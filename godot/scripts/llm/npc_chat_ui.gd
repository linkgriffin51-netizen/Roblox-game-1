extends CanvasLayer
# The chat window: talk to the buddy or a customer in your own words (the Chat button next to
# Interact, or C). A glass panel at the TOP of the screen (the phone's keyboard comes up from the
# bottom): the character's name, the conversation so far, a text box and Send. The first time it
# offers to download the characters' chat brain (npc_chat.gd); after that the answers are made
# on the phone by the language model, a few letters at a time, with the buddy's typing sound.

const Glass := preload("res://scripts/glass.gd")
const Personas := preload("res://scripts/llm/npc_personas.gd")
const TYPE_SOUND := "res://assets/sfx/bubble_type.ogg"
const PANEL := Vector2(780, 340)
const NAME_COLORS := {
	"buddy": "#1f8fff", "customer_1": "#ff5fae", "customer_2": "#a070ff", "customer_3": "#e0b000",
	"customer_4": "#ff4040", "customer_5": "#10b8b0", "customer_6": "#60b818",
}

var brain: Node                # npc_chat.gd
var player: Node
var sfx: Node
var keep_playing: Array = []   # nodes that go on while the game is paused for the chat (music, ui sound)
var hide_while_open: Array = [] # layers hidden while it's open (the touch buttons: paused, they can't hide themselves)

var _open := false
var _id := ""
var _who: Node                 # the character (customers hop when they answer)
var _locked_player := false
var _paused_game := false
var _root: Control
var _panel: ColorRect
var _title: Label
var _log: RichTextLabel
var _status: Label
var _text_box: LineEdit
var _send: Button
var _send_glass: ColorRect
var _download: Button
var _download_glass: ColorRect
var _type_sound: AudioStreamPlayer
var _logs := {}                # id -> bbcode of the conversation so far
var _thinking := 0.0
var _got_piece := false


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	_panel = Glass.panel(_root, PANEL, Vector2.ZERO, {
		"top": Color8(245, 253, 255), "bottom": Color8(80, 190, 245), "opacity": 0.93, "radius": 30,
	})
	Glass.anchored(_panel, 0.5, 0.0, -PANEL.x / 2.0, 14.0, PANEL.x, PANEL.y)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_title = _label(_panel, "", 30, Vector2(0, 10), Vector2(PANEL.x, 44))
	_close_button()
	var well := Glass.panel(_panel, Vector2(PANEL.x - 40, 178), Vector2(20, 60), {
		"top": Color8(255, 255, 255), "bottom": Color8(215, 240, 255), "opacity": 0.75, "radius": 18,
	})
	_log = RichTextLabel.new()
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.position = Vector2(16, 10)
	_log.size = well.size - Vector2(32, 20)
	_log.add_theme_font_size_override("normal_font_size", 20)
	_log.add_theme_font_size_override("bold_font_size", 20)
	_log.add_theme_color_override("default_color", Color8(20, 50, 90))
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	well.add_child(_log)
	_status = _label(_panel, "", 16, Vector2(20, 240), Vector2(PANEL.x - 40, 22))
	_text_box = LineEdit.new()
	_text_box.position = Vector2(20, 270)
	_text_box.size = Vector2(PANEL.x - 200, 52)
	_text_box.placeholder_text = "Say something..."
	_text_box.max_length = 160
	_text_box.add_theme_font_size_override("font_size", 22)
	_text_box.add_theme_color_override("font_color", Color8(20, 50, 90))
	_text_box.add_theme_color_override("font_placeholder_color", Color8(110, 150, 190))
	_text_box.add_theme_color_override("caret_color", Color8(30, 140, 240))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.9)
	box.set_corner_radius_all(20)
	box.border_color = Color8(150, 215, 250)
	box.set_border_width_all(2)
	box.content_margin_left = 16
	box.content_margin_right = 16
	_text_box.add_theme_stylebox_override("normal", box)
	_text_box.add_theme_stylebox_override("focus", box)
	_text_box.add_theme_stylebox_override("read_only", box)
	_text_box.text_submitted.connect(func(_t: String) -> void: _on_send())
	_panel.add_child(_text_box)
	var send := _glass_button("Send", Vector2(PANEL.x - 166, 270), Vector2(146, 52), _on_send)
	_send = send[0]
	_send_glass = send[1]
	var dl := _glass_button("Try the download again", Vector2(120, 270), Vector2(PANEL.x - 240, 52), _on_download)
	_download = dl[0]
	_download_glass = dl[1]
	_type_sound = AudioStreamPlayer.new()
	_type_sound.stream = load(TYPE_SOUND)
	_type_sound.volume_db = -16.0
	add_child(_type_sound)
	if brain:
		brain.changed.connect(_refresh)


func is_open() -> bool:
	return _open


