extends Node
# The tennis racket. It is held in his RIGHT hand while its hotbar slot is selected (press the
# slot's number, or scroll, as with any item; not while he is carrying a package). The handle
# runs through his hand and the racket points up and a little outward. Press R to swing:
# the racket goes round his body horizontally, from behind-right across the front to the left,
# with the net always facing the way it is travelling; his body tilts to the right as he
# swings and bounces gently back upright afterwards (the springs are in player.gd).

const Model := preload("res://scripts/racket_model.gd")
const ITEM_ID := "racket"
const PRICE := 500
const SWING_SOUND := "res://assets/sfx/racket_swing.ogg"

const REST_TILT := 22.0           # degrees the racket leans outward from straight up
const WIND_UP := 0.14             # seconds: pulling the racket back
const SWING := 0.22               # seconds: the fast horizontal swing
const HOLD := 0.10                # seconds: follow-through
const RETURN := 0.30              # seconds: bringing it back to his side
const PHI_BACK := -65.0           # degrees round his body (0 = out at his side, 90 = straight in front)
const PHI_FRONT := 105.0
const BODY_TILT := 0.25           # radians he leans to his right in the swing (about 14 degrees)

var player: Node3D
var inventory: Node
var hotbar: Node
var sfx: Node

var _model: Node3D
var _equipped := false
var _swinging := false
var _time := 0.0
var _sound: AudioStreamPlayer
var _hint: Label
var _hint_tween: Tween


func _ready() -> void:
	_model = Model.new()
	_model.visible = false
	player.right_hand_node().add_child(_model)
	_sound = AudioStreamPlayer.new()
	if ResourceLoader.exists(SWING_SOUND):
		_sound.stream = load(SWING_SOUND)
	_sound.volume_db = -13.0
	add_child(_sound)
	_build_hint()
	_orient(0.0)


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	_hint = Label.new()
	_hint.text = "Swing  -  swing the racket"
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.85))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -250
	_hint.offset_right = 250
	_hint.offset_top = -130
	_hint.offset_bottom = -104
	_hint.modulate.a = 0.0
	layer.add_child(_hint)


func is_equipped() -> bool:
	return _equipped


func is_swinging() -> bool:
	return _swinging


# He holds it while its slot is selected and his hands are free.
func _wants_racket() -> bool:
	if hotbar == null or hotbar.selected < 0 or hotbar.selected >= inventory.hotbar.size():
		return false
	return inventory.hotbar[hotbar.selected] == ITEM_ID and player.carrying == null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		if swing():
			get_viewport().set_input_as_handled()


# Start a swing (if he's holding it, not busy, and not paused). Returns whether it started.
func swing() -> bool:
	if not _equipped or _swinging:
		return false
	if player.process_mode == Node.PROCESS_MODE_DISABLED or player.input_locked:
		return false
	_swinging = true
	_time = 0.0
	return true


func _process(delta: float) -> void:
	var wants := _wants_racket()
	if wants != _equipped:
		_equipped = wants
		_model.visible = wants
		if wants:
			_show_hint()
		else:
			_swinging = false
			player.racket_phi = 0.0
			player.side_tilt_target = 0.0
	if not _equipped:
		return
	var phi := 0.0
	var tilt := 0.0
	if _swinging:
		var before := _time
		_time += delta
		var back := deg_to_rad(PHI_BACK)
		var front := deg_to_rad(PHI_FRONT)
		if _time < WIND_UP:
			phi = lerpf(0.0, back, smoothstep(0.0, 1.0, _time / WIND_UP))
		elif _time < WIND_UP + SWING:
			var k := (_time - WIND_UP) / SWING
			phi = lerpf(back, front, 1.0 - pow(1.0 - k, 2.0))   # fast at first, easing off
			tilt = BODY_TILT
			if before < WIND_UP and _sound.stream:
				_sound.pitch_scale = randf_range(0.95, 1.05)
				_sound.play()
		elif _time < WIND_UP + SWING + HOLD:
			phi = front
			tilt = BODY_TILT
		elif _time < WIND_UP + SWING + HOLD + RETURN:
			var k := (_time - (WIND_UP + SWING + HOLD)) / RETURN
			phi = lerpf(front, 0.0, smoothstep(0.0, 1.0, k))
		else:
			_swinging = false
	player.racket_phi = phi
	player.side_tilt_target = tilt
	_orient(phi)


# Up and a little outward, with the net facing the direction the racket is travelling.
func _orient(phi: float) -> void:
	var radial := Vector3(sin(phi), 0.0, cos(phi))
	var tangent := Vector3(cos(phi), 0.0, -sin(phi))
	var up := (Vector3.UP * cos(deg_to_rad(REST_TILT)) + radial * sin(deg_to_rad(REST_TILT))).normalized()
	_model.transform = Transform3D(Basis(up.cross(tangent), up, tangent), Vector3.ZERO)


func _show_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
	_hint.modulate.a = 1.0
	_hint_tween = create_tween()
	_hint_tween.tween_interval(3.5)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.8)
