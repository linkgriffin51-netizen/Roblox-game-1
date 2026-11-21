extends Node3D
# The gravity gun's look (no logic): a small glossy aqua and white blaster with a lime
# grip and a glowing blue glass bead at the muzzle. In his MODEL units, origin = the middle
# of his hand, the barrel points along +X (his front), +Y up. `MUZZLE` is where the beam starts.

const Buddy := preload("res://scripts/buddy.gd")
const MUZZLE := Vector3(1.95, 0.18, 0.0)

var bead_material: StandardMaterial3D


func _ready() -> void:
	var aqua := StandardMaterial3D.new()
	aqua.albedo_color = Color(0.16, 0.82, 0.95)
	aqua.roughness = 0.1
	aqua.metallic = 0.2
	aqua.emission_enabled = true
	aqua.emission = Color(0.04, 0.5, 0.65)
	aqua.emission_energy_multiplier = 0.6
	aqua.rim_enabled = true
	aqua.rim = 0.4
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.97, 0.99, 1.0)
	white.roughness = 0.08
	white.metallic = 0.3
	white.emission_enabled = true
	white.emission = Color(0.7, 0.9, 1.0)
	white.emission_energy_multiplier = 0.35
	var lime := StandardMaterial3D.new()
	lime.albedo_color = Color(0.45, 0.95, 0.25)
	lime.roughness = 0.14
	lime.emission_enabled = true
	lime.emission = Color(0.15, 0.55, 0.05)
	lime.emission_energy_multiplier = 0.5
	bead_material = StandardMaterial3D.new()
	bead_material.albedo_color = Color(0.4, 0.8, 1.0)
	bead_material.emission_enabled = true
	bead_material.emission = Color(0.2, 0.65, 1.0)
	bead_material.emission_energy_multiplier = 1.6
	bead_material.roughness = 0.05

	_add(Buddy.soft_box(Vector3(1.55, 0.62, 0.55), 5.0, 5), aqua, Vector3(0.62, 0.2, 0))               # body
	_add(Buddy.soft_box(Vector3(0.5, 0.95, 0.46), 5.0, 5), lime, Vector3(0.12, -0.42, 0), Vector3(0, 0, 0.2))   # grip
	_add(Buddy.soft_box(Vector3(0.9, 0.2, 0.3), 5.0, 4), white, Vector3(0.55, 0.58, 0))                # top fin
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.17
	barrel.bottom_radius = 0.17
	barrel.height = 0.8
	_add(barrel, white, Vector3(1.55, 0.18, 0), Vector3(0, 0, PI / 2.0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.27
	_add(ring, lime, Vector3(1.8, 0.18, 0), Vector3(0, 0, PI / 2.0))
	var bead := SphereMesh.new()
	bead.radius = 0.2
	bead.height = 0.4
	_add(bead, bead_material, MUZZLE)


func _add(mesh: Mesh, material: Material, at: Vector3, rot := Vector3.ZERO) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation = rot
	add_child(instance)
