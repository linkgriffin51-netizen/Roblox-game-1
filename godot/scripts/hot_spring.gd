extends Node3D
# The hot spring at the end of the stone path: a flat plateau in the mountainside (shaped by
# field.gd + hot_spring_shape.gd) with a round pool dug into it. This lays the plateau's own
# fine ground (the field's coarse ground is dropped out of sight under it), the milky
# turquoise water (shaders/hot_spring_water.gdshader), a ring of rounded grey boulders with a
# gap where the path comes in, wisps of steam rising from random spots on the water, and a
# thin, slow cloud that always hovers over it (both shaders/steam_wisp.gdshader). You can wade
# in: moat.gd asks depth_at() for the player like it does for the moat.

const Shape := preload("res://scripts/hot_spring_shape.gd")
const WATER_SHADER := preload("res://shaders/hot_spring_water.gdshader")
const WISP_SHADER := preload("res://shaders/steam_wisp.gdshader")
const MeshMerge := preload("res://scripts/mesh_merge.gd")
const PATCH_LIFT := 0.03       # the fine ground sits this much above the field's (no flicker)
const PATCH_STEP := 0.5
const BED := Color8(96, 150, 146)         # soft mineral teal-grey under the water
const ROCK_COUNT := 22
const GAP_HALF := 0.42         # radians: the opening in the ring of rocks where the path arrives

const STREAMS := 7             # steam streams at once (each starts somewhere random on the water)
const STREAM_LIFE := Vector2(1.6, 4.5)
const PUFF_EVERY := 0.13
const PUFF_LIFE := Vector2(2.6, 4.2)
const MAX_PUFFS := 240
const PUFF_ALPHA := 0.34
const CLOUD_PIECES := 9
const CLOUD_HEIGHT := 5.6      # above the water
const CLOUD_ALPHA := 0.3

var field: Node

var _water_r := 6.0
var _streams: Array = []       # [position, time left, emit timer]
var _puffs: Array = []         # [start, age, life, rise, phase, sway, size0, size1, seed]
var _steam: MultiMesh
var _cloud: MultiMesh
var _cloud_pieces: Array = []  # [angle, radius, height, width, tall, seed, speed]
var _time := 0.0
var _watch: VisibleOnScreenNotifier3D   # the steam only moves while the spring is in view


func _ready() -> void:
	_water_r = _find_water_radius()
	_build_ground()
	_build_water()
	_build_rocks()
	_steam = _make_wisps(MAX_PUFFS, false, 0.55, 0.25)
	_cloud = _make_wisps(CLOUD_PIECES, true, 0.42, 0.04)
	for i in STREAMS:
		_streams.append(_new_stream())
	for i in CLOUD_PIECES:
		_cloud_pieces.append([randf() * TAU, randf_range(0.0, 3.5), randf_range(-0.35, 0.35),
			randf_range(6.0, 9.5), randf_range(1.4, 2.3), randf(), randf_range(0.015, 0.035)])
	# Let the steam get going before anyone sees it.
	for i in 120:
		_update(1.0 / 30.0)
	# A box round the pool, its steam and its cloud: is any of it on the screen?
	_watch = VisibleOnScreenNotifier3D.new()
	_watch.aabb = AABB(Vector3(Shape.CENTER.x - 14.0, Shape.water_y() - 2.0, Shape.CENTER.y - 14.0), Vector3(28.0, 20.0, 28.0))
	add_child(_watch)


# How deep the player is in the spring (0 = not in it), and the water's height.
func depth_at(where: Vector3) -> float:
	if not Shape.is_water(where.x, where.z):
		return 0.0
	return maxf(Shape.water_y() - where.y, 0.0)


func level() -> float:
	return Shape.water_y()


func _find_water_radius() -> float:
	var r := 0.0
	while r < Shape.POOL_R and Shape.ground_at(Shape.CENTER.x + r, Shape.CENTER.y) < Shape.water_y():
		r += 0.02
	return r


func _process(delta: float) -> void:
	# (nothing to move while the spring is off the screen: it carries on when you look again)
	if _watch.is_on_screen():
		_update(delta)


