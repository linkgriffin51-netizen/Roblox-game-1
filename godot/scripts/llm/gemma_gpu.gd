extends Node
# Runs the Gemma 3 270M language model on the GPU with ordinary 2D fragment shaders (only plain
# drawing shaders, so it works on the Compatibility renderer and in Xogot).
#
# How: a small off-screen SubViewport picture (1024 x 323, RGBA8, ~1.3 MB) is the model's working
# memory. Every number is one pixel holding the 4 bytes of a 32-bit float. Each step of the model
# is a ColorRect drawn over the pixels it produces, with a shader that reads earlier results from
# the back buffer; a BackBufferCopy right after it makes those results readable by the next step.
# (Kept small on purpose: a phone GPU saves and reloads the whole picture at every one of those
# ~280 copies per word.) One render = one word through all 24 layers per chain.
# The KV cache (what the model remembers of earlier words) is a SECOND picture (`_kv`, 3072 x
# 3072, never cleared) that is drawn once per frame, after the working picture: each chain leaves
# its word's keys/values in 9 rows of the working picture and a copy pass moves them into the KV
# picture at the word's position. So a conversation that starts the same way as the last one only
# pays for the new words.
# The weights are the model file's raw bytes uploaded as RGBA8 textures; the shaders decode the
# quantised formats (Q8_0, Q5_0, Q4_K, Q6_K) themselves.

signal loaded
signal load_failed(message)
signal load_progress(fraction)
signal token_ready(id)

const Gguf := preload("res://scripts/llm/gguf.gd")
const Tokenizer := preload("res://scripts/llm/gemma_tokenizer.gd")

const MAXPOS := 1024
const D := 640
const FF := 2048
const LAYERS := 18
const HEADS := 4                     # query heads of 256 (one shared key/value head)
const VOCAB := 262144
const EMB_ROW_BYTES := 680           # Q8_0: 640 numbers
const TEX_W := 4096                  # weight textures
const LW := 1024                     # working picture width (long vectors wrap)
const CHUNK := 65536                 # embedding rows per texture
const KV_W := 3072                   # KV picture: 6 layers x (256 keys + 256 values) per band
const KV_H := 3 * MAXPOS             # 3 bands of MAXPOS rows
const KV_ROWS := 9                   # working-picture rows of new keys/values per chain
const WINDOW := 512                  # the near ("sliding") layers look back this many words

# Rows of the working picture.
const X_ROW := 0           # residual stream
const XN_ROW := 1          # normed
const QR_ROW := 2          # q before its norm
const KR_ROW := 3          # k before its norm
const Q_ROW := 4
const ATT_ROW := 5
const O_ROW := 6           # attention / feed-forward output before its norm
const H_ROW := 7           # 2 rows: feed-forward hidden
const SC_ROW := 9          # 4 rows: attention scores
const KVNEW_ROW := 13      # 9 rows per chain: this frame's keys/values
const LOGIT_ROW := 49      # 256 rows
const R1_ROW := 305        # 4 rows
const R2_ROW := 309
const R3_ROW := 310
const S1V_ROW := 311       # 4 rows of values, then 4 of word numbers
const S1I_ROW := 315
const S2V_ROW := 319
const S2I_ROW := 320
const S3V_ROW := 321
const S3I_ROW := 322       # chosen word, step, magic (what the CPU reads)
const HEIGHT := 323

const GROUP := 64
const R1_N := (VOCAB + GROUP - 1) / GROUP      # 4096
const R2_N := (R1_N + GROUP - 1) / GROUP       # 64
const ROPE_GLOBAL := 1000000.0       # every 6th layer looks at the whole conversation
const ROPE_LOCAL := 10000.0
const COPIES := 4                    # most words read in one frame

# Sampling (how adventurous the words are).
var temperature := 0.7
var min_p := 0.05
var penalty := 1.15

var tokenizer
var is_loaded := false
var busy := false
var running := true               # false: hold still (the chat window is closed), carry on later

var _vp: SubViewport
var _kv: SubViewport
var _kv_mats: Array = []          # COPIES x 2 bands of copy passes
var _kv_rects: Array = []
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
var _flip := false                # other viewports' pictures read upside down (found at load)
var _calibrating := false
var _attn_mats: Array = []        # every scores/attn material (base_pos, flip)


# ---------------------------------------------------------------- loading

