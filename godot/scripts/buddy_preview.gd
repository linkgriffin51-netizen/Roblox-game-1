extends SubViewportContainer
# A little window showing the glossy buddy in a given colour, swaying gently.
# Used on the shop and wardrobe cards.

const BUDDY_SHADER := preload("res://shaders/buddy_glass.gdshader")
const MODEL_PATH := "res://assets/Buddy.glb"

var _pivot: Node3D
var _material: ShaderMaterial
var _time := randf() * 6.0


func setup(core: Color, edge: Color, window: Vector2i) -> void:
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

	_material = ShaderMaterial.new()
	_material.shader = BUDDY_SHADER
	_material.set_shader_parameter("core_color", core)
	_material.set_shader_parameter("edge_color", edge)
	_material.set_shader_parameter("night_response", 0.0)   # (the shop cards stay bright at night)
	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	var camera := Camera3D.new()
	camera.fov = 30.0
	viewport.add_child(camera)
	if not ResourceLoader.exists(MODEL_PATH):
		return
	var scene := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	_pivot.add_child(scene)
	var box := AABB()
	var first := true
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = _material
		var t := Transform3D()
		var n: Node = mesh
		while n != scene and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	scene.position = -(box.position + box.size / 2.0)
	# (turned to face the camera, so his width on screen is his depth in the model)
	var extent := maxf(box.size.y, maxf(box.size.x, box.size.z) * float(window.y) / float(window.x))
	camera.position = Vector3(0, 0, extent * 0.5 / tan(deg_to_rad(15.0)) * 1.15)


func _process(delta: float) -> void:
	_time += delta
	if _pivot:
		# His front is +X, so turn it to face the camera, then sway a little.
		_pivot.rotation.y = -PI / 2.0 + sin(_time * 1.1) * 0.5
		_pivot.position.y = sin(_time * 1.6) * 0.04
