extends CanvasLayer
# On-screen touch controls: the game is played on the iPhone (in Xogot), so these are always on.
# (A keyboard and mouse still work alongside them, e.g. a Bluetooth keyboard.)
#
#   - Left part of the screen: a floating joystick (put your thumb down anywhere there). Push
#     it all the way to the edge to run.
#   - Right side: Jump, the item button (Light = lantern, Swing = racket, hold Beam =
#     gravity gun, aimed at the little ring in the middle of the screen) and Put down (only
#     while carrying a package).
#   - Top left: Pause and Wardrobe.
#   - Interact (next to Jump): talk, take / pick up / deliver packages, drive the truck. Its
#     label says what it will do; it's dimmed when there's nothing nearby.
#   - Anywhere else: drag to turn the camera (tapping things in the world does nothing).
#     Menus, the shop, the hotbar and the inventory are tapped like normal buttons.
#
# The buttons work by pretending to press the keyboard keys (Space, C, F, R, Tab, Esc, I), so the
# rest of the game doesn't need to know about touch at all.

const RUN_RIM := 94.0              # thumb this far from the centre (the drawn rim) = run
const STICK_RADIUS := 80.0         # how far the knob can go from the centre (screen pixels, 1280x720)
const STICK_ZONE := Vector2(0.42, 0.3)   # the joystick zone: left 42% of the screen, below the top 30%
const STICK_HOME := Vector2(170, 560)    # where the joystick rests when nobody is touching it
const CAMERA_SPEED := 1.25         # finger pixels -> mouse-drag pixels
const AIM_POINT := Vector2(0.5, 0.45)   # where the gravity gun aims (fraction of the screen)

var player: Node3D
var inventory: Node
var hotbar: Node
var gravity_gun: Node
var shop: Node
var inventory_ui: Node
var pause_menu: Node
var world: Node          # (its interact() / interact_label() run the Interact button)
var chat_ui: CanvasLayer # the chat window (the Chat button opens it; the controls hide while it's open)

var _root: Control
var _stick: Control
var _stick_center := STICK_HOME
var _stick_vector := Vector2.ZERO
var _stick_running := false        # thumb pulled out past the joystick's rim = run
var _stick_finger := -1
var _buttons: Array = []            # [{name, center, radius, label, key, visible, finger}]
var _fingers := {}                  # touch index -> {kind, start, last, time, moved, button}
var _crosshair: Control
var _time := 0.0
var _drawn_hash := 0          # what the controls looked like when they were last drawn
const ITEM_LABELS := {"beam": "Beam", "swing": "Swing", "light": "Light"}
var _driving := {}                 # actions the joystick is holding down
var _free_click := Vector2(-1, -1)
var _free_click_frame := -1
var _clicks := {}                  # button name -> AudioStreamPlayer (soft round clicks; the stick is silent)


static func wanted() -> bool:
	return true   # (the game is made for the phone now: the touch controls are always on)


func _ready() -> void:
	# Jump and Interact make the same soft, rounded click (an ElevenLabs take, cut by
	# assets/source/button_sfx/make_button_sfx.py; the user liked it best).
	for button in ["jump", "interact", "chat"]:
		var click := AudioStreamPlayer.new()
		click.stream = load("res://assets/sfx/button_interact.ogg")
		click.volume_db = -8.0
		click.bus = "Master"
		add_child(click)
		_clicks[button] = click
	layer = 17   # above the world HUD, below the shop (18), hotbar (20) and menus
	player.touch_mode = true
	if gravity_gun:
		gravity_gun.touch_mode = true
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_stick = Control.new()
	_stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick.draw.connect(_draw_controls)
	_root.add_child(_stick)
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	_crosshair.visible = false
	_root.add_child(_crosshair)

	_add_button("jump", Vector2(-110, -120), 62.0, "Jump", KEY_SPACE)
	_add_button("interact", Vector2(-245, -72), 46.0, "Interact", KEY_NONE)
	_add_button("chat", Vector2(-360, -72), 38.0, "Chat", KEY_NONE)
	_add_button("item", Vector2(-250, -190), 46.0, "", KEY_NONE)
	_add_button("put", Vector2(-110, -270), 48.0, "Put\ndown", KEY_TAB)
	_add_button("pause", Vector2(48, 108), 28.0, "II", KEY_ESCAPE, true)
	_add_button("wardrobe", Vector2(116, 108), 28.0, "Wear", KEY_I, true)


