extends Node3D
# The Frutiger Aero glass house round the platform (model: assets/House.glb, built by
# assets/source/build_house.py). Its pieces are named by look, and get their materials
# here: White_* glossy white, Aqua_* glossy aqua, Glass_* glass, Lamp_* glowing,
# Floor_* the pale floor inside. The walls, porch and lamps are made solid; the door
# (on the -Z side, behind where you arrive) is open.

const MODEL_PATH := "res://assets/House.glb"
const GLASS_SHADER := preload("res://shaders/house_glass.gdshader")

# Must match build_house.py.
const WALL := 18.6        # wall centre line, half-size
const SQUARENESS := 6.0
const DOOR := 4.3         # door half-width
const WALL_HEIGHT := 13.0
const WALL_THICKNESS := 2.0


func _ready() -> void:
	_build_model()
	_build_collision()


static func squircle(a: float, n: float, t: float) -> Vector2:
	var c := cos(t)
	var s := sin(t)
	return Vector2(a * signf(c) * pow(absf(c), 2.0 / n), a * signf(s) * pow(absf(s), 2.0 / n))


func _build_model() -> void:
	if not ResourceLoader.exists(MODEL_PATH):
		push_warning("House model not imported yet (%s)." % MODEL_PATH)
		return
	var house := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	house.name = "HouseModel"
	add_child(house)

	style(house)


# Gives every piece of a house-style model its look, by the start of its name.
# (Also used for the bridge.)
static func style(root: Node) -> void:
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.93, 0.97)
	white.roughness = 0.14
	white.metallic_specular = 0.75
	var aqua := StandardMaterial3D.new()
	aqua.albedo_color = Color8(40, 175, 240)
	aqua.roughness = 0.1
	aqua.metallic_specular = 0.8
	aqua.emission_enabled = true
	aqua.emission = Color8(40, 175, 240)
	aqua.emission_energy_multiplier = 0.15
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(0.75, 0.96, 1.0)
	lamp.emission_enabled = true
	lamp.emission = Color(0.6, 0.92, 1.0)
	lamp.emission_energy_multiplier = 1.3
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.86, 0.93, 1.0)
	floor_material.roughness = 0.22
	floor_material.metallic_specular = 0.6
	var glass := ShaderMaterial.new()
	glass.shader = GLASS_SHADER

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	for mesh in meshes:
		var label := String(mesh.name)
		if label.begins_with("Glass"):
			mesh.material_override = glass
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif label.begins_with("Aqua"):
			mesh.material_override = aqua
		elif label.begins_with("Lamp"):
			mesh.material_override = lamp
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif label.begins_with("Floor"):
			mesh.material_override = floor_material
		else:
			mesh.material_override = white


static func _collect_meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		into.append(node)
	for child in node.get_children():
		_collect_meshes(child, into)


func _in_door(p: Vector2) -> bool:
	# The door faces -Z.
	return p.y < 0.0 and absf(p.x) < DOOR


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "HouseCollision"
	add_child(body)

	# Walls: short straight boxes all the way round, leaving the door open.
	var segments := 96
	for i in segments:
		var a := squircle(WALL, SQUARENESS, TAU * i / segments)
		var b := squircle(WALL, SQUARENESS, TAU * (i + 1) / segments)
		var mid := (a + b) / 2.0
		if _in_door(mid) or (_in_door(a) and _in_door(b)):
			continue
		var length := a.distance_to(b) + 0.3
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length, WALL_HEIGHT, WALL_THICKNESS)
		shape.shape = box
		var angle := atan2(b.y - a.y, b.x - a.x)
		shape.transform = Transform3D(Basis(Vector3.UP, -angle), Vector3(mid.x, WALL_HEIGHT / 2.0 - 0.3, mid.y))
		body.add_child(shape)

	# Door pillars.
	var door_z := -squircle(WALL, SQUARENESS, PI / 2.0).y
	for side in [-1.0, 1.0]:
		_add_box(body, Vector3(1.6, WALL_HEIGHT, 1.6), Vector3(side * DOOR, WALL_HEIGHT / 2.0 - 0.3, door_z))
		# Lamp posts by the porch.
		_add_box(body, Vector3(1.0, 4.4, 1.0), Vector3(side * (DOOR + 2.6), 2.2, door_z - 4.6))

	# The floor inside (the platform sits in the middle of it), and the porch.
	var points := PackedVector3Array()
	for i in 64:
		var p := squircle(WALL - 0.3, SQUARENESS, TAU * i / 64)
		points.append(Vector3(p.x, -0.02, p.y))
		points.append(Vector3(p.x, -0.4, p.y))
	var floor_shape := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	convex.points = points
	floor_shape.shape = convex
	body.add_child(floor_shape)
	_add_box(body, Vector3(11.0, 0.4, 6.0), Vector3(0, -0.22, door_z - 3.2))


func _add_box(body: Node, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
