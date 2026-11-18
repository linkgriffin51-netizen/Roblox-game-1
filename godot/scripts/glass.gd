extends RefCounted
# Liquid-glass pieces for the interface. Use it with:
#   const Glass := preload("res://scripts/glass.gd")
#   Glass.panel(parent, Vector2(200, 60), Vector2(10, 10), {"radius": 14})

const SHADER := preload("res://shaders/glass.gdshader")

const AERO_BLUE := Color8(46, 160, 238)
const AERO_LIGHT := Color8(150, 222, 255)
const AERO_DEEP := Color8(10, 104, 206)
const ICE := Color8(226, 244, 255)


# Options: top, bottom (colours), opacity (0-1), radius (pixels, 999 = circle).
static func panel(parent: Node, size: Vector2, position: Vector2, options: Dictionary = {}) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color.WHITE
	rect.position = position
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	rect.material = material
	set_look(rect, options)
	material.set_shader_parameter("rect_size", size)
	rect.resized.connect(func() -> void: material.set_shader_parameter("rect_size", rect.size))
	parent.add_child(rect)
	return rect


static func set_look(rect: ColorRect, options: Dictionary) -> void:
	var material := rect.material as ShaderMaterial
	if options.has("top"):
		material.set_shader_parameter("top_color", options["top"])
	if options.has("bottom"):
		material.set_shader_parameter("bottom_color", options["bottom"])
	if options.has("opacity"):
		material.set_shader_parameter("opacity", options["opacity"])
	if options.has("radius"):
		material.set_shader_parameter("radius", float(options["radius"]))


# Place a control relative to an anchor point (0-1 across its parent).
static func anchored(control: Control, anchor_x: float, anchor_y: float, offset_x: float, offset_y: float, width: float, height: float) -> void:
	control.anchor_left = anchor_x
	control.anchor_right = anchor_x
	control.anchor_top = anchor_y
	control.anchor_bottom = anchor_y
	control.offset_left = offset_x
	control.offset_right = offset_x + width
	control.offset_top = offset_y
	control.offset_bottom = offset_y + height


# Squishes slightly when pressed, like a soft button.
static func pressable(button: BaseButton, target: Control) -> void:
	button.button_down.connect(func() -> void:
		target.pivot_offset = target.size / 2.0
		var tween := target.create_tween()
		tween.tween_property(target, "scale", Vector2(0.92, 0.92), 0.12).set_trans(Tween.TRANS_QUAD))
	var release := func() -> void:
		var tween := target.create_tween()
		tween.tween_property(target, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	button.button_up.connect(release)
	button.mouse_exited.connect(release)