# `at` is measured from the bottom-right corner (or the top-left one when `from_top_left`).
func _add_button(name: String, at: Vector2, radius: float, label: String, key: Key, from_top_left := false) -> void:
	_buttons.append({"name": name, "at": at, "top_left": from_top_left, "radius": radius, "label": label,
		"key": key, "visible": true, "finger": -1})


func _screen() -> Vector2:
	return _root.get_viewport_rect().size


func _button_center(b: Dictionary) -> Vector2:
	if b["top_left"]:
		return b["at"]
	return _screen() + (b["at"] as Vector2)


func _blocked() -> bool:
	# (a menu is open: the controls step aside so its buttons can be tapped)
	return (shop != null and shop._open) or (inventory_ui != null and inventory_ui._open) \
		or (pause_menu != null and pause_menu._open) or get_tree().paused \
		or (chat_ui != null and chat_ui.is_open())


# ---------------------------------------------------------------------------
# Touches
# ---------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position, event.relative)


func _touch_down(index: int, position: Vector2) -> void:
	_fingers.erase(index)
	if _blocked():
		return
	var finger := {"kind": "", "start": position, "time": _time, "moved": 0.0, "button": -1}
	for i in _buttons.size():
		var b: Dictionary = _buttons[i]
		if b["visible"] and position.distance_to(_button_center(b)) <= float(b["radius"]) + 10.0:
			finger["kind"] = "button"
			finger["button"] = i
			_fingers[index] = finger
			_press_button(i, index)
			get_viewport().set_input_as_handled()
			return
	var size := _screen()
	if _stick_finger < 0 and position.x < size.x * STICK_ZONE.x and position.y > size.y * STICK_ZONE.y:
		finger["kind"] = "stick"
		_stick_finger = index
		_stick_center = position
		_stick_vector = Vector2.ZERO
		_fingers[index] = finger
		get_viewport().set_input_as_handled()
		_stick.queue_redraw()
		return
	# Anywhere else turns the camera (or taps). The first finger is also sent as a pretend mouse
	# click; if a menu or the hotbar takes that click, the finger belongs to it, not the camera.
	# (Only the first finger down gets a pretend click; any other finger is always on the world.)
	var first := _fingers.is_empty()
	var took_by_menu := first and not (_free_click_frame == Engine.get_process_frames() and _free_click.distance_to(position) < 1.0)
	finger["kind"] = "gui" if took_by_menu else "world"
	_fingers[index] = finger


# Godot sends the pretend mouse click for a touch just BEFORE the touch itself. If it gets here,
# no menu or button took it, so that touch is on the world.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_free_click = event.position
		_free_click_frame = Engine.get_process_frames()


func _touch_move(index: int, position: Vector2, relative: Vector2) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	finger["moved"] = float(finger["moved"]) + relative.length()
	match finger["kind"]:
		"stick":
			# The joystick stays where your thumb first landed. Pull past its rim and you RUN
			# (the knob stops at the rim); slide back inside the rim and you walk again.
			var offset := position - _stick_center
			_stick_running = offset.length() > RUN_RIM
			if offset.length() > STICK_RADIUS:
				offset = offset.normalized() * STICK_RADIUS
			_stick_vector = offset / STICK_RADIUS
			_stick.queue_redraw()
		"world":
			if not _blocked():
				player.orbit_pixels(relative * CAMERA_SPEED)


