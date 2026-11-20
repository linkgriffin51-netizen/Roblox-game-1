extends CanvasLayer
# A small performance read-out, hidden until you press F3 (press again to hide it):
# frames per second, how long a frame takes, how much is drawn, and the resolution the
# game is really being drawn at (a big window or a Retina screen means many more pixels).

var _label: Label
var _wait := 0.0


func _ready() -> void:
	layer = 100
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 5)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.anchor_left = 1.0
	_label.anchor_right = 1.0
	_label.offset_left = -520
	_label.offset_right = -12
	_label.offset_top = 84
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.visible = false
	set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_label.visible = not _label.visible
		set_process(_label.visible)
		_wait = 0.0
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	var fps := Engine.get_frames_per_second()
	var window := DisplayServer.window_get_size()
	var clock := ""
	var day_night := get_parent().get_node_or_null("DayNight")
	if day_night:
		clock = "\ntime of day: " + day_night.describe() + "   (F4 skips to the next fade)"
	_label.text = "%d fps  (%.1f ms)\n%d draw calls, %dk triangles, %d objects\ndrawn at %d x %d pixels%s" % [
		fps, 1000.0 / maxf(fps, 1.0),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		window.x, window.y, clock]
