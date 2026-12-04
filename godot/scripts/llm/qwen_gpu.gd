extends Node
# Runs the Qwen 2.5 0.5B language model on the GPU with ordinary 2D fragment shaders (only plain
# drawing shaders, so it works on the Compatibility renderer and in Xogot).
#
# How: one big off-screen SubViewport picture (4096 x 2128, RGBA8, never cleared) is the model's
# memory. Every number is one pixel holding the 4 bytes of a 32-bit float. Each step of the model
# is a ColorRect drawn over the pixels it produces, with a shader that reads earlier results from
# the back buffer; a BackBufferCopy right after it makes those results readable by the next step.
# One render of the picture = one word through all 24 layers. The KV cache (what the model
# remembers of earlier words) is the top 2048 rows and stays between renders, so a conversation
# that starts the same way as the last one only pays for the new words.
# The weights are the model file's raw bytes uploaded as RGBA8 textures; the shaders decode the
# quantised formats (Q8_0, Q5_0, Q4_K, Q6_K) themselves.

signal loaded
signal load_failed(message)
signal load_progress(fraction)
signal token_ready(id)

const Gguf := preload("res://scripts/llm/gguf.gd")
const Tokenizer := preload("res://scripts/llm/qwen_tokenizer.gd")

const MAXPOS := 1024
const D := 896
const FF := 4864
const LAYERS := 24
const VOCAB := 151936
const TEX_W := 4096
const CHUNK := 65536                 # embedding rows per texture

# Rows of the picture.
const X_ROW := 2048        # residual stream
const XN_ROW := 2049       # normed
const Q_ROW := 2050
const ATT_ROW := 2051
const H_ROW := 2052        # 2 rows: feed-forward hidden
const SC_ROW := 2056       # 14 rows: attention scores
const LOGIT_ROW := 2072    # 38 rows
const R1_ROW := 2112
const R2_ROW := 2113
const R3_ROW := 2114
const S1_ROW := 2116       # value row + index row
const S2_ROW := 2118
const S3_ROW := 2120
const HEIGHT := 2128

const GROUP := 64
const R1_N := (VOCAB + GROUP - 1) / GROUP      # 2374
const R2_N := (R1_N + GROUP - 1) / GROUP       # 38
const ROPE_BASE := 1000000.0
const COPIES := 4                    # most words read in one frame

# Sampling (how adventurous the words are).
var temperature := 0.7
var min_p := 0.05
var penalty := 1.15

var tokenizer
var is_loaded := false
var busy := false

var _vp: SubViewport
var _rb: SubViewport
var _rb_mat: ShaderMaterial
var _emb_tex: Array = []
var _layer_tex: Array = []
var _layer_t: Array = []          # per layer: tensor name -> [offset in its texture, type]
var _head_tex: ImageTexture
var _chains: Array = []           # COPIES x {node, embed, layers (per layer dict of nodes/materials)}
var _per_frame := 1.0             # how many words to read per frame (grows while the frame rate allows)
var force_per_frame := 0          # (tests: always read this many words per frame)
var _head: Node2D
var _reduce_mats: Array = []
var _shaders := {}

var _cached := PackedInt32Array()  # the words whose memory is in the KV cache, in order
var _queue: Array = []             # [token, sample]
var _waiting := -1
var _step := 0
var _recent := PackedInt32Array()
var _flip_row := -1


# ---------------------------------------------------------------- loading