# ---------------------------------------------------------------------------
# Ground, water, rocks
# ---------------------------------------------------------------------------
func _build_ground() -> void:
	var c := Shape.CENTER
	var n := int(ceilf(Shape.PATCH_R * 2.0 / PATCH_STEP))
	var stride := n + 1
	var origin := c - Vector2.ONE * Shape.PATCH_R
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var water := Shape.water_y()
	for j in stride:
		for i in stride:
			var x := origin.x + i * PATCH_STEP
			var z := origin.y + j * PATCH_STEP
			var h := Shape.ground_at(x, z) + PATCH_LIFT
			vertices.append(Vector3(x, h, z))
			var e := 0.25
			var dx := Shape.ground_at(x + e, z) - Shape.ground_at(x - e, z)
			var dz := Shape.ground_at(x, z + e) - Shape.ground_at(x, z - e)
			normals.append(Vector3(-dx, 2.0 * e, -dz).normalized())
			var color: Color = field.grass_color(x, z, h) if field else Color8(110, 185, 70)
			color = color.lerp(BED, clampf((water + 0.15 - h) / 0.3, 0.0, 1.0))
			colors.append(color.srgb_to_linear())
	for j in n:
		for i in n:
			var mid := origin + Vector2(i + 0.5, j + 0.5) * PATCH_STEP
			if mid.distance_to(c) > Shape.PATCH_R:
				continue
			var a := j * stride + i
			indices.append_array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = false
	material.roughness = 0.95
	material.metallic_specular = 0.1
	mesh.surface_set_material(0, material)
	var ground := MeshInstance3D.new()
	ground.name = "SpringGround"
	ground.mesh = mesh
	add_child(ground)
	var faces := PackedVector3Array()
	for k in indices:
		faces.append(vertices[k])
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)


func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := _water_r + 0.4
	var seg := 64
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		for p in [Vector3.ZERO, Vector3(cos(a1), 0, sin(a1)) * r, Vector3(cos(a0), 0, sin(a0)) * r]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	var water := MeshInstance3D.new()
	water.name = "SpringWater"
	water.mesh = st.commit()
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	water.material_override = material
	add_child(water)
	water.position = Vector3(Shape.CENTER.x, Shape.water_y(), Shape.CENTER.y)


func _build_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var c := Shape.CENTER
	var path_end: Vector2 = preload("res://scripts/stone_path.gd").POINTS[-1]
	var gap_angle := (path_end - c).angle()
	var body := StaticBody3D.new()
	body.name = "Rocks"
	add_child(body)
	var greys := [Color8(92, 94, 98), Color8(76, 78, 82), Color8(106, 108, 112), Color8(66, 68, 72)]
	# One material per grey (not one per rock), and the rocks of one grey are drawn as one mesh.
	var materials := []
	for grey in greys:
		var material := StandardMaterial3D.new()
		material.albedo_color = grey
		material.roughness = 0.5
		material.metallic_specular = 0.3
		materials.append(material)
	var rocks := Node3D.new()
	rocks.name = "RockMeshes"
	add_child(rocks)
	for k in ROCK_COUNT:
		var a := TAU * (k + rng.randf_range(-0.25, 0.25)) / ROCK_COUNT
		if absf(wrapf(a - gap_angle, -PI, PI)) < GAP_HALF:
			continue
		var r := Shape.RIM_R + rng.randf_range(-0.35, 0.5)
		var size := Vector3(rng.randf_range(1.2, 2.0), rng.randf_range(0.7, 1.25), rng.randf_range(1.0, 1.6))
		var x := c.x + cos(a) * r
		var z := c.y + sin(a) * r
		var rock := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 20
		ball.rings = 12
		rock.mesh = ball
		rock.material_override = materials[rng.randi() % greys.size()]
		rock.scale = size
		rock.rotation.y = -a + rng.randf_range(-0.4, 0.4)
		rocks.add_child(rock)
		rock.global_position = Vector3(x, Shape.ground_at(x, z) + size.y * 0.22, z)
		var hit := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = minf(size.x, size.z) * 0.45
		hit.shape = sphere
		body.add_child(hit)
		hit.global_position = rock.global_position + Vector3(0, size.y * 0.05, 0)
	MeshMerge.merge(rocks)


