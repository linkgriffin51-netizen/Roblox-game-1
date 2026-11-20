extends CanvasLayer
# Setting a package down on purpose (Tab): a quick timing mini-game. A marker sweeps back
# and forth along a glass bar; press Tab (or Space, or click) while it's inside the green
# zone before the timer runs out. Heavier packages have a smaller green zone.
#   check.start(weight)  ->  emits finished(success)

signal finished(success: bool)

const Glass := preload("res://scripts/glass.gd")
const BAR := Vector2(460, 30)
const TIME_LIMIT := 5.0       # slower sweep, so a bit longer to line it up
const SWEEP_LIGHT := 0.5      # bar widths per second for a feather-light box
const SWEEP_HEAVY := 0.8      # ...and for a 100 lb one (heavier = faster and a smaller zone)
const ZONE_LIGHT := 0.32      # green zone as a fraction of the bar
const ZONE_HEAVY := 0.12

var _panel: ColorRect
var _bar: ColorRect
var _zone: ColorRect
var _marker: ColorRect
var _timer_fill: ColorRect
var _title: Label
var _active := false
var _pos := 0.0
var _dir := 1.0
var _speed := SWEEP_LIGHT
var _time := 0.0
var _zone_start := 0.0
var _zone_width := 0.2


func _ready() -> void:
	layer = 23
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var size := Vector2(BAR.x + 60.0, 150.0)
	_panel = Glass.panel(root, size, Vector2.ZERO, {
		"top": Color8(245, 253, 255), "bottom": Color8(80, 190, 245), "opacity": 0.85, "radius": 26,
	})
	Glass.anchored(_panel, 0.5, 1.0, -size.x / 2.0, -size.y - 150.0, size.x, size.y)
	_panel.pivot_offset = size / 2.0
	_title = Label.new()
	_title.text = "set it down gently"
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color.WHITE)
	_title.add_theme_color_override("font_outline_color", Color(0.04, 0.25, 0.5, 0.8))
	_title.add_theme_constant_override("outline_size", 6)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.position = Vector2(0, 12)
	_title.size = Vector2(size.x, 30)
	_panel.add_child(_title)
	_bar = Glass.panel(_panel, BAR, Vector2(30, 54), {
		"top": Color8(230, 246, 255), "bottom": Color8(150, 206, 245), "opacity": 0.6, "radius": 15,
	})
	_zone = Glass.panel(_bar, Vector2(60, BAR.y - 6), Vector2(0, 3), {
		"top": Color8(200, 255, 190), "bottom": Color8(40, 185, 80), "opacity": 1.0, "radius": 10,
	})
	_marker = ColorRect.new()
	_marker.color = Color(1, 1, 1, 0.95)
	_marker.size = Vector2(6, BAR.y + 14)
	_marker.position = Vector2(0, -7)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_marker)
	var track := Glass.panel(_panel, Vector2(BAR.x, 10), Vector2(30, 100), {
		"top": Color8(230, 246, 255), "bottom": Color8(150, 206, 245), "opacity": 0.4, "radius": 5,
	})
	_timer_fill = Glass.panel(track, Vector2(BAR.x - 4, 6), Vector2(2, 2), {
		"top": Color8(255, 250, 200), "bottom": Color8(250, 180, 60), "opacity": 1.0, "radius": 3,
	})
	var hint := Label.new()
	hint.text = "press Tab when the marker is in the green"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color.WHITE)
	hint.add_theme_color_override("font_outline_color", Color(0.04, 0.25, 0.5, 0.7))
	hint.add_theme_constant_override("outline_size", 4)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.position = Vector2(0, 116)
	hint.size = Vector2(size.x, 22)
	_panel.add_child(hint)
	_panel.visible = false


func is_active() -> bool:
	return _active


func start(weight: float) -> void:
	_active = true
	_time = 0.0
	_pos = 0.0
	_dir = 1.0
	# Heavier = a smaller zone and a quicker marker (still always doable).
	var heft := clampf(weight / 100.0, 0.0, 1.0)
	_zone_width = lerpf(ZONE_LIGHT, ZONE_HEAVY, heft)
	_speed = lerpf(SWEEP_LIGHT, SWEEP_HEAVY, heft)
	_zone_start = randf_range(0.25, 0.95 - _zone_width)
	_zone.position.x = 3.0 + _zone_start * (BAR.x - 6.0)
	_zone.size.x = _zone_width * (BAR.x - 6.0)
	_panel.visible = true
	_panel.scale = Vector2(0.85, 0.85)
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.15)


func _input(event: InputEvent) -> void:
	if not _active or _time < 0.15:   # (ignore the Tab press that opened it)
		return
	var pressed := false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_TAB, KEY_SPACE]:
		pressed = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
	if pressed:
		get_viewport().set_input_as_handled()
		_finish(_pos >= _zone_start and _pos <= _zone_start + _zone_width)


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	_pos += _dir * _speed * delta
	if _pos >= 1.0:
		_pos = 2.0 - _pos
		_dir = -1.0
	elif _pos <= 0.0:
		_pos = -_pos
		_dir = 1.0
	_marker.position.x = _pos * (BAR.x - 6.0)
	_timer_fill.size.x = maxf((BAR.x - 4.0) * (1.0 - _time / TIME_LIMIT), 0.0)
	if _time >= TIME_LIMIT:
		_finish(false)


func _finish(success: bool) -> void:
	_active = false
	_title.text = "nice and gentle!" if success else "whoops!"
	var tween := create_tween()
	tween.tween_interval(0.35)
	tween.tween_property(_panel, "modulate:a", 0.0, 0.2)
	tween.tween_callback(func() -> void:
		_panel.visible = false
		_title.text = "set it down gently")
	finished.emit(success)