func load_model(path: String) -> void:
	var g := Gguf.new()
	if not g.read(path):
		load_failed.emit(g.error)
		return
	if g.meta.get("general.architecture", "") != "qwen2" or int(g.meta.get("qwen2.block_count", 0)) != LAYERS \
			or int(g.meta.get("qwen2.embedding_length", 0)) != D:
		load_failed.emit("this isn't the Qwen 2.5 0.5B model")
		return
	tokenizer = Tokenizer.new(g.meta["tokenizer.ggml.tokens"], g.meta["tokenizer.ggml.merges"])
	load_progress.emit(0.05)
	await get_tree().process_frame
	var f := FileAccess.open(path, FileAccess.READ)
	# The embedding table, in 3 textures of CHUNK rows.
	var emb: Dictionary = g.tensors["token_embd.weight"]
	if emb.type != 8:
		load_failed.emit("unexpected embedding format")
		return
	var start := 0
	while start < VOCAB:
		var rows := mini(CHUNK, VOCAB - start)
		f.seek(emb.offset + start * 952)
		_emb_tex.append(_texture(f.get_buffer(rows * 952)))
		start += rows
		load_progress.emit(0.05 + 0.35 * start / VOCAB)
		await get_tree().process_frame
	# Each layer's tensors sit together in the file: one texture per layer.
	for l in LAYERS:
		var names := ["attn_norm.weight", "attn_q.weight", "attn_q.bias", "attn_k.weight", "attn_k.bias",
				"attn_v.weight", "attn_v.bias", "attn_output.weight", "ffn_norm.weight", "ffn_gate.weight",
				"ffn_up.weight", "ffn_down.weight"]
		var lo := 1 << 62
		var hi := 0
		for n in names:
			var t: Dictionary = g.tensors["blk.%d.%s" % [l, n]]
			if Gguf.type_size(t.type, 1 if t.type == 0 else 256) < 0 and t.type != 0:
				load_failed.emit("unsupported tensor format %d" % t.type)
				return
			lo = mini(lo, t.offset)
			hi = maxi(hi, t.offset + t.size)
		var info := {}
		for n in names:
			var t: Dictionary = g.tensors["blk.%d.%s" % [l, n]]
			info[n] = [t.offset - lo, t.type]
		f.seek(lo)
		_layer_tex.append(_texture(f.get_buffer(hi - lo)))
		_layer_t.append(info)
		load_progress.emit(0.4 + 0.55 * (l + 1) / LAYERS)
		await get_tree().process_frame
	var on: Dictionary = g.tensors["output_norm.weight"]
	f.seek(on.offset)
	_head_tex = _texture(f.get_buffer(on.size))
	_build()
	load_progress.emit(1.0)
	is_loaded = true
	loaded.emit()


func _texture(bytes: PackedByteArray) -> ImageTexture:
	var rows := bytes.size() / (TEX_W * 4) + 2      # (a spare row for reads past the end)
	bytes.resize(rows * TEX_W * 4)
	return ImageTexture.create_from_image(Image.create_from_data(TEX_W, rows, false, Image.FORMAT_RGBA8, bytes))


# ---------------------------------------------------------------- the pipeline

func _mat(name: String, params := {}) -> ShaderMaterial:
	if not _shaders.has(name):
		_shaders[name] = load("res://shaders/llm/llm_%s.gdshader" % name)
	var m := ShaderMaterial.new()
	m.shader = _shaders[name]
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


func _pass(parent: Node, rect: Rect2, mat: ShaderMaterial) -> Array:
	var r := ColorRect.new()
	r.position = rect.position
	r.size = rect.size
	r.material = mat
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	var c := BackBufferCopy.new()
	c.copy_mode = BackBufferCopy.COPY_MODE_RECT
	c.rect = rect
	parent.add_child(c)
	return [r, c]


# Rectangles covering n numbers laid out 4096 to a row from `row` (+ `first` numbers in).
func _lin(row: int, first: int, n: int) -> Array:
	var out := []
	var i := first
	var end := first + n
	while i < end:
		var x := i % TEX_W
		var y := row + i / TEX_W
		var w := mini(TEX_W - x, end - i)
		if x == 0 and end - i >= TEX_W:
			var full := (end - i) / TEX_W
			out.append(Rect2(0, y, TEX_W, full))
			i += full * TEX_W
		else:
			out.append(Rect2(x, y, w, 1))
			i += w
	return out