func _touch_up(index: int, position: Vector2) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	_fingers.erase(index)
	match finger["kind"]:
		"stick":
			_stick_finger = -1
			_stick_vector = Vector2.ZERO
			_stick_running = false
			_stick_center = STICK_HOME
			_stick.queue_redraw()
		"button":
			_release_button(int(finger["button"]))
		# ("world" fingers only turn the camera: tapping things in the world does nothing,
		# the Interact button is how you talk, drive and handle packages)


# ---------------------------------------------------------------------------
# Buttons (pretend key presses)
# ---------------------------------------------------------------------------
func _press_button(i: int, finger: int) -> void:
	var b: Dictionary = _buttons[i]
	b["finger"] = finger
	if _clicks.has(b["name"]):
		var click: AudioStreamPlayer = _clicks[b["name"]]
		click.pitch_scale = randf_range(0.97, 1.03)
		click.play()
	if b["name"] == "jump":
		player.press_jump()   # (straight to the player: a pretend key could be missed)
	elif b["name"] == "interact":
		if world:
			world.interact()
	elif b["name"] == "chat":
		if world:
			world.open_chat()
	elif b["name"] == "item":
		match _item_mode():
			"beam":
				gravity_gun.touch_firing = true
				_crosshair.visible = true
			"swing":
				_key(KEY_R, true)
			"light":
				_key(KEY_F, true)
	else:
		_key(b["key"], true)
	_stick.queue_redraw()


func _release_button(i: int) -> void:
	var b: Dictionary = _buttons[i]
	b["finger"] = -1
	if b["name"] == "jump":
		player.release_jump()
	elif b["name"] == "item":
		if gravity_gun:
			gravity_gun.touch_firing = false
		_crosshair.visible = false
		_key(KEY_R, false)
		_key(KEY_F, false)
	else:
		_key(b["key"], false)
	_stick.queue_redraw()


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


# What the item button does right now: the selected item, else the lantern if you have one.
func _item_mode() -> String:
	var id := ""
	if hotbar and hotbar.selected >= 0 and hotbar.selected < inventory.hotbar.size():
		id = inventory.hotbar[hotbar.selected]
	if player.carrying == null:
		if id == "gravity_gun":
			return "beam"
		if id == "racket":
			return "swing"
	if inventory and inventory.hotbar.has("lantern"):
		return "light"
	return ""


# ---------------------------------------------------------------------------
# Every frame: the joystick drives the movement actions; buttons show/hide.
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	_time += delta
	var blocked := _blocked()
	_root.visible = not blocked
	if blocked and _stick_finger >= 0:
		_touch_up(_stick_finger, Vector2.ZERO)
	var v := _stick_vector
	_set_action("move_right", maxf(v.x, 0.0))
	_set_action("move_left", maxf(-v.x, 0.0))
	_set_action("move_back", maxf(v.y, 0.0))
	_set_action("move_forward", maxf(-v.y, 0.0))
	_set_action("sprint", 1.0 if _stick_running else 0.0)

	var mode := _item_mode()
	var labels := ITEM_LABELS
	for b in _buttons:
		var show := true
		match b["name"]:
			"item":
				show = mode != ""
				b["label"] = labels.get(mode, "")
			"put":
				show = player.carrying != null
			"interact":
				var what: String = world.interact_label() if world else ""
				b["idle"] = what == ""
				b["label"] = "Interact" if what == "" else what
			"jump":
				show = player.carrying == null
			"chat":
				show = world != null and world.chat_target() != ""
		if not show and b["finger"] >= 0:
			_release_button(_buttons.find(b))
		b["visible"] = show
	if gravity_gun and gravity_gun.touch_firing and mode != "beam":
		gravity_gun.touch_firing = false
		_crosshair.visible = false
	if gravity_gun:
		gravity_gun.touch_aim = _screen() * AIM_POINT
	# Redraw only when something you can see has changed (not every frame).
	var look := [_screen(), _stick_center, _stick_vector, _stick_finger >= 0, _stick_running]
	for b in _buttons:
		look.append(b["visible"])
		look.append(b["label"])
		look.append(b.get("idle", false))
		look.append(b["finger"] >= 0)
	var look_hash := look.hash()
	if look_hash != _drawn_hash:
		_drawn_hash = look_hash
		_stick.queue_redraw()