func load_model(path: String) -> void:
	var g := Gguf.new()
	if not g.read(path):
		load_failed.emit(g.error)
		return
	if g.meta.get("general.architecture", "") != "gemma3" or int(g.meta.get("gemma3.block_count", 0)) != LAYERS \
			or int(g.meta.get("gemma3.embedding_length", 0)) != D:
		load_failed.emit("this isn't the Gemma 3 270M model")
		return
	tokenizer = Tokenizer.new(g.meta["tokenizer.ggml.tokens"], g.meta["tokenizer.ggml.scores"],
			g.meta["tokenizer.ggml.token_type"])
	load_progress.emit(0.05)
	await get_tree().process_frame
	var f := FileAccess.open(path, FileAccess.READ)
	# The embedding table, in 4 textures of CHUNK rows.
	var emb: Dictionary = g.tensors["token_embd.weight"]
	if emb.type != 8:
		load_failed.emit("unexpected embedding format")
		return
	var start := 0
	while start < VOCAB:
		var rows := mini(CHUNK, VOCAB - start)
		f.seek(emb.offset + start * EMB_ROW_BYTES)
		_emb_tex.append(_texture(f.get_buffer(rows * EMB_ROW_BYTES)))
		start += rows
		load_progress.emit(0.05 + 0.35 * start / VOCAB)
		await get_tree().process_frame
	# Each layer's tensors sit together in the file: one texture per layer.
	for l in LAYERS:
		var names := ["attn_norm.weight", "attn_q.weight", "attn_k.weight", "attn_v.weight", "attn_q_norm.weight",
				"attn_k_norm.weight", "attn_output.weight", "post_attention_norm.weight", "ffn_norm.weight",
				"ffn_gate.weight", "ffn_up.weight", "ffn_down.weight", "post_ffw_norm.weight"]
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
	# One render of just the word-picking passes, to see which way up the picture reads back.
	_calibrating = true
	for k in COPIES:
		_chains[k].node.visible = false
	_head.visible = true
	_step = 1
	_waiting = 1
	for m in _reduce_mats:
		m.set_shader_parameter("step", _step)
	_rb.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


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


# Rectangles covering n numbers laid out LW to a row from `row` (+ `first` numbers in).
func _lin(row: int, first: int, n: int) -> Array:
	var out := []
	var i := first
	var end := first + n
	while i < end:
		var x := i % LW
		var y := row + i / LW
		var w := mini(LW - x, end - i)
		if x == 0 and end - i >= LW:
			var full := (end - i) / LW
			out.append(Rect2(0, y, LW, full))
			i += full * LW
		else:
			out.append(Rect2(x, y, w, 1))
			i += w
	return out


