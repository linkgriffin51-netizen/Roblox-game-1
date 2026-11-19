extends Node3D
# The town's land: flat bright green plains, rising at the edges into a ring of big soft
# mountains (with pale minty tops), and invisible walls beyond them.

const SIZE := 640.0
const STEP := 4.0
const FLAT := 190.0          # flat this far out from the middle (square distance)...
const RIM_END := 300.0       # ...rising into the mountains by here
const MOUNTAIN_HEIGHT := 120.0

const GRASS := Color8(92, 176, 62)
const GRASS_LIGHT := Color8(140, 206, 92)
const GRASS_DARK := Color8(66, 144, 46)
const PEAK := Color8(214, 240, 236)
const SLOPE := Color8(104, 168, 132)   # mountainsides turn a soft, hazy blue-green

var _ridges := FastNoiseLite.new()
var _tint := FastNoiseLite.new()


func _ready() -> void:
	_ridges.seed = 31
	_ridges.frequency = 1.0 / 90.0
	_ridges.fractal_octaves = 3
	_ridges.fractal_type = FastNoiseLite.FRACTAL_FBM
	_tint.seed = 9
	_tint.frequency = 1.0 / 55.0
	_build()


static func _smooth(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func height_at(x: float, z: float) -> float:
	var edge := maxf(absf(x), absf(z))
	var rise := _smooth(FLAT, RIM_END, edge)
	if rise <= 0.0:
		return 0.0
	var ridge := (_ridges.get_noise_2d(x, z) + 1.0) * 0.5
	return rise * MOUNTAIN_HEIGHT * (0.45 + 0.75 * ridge) * rise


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
			var color := GRASS.lerp(GRASS_DARK, clampf(_tint.get_noise_2d(x, z) * 0.6, 0.0, 0.3))
			color = color.lerp(GRASS_LIGHT, clampf(h / 30.0, 0.0, 1.0) * 0.5)
			color = color.lerp(SLOPE, _smooth(20.0, 90.0, h) * 0.8)
			color = color.lerp(PEAK, _smooth(85.0, 125.0, h))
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
	material.vertex_color_is_srgb = false
	material.roughness = 0.95
	material.metallic_specular = 0.1
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "Plains"
	instance.mesh = mesh
	add_child(instance)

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
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4, 500, SIZE) if side.x != 0 else Vector3(SIZE, 500, 4)
		wall.shape = box
		wall.position = side * (half - 8.0) + Vector3(0, 200, 0)
		body.add_child(wall)
