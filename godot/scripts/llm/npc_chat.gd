extends Node
# The characters' "brain": the Gemma 3 270M model the user put in the repo's Releases (tag Llm).
# It's 253 MB, too big for git, so the game downloads it once, by itself when the game starts
# (auto_start), into the phone's own storage (user://), loads it onto the GPU (gemma_gpu.gd), and keeps a separate conversation with each character (npc_personas.gd).
# The model only WORKS while the chat window is open (set_active): running it costs the phone's
# GPU a lot, so it never runs in the background while you play.

signal changed      # state / progress changed (the chat window redraws)

const GemmaGPU := preload("res://scripts/llm/gemma_gpu.gd")
const Personas := preload("res://scripts/llm/npc_personas.gd")
const Tokenizer := preload("res://scripts/llm/gemma_tokenizer.gd")

var model_url := "https://github.com/linkgriffin51-netizen/Roblox-game-1/releases/download/Llm/google_gemma-3-270m-it-Q4_K_M.gguf"
const MODEL_SIZE := 253115168
const MODEL_PATH := "user://gemma-3-270m-it-q4_k_m.gguf"
const OLD_MODELS := ["user://qwen2.5-0.5b-instruct-q4_k_m.gguf", "user://qwen2.5-0.5b-instruct-q4_k_m.gguf.part"]
const MAX_REPLY := 72        # words (tokens) per answer at most
const KEEP_TURNS := 6        # how many earlier exchanges each character remembers

# missing -> downloading -> downloaded -> loading -> ready; failed (message says why)
var state := "missing"
var progress := 0.0
var message := ""
var day_night: Node          # (for "it is night")
var warm_up := true          # (tests switch off the early read of a character's instructions)
var engine: Node
var _active := false         # the chat window is open: the model may work
var _in_memory := ""         # whose instructions the model last read

var _http: HTTPRequest
var _histories := {}         # character id -> [[question, reply ids], ...]
var _prefix_cache := {}      # character id + time of day -> ids of the system part + examples
var _asking := ""
var _question := ""
var _reply := PackedInt32Array()
var _decoder
var _on_piece: Callable
var _on_done: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS    # (the game is paused while the chat window is open)
	# The first chat brain (Qwen, 398 MB) was replaced by Gemma: free the phone's space.
	for old in OLD_MODELS:
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
	if _model_ok():
		state = "downloaded"


func _model_ok() -> bool:
	var f := FileAccess.open(MODEL_PATH, FileAccess.READ)
	return f != null and f.get_length() == MODEL_SIZE


# On game start: download the model if it isn't on the phone yet (it then loads by itself),
# or load it if it is, so chatting is ready without tapping anything.
func auto_start() -> void:
	if state == "missing":
		download()
	elif state == "downloaded":
		load_model()


func busy() -> bool:
	return _asking != ""


# ------------------------------------------------------------------ download + load

func download() -> void:
	if state != "missing" and state != "failed":
		return
	if _model_ok():
		state = "downloaded"
		changed.emit()
		return
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_file = MODEL_PATH + ".part"
	_http.download_chunk_size = 1 << 20
	_http.timeout = 0.0
	_http.request_completed.connect(_on_downloaded)
	add_child(_http)
	var err := _http.request(model_url)
	if err != OK:
		_fail("couldn't start the download (%s)" % error_string(err))
		return
	state = "downloading"
	progress = 0.0
	changed.emit()


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	var part := MODEL_PATH + ".part"
	var f := FileAccess.open(part, FileAccess.READ)
	var size := f.get_length() if f else 0
	f = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size != MODEL_SIZE:
		DirAccess.remove_absolute(part)
		_fail("download didn't finish (%s, %d) - check the internet and try again" % [result, code])
		return
	DirAccess.remove_absolute(MODEL_PATH)
	DirAccess.rename_absolute(part, MODEL_PATH)
	state = "downloaded"
	changed.emit()
	load_model()


func load_model() -> void:
	if state != "downloaded":
		return
	state = "loading"
	progress = 0.0
	changed.emit()
	engine = GemmaGPU.new()
	engine.name = "Gemma"
	engine.running = _active
	add_child(engine)
	engine.load_progress.connect(func(f: float) -> void:
		progress = f
		changed.emit())
	engine.load_failed.connect(func(why: String) -> void: _fail(why))
	engine.loaded.connect(_on_loaded)
	engine.token_ready.connect(_on_token)
	engine.load_model(MODEL_PATH)


func _on_loaded() -> void:
	state = "ready"
	changed.emit()


