extends Node3D
# The moat round the house, with simulated water (ported from the Roblox water engine):
#  - the surface rolls with layered waves and is drawn by moat_water.gdshader;
#  - ripples are a real wave simulation on a grid (here, on the CPU): they spread out,
#    bounce off the banks and die away, and are handed to the shader as a height map;
#  - wading makes a wake, jumping in makes a splash (rings plus flying droplets);
#  - in the water you move more slowly and your footsteps go quiet.
# The bridge (assets/Bridge.glb) crosses it from the house's door.

const MoatShape := preload("res://scripts/moat_shape.gd")
const House := preload("res://scripts/house.gd")
const WATER_SHADER := preload("res://shaders/moat_water.gdshader")
const BRIDGE_PATH := "res://assets/Bridge.glb"

# Ripple simulation (same numbers as the Roblox engine).
const SIM_HALF := 43.0
const SIM_CELL := 1.25
const RIPPLE_SPEED := 11.0      # studs per second
const RIPPLE_STEP := 1.0 / 30.0
const RIPPLE_DAMPING := 0.985
const RIPPLE_LIMIT := 1.2
const WAKE_STRENGTH := 0.05     # per sim step, at walking speed
const AWAKE_STEPS := 600       # the ripples sleep this many steps after the last disturbance (they've died away by then)
const MESH_CELL := 0.6          # detail of the drawn surface

# The bridge, as in build_bridge.py (game coordinates: it runs toward -Z).
const BRIDGE_Z0 := -25.0
const BRIDGE_Z1 := -45.0
const BRIDGE_H0 := -0.02
const BRIDGE_H1 := -0.35
const BRIDGE_ARCH := 1.4
const BRIDGE_HALF := 3.5
const RAIL_X := 3.15

var player: CharacterBody3D

var _count := 0
var _h := PackedFloat32Array()
var _hp := PackedFloat32Array()
var _active := PackedInt32Array()
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial
var _step_time := 0.0
var _awake := 0              # steps left before the still water goes to sleep
var _was_in_water := false
var _splash: CPUParticles3D
var _stay_max_depth := 0.0   # deepest you got since you stepped in


func _ready() -> void:
	_build_sim()
	_build_surface()
	_build_splash()
	_build_bridge()


# ---------------------------------------------------------------------------
# Ripple simulation
# ---------------------------------------------------------------------------
func _build_sim() -> void:
	_count = int(ceil(SIM_HALF * 2.0 / SIM_CELL)) + 1
	_h.resize(_count * _count)
	_hp.resize(_count * _count)
	_h.fill(0.0)
	_hp.fill(0.0)
	for j in range(1, _count - 1):
		for i in range(1, _count - 1):
			var x := -SIM_HALF + i * SIM_CELL
			var z := -SIM_HALF + j * SIM_CELL
			if MoatShape.is_water(x, z):
				_active.append(j * _count + i)
	_image = Image.create_from_data(_count, _count, false, Image.FORMAT_RF, _h.to_byte_array())
	_texture = ImageTexture.create_from_image(_image)


func _index_at(x: float, z: float) -> int:
	var i := int(round((x + SIM_HALF) / SIM_CELL))
	var j := int(round((z + SIM_HALF) / SIM_CELL))
	if i < 1 or j < 1 or i >= _count - 1 or j >= _count - 1:
		return -1
	return j * _count + i


# Push the water down at a point (a stone dropping in). Bigger = bigger rings.
func ripple(x: float, z: float, strength: float) -> void:
	var index := _index_at(x, z)
	if index < 0 or not MoatShape.is_water(x, z):
		return
	var s := clampf(strength, 0.0, 1.5)
	_awake = AWAKE_STEPS
	_h[index] -= s
	for offset in [-1, 1, -_count, _count]:
		_h[index + offset] -= s * 0.5


func _step_ripples() -> void:
	var c2 := pow(RIPPLE_SPEED * RIPPLE_STEP / SIM_CELL, 2.0)
	var h := _h
	var hp := _hp
	var stride := _count
	for index in _active:
		var here := h[index]
		var lap := h[index - 1] + h[index + 1] + h[index - stride] + h[index + stride] - 4.0 * here
		hp[index] = clampf((2.0 * here - hp[index] + c2 * lap) * RIPPLE_DAMPING, -RIPPLE_LIMIT, RIPPLE_LIMIT)
	_h = hp
	_hp = h