func _viewport(size: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.transparent_bg = true
	v.disable_3d = true
	v.gui_disable_input = true
	v.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return v


func _build() -> void:
	# Nesting sets the drawing order within a frame (children first): working picture, then the
	# KV picture (copies this frame's keys/values in), then the tiny readback picture.
	_rb = _viewport(Vector2i(6, 1))
	add_child(_rb)
	_kv = _viewport(Vector2i(KV_W, KV_H))
	_rb.add_child(_kv)
	_vp = _viewport(Vector2i(LW, HEIGHT))
	_kv.add_child(_vp)
	var root := Node2D.new()
	_vp.add_child(root)
	# COPIES chains, each takes one word through all 24 layers; when the phone keeps up, several
	# words are read per frame (one chain each, one after another in the same render).
	for k in COPIES:
		_chains.append(_build_chain(root, k))
	# The head: final norm, logits, picking the next word.
	_head = Node2D.new()
	root.add_child(_head)
	_pass(_head, Rect2(0, XN_ROW, D, 1), _mat("norm", {"wt": _head_tex, "in_row": X_ROW, "n": D, "w_off": 0}))
	for c in _emb_tex.size():
		var m := _mat("logits", {"wt": _emb_tex[c], "in_row": XN_ROW, "out_row": LOGIT_ROW, "chunk_start": c * CHUNK})
		for rect in _lin(LOGIT_ROW, c * CHUNK, mini(CHUNK, VOCAB - c * CHUNK)):
			_pass(_head, rect, m)
	var common := {"logit_row": LOGIT_ROW, "group": GROUP, "stop_a": Tokenizer.EOS, "stop_b": Tokenizer.END_OF_TURN,
			"max_x": 0, "max_y": R3_ROW}
	# [mode, in values, in word numbers, n in, out values, out word numbers (-1: none), n out]
	var steps := [
		[0, 0, 0, VOCAB, R1_ROW, -1, R1_N],
		[1, R1_ROW, 0, R1_N, R2_ROW, -1, R2_N],
		[1, R2_ROW, 0, R2_N, R3_ROW, -1, 1],
		[2, 0, 0, VOCAB, S1V_ROW, S1I_ROW, R1_N],
		[3, S1V_ROW, S1I_ROW, R1_N, S2V_ROW, S2I_ROW, R2_N],
		[3, S2V_ROW, S2I_ROW, R2_N, S3V_ROW, S3I_ROW, 3],
	]
	for s in steps:
		var p := common.duplicate()
		p.merge({"mode": s[0], "in_row": s[1], "in_idx_row": s[2], "n_in": s[3], "out_row": s[4],
				"out_idx_row": s[5], "stamp": s[4] == S3V_ROW})
		var m := _mat("reduce", p)
		_reduce_mats.append(m)
		for rect in _lin(s[4], 0, s[6]):
			_pass(_head, rect, m)
		if s[5] >= 0:
			for rect in _lin(s[5], 0, s[6]):
				_pass(_head, rect, m)
	# The KV picture: per chain and band, one row copied in from the working picture.
	for k in COPIES:
		for band in 3:
			var m := _mat("kvcopy", {"src": _vp.get_texture(), "src_row": KVNEW_ROW + k * KV_ROWS, "band": band,
					"src_h": HEIGHT})
			var r := ColorRect.new()
			r.size = Vector2(KV_W, 1)
			r.material = m
			r.visible = false
			_kv.add_child(r)
			_kv_mats.append(m)
			_kv_rects.append(r)
	# The tiny picture the CPU reads the chosen word from (both ways up; the magic number says which).
	_rb_mat = _mat("readback", {"src": _vp.get_texture(), "row_a": S3I_ROW, "row_b": HEIGHT - 1 - S3I_ROW})
	var r := ColorRect.new()
	r.size = Vector2(6, 1)
	r.material = _rb_mat
	_rb.add_child(r)


func _build_chain(root: Node, chain_index: int) -> Dictionary:
	var node := Node2D.new()
	root.add_child(node)
	var chain := {"node": node, "layers": []}
	chain.embed = _mat("embed", {"wt": _emb_tex[0], "scale": sqrt(float(D))})
	_pass(node, Rect2(0, X_ROW, D, 1), chain.embed)
	var kv_row := KVNEW_ROW + chain_index * KV_ROWS
	for l in LAYERS:
		var g := Node2D.new()
		node.add_child(g)
		var t: Dictionary = _layer_t[l]
		var tex: ImageTexture = _layer_tex[l]
		var e := {"global": l % 6 == 5}
		_pass(g, Rect2(0, XN_ROW, D, 1), _mat("norm", {"wt": tex, "in_row": X_ROW, "n": D, "w_off": t["attn_norm.weight"][0]}))
		# q (4 heads x 256), k (256) before their norms; v straight into this chain's new keys/values.
		var kx := (l % 2) * 512
		var ky := kv_row + l / 2
		_pass(g, Rect2(0, QR_ROW, 1024, 1), _mat("mat", {"wt": tex, "in_row": XN_ROW, "n_in": D, "x0": 0,
				"type": t["attn_q.weight"][1], "w_off": t["attn_q.weight"][0]}))
		_pass(g, Rect2(0, KR_ROW, 256, 1), _mat("mat", {"wt": tex, "in_row": XN_ROW, "n_in": D, "x0": 0,
				"type": t["attn_k.weight"][1], "w_off": t["attn_k.weight"][0]}))
		_pass(g, Rect2(kx + 256, ky, 256, 1), _mat("mat", {"wt": tex, "in_row": XN_ROW, "n_in": D, "x0": kx + 256,
				"type": t["attn_v.weight"][1], "w_off": t["attn_v.weight"][0]}))
		e.qn = _mat("headnorm", {"wt": tex, "in_row": QR_ROW, "x0": 0, "w_off": t["attn_q_norm.weight"][0]})
		_pass(g, Rect2(0, Q_ROW, 1024, 1), e.qn)
		e.kn = _mat("headnorm", {"wt": tex, "in_row": KR_ROW, "x0": kx, "w_off": t["attn_k_norm.weight"][0]})
		_pass(g, Rect2(kx, ky, 256, 1), e.kn)
		var kv := {"kvt": _kv.get_texture(), "kv_h": KV_H, "new_row": KVNEW_ROW, "layer": l,
				"kx": (l % 6) * 512, "ky0": (l / 6) * MAXPOS}
		e.scores_mat = _mat("scores", kv.merged({"q_row": Q_ROW, "sc_row": SC_ROW}))
		e.scores = _pass(g, Rect2(0, SC_ROW, 1, HEADS), e.scores_mat)
		e.attn_mat = _mat("attn", kv.merged({"sc_row": SC_ROW, "npos": 1, "p_start": 0}))
		_pass(g, Rect2(0, ATT_ROW, 1024, 1), e.attn_mat)
		_attn_mats.append(e.scores_mat)
		_attn_mats.append(e.attn_mat)
		_pass(g, Rect2(0, O_ROW, D, 1), _mat("mat", {"wt": tex, "in_row": ATT_ROW, "n_in": 1024, "x0": 0,
				"type": t["attn_output.weight"][1], "w_off": t["attn_output.weight"][0]}))
		_pass(g, Rect2(0, X_ROW, D, 1), _mat("normres", {"wt": tex, "in_row": O_ROW, "res_row": X_ROW, "n": D,
				"w_off": t["post_attention_norm.weight"][0]}))
		_pass(g, Rect2(0, XN_ROW, D, 1), _mat("norm", {"wt": tex, "in_row": X_ROW, "n": D, "w_off": t["ffn_norm.weight"][0]}))
		var gu := _mat("gateup", {"wt": tex, "in_row": XN_ROW, "out_row": H_ROW, "type": t["ffn_gate.weight"][1],
				"g_off": t["ffn_gate.weight"][0], "u_off": t["ffn_up.weight"][0]})
		for rect in _lin(H_ROW, 0, FF):
			_pass(g, rect, gu)
		_pass(g, Rect2(0, O_ROW, D, 1), _mat("mat", {"wt": tex, "in_row": H_ROW, "n_in": FF, "x0": 0,
				"type": t["ffn_down.weight"][1], "w_off": t["ffn_down.weight"][0]}))
		_pass(g, Rect2(0, X_ROW, D, 1), _mat("normres", {"wt": tex, "in_row": O_ROW, "res_row": X_ROW, "n": D,
				"w_off": t["post_ffw_norm.weight"][0]}))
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
	if _vp == null:
		return
	for r in _kv_rects:
		r.visible = false
	if _waiting >= 0:
		var got := _read_result()
		if got[0] != _waiting:
			return
		_waiting = -1
		_rb.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _calibrating:
			_finish_calibration(got[2])
			return
		if _queue.is_empty():
			busy = false
		token_ready.emit(got[1])
	if not running or _calibrating or _queue.is_empty() or _cached.size() >= MAXPOS:
		return
	# Reading a long prompt: more words per frame while the game stays smooth, fewer if not.
	if delta < 1.0 / 50.0:
		_per_frame = minf(_per_frame + 0.25, COPIES)
	elif delta > 1.0 / 28.0:
		_per_frame = maxf(_per_frame - 1.0, 1.0)
	var n := 0
	var sample := false
	var base := _cached.size()
	for m in _attn_mats:
		m.set_shader_parameter("base_pos", base)
	var limit := force_per_frame if force_per_frame > 0 else int(_per_frame)
	while n < limit and not _queue.is_empty() and _cached.size() < MAXPOS:
		var e: Array = _queue.pop_front()
		_configure(_chains[n], e[0], _cached.size())
		for band in 3:
			var r: ColorRect = _kv_rects[n * 3 + band]
			r.position = Vector2(0, band * MAXPOS + _cached.size())
			r.visible = true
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
	_kv.render_target_update_mode = SubViewport.UPDATE_ONCE


func _finish_calibration(flipped: bool) -> void:
	_calibrating = false
	_flip = flipped
	for m in _attn_mats:
		m.set_shader_parameter("kv_flip", _flip)
	for m in _kv_mats:
		m.set_shader_parameter("flip", _flip)
	_step = 1
	is_loaded = true
	loaded.emit()


# One chain reads one word at position `pos`.
func _configure(chain: Dictionary, token: int, pos: int) -> void:
	var embed: ShaderMaterial = chain.embed
	embed.set_shader_parameter("wt", _emb_tex[token / CHUNK])
	embed.set_shader_parameter("row_in_chunk", token % CHUNK)
	var tables := {}
	for base in [ROPE_GLOBAL, ROPE_LOCAL]:
		var rope := PackedVector2Array()
		for i in 128:
			var a := pos * pow(base, -float(i) / 128.0)
			rope.append(Vector2(cos(a), sin(a)))
		tables[base] = rope
	for e in chain.layers:
		var rope: PackedVector2Array = tables[ROPE_GLOBAL if e.global else ROPE_LOCAL]
		e.qn.set_shader_parameter("rope", rope)
		e.kn.set_shader_parameter("rope", rope)
		e.scores[0].size = Vector2(pos + 1, HEADS)
		e.scores[1].rect = Rect2(0, SC_ROW, pos + 1, HEADS)
		e.attn_mat.set_shader_parameter("npos", pos + 1)
		e.attn_mat.set_shader_parameter("p_start", 0 if e.global else maxi(0, pos - WINDOW + 1))


# [step, token, upside down] from the tiny picture, or [-1, 0, false] while it isn't there yet.
func _read_result() -> Array:
	var img := _rb.get_texture().get_image()
	if img == null or img.is_empty():
		return [-1, 0, false]
	var b := img.get_data()
	if img.get_format() != Image.FORMAT_RGBA8 or b.size() < 24:
		img.convert(Image.FORMAT_RGBA8)
		b = img.get_data()
	for base in [0, 12]:
		if is_equal_approx(b.decode_float(base + 8), 12345.0):
			return [int(b.decode_float(base + 4)), int(b.decode_float(base)), base == 12]
	return [-1, 0, false]