# (it only lets go of actions the joystick itself pressed, so a real keyboard still works too)
func _set_action(action: String, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
		_driving[action] = true
	elif _driving.has(action):
		_driving.erase(action)
		Input.action_release(action)


# ---------------------------------------------------------------------------
# Drawing (Frutiger Aero glass circles)
# ---------------------------------------------------------------------------
func _draw_controls() -> void:
	var font := ThemeDB.fallback_font
	# Joystick: a soft glass ring with a glossy knob.
	var c := _stick_center
	var active := _stick_finger >= 0
	var alpha := 0.9 if active else 0.55
	_stick.draw_circle(c, RUN_RIM, Color(0.85, 0.95, 1.0, 0.18 * alpha))
	_stick.draw_arc(c, RUN_RIM, 0, TAU, 64, Color(1, 1, 1, 0.55 * alpha), 3.0, true)
	var knob := c + _stick_vector * STICK_RADIUS
	var run := _stick_running
	var knob_color := Color(0.45, 0.95, 0.45) if run else Color(0.35, 0.75, 1.0)
	_glass_circle(_stick, knob, 40.0, knob_color, alpha)
	if run:
		_stick.draw_string(font, c + Vector2(-40, -STICK_RADIUS - 24), "RUN", HORIZONTAL_ALIGNMENT_CENTER, 80, 18, Color(1, 1, 1, 0.9))
	# Buttons.
	for b in _buttons:
		if not b["visible"]:
			continue
		var held: bool = b["finger"] >= 0
		var center := _button_center(b)
		var r: float = b["radius"]
		var tint := Color(0.4, 0.8, 1.0)
		match b["name"]:
			"jump":
				tint = Color(0.45, 0.95, 0.5)
			"item":
				tint = Color(0.35, 0.65, 1.0)
			"put":
				tint = Color(1.0, 0.75, 0.35)
			"interact":
				tint = Color(0.3, 0.9, 0.85)
		var strength := 1.0 if held else 0.75
		if b.get("idle", false):
			strength = 0.4   # (nothing to interact with here: dimmed)
		_glass_circle(_stick, center, r * (0.92 if held else 1.0), tint, strength)
		var label: String = b["label"]
		var size := 15 if r < 30.0 else (20 if r < 50.0 else 24)
		var lines := label.split("\n")
		var y := center.y - (lines.size() - 1) * size * 0.55 + size * 0.35
		for line in lines:
			_stick.draw_string_outline(font, Vector2(center.x - r, y), line, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size, 5, Color(0.04, 0.2, 0.43, 0.7))
			_stick.draw_string(font, Vector2(center.x - r, y), line, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, size, Color.WHITE)
			y += size * 1.1


func _glass_circle(canvas: Control, center: Vector2, r: float, tint: Color, alpha: float) -> void:
	canvas.draw_circle(center, r, Color(tint.r, tint.g, tint.b, 0.45 * alpha))
	canvas.draw_circle(center + Vector2(0, r * 0.18), r * 0.8, Color(tint.r * 0.8, tint.g * 0.9, tint.b, 0.35 * alpha))
	# The shine on top.
	canvas.draw_circle(center - Vector2(0, r * 0.42), r * 0.5, Color(1, 1, 1, 0.32 * alpha))
	canvas.draw_arc(center, r, 0, TAU, 48, Color(1, 1, 1, 0.75 * alpha), 2.5, true)


func _draw_crosshair() -> void:
	var p := _screen() * AIM_POINT
	_crosshair.draw_arc(p, 14.0, 0, TAU, 32, Color(0.6, 0.9, 1.0, 0.9), 2.5, true)
	_crosshair.draw_circle(p, 3.0, Color(1, 1, 1, 0.9))