func _build() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(TEX_W, HEIGHT)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var root := Node2D.new()
	_vp.add_child(root)
	# A full copy of the picture into the back buffer comes first, so the KV cache is readable
	# even if the back buffer didn't keep it from the last render.
	var all := BackBufferCopy.new()
	all.copy_mode = BackBufferCopy.COPY_MODE_RECT
	all.rect = Rect2(0, 0, TEX_W, HEIGHT)
	root.add_child(all)
	# COPIES chains, each takes one word through all 24 layers; when the phone keeps up, several
	# words are read per frame (one chain each, one after another in the same render).
	for k in COPIES:
		_chains.append(_build_chain(root))
	# The head: final norm, logits, picking the next word.
	_head = Node2D.new()
	root.add_child(_head)
	_pass(_head, Rect2(0, XN_ROW, D, 1), _mat("norm", {"wt": _head_tex, "in_row": X_ROW, "w_off": 0}))
	for c in _emb_tex.size():
		var m := _mat("logits", {"wt": _emb_tex[c], "in_row": XN_ROW, "out_row": LOGIT_ROW, "chunk_start": c * CHUNK})
		for rect in _lin(LOGIT_ROW, c * CHUNK, mini(CHUNK, VOCAB - c * CHUNK)):
			_pass(_head, rect, m)
	var common := {"logit_row": LOGIT_ROW, "group": GROUP, "last_word": Tokenizer.IM_END, "max_x": 0, "max_y": R3_ROW}
	var steps := [
		[0, 0, VOCAB, R1_ROW, R1_N, 1],
		[1, R1_ROW, R1_N, R2_ROW, R2_N, 1],
		[1, R2_ROW, R2_N, R3_ROW, 1, 1],
		[2, 0, VOCAB, S1_ROW, R1_N, 2],
		[3, S1_ROW, R1_N, S2_ROW, R2_N, 2],
		[3, S2_ROW, R2_N, S3_ROW, 3, 2],
	]
	for s in steps:
		var p := common.duplicate()
		p.merge({"mode": s[0], "in_row": s[1], "n_in": s[2], "out_row": s[3], "stamp": s[3] == S3_ROW})
		var m := _mat("reduce", p)
		_reduce_mats.append(m)
		_pass(_head, Rect2(0, s[3], s[4], s[5]), m)
	# The tiny picture the CPU reads the chosen word from.
	_rb = SubViewport.new()
	_rb.size = Vector2i(6, 1)
	_rb.transparent_bg = true
	_rb.disable_3d = true
	_rb.gui_disable_input = true
	_rb.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_rb)
	_rb_mat = _mat("readback", {"src": _vp.get_texture(), "row_a": S3_ROW + 1, "row_b": HEIGHT - 1 - (S3_ROW + 1)})
	var r := ColorRect.new()
	r.size = Vector2(6, 1)
	r.material = _rb_mat
	_rb.add_child(r)


func _build_chain(root: Node) -> Dictionary:
	var node := Node2D.new()
	root.add_child(node)
	var chain := {"node": node, "layers": []}
	chain.embed = _mat("embed", {"wt": _emb_tex[0]})
	_pass(node, Rect2(0, X_ROW, D, 1), chain.embed)
	for l in LAYERS:
		var g := Node2D.new()
		node.add_child(g)
		var t: Dictionary = _layer_t[l]
		var tex: ImageTexture = _layer_tex[l]
		var kx := (l % 12) * 256
		var ky0 := (l / 12) * MAXPOS
		var e := {"kx": kx, "ky0": ky0}
		_pass(g, Rect2(0, XN_ROW, D, 1), _mat("norm", {"wt": tex, "in_row": X_ROW, "w_off": t["attn_norm.weight"][0]}))
		var qkv := []
		for part in 3:
			var wn: String = ["attn_q.weight", "attn_k.weight", "attn_v.weight"][part]
			var bn: String = ["attn_q.bias", "attn_k.bias", "attn_v.bias"][part]
			var x0: int = [0, kx, kx + 128][part]
			var m := _mat("qkv", {"wt": tex, "part": part, "x0": x0, "in_row": XN_ROW, "type": t[wn][1],
					"w_off": t[wn][0], "b_off": t[bn][0]})
			var rect := Rect2(0, Q_ROW, D, 1) if part == 0 else Rect2(x0, ky0, 128, 1)
			qkv.append([m] + _pass(g, rect, m))
		e.qkv = qkv
		e.scores_mat = _mat("scores", {"q_row": Q_ROW, "sc_row": SC_ROW, "kx": kx, "ky0": ky0})
		e.scores = _pass(g, Rect2(0, SC_ROW, 1, 14), e.scores_mat)
		e.attn_mat = _mat("attn", {"sc_row": SC_ROW, "vx": kx + 128, "ky0": ky0, "npos": 1})
		_pass(g, Rect2(0, ATT_ROW, D, 1), e.attn_mat)
		_pass(g, Rect2(0, X_ROW, D, 1), _mat("matres", {"wt": tex, "in_row": ATT_ROW, "n_in": D, "res_row": X_ROW,
				"type": t["attn_output.weight"][1], "w_off": t["attn_output.weight"][0]}))
		_pass(g, Rect2(0, XN_ROW, D, 1), _mat("norm", {"wt": tex, "in_row": X_ROW, "w_off": t["ffn_norm.weight"][0]}))
		var gu := _mat("gateup", {"wt": tex, "in_row": XN_ROW, "out_row": H_ROW, "type": t["ffn_gate.weight"][1],
				"g_off": t["ffn_gate.weight"][0], "u_off": t["ffn_up.weight"][0]})
		for rect in _lin(H_ROW, 0, FF):
			_pass(g, rect, gu)
		_pass(g, Rect2(0, X_ROW, D, 1), _mat("matres", {"wt": tex, "in_row": H_ROW, "n_in": FF, "res_row": X_ROW,
				"type": t["ffn_down.weight"][1], "w_off": t["ffn_down.weight"][0]}))
		chain.layers.append(e)
	return chain


