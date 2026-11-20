extends SubViewportContainer
# A little window showing the racket turning slowly. Used on the shop card.

const Model := preload("res://scripts/racket_model.gd")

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
	_pivot.add_child(model)
	model.position = Vector3(0, -1.6, 0)   # (centres the racket in the window)
	_pivot.rotation_degrees = Vector3(0, 0, -12)
	var camera := Camera3D.new()
	camera.fov = 30.0
	viewport.add_child(camera)
	camera.position = Vector3(0, 0.0, 10.5)


func _process(delta: float) -> void:
	_time += delta
	_pivot.rotation.y = sin(_time * 0.9) * 0.9