# The water's height (resting level plus ripples) at a point.
func level_at(x: float, z: float) -> float:
	var index := _index_at(x, z)
	return MoatShape.WATER_Y + (_h[index] if index >= 0 else 0.0)


func _physics_process(delta: float) -> void:
	_interact(delta)
	_step_time = minf(_step_time + delta, RIPPLE_STEP * 4.0)
	var stepped := false
	while _step_time >= RIPPLE_STEP:
		_step_time -= RIPPLE_STEP
		if _awake <= 0:
			continue   # still water: nothing to work out
		_step_ripples()
		stepped = true
		_awake -= 1
		if _awake == 0:
			# The ripples have died away (to less than a thousandth of a stud): make the water
			# perfectly flat and stop working on it until something disturbs it again.
			_h.fill(0.0)
			_hp.fill(0.0)
	if stepped:
		_image.set_data(_count, _count, false, Image.FORMAT_RF, _h.to_byte_array())
		_texture.update(_image)


# ---------------------------------------------------------------------------
# The player and the water
# ---------------------------------------------------------------------------
func _interact(delta: float) -> void:
	if player == null:
		return
	var p := player.global_position
	var depth := 0.0
	if MoatShape.is_water(p.x, p.z):
		depth = maxf(level_at(p.x, p.z) - p.y, 0.0)
	if player.has_method("set_water_depth"):
		player.set_water_depth(depth)
	# (a little slack once you're in, so bobbing at the edge doesn't count as leaving)
	var in_water := depth > (0.0 if _was_in_water else 0.05)
	if in_water and not _was_in_water:
		# Jumping or falling in: a splash, bigger the faster you land.
		var speed := maxf(-player.velocity.y, 6.0)
		ripple(p.x, p.z, clampf(speed / 30.0, 0.4, 1.4))
		_splash_at(Vector3(p.x, MoatShape.WATER_Y, p.z), speed)
		if player.has_method("water_splash"):
			player.water_splash(speed)
	elif in_water:
		# Wading: a wake behind you.
		var flat := Vector2(player.velocity.x, player.velocity.z).length()
		if flat > 1.0:
			ripple(p.x, p.z, WAKE_STRENGTH * flat / 16.0 * delta * 30.0)
	if _was_in_water and not in_water and player.has_method("water_exit"):
		player.water_exit(_stay_max_depth)
	_was_in_water = in_water
	_stay_max_depth = maxf(depth, _stay_max_depth) if in_water else 0.0


func _build_splash() -> void:
	_splash = CPUParticles3D.new()
	_splash.emitting = false
	_splash.one_shot = true
	_splash.amount = 48
	_splash.lifetime = 1.1
	_splash.explosiveness = 0.95
	_splash.direction = Vector3.UP
	_splash.spread = 38.0
	_splash.initial_velocity_min = 6.0
	_splash.initial_velocity_max = 14.0
	_splash.gravity = Vector3(0, -35.0, 0)
	_splash.scale_amount_min = 0.5
	_splash.scale_amount_max = 1.2
	var drop := SphereMesh.new()
	drop.radius = 0.14
	drop.height = 0.28
	drop.radial_segments = 8
	drop.rings = 4
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color(0.75, 0.93, 1.0, 0.75)
	drop_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_material.roughness = 0.05
	drop_material.emission_enabled = true
	drop_material.emission = Color(0.5, 0.85, 1.0)
	drop_material.emission_energy_multiplier = 0.3
	drop.material = drop_material
	_splash.mesh = drop
	add_child(_splash)


func _splash_at(where: Vector3, speed: float) -> void:
	_splash.global_position = where
	_splash.initial_velocity_max = clampf(speed * 0.45, 8.0, 16.0)
	_splash.restart()
	# Droplets falling back make a few small rings around the splash.
	for i in 6:
		var angle := randf() * TAU
		var r := randf_range(1.0, 3.5)
		get_tree().create_timer(randf_range(0.45, 0.9)).timeout.connect(func() -> void:
			ripple(where.x + cos(angle) * r, where.z + sin(angle) * r, 0.25))


