extends Node3D
# The delivery town: flat green plains ringed by mountains, one glossy road running north
# with three houses on each side (laid out from the user's sketch), each with a path from
# its front porch to the road. The truck is parked at the south end of the road.
# Houses: assets/TownHouses.glb (assets/source/town/build_town_houses.py), one group per
# house (TownHouse_1..6), each with its porch facing its local +X. No interiors.

const TownGround := preload("res://scripts/town_ground.gd")
const Truck := preload("res://scripts/truck.gd")
const House := preload("res://scripts/house.gd")
const AeroPalette := preload("res://scripts/aero_palette.gd")
const Customer := preload("res://scripts/customer.gd")
const Delivery := preload("res://scripts/delivery.gd")
const MeshMerge := preload("res://scripts/mesh_merge.gd")
const HOUSES_PATH := "res://assets/TownHouses.glb"
# Each house's customer, in order of the houses: [glossy middle, deep edge].
const CUSTOMER_COLORS := [
	[Color(1.0, 0.45, 0.72), Color(0.55, 0.04, 0.3)],    # pink
	[Color(0.7, 0.45, 1.0), Color(0.22, 0.04, 0.55)],    # purple
	[Color(1.0, 0.92, 0.25), Color(0.6, 0.45, 0.0)],     # yellow
	[Color(1.0, 0.3, 0.3), Color(0.5, 0.02, 0.05)],      # red
	[Color(0.2, 0.9, 0.85), Color(0.0, 0.3, 0.4)],       # teal
	[Color(0.7, 1.0, 0.3), Color(0.15, 0.4, 0.0)],       # lime
]

const ROAD_HALF := 7.0
const ROAD_NORTH := -100.0
const ROAD_SOUTH := 116.0
# Where each house stands: [model number, x, z]. Left side faces east (+X) onto the road,
# right side faces west.
const LOTS := [
	[1, -46.0, -60.0], [2, -42.0, -13.0], [3, -45.0, 52.0],
	[4, 44.0, -65.0], [5, 47.0, -14.0], [6, 50.0, 52.0],
]
# How far each house's porch steps reach in front of its middle (from the model).
const PORCH_REACH := [17.6, 14.7, 17.3, 19.7, 15.7, 19.3]

const TRUCK_SPOT := Vector3(3.0, 0.08, 106.0)   # (y = the top of the road slab)
const SPAWN := Vector3(-6.0, 0.5, 100.0)
const SPAWN_YAW := 0.0   # looking up the road (north)

var player: Node3D
var wallet: Node
var truck: Node3D
var delivery: Node          # the package route (delivery.gd)
var _customers: Array = []
var _road: Node3D            # the road, its dashes and the paths (joined into a few meshes)


func _ready() -> void:
	add_child(TownGround.new())
	_road = Node3D.new()
	_road.name = "Road"
	add_child(_road)
	_build_road()
	_build_houses()
	MeshMerge.merge(_road)
	truck = Truck.new()
	truck.destination = "home"
	truck.position = TRUCK_SPOT
	truck.rotation.y = PI / 2.0   # front (+X) to the north (-Z)
	truck.player = player
	add_child(truck)
	delivery = Delivery.new()
	delivery.player = player
	delivery.wallet = wallet
	delivery.truck = truck
	delivery.area = self
	delivery.customers = _customers
	add_child(delivery)
	delivery.start_route()


func _road_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.72, 0.84)
	m.roughness = 0.22
	m.metallic_specular = 0.6
	return m


func _glow_material(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.1
	return m


func _slab(size: Vector3, at: Vector3, material: Material, angle := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation.y = angle
	_road.add_child(instance)
	return instance


func _build_road() -> void:
	var road := _road_material()
	var aqua := _glow_material(Color8(40, 175, 240), 0.35)
	var lamp := _glow_material(Color(0.7, 0.95, 1.0), 1.2)
	var length := ROAD_SOUTH - ROAD_NORTH
	var mid := (ROAD_SOUTH + ROAD_NORTH) / 2.0
	_slab(Vector3(ROAD_HALF * 2.0, 0.12, length), Vector3(0, 0.02, mid), road)
	for side in [-1.0, 1.0]:
		_slab(Vector3(0.5, 0.16, length), Vector3(side * (ROAD_HALF - 0.4), 0.04, mid), aqua)
	# glowing dashes down the middle
	var z := ROAD_NORTH + 4.0
	while z < ROAD_SOUTH - 2.0:
		_slab(Vector3(0.35, 0.14, 3.0), Vector3(0, 0.04, z), lamp)
		z += 7.0
	# round ends
	for end in [ROAD_NORTH, ROAD_SOUTH]:
		var disc := CylinderMesh.new()
		disc.top_radius = ROAD_HALF
		disc.bottom_radius = ROAD_HALF
		disc.height = 0.12
		disc.radial_segments = 40
		var instance := MeshInstance3D.new()
		instance.mesh = disc
		instance.material_override = road
		instance.position = Vector3(0, 0.02, end)
		_road.add_child(instance)


func _build_houses() -> void:
	if not ResourceLoader.exists(HOUSES_PATH):
		push_warning("Town houses not imported yet (%s)." % HOUSES_PATH)
		return
	var source := (load(HOUSES_PATH) as PackedScene).instantiate() as Node3D
	House.style(source)
	var road := _road_material()
	var body := StaticBody3D.new()
	body.name = "HouseCollision"
	add_child(body)
	for lot in LOTS:
		var number: int = lot[0]
		var model := source.get_node_or_null("TownHouse_%d" % number) as Node3D
		if model == null:
			continue
		source.remove_child(model)
		model.owner = null
		for child in model.find_children("*", "", true, false):
			child.owner = null
		var east: bool = lot[1] < 0.0   # left side of the road: porch faces east
		model.position = Vector3(lot[1], 0.0, lot[2])
		model.rotation.y = 0.0 if east else PI
		AeroPalette.paint_house(model, number)   # (blue, white and Aero green, alternating house to house)
		add_child(model)
		# Solid: every piece of the house (they're all soft rounded shells).
		for mesh_instance in model.find_children("*", "MeshInstance3D", true, false):
			var mi := mesh_instance as MeshInstance3D
			if String(mi.name).begins_with("Lamp"):
				continue
			var shape := CollisionShape3D.new()
			shape.shape = mi.mesh.create_trimesh_shape()
			body.add_child(shape)
			shape.global_transform = mi.global_transform
		MeshMerge.merge(model)   # (after the collision, which is made piece by piece)
		# A customer sits on the porch bench.
		var seat := model.get_node_or_null("PorchSeat_%d" % number) as Node3D
		if seat:
			var customer := Customer.new()
			customer.name = "Customer_%d" % number
			customer.position = seat.position + Vector3(0, -0.02, 0)
			customer.core_color = CUSTOMER_COLORS[number - 1][0]
			customer.edge_color = CUSTOMER_COLORS[number - 1][1]
			customer.player = player
			model.add_child(customer)
			_customers.append(customer)
		# A path from the porch steps to the road.
		var reach: float = PORCH_REACH[number - 1]
		var start: float = lot[1] + (reach if east else -reach)
		var finish := -ROAD_HALF if east else ROAD_HALF
		var path_length := absf(finish - start)
		_slab(Vector3(path_length, 0.1, 4.0), Vector3((start + finish) / 2.0, 0.02, lot[2]), road)
	source.queue_free()
