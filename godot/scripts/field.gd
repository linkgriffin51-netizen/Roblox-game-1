extends Node3D
# The green field round the house: plain bright grass, with wide flat meadows and
# patches of rolling hills. It is flat near the house and rises into a ring of big hills
# at the far edge, with invisible walls beyond them so you can't wander off the world.

const SIZE := 640.0          # studs across
const STEP := 4.0            # mesh detail (studs between points)
const GROUND := -0.35        # height of the flat ground near the house
const HOUSE_FLAT := 45.0     # stays flat this far from the middle...
const HOUSE_BLEND := 110.0   # ...and reaches full hilliness here
const HILL_HEIGHT := 30.0
const RIM_START := 220.0     # the big hills round the edge begin here
const RIM_HEIGHT := 70.0

const GRASS := Color8(86, 168, 58)
const GRASS_LIGHT := Color8(132, 200, 86)
const GRASS_DARK := Color8(62, 138, 44)

var _hills := FastNoiseLite.new()
var _patches := FastNoiseLite.new()
var _tint := FastNoiseLite.new()


func _ready() -> void:
	_hills.seed = 11
	_hills.frequency = 1.0 / 140.0
	_hills.fractal_octaves = 3
	_patches.seed = 23
	_patches.frequency = 1.0 / 260.0
	_tint.seed = 5
	_tint.frequency = 1.0 / 60.0
	_build()


static func _smooth(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func height_at(x: float, z: float) -> float:
	var from_house := Vector2(x, z).length()
	var hilliness := _smooth(HOUSE_FLAT, HOUSE_BLEND, from_house)
	# Some areas are hilly, others stay flat meadows.
	var hilly_area := _smooth(0.42, 0.62, (_patches.get_noise_2d(x, z) + 1.0) * 0.5)
	var hill := pow((_hills.get_noise_2d(x, z) + 1.0) * 0.5, 1.6) * HILL_HEIGHT
	var rim := pow(_smooth(RIM_START, SIZE * 0.5, maxf(absf(x), absf(z))), 1.5) * RIM_HEIGHT
	return GROUND + hill * hilly_area * hilliness + rim


func _build() -> void:
	var n := int(SIZE / STEP)
	var stride := n + 1
	var half := SIZE / 2.0
	var heights := PackedFloat32Array()
	heights.resize(stride * stride)
	for j in stride:
		for i in stride:
			heights[j * stride + i] = height_at(-half + i * STEP, -half + j * STEP)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for j in stride:
		for i in stride:
			var x := -half + i * STEP
			var z := -half + j * STEP
			var h := heights[j * stride + i]
			vertices.append(Vector3(x, h, z))
			var hl := heights[j * stride + maxi(i - 1, 0)]
			var hr := heights[j * stride + mini(i + 1, n)]
			var hd := heights[maxi(j - 1, 0) * stride + i]
			var hu := heights[mini(j + 1, n) * stride + i]
			normals.append(Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized())
			# Lighter grass up on the hills, a soft patchy tint everywhere.
			var color := GRASS.lerp(GRASS_LIGHT, clampf((h - GROUND) / 40.0, 0.0, 1.0) * 0.7)
			color = color.lerp(GRASS_DARK, clampf(_tint.get_noise_2d(x, z) * 0.6, 0.0, 0.35))
			colors.append(color.srgb_to_linear())
	for j in n:
		for i in n:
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
	material.vertex_color_is_srgb = false  # already converted above
	material.roughness = 0.95
	material.metallic_specular = 0.1
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "Grass"
	instance.mesh = mesh
	add_child(instance)

	# Ground you can walk on: a height map (its cells are scaled up to STEP studs).
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	add_child(body)
	var shape := CollisionShape3D.new()
	var map := HeightMapShape3D.new()
	map.map_width = stride
	map.map_depth = stride
	var scaled := PackedFloat32Array()
	scaled.resize(heights.size())
	for k in heights.size():
		scaled[k] = heights[k] / STEP
	map.map_data = scaled
	shape.shape = map
	shape.scale = Vector3(STEP, STEP, STEP)
	body.add_child(shape)

	# Invisible walls just inside the edge.
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4, 400, SIZE) if side.x != 0 else Vector3(SIZE, 400, 4)
		wall.shape = box
		wall.position = side * (half - 8.0) + Vector3(0, 150, 0)
		body.add_child(wall)