# ---------------------------------------------------------------------------
# The drawn surface
# ---------------------------------------------------------------------------
func _build_surface() -> void:
	var n := int(ceil(SIM_HALF * 2.0 / MESH_CELL))
	var stride := n + 1
	var vertices := PackedVector3Array()
	var keep := PackedByteArray()
	for j in stride:
		for i in stride:
			var x := -SIM_HALF + i * MESH_CELL
			var z := -SIM_HALF + j * MESH_CELL
			vertices.append(Vector3(x, MoatShape.WATER_Y, z))
			# A little past the shore, so the water meets the banks (the bank hides the rest).
			keep.append(1 if MoatShape.distance(x, z) < MoatShape.WATER_EDGE + 0.35 else 0)
	var indices := PackedInt32Array()
	for j in n:
		for i in n:
			var a := j * stride + i
			if keep[a] or keep[a + 1] or keep[a + stride] or keep[a + stride + 1]:
				indices.append_array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride])
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Waves move the surface on the graphics card, so give it room to move.
	mesh.custom_aabb = AABB(Vector3(-SIM_HALF, MoatShape.WATER_Y - 2.0, -SIM_HALF), Vector3(SIM_HALF * 2.0, 4.0, SIM_HALF * 2.0))

	_material = ShaderMaterial.new()
	_material.shader = WATER_SHADER
	_material.set_shader_parameter("ripple_map", _texture)
	_material.set_shader_parameter("sim_origin", -SIM_HALF)
	_material.set_shader_parameter("sim_cell", SIM_CELL)
	_material.set_shader_parameter("sim_count", float(_count))
	_material.set_shader_parameter("center", MoatShape.CENTER)
	_material.set_shader_parameter("squareness", MoatShape.SQUARENESS)
	_material.set_shader_parameter("water_edge", MoatShape.WATER_EDGE)
	_material.set_shader_parameter("bank_top", MoatShape.BANK_TOP)
	_material.set_shader_parameter("bank_foot", MoatShape.BANK_FOOT)
	_material.set_shader_parameter("ground", MoatShape.GROUND)
	_material.set_shader_parameter("bed", MoatShape.BED)
	_material.set_shader_parameter("water_y", MoatShape.WATER_Y)
	mesh.surface_set_material(0, _material)
	var instance := MeshInstance3D.new()
	instance.name = "MoatWater"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


# ---------------------------------------------------------------------------
# The bridge
# ---------------------------------------------------------------------------
static func bridge_top(s: float) -> float:
	return BRIDGE_H0 + (BRIDGE_H1 - BRIDGE_H0) * s + BRIDGE_ARCH * sin(PI * s)


func _build_bridge() -> void:
	if ResourceLoader.exists(BRIDGE_PATH):
		var bridge := (load(BRIDGE_PATH) as PackedScene).instantiate() as Node3D
		bridge.name = "Bridge"
		add_child(bridge)
		House.style(bridge)
	else:
		push_warning("Bridge model not imported yet (%s)." % BRIDGE_PATH)

	# Walkable deck: short tilted slabs following the arch, plus the rails.
	var body := StaticBody3D.new()
	body.name = "BridgeCollision"
	add_child(body)
	var pieces := 16
	for i in pieces:
		var s0 := float(i) / pieces
		var s1 := float(i + 1) / pieces
		var a := Vector3(0, bridge_top(s0), lerpf(BRIDGE_Z0, BRIDGE_Z1, s0))
		var b := Vector3(0, bridge_top(s1), lerpf(BRIDGE_Z0, BRIDGE_Z1, s1))
		var length := a.distance_to(b) + 0.1
		var slope := atan2(b.y - a.y, absf(b.z - a.z))
		for part in [[Vector3(BRIDGE_HALF * 2.0, 0.6, length), 0.0, -0.3], [Vector3(0.4, 1.5, length), RAIL_X, 0.75], [Vector3(0.4, 1.5, length), -RAIL_X, 0.75]]:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = part[0]
			shape.shape = box
			var mid := (a + b) / 2.0
			# Tilt round X to follow the arch (the bridge runs toward -Z).
			var basis := Basis(Vector3.RIGHT, slope)
			shape.transform = Transform3D(basis, Vector3(part[1], mid.y, mid.z) + basis * Vector3(0, part[2], 0))
			body.add_child(shape)
