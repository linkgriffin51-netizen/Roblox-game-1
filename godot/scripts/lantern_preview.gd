extends SubViewportContainer
# A little window showing the lantern turning slowly and glowing. Used on the shop card.

const Model := preload("res://scripts/lantern_model.gd")

var _pivot: Node3D
var _time := 0.0


func setup(window: Vector2i) -> void:
	stretch = true
	size = Vector2(window)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.size = window
	add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.9, 1.0)
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	viewport.add_child(light)
	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	var model := Model.new()
	model.with_light = false
	model.lit = true
	_pivot.add_child(model)
	model.position = Vector3(0, 0.55, 0)   # (centres the hanging lantern in the window)
	var camera := Camera3D.new()
	camera.fov = 30.0
	viewport.add_child(camera)
	camera.position = Vector3(0, 0.0, 4.2)


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotation.y = _time * 0.9
	_pivot.rotation.z = sin(_time * 1.7) * 0.08
