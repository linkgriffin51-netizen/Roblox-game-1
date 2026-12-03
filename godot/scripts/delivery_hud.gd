extends CanvasLayer
# The delivery interface in town:
#  - the action bubble at the top ("take package", "pick up package", "deliver package"):
#    tap it (or press E) to do it;
#  - a small route pill above it: deliveries done and packages left in the truck;
#  - the carried package's weight and how many tumbles it has left (bottom left, above the
#    stamina bar);
#  - pop-up notifications (deliveries, route finished, out of packages...).

signal action_pressed

const Glass := preload("res://scripts/glass.gd")
const Package := preload("res://scripts/package.gd")

var _root: Control
var _bubble: ColorRect
var _bubble_label: Label
var _bubble_text := ""
var _route_label: Label
var _carry: ColorRect
var _carry_label: Label
var _dots: Control
var _drops := 0
var _toast: ColorRect
var _toast_title: Label
var _toast_body: Label
var _toast_tween: Tween
var _queue: Array = []
var _toast_busy := false


func _ready() -> void:
	layer = 22
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Route pill.
	var route := Glass.panel(_root, Vector2(330, 34), Vector2.ZERO, {
		"top": Color8(240, 250, 255), "bottom": Color8(70, 170, 240), "opacity": 0.55, "radius": 17,
	})
	Glass.anchored(route, 0.5, 0.0, -165.0, 16.0, 330.0, 34.0)
	_route_label = _label(route, "", 16, Vector2(330, 34))

	# The action bubble.
	_bubble = Glass.panel(_root, Vector2(300, 52), Vector2.ZERO, {
		"top": Color8(255, 255, 255), "bottom": Color8(60, 190, 250), "opacity": 0.85, "radius": 26,
	})
	Glass.anchored(_bubble, 0.5, 0.0, -150.0, 60.0, 300.0, 52.0)
	_bubble.pivot_offset = Vector2(150, 26)
	_bubble_label = _label(_bubble, "", 20, Vector2(300, 52))
	var key := Glass.panel(_bubble, Vector2(30, 30), Vector2(12, 11), {
		"top": Color8(255, 255, 255), "bottom": Color8(170, 220, 250), "opacity": 0.9, "radius": 8,
	})
	key.visible = false   # (no keyboard on the phone: you tap the bubble)
	var key_label := _label(key, "E", 15, Vector2(30, 30))
	key_label.add_theme_color_override("font_color", Color8(20, 90, 170))
	key_label.add_theme_constant_override("outline_size", 0)
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(300, 52)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func() -> void: action_pressed.emit())
	_bubble.add_child(button)
	Glass.pressable(button, _bubble)
	_bubble.visible = false

	# The carried package.
	_carry = Glass.panel(_root, Vector2(260, 44), Vector2.ZERO, {
		"top": Color8(255, 250, 235), "bottom": Color8(240, 180, 90), "opacity": 0.6, "radius": 22,
	})
	Glass.anchored(_carry, 0.0, 1.0, 22.0, -26.0 - 22.0 - 54.0, 260.0, 44.0)
	_carry_label = _label(_carry, "", 17, Vector2(170, 44))
	_carry_label.position.x = 8.0
	_dots = Control.new()
	_dots.position = Vector2(176, 0)
	_dots.size = Vector2(80, 44)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	_carry.add_child(_dots)
	_carry.visible = false

	# Notifications.
	_toast = Glass.panel(_root, Vector2(460, 92), Vector2.ZERO, {
		"top": Color8(120, 200, 250), "bottom": Color8(20, 100, 200), "opacity": 0.92, "radius": 24,
	})
	Glass.anchored(_toast, 0.5, 0.0, -230.0, 126.0, 460.0, 92.0)
	_toast.pivot_offset = Vector2(230, 46)
	_toast_title = _label(_toast, "", 22, Vector2(460, 40))
	_toast_title.position.y = 8
	_toast_body = _label(_toast, "", 16, Vector2(440, 40))
	_toast_body.position = Vector2(10, 44)
	_toast_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.visible = false


func _label(parent: Control, text: String, size: int, extent: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.25, 0.5, 0.75))
	label.add_theme_constant_override("outline_size", maxi(4, size / 4))
	parent.add_child(label)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if _bubble.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		action_pressed.emit()


# The action bubble: "" hides it. It pops in when the text changes.
func set_prompt(text: String) -> void:
	if text == _bubble_text:
		return
	_bubble_text = text
	_bubble.visible = text != ""
	if text == "":
		return
	_bubble_label.text = text
	_bubble.scale = Vector2(0.7, 0.7)
	var tween := create_tween()
	tween.tween_property(_bubble, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_route(delivered: int, customers: int, left: int) -> void:
	_route_label.text = "deliveries %d/%d   ·   packages in truck %d" % [delivered, customers, left]


func set_carried(package: Node) -> void:
	_carry.visible = package != null
	if package == null:
		return
	_carry_label.text = "package  %d lbs" % package.weight
	_drops = package.drops
	_dots.queue_redraw()


# One dot per tumble it can take: glossy green while good, red once used up.
func _draw_dots() -> void:
	for i in Package.MAX_DROPS:
		var center := Vector2(14 + i * 24, 22)
		var used := i < _drops
		var color := Color8(240, 80, 80) if used else Color8(60, 210, 100)
		_dots.draw_circle(center, 8.0, color)
		_dots.draw_circle(center + Vector2(-2.5, -2.5), 3.0, Color(1, 1, 1, 0.7))
		_dots.draw_arc(center, 8.0, 0.0, TAU, 20, Color(1, 1, 1, 0.8), 1.5, true)


# A notification (they queue up so none is missed).
func notify(title: String, body: String, seconds := 3.5) -> void:
	_queue.append([title, body, seconds])
	if not _toast_busy:
		_next_toast()


func _next_toast() -> void:
	if _queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var item: Array = _queue.pop_front()
	_toast_title.text = item[0]
	_toast_body.text = item[1]
	_toast.visible = true
	_toast.scale = Vector2(0.8, 0.8)
	_toast.modulate.a = 0.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.chain().tween_interval(item[2])
	_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.35)
	_toast_tween.chain().tween_callback(func() -> void:
		_toast.visible = false
		_next_toast())
