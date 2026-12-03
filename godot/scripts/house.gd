extends Node3D
# The Frutiger Aero glass house round the platform (model: assets/House.glb, built by
# assets/source/build_house.py). Its pieces are named by look, and get their materials
# here: White_* glossy white, Aqua_* glossy aqua, Glass_* glass, Lamp_* glowing,
# Floor_* the pale floor inside. The walls, porch and lamps are made solid; the door
# (on the -Z side, behind where you arrive) is open.

const MODEL_PATH := "res://assets/House.glb"
const MeshMerge := preload("res://scripts/mesh_merge.gd")
const GLASS_SHADER := preload("res://shaders/house_glass.gdshader")
const SCREEN_SHADER := preload("res://shaders/aero_screen.gdshader")
const FURNITURE_PATH := "res://assets/Furniture.glb"
const LAMP_LIGHT_AT := Vector3(0, 13.9, 0)  # the hanging lamp's globe (build_furniture.py)

# Must match build_house.py.
const WALL := 18.6        # wall centre line, half-size
const SQUARENESS := 6.0
const DOOR := 4.3         # door half-width
const WALL_HEIGHT := 13.0
const WALL_THICKNESS := 2.0


func _ready() -> void:
	_build_model()
	_build_collision()
	_build_furniture()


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
	MeshMerge.merge(house)   # (pieces that share a material are drawn as one)


# Gives every piece of a house-style model its look, by the start of its name.
# (Also used for the bridge, the furniture, the truck and the town's houses.)
# Lime_* glossy lime green, Dark_* glossy charcoal (tyres).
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
	# See-through coloured plastic, like the old translucent computers.
	var bondi := StandardMaterial3D.new()
	bondi.albedo_color = Color(0.0, 0.62, 0.74, 0.55)
	bondi.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bondi.roughness = 0.08
	bondi.metallic_specular = 0.9
	bondi.emission_enabled = true
	bondi.emission = Color(0.0, 0.45, 0.55)
	bondi.emission_energy_multiplier = 0.25
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.86, 0.89, 0.93)
	chrome.metallic = 1.0
	chrome.roughness = 0.12
	var screen := ShaderMaterial.new()
	screen.shader = SCREEN_SHADER
	var lime := StandardMaterial3D.new()
	lime.albedo_color = Color8(120, 210, 60)
	lime.roughness = 0.1
	lime.metallic_specular = 0.8
	lime.emission_enabled = true
	lime.emission = Color8(120, 210, 60)
	lime.emission_energy_multiplier = 0.12
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color8(28, 34, 48)
	dark.roughness = 0.2
	dark.metallic_specular = 0.7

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
		elif label.begins_with("Bondi"):
			mesh.material_override = bondi
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif label.begins_with("Chrome"):
			mesh.material_override = chrome
		elif label.begins_with("Lime"):
			mesh.material_override = lime
		elif label.begins_with("Dark"):
			mesh.material_override = dark
		elif label.begins_with("Screen"):
			mesh.material_override = screen
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


# Furniture (assets/Furniture.glb, built by assets/source/build_furniture.py): a desk with a
# computer, a dinner table with chairs, a hanging lamp and a side table with a CD player.
func _build_furniture() -> void:
	if not ResourceLoader.exists(FURNITURE_PATH):
		push_warning("Furniture model not imported yet (%s)." % FURNITURE_PATH)
		return
	var furniture := (load(FURNITURE_PATH) as PackedScene).instantiate() as Node3D
	furniture.name = "Furniture"
	add_child(furniture)
	style(furniture)

	# The hanging lamp really gives off light.
	var light := OmniLight3D.new()
	light.position = LAMP_LIGHT_AT
	light.light_color = Color(0.85, 0.95, 1.0)
	light.light_energy = 1.4
	light.omni_range = 30.0
	light.omni_attenuation = 1.2
	add_child(light)

	# Solid furniture: a box round each bigger piece near the floor (small things on top
	# of the desk and table, and the lamp overhead, are left out).
	var body := StaticBody3D.new()
	body.name = "FurnitureCollision"
	add_child(body)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(furniture, meshes)
	for mesh in meshes:
		var box := mesh.global_transform * mesh.get_aabb()
		if box.position.y > 3.0 or box.size.length() < 1.2:
			continue
		var label := String(mesh.name)
		if label.contains("Keys") or label.contains("Mouse") or label.contains("Orb") or label.contains("Speaker"):
			continue
		_add_box(body, box.size, box.get_center())
	MeshMerge.merge(furniture)   # (after the collision boxes, which are measured piece by piece)
