extends RigidBody3D
# A delivery package: a glossy, rounded Frutiger Aero box in a random colour, tied with a
# white ribbon. Its weight (1-100 lbs) is picked when it's pulled from the truck; heavier
# boxes are a little bigger. Each tumble to the ground adds a strip of tape and a damage
# point; it survives MAX_DROPS tumbles and bursts on the next one.
# While carried it's frozen and has no collision (it rides in the player's hands); on the
# ground it's a normal physics body you can bump into and pick up again.

const Buddy := preload("res://scripts/buddy.gd")
const MAX_DROPS := 3

var weight := 50                 # pounds
var drops := 0                   # tumbles so far
var color := Color(0.2, 0.7, 1.0)
var pulled_at := 0.0             # route clock time when it came out of the truck
var size := Vector3.ONE
var visual: Node3D

var _shape: CollisionShape3D
var _tape_material: StandardMaterial3D


func setup(pounds: int, tint: Color, clock: float) -> void:
	weight = pounds
	color = tint
	pulled_at = clock
	var side := 1.7 + weight / 100.0 * 1.1
	size = Vector3(side * 1.12, side * 0.86, side)


func _ready() -> void:
	add_to_group("packages")
	mass = 1.0 + weight * 0.05
	var physics := PhysicsMaterial.new()
	physics.bounce = 0.25
	physics.friction = 0.8
	physics_material_override = physics
	visual = Node3D.new()
	add_child(visual)

	var box := MeshInstance3D.new()
	box.mesh = Buddy.soft_box(size, 5.0, 6)
	var glossy := StandardMaterial3D.new()
	glossy.albedo_color = color
	glossy.roughness = 0.08
	glossy.metallic_specular = 0.9
	glossy.clearcoat_enabled = true
	glossy.clearcoat = 1.0
	glossy.clearcoat_roughness = 0.05
	glossy.rim_enabled = true
	glossy.rim = 0.4
	glossy.rim_tint = 0.2
	glossy.emission_enabled = true
	glossy.emission = color
	glossy.emission_energy_multiplier = 0.12
	box.material_override = glossy
	visual.add_child(box)

	# A white ribbon round it both ways, slightly proud of the box.
	var ribbon_material := StandardMaterial3D.new()
	ribbon_material.albedo_color = Color(0.97, 0.98, 1.0)
	ribbon_material.roughness = 0.1
	ribbon_material.metallic_specular = 0.9
	for ribbon_size in [Vector3(size.x * 0.22, size.y + 0.08, size.z + 0.08), Vector3(size.x + 0.08, size.y + 0.08, size.z * 0.22)]:
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = Buddy.soft_box(ribbon_size, 5.0, 4)
		ribbon.material_override = ribbon_material
		visual.add_child(ribbon)
	# A little glossy bow on top.
	for side in [-1.0, 1.0]:
		var loop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = size.x * 0.16
		sphere.height = size.x * 0.2
		loop.mesh = sphere
		loop.material_override = ribbon_material
		loop.position = Vector3(side * size.x * 0.14, size.y / 2.0 + 0.08, 0)
		loop.rotation.z = side * 0.5
		visual.add_child(loop)

	_tape_material = StandardMaterial3D.new()
	_tape_material.albedo_color = Color(0.92, 0.86, 0.62, 0.9)
	_tape_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tape_material.roughness = 0.35

	_shape = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	_shape.shape = shape
	add_child(_shape)


# Carried (frozen, no collision) or loose on the ground (a physics body).
func set_carried(carried: bool) -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = carried
	collision_layer = 0 if carried else 1
	collision_mask = 0 if carried else 1
	if not carried:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


# Sits still where it's put (delivered to a porch).
func set_resting() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	collision_layer = 1
	collision_mask = 1


# The box pops into existence between your hands.
func grow() -> void:
	visual.scale = Vector3.ONE * 0.05
	var tween := create_tween()
	tween.tween_property(visual, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# One more tumble: tape it up. Returns false if this one broke it.
func damage() -> bool:
	drops += 1
	if drops > MAX_DROPS:
		return false
	var tape := MeshInstance3D.new()
	tape.mesh = Buddy.soft_box(Vector3(size.x * 0.9, 0.06, size.z * 0.18), 4.0, 3)
	tape.material_override = _tape_material
	tape.position = Vector3(0, size.y / 2.0 + 0.04, randf_range(-0.3, 0.3) * size.z)
	tape.rotation.y = randf_range(-0.7, 0.7)
	visual.add_child(tape)
	return true