func open(id: String, who: Node = null) -> void:
	_id = id
	_who = who
	_open = true
	_root.visible = true
	_title.text = "Chat with " + Personas.name_of(id)
	_log.text = _logs.get(id, "")
	if player and not player.input_locked:
		player.input_locked = true
		_locked_player = true
	# The whole game stands still while you chat, so the phone keyboard's keys (and stray taps)
	# can't jump, open the shop, swing the racket... Only this window (and the music) keeps going.
	if not get_tree().paused:
		get_tree().paused = true
		_paused_game = true
		for n in keep_playing:
			if is_instance_valid(n):
				n.process_mode = Node.PROCESS_MODE_ALWAYS
	for n in hide_while_open:
		if is_instance_valid(n):
			n.visible = false
	if sfx:
		sfx.click()
	if brain.state == "downloaded":
		brain.load_model()
	brain.set_active(true, id)
	_refresh()
	_panel.pivot_offset = PANEL / 2.0
	_panel.scale = Vector2(0.9, 0.9)
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	_text_box.release_focus()
	DisplayServer.virtual_keyboard_hide()
	brain.set_active(false)
	if _paused_game:
		for n in keep_playing:
			if is_instance_valid(n):
				n.process_mode = Node.PROCESS_MODE_INHERIT
		get_tree().paused = false
	_paused_game = false
	for n in hide_while_open:
		if is_instance_valid(n):
			n.visible = true
	if _locked_player and player:
		player.input_locked = false
	_locked_player = false


func _input(event: InputEvent) -> void:
	if _open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _open:
		return
	if brain.busy() and not _got_piece:
		_thinking += delta
		_status.text = Personas.name_of(_id) + " is thinking" + ".".repeat(1 + int(_thinking * 3.0) % 3)


func _refresh() -> void:
	if not _open:
		return
	var state: String = brain.state
	var is_ready := state == "ready"
	if is_ready:
		brain.warm(_id)
	_text_box.visible = is_ready
	_send_glass.visible = is_ready
	_download_glass.visible = state == "missing" or state == "failed"
	_text_box.editable = is_ready and not brain.busy()
	_send.disabled = not is_ready or brain.busy()
	match state:
		"missing":
			_status.text = "The characters' chat brain (398 MB) downloads by itself when the game starts."
		"downloading":
			_status.text = "Downloading the chat brain... %d%%" % int(brain.progress * 100.0)
		"downloaded", "loading":
			_status.text = "Waking up the chat brain... %d%%" % int(brain.progress * 100.0)
		"failed":
			_status.text = "Hmm, that didn't work: " + brain.message
		"ready":
			if not brain.busy():
				_status.text = "Type a message and tap Send."
	if _log.text == "" and is_ready:
		_log.text = "[i]Say hi to " + Personas.name_of(_id) + "![/i]"


func _on_download() -> void:
	brain.download()
	_refresh()


func _on_send() -> void:
	var text := _text_box.text.strip_edges()
	if text == "" or brain.state != "ready" or brain.busy():
		return
	_text_box.text = ""
	var id := _id
	var log_text: String = _logs.get(id, "")
	log_text += ("\n" if log_text != "" else "") + "[b]You:[/b] " + _escape(text) + "\n[b][color=%s]%s:[/color][/b] " \
			% [NAME_COLORS.get(id, "#1f8fff"), Personas.name_of(id)]
	_logs[id] = log_text
	_log.text = log_text
	_thinking = 0.0
	_got_piece = false
	brain.ask(id, text, _on_piece.bind(id), _on_done)
	_refresh()


func _on_piece(piece: String, id: String) -> void:
	_got_piece = true
	_logs[id] = _logs.get(id, "") + _escape(piece)
	if _open and _id == id:
		_log.text = _logs[id]
		_status.text = ""
		if piece.strip_edges() != "":
			_type_sound.pitch_scale = randf_range(0.92, 1.08)
			_type_sound.play()


func _on_done(id: String, answer: String) -> void:
	_got_piece = false
	if answer.strip_edges() == "":
		_logs[id] = _logs.get(id, "") + "..."      # (the window was closed before they said anything)
	if _who and is_instance_valid(_who) and _who.has_method("cheer") and _id == id:
		_who.cheer()
	_refresh()


func _escape(s: String) -> String:
	return s.replace("[", "[lb]")


func _label(parent: Node, text: String, size: int, position: Vector2, extent: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.25, 0.5, 0.75))
	label.add_theme_constant_override("outline_size", maxi(4, size / 5))
	parent.add_child(label)
	return label


func _glass_button(text: String, position: Vector2, extent: Vector2, action: Callable) -> Array:
	var glass := Glass.panel(_panel, extent, position, {
		"top": Color8(120, 230, 90), "bottom": Color8(40, 150, 20), "opacity": 0.92, "radius": 22,
	})
	_label(glass, text, 20, Vector2.ZERO, extent)
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = extent
	button.pressed.connect(action)
	glass.add_child(button)
	Glass.pressable(button, glass)
	return [button, glass]


func _close_button() -> void:
	var s := 44.0
	var glass := Glass.panel(_panel, Vector2(s, s), Vector2(PANEL.x - s - 14.0, 10.0), {
		"top": Color8(240, 250, 255), "bottom": Color8(70, 170, 240), "opacity": 0.7, "radius": 999,
	})
	var icon := Control.new()
	icon.size = Vector2(s, s)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var c := Vector2(s, s) / 2.0
		icon.draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), Color.WHITE, 3.0, true)
		icon.draw_line(c + Vector2(-8, 8), c + Vector2(8, -8), Color.WHITE, 3.0, true))
	glass.add_child(icon)
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(s, s)
	button.pressed.connect(close)
	glass.add_child(button)
	Glass.pressable(button, glass)