# ---------------------------------------------------------------------------
# Steam and the cloud
# ---------------------------------------------------------------------------
func _make_wisps(count: int, upright: bool, wispiness: float, drift: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = count
	mm.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.top_level = true
	# (bounds: the whole spring and the air above it, so it's never culled by mistake)
	instance.custom_aabb = AABB(Vector3(Shape.CENTER.x - 15, Shape.water_y() - 2, Shape.CENTER.y - 15), Vector3(30, 16, 30))
	var material := ShaderMaterial.new()
	material.shader = WISP_SHADER
	material.set_shader_parameter("upright_only", upright)
	material.set_shader_parameter("wispiness", wispiness)
	material.set_shader_parameter("drift", drift)
	instance.material_override = material
	add_child(instance)
	return mm


func _new_stream() -> Array:
	var a := randf() * TAU
	var r := sqrt(randf()) * _water_r * 0.85
	var where := Vector3(Shape.CENTER.x + cos(a) * r, Shape.water_y() + 0.1, Shape.CENTER.y + sin(a) * r)
	return [where, randf_range(STREAM_LIFE.x, STREAM_LIFE.y), randf() * PUFF_EVERY]


func _update(delta: float) -> void:
	_time += delta
	# Streams: each puffs out wisps for a while, then starts again somewhere else.
	for s in _streams:
		s[1] -= delta
		s[2] -= delta
		if s[2] <= 0.0 and _puffs.size() < MAX_PUFFS:
			s[2] += PUFF_EVERY * randf_range(0.7, 1.3)
			_puffs.append([s[0] + Vector3(randf_range(-0.15, 0.15), 0, randf_range(-0.15, 0.15)), 0.0,
				randf_range(PUFF_LIFE.x, PUFF_LIFE.y), randf_range(0.45, 0.75), randf() * TAU,
				randf_range(0.12, 0.3), randf_range(0.35, 0.55), randf_range(1.5, 2.4), randf()])
		if s[1] <= 0.0:
			var fresh := _new_stream()
			s[0] = fresh[0]
			s[1] = fresh[1]
	# A slow breeze that turns now and then, so the streams lean together.
	var wind := Vector3(sin(_time * 0.07), 0, cos(_time * 0.05)) * 0.18
	var shown := 0
	for i in range(_puffs.size() - 1, -1, -1):
		var p: Array = _puffs[i]
		p[1] += delta
		var age: float = p[1]
		var life: float = p[2]
		if age >= life:
			_puffs.remove_at(i)
	for p in _puffs:
		var age: float = p[1]
		var t: float = age / p[2]
		var sway: float = p[5] * age
		var offset := Vector3(sin(age * 1.4 + p[4]) * sway, p[3] * age * (1.0 + 0.12 * age), cos(age * 1.1 + p[4]) * sway * 0.7) + wind * age * age * 0.5
		var size: float = lerpf(p[6], p[7], 1.0 - pow(1.0 - t, 2.0))
		var basis := Basis.IDENTITY.scaled(Vector3(size, size * 1.7, size))
		_steam.set_instance_transform(shown, Transform3D(basis, p[0] + offset))
		var alpha := PUFF_ALPHA * smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.45, 1.0, t))
		_steam.set_instance_color(shown, Color(1, 1, 1, alpha))
		_steam.set_instance_custom_data(shown, Color(p[8], 0, 0, 0))
		shown += 1
	_steam.visible_instance_count = shown
	# The cloud: a few wide, thin pieces slowly turning round above the water and breathing.
	for i in CLOUD_PIECES:
		var c: Array = _cloud_pieces[i]
		c[0] += c[6] * delta
		var where := Vector3(Shape.CENTER.x + cos(c[0]) * c[1], Shape.water_y() + CLOUD_HEIGHT + c[2] + sin(_time * 0.3 + c[5] * 6.0) * 0.15, Shape.CENTER.y + sin(c[0]) * c[1])
		var basis := Basis.IDENTITY.scaled(Vector3(c[3], c[4], c[3]))
		_cloud.set_instance_transform(i, Transform3D(basis, where))
		_cloud.set_instance_color(i, Color(1, 1, 1, CLOUD_ALPHA * (0.85 + 0.15 * sin(_time * 0.2 + c[5] * 9.0))))
		_cloud.set_instance_custom_data(i, Color(c[5], 0, 0, 0))
	_cloud.visible_instance_count = CLOUD_PIECES