# ---------------------------------------------------------------- running

# Feed a whole conversation (word ids). Whatever it shares with the start of the last one is
# already remembered; the rest is fed in, and after the last word the model picks the next one
# (token_ready). Call feed_next(id) to keep going, or stop by not calling it.
func run(tokens: PackedInt32Array) -> void:
	var c := 0
	while c < mini(_cached.size(), tokens.size()) and _cached[c] == tokens[c]:
		c += 1
	c = mini(c, tokens.size() - 1)
	_cached = _cached.slice(0, c)
	_queue.clear()
	_waiting = -1      # (a word still being picked for an earlier request is ignored)
	_recent = PackedInt32Array()
	for i in range(c, tokens.size()):
		_queue.append([tokens[i], i == tokens.size() - 1])
	busy = true


func feed_next(id: int) -> void:
	_recent.append(id)
	if _recent.size() > 64:
		_recent = _recent.slice(_recent.size() - 64)
	_queue.append([id, true])


func position() -> int:
	return _cached.size() + _queue.size()


func stop() -> void:
	_queue.clear()
	_waiting = -1
	busy = false


func _process(delta: float) -> void:
	if not is_loaded:
		return
	if _waiting >= 0:
		var got := _read_result()
		if got[0] != _waiting:
			return
		_waiting = -1
		_rb.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _queue.is_empty():
			busy = false
		token_ready.emit(got[1])
	if _queue.is_empty() or _cached.size() >= MAXPOS:
		return
	# Reading a long prompt: more words per frame while the game stays smooth, fewer if not.
	if delta < 1.0 / 50.0:
		_per_frame = minf(_per_frame + 0.25, COPIES)
	elif delta > 1.0 / 28.0:
		_per_frame = maxf(_per_frame - 1.0, 1.0)
	var n := 0
	var sample := false
	var limit := force_per_frame if force_per_frame > 0 else int(_per_frame)
	while n < limit and not _queue.is_empty() and _cached.size() < MAXPOS:
		var e: Array = _queue.pop_front()
		_configure(_chains[n], e[0], _cached.size())
		_cached.append(e[0])
		n += 1
		if e[1]:
			sample = true
			break
	for k in COPIES:
		_chains[k].node.visible = k < n
	_head.visible = sample
	if sample:
		_step += 1
		var recent := PackedInt32Array(_recent)
		recent.resize(64)
		for m in _reduce_mats:
			m.set_shader_parameter("temp", temperature)
			m.set_shader_parameter("minp_log", log(min_p))
			m.set_shader_parameter("seed", randi() & 0x7fffffff)
			m.set_shader_parameter("recent", recent)
			m.set_shader_parameter("n_recent", _recent.size())
			m.set_shader_parameter("penalty", penalty)
			m.set_shader_parameter("step", _step)
		_waiting = _step
		_rb.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# One chain reads one word at position `pos`.
func _configure(chain: Dictionary, token: int, pos: int) -> void:
	var embed: ShaderMaterial = chain.embed
	embed.set_shader_parameter("wt", _emb_tex[token / CHUNK])
	embed.set_shader_parameter("row_in_chunk", token % CHUNK)
	var rope := PackedVector2Array()
	for i in 32:
		var a := pos * pow(ROPE_BASE, -float(i) / 32.0)
		rope.append(Vector2(cos(a), sin(a)))
	for e in chain.layers:
		for part in 3:
			var q: Array = e.qkv[part]
			q[0].set_shader_parameter("rope", rope)
			if part > 0:
				var y: int = e.ky0 + pos
				q[1].position.y = y
				q[2].rect = Rect2(q[1].position, q[1].size)
		e.scores[0].size = Vector2(pos + 1, 14)
		e.scores[1].rect = Rect2(0, SC_ROW, pos + 1, 14)
		e.attn_mat.set_shader_parameter("npos", pos + 1)


# [step, token] from the tiny picture, or [-1, 0] while it isn't there yet.
func _read_result() -> Array:
	var img := _rb.get_texture().get_image()
	if img == null or img.is_empty():
		return [-1, 0]
	var b := img.get_data()
	if img.get_format() != Image.FORMAT_RGBA8 or b.size() < 24:
		img.convert(Image.FORMAT_RGBA8)
		b = img.get_data()
	for base in [0, 12]:
		if is_equal_approx(b.decode_float(base + 8), 12345.0):
			return [int(b.decode_float(base + 4)), int(b.decode_float(base))]
	return [-1, 0]