# The chat window opened (true) or closed (false). Closed: the model stops working (an answer
# being written is cut off where it is).
func set_active(on: bool, id := "") -> void:
	_active = on
	if not on and busy():
		engine.stop()
		_finish()
	if engine:
		engine.running = on
	if on and id != "":
		warm(id)


# Start reading a character's instructions while the player is still typing, so the answer
# comes sooner. (The world facts at the start are shared, so they're read only once.)
func warm(id: String) -> void:
	if warm_up and state == "ready" and not busy() and _in_memory != id:
		_in_memory = id
		engine.run(_prompt_prefix(id))


func _fail(why: String) -> void:
	state = "failed"
	message = why
	changed.emit()


func _process(_delta: float) -> void:
	if state == "downloading" and _http:
		progress = float(_http.get_downloaded_bytes()) / MODEL_SIZE
		changed.emit()


# ------------------------------------------------------------------ chatting

# Ask character `id` something. on_piece(text) gets the answer a few letters at a time,
# on_done(id, whole answer) at the end.
func ask(id: String, question: String, on_piece: Callable, on_done: Callable) -> bool:
	if state != "ready" or busy():
		return false
	_asking = id
	_question = question
	_reply = PackedInt32Array()
	_decoder = Tokenizer.Decoder.new(engine.tokenizer)
	_on_piece = on_piece
	_on_done = on_done
	_in_memory = id
	engine.run(_prompt(id, question))
	return true


# Forget what a character was told (not used by the game yet, handy for testing).
func forget(id: String) -> void:
	_histories.erase(id)


func _now() -> String:
	if day_night and float(day_night.get("night_amount")) > 0.5:
		return "It is night time and the stars are out."
	return "It is a sunny day."


func _encode(text: String) -> PackedInt32Array:
	return engine.tokenizer.encode(text)


# Gemma's chat format: turns of "user" and "model"; the instructions (there's no system turn) go
# at the start of the first user turn. Here the first turns are the character's example chat,
# so the instructions + examples are the same every time and stay remembered.
func _turn(role: String, text: String) -> String:
	return "<start_of_turn>" + role + "\n" + text.strip_edges() + "<end_of_turn>\n"


# The instructions and the example chat of a character (the same every time).
func _prompt_prefix(id: String) -> PackedInt32Array:
	var now := _now()
	var key := id + "|" + now
	if not _prefix_cache.has(key):
		var text := "<bos>"
		var first := true
		for ex in Personas.examples(id):
			var q: String = ex[0]
			if first:
				q = Personas.system_prompt(id, now) + "\n\n" + q
				first = false
			text += _turn("user", q) + _turn("model", ex[1])
		_prefix_cache[key] = _encode(text)
	return _prefix_cache[key]


func _prompt(id: String, question: String) -> PackedInt32Array:
	var prefix := _prompt_prefix(id)
	var history: Array = _histories.get(id, [])
	# (what the player typed is read as plain text: typing "<start_of_turn>" can't fool it)
	var question_ids := _encode("<start_of_turn>user\n")
	question_ids.append_array(engine.tokenizer.encode(question.strip_edges(), false))
	question_ids.append_array(_encode("<end_of_turn>\n<start_of_turn>model\n"))
	while true:
		var ids := PackedInt32Array(prefix)
		for turn in history:
			ids.append_array(_encode("<start_of_turn>user\n"))
			ids.append_array(engine.tokenizer.encode(turn[0].strip_edges(), false))
			ids.append_array(_encode("<end_of_turn>\n<start_of_turn>model\n"))
			ids.append_array(turn[1])
			ids.append_array(_encode("<end_of_turn>\n"))
		ids.append_array(question_ids)
		if ids.size() + MAX_REPLY + 4 <= GemmaGPU.MAXPOS or history.is_empty():
			return ids
		history = history.slice(1)    # too long to remember it all: forget the oldest exchange
	return PackedInt32Array()


func _on_token(id: int) -> void:
	if _asking == "":
		return
	var stop: bool = id == Tokenizer.END_OF_TURN or id == Tokenizer.EOS or _reply.size() >= MAX_REPLY \
			or engine.position() >= GemmaGPU.MAXPOS - 1
	if not stop:
		_reply.append(id)
		var piece: String = _decoder.push(id)
		if piece != "":
			_on_piece.call(piece)
		engine.feed_next(id)
		return
	engine.stop()
	_finish()


func _finish() -> void:
	var tail: String = _decoder.flush()
	if tail != "":
		_on_piece.call(tail)
	var history: Array = _histories.get(_asking, [])
	if not _reply.is_empty():
		history.append([_question, _reply])
	_histories[_asking] = history.slice(maxi(0, history.size() - KEEP_TURNS))
	var who := _asking
	_asking = ""
	_on_done.call(who, _decoder.text + tail)
