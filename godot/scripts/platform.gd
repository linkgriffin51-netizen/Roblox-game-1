extends Node3D
# The sky platform: 30 x 30 with its top at height 0. Wavy channels are carved
# into the top (one smooth mesh); the channel floors are white like foam. What
# you walk on is a separate flat invisible floor, so the channels never catch you.

const SIZE := 30.0
const HALF := 15.0
const CARVE := 0.4          # how deep the channels are
const DROP := 0.7           # how far the sides reach down
const STEP := 0.25          # mesh detail
const ROWS := [-9.0, -4.5, 0.0, 4.5, 9.0]
const WAVE_HEIGHT := 1.3
const WAVE_SPEED := 0.45
const CHANNEL_TOP := 1.25   # half-width where a channel starts to dip
const CHANNEL_FLOOR := 0.3  # half-width of its flat white bottom

const TOP_BLUE := Color8(70, 170, 235)
const SIDE_BLUE := Color8(40, 125, 215)
const FOAM_WHITE := Color8(245, 252, 255)

const SOFA_PATH := "res://assets/Sofa.glb"
const SOFA_SHADER := preload("res://shaders/water_fabric.gdshader")
const SOFA_WIDTH := 9.0     # how wide the sofa is, in studs
const SOFA_MARGIN := 0.6    # gap between the sofa's back and the platform's edge



static func smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


# How far into a channel a point is: 0 = on the surface, 1 = at the bottom.
static func depth_at(x: float, z: float) -> float:
	var best := 0.0
	for k in ROWS.size():
		var phase := x * WAVE_SPEED + (k + 1) * 1.1
		var slope := WAVE_HEIGHT * WAVE_SPEED * cos(phase)
		var d := absf(z - (ROWS[k] + WAVE_HEIGHT * sin(phase))) / sqrt(1.0 + slope * slope)
		best = maxf(best, smooth((CHANNEL_TOP - d) / (CHANNEL_TOP - CHANNEL_FLOOR)))
	return best


func _ready() -> void:
	_build_collision()
	_build_base()
	_build_surface()
	_build_sofa()


# The flat floor you walk on (invisible).
func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, 1.0, SIZE)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	add_child(body)


# A solid block under the carved surface so there are never gaps.
func _build_base() -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "Base"
	var box := BoxMesh.new()
	box.size = Vector3(SIZE, 1.5, SIZE)
	mesh.mesh = box
	mesh.position = Vector3(0, -0.62 - 0.75, 0)
	var material := StandardMaterial3D.new()
	material.albedo_color = SIDE_BLUE
	material.roughness = 1.0
	material.metallic_specular = 0.0
	mesh.material_override = material
	add_child(mesh)


func _build_surface() -> void:
	var n := int(round(SIZE / STEP))
	var stride := n + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	for j in stride:
		for i in stride:
			var x := -HALF + i * SIZE / n
			var z := -HALF + j * SIZE / n
			var d := depth_at(x, z)
			vertices.append(Vector3(x, -CARVE * d, z))
			# Slope of the surface, so light shades the grooves correctly.
			var e := 0.05
			var hx := (depth_at(x + e, z) - depth_at(x - e, z)) / (2.0 * e) * -CARVE
			var hz := (depth_at(x, z + e) - depth_at(x, z - e)) / (2.0 * e) * -CARVE
			normals.append(Vector3(-hx, 1.0, -hz).normalized())
			colors.append(TOP_BLUE.lerp(FOAM_WHITE, smooth(d * 1.15)).srgb_to_linear())
	for j in n:
		for i in n:
			var a := j * stride + i
			var b := a + 1
			var c := a + stride
			var d2 := a + stride + 1
			indices.append_array([a, b, c, b, d2, c])

	# Sides: a wall down from each edge of the top.
	var edges := []
	for i in n:
		edges.append([i, 0, i + 1, 0, Vector3(0, 0, -1)])
		edges.append([i + 1, n, i, n, Vector3(0, 0, 1)])
		edges.append([0, i + 1, 0, i, Vector3(-1, 0, 0)])
		edges.append([n, i, n, i + 1, Vector3(1, 0, 0)])
	for e in edges:
		var pa: Vector3 = vertices[e[1] * stride + e[0]]
		var pb: Vector3 = vertices[e[3] * stride + e[2]]
		var base := vertices.size()
		vertices.append_array([pa, pb, Vector3(pa.x, -DROP, pa.z), Vector3(pb.x, -DROP, pb.z)])
		for q in 4:
			normals.append(e[4])
			colors.append(SIDE_BLUE.srgb_to_linear())
		# Both windings, so the wall shows from either side.
		indices.append_array([base, base + 1, base + 3, base, base + 3, base + 2])
		indices.append_array([base, base + 3, base + 1, base, base + 2, base + 3])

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
	material.vertex_color_is_srgb = false  # the colours above are already converted to linear
	# Matte, so it keeps its blue from every angle (shiny glare washed it out to teal and white).
	material.roughness = 1.0
	material.metallic_specular = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)

	var instance := MeshInstance3D.new()
	instance.name = "CarvedFloor"
	instance.mesh = mesh
	add_child(instance)


# The water sofa (its water look is a shader: the model has no image), against the far (+Z) edge, facing the middle.
func _build_sofa() -> void:
	if not ResourceLoader.exists(SOFA_PATH):
		push_warning("Sofa model not imported yet (%s)." % SOFA_PATH)
		return
	var scene := load(SOFA_PATH) as PackedScene
	if scene == null:
		return
	var sofa := scene.instantiate() as Node3D
	sofa.name = "Sofa"
	add_child(sofa)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(sofa, meshes)
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for mesh in meshes:
		var box := mesh.global_transform * mesh.get_aabb()
		low = low.min(box.position)
		high = high.max(box.end)
	var width := maxf(high.x - low.x, high.z - low.z)
	var factor := SOFA_WIDTH / width

	# The model's front faces +Z, so turn it half way round to face the middle.
	sofa.scale = Vector3.ONE * factor
	sofa.rotation.y = PI
	sofa.position = Vector3(
		factor * (low.x + high.x) / 2.0,
		-factor * low.y - 0.05,
		HALF - SOFA_MARGIN + factor * low.z
	)

	var water := ShaderMaterial.new()
	water.shader = SOFA_SHADER
	for mesh in meshes:
		mesh.material_override = water

	# Solid, so you can't walk through it: a simple box around each piece.
	var body := StaticBody3D.new()
	body.name = "SofaCollision"
	add_child(body)
	for mesh in meshes:
		var box := mesh.global_transform * mesh.get_aabb()
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = box.size
		shape.shape = box_shape
		shape.position = box.get_center()
		body.add_child(shape)

func _collect_meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		into.append(node)
	for child in node.get_children():
		_collect_meshes(child, into)
