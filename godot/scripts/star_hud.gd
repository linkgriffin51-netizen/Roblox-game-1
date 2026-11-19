extends CanvasLayer
# Your stars, top left: a glass pill with a slowly spinning glossy star and the count.
# When stars come in the count ticks up and the pill gives a little bounce.

const Glass := preload("res://scripts/glass.gd")
const StarCoin := preload("res://scripts/star_coin.gd")

var wallet: Node

var _pill: ColorRect
var _label: Label
var _star: MeshInstance3D
var _shown := 0


func _ready() -> void:
	layer = 21
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_pill = Glass.panel(root, Vector2(150, 56), Vector2(18, 18), {
		"top": Color8(240, 255, 245), "bottom": Color8(90, 200, 130), "opacity": 0.55, "radius": 28,
	})
	_pill.pivot_offset = Vector2(75, 28)

	# The star icon: the real 3D star, spinning in its own little window.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.position = Vector2(4, 2)
	container.size = Vector2(52, 52)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(container)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.size = Vector2i(52, 52)
	container.add_child(viewport)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 3.2)
	camera.fov = 30.0
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	viewport.add_child(light)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.9, 1.0)
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)
	_star = StarCoin.make()
	viewport.add_child(_star)

	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 28)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color(0.02, 0.35, 0.15, 0.9))
	_label.add_theme_constant_override("outline_size", 8)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.position = Vector2(60, 0)
	_label.size = Vector2(86, 56)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(_label)

	if wallet:
		_shown = wallet.stars
		wallet.changed.connect(_on_changed)
	_label.text = str(_shown)


func _on_changed(stars: int) -> void:
	_shown = stars
	_label.text = str(stars)
	var tween := _pill.create_tween()
	tween.tween_property(_pill, "scale", Vector2(1.08, 1.08), 0.06)
	tween.tween_property(_pill, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_star.rotation.y += delta * 1.4
