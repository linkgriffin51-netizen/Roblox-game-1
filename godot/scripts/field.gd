extends Node3D
# The green field round the house: plain bright grass, with wide flat meadows and
# patches of rolling hills. It is flat near the house and rises into a ring of big hills
# at the far edge, with invisible walls beyond them so you can't wander off the world.

const SIZE := 640.0          # studs across
const STEP := 4.0            # mesh detail (studs between points)
const GROUND := -0.35        # height of the flat ground near the house
const HOUSE_FLAT := 76.0     # stays flat this far from the middle...
const HOUSE_BLEND := 130.0   # ...and reaches full hilliness here
const HILL_HEIGHT := 30.0
const RIM_START := 220.0     # the big hills round the edge begin here
const RIM_HEIGHT := 70.0

const MoatShape := preload("res://scripts/moat_shape.gd")
const StonePath := preload("res://scripts/stone_path.gd")
const SpringShape := preload("res://scripts/hot_spring_shape.gd")
const HotSpring := preload("res://scripts/hot_spring.gd")
const INNER_HALF := 52.0     # round the house the ground is finer (1 stud), with the moat dug in
const INNER_STEP := 1.0
const BED_COLOR := Color8(176, 214, 196)  # pale sandy aqua under the water

const GRASS := Color8(86, 168, 58)
const GRASS_LIGHT := Color8(132, 200, 86)
const GRASS_DARK := Color8(62, 138, 44)

# Path grading: the route sampled every PATH_SAMPLE studs, the graded height at each sample,
# and buckets of samples for a quick "nearest point of the path" lookup.
const PATH_GRADE := 0.36       # steepest climb along the path (rise per stud: about 20 degrees)
const PATH_SMOOTH := 14.0      # the natural ground along the path is averaged over this many studs first
const PATH_SAMPLE := 2.0
const PATH_FLAT_OUT := 6.5     # the graded ground is exact out to here from the path's middle...
const PATH_BLEND_OUT := 14.0   # ...and blends back into the hills by here
const BUCKET := 8.0
var _path_points := PackedVector2Array()
var _path_heights := PackedFloat32Array()
var _path_buckets := {}
var _outer_heights := PackedFloat32Array()
var _inner_heights := PackedFloat32Array()
var _grade_min := Vector2.ZERO
var _grade_max := Vector2.ZERO
var spring: Node3D                 # the hot spring (moat.gd asks it how deep the player is)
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
	SpringShape.plateau_y = _raw_height(SpringShape.CENTER.x, SpringShape.CENTER.y)
	_plan_path_grade()
	_build()


static func _smooth(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func height_at(x: float, z: float) -> float:
	var h := _natural_height(x, z)
	# The stone path is graded: the ground under it (and a little either side) is cut and
	# filled to a smooth climb no steeper than PATH_GRADE, so you can always walk up it.
	if x > _grade_min.x and x < _grade_max.x and z > _grade_min.y and z < _grade_max.y:
		var near := _path_nearest(x, z)
		if near.x < PATH_BLEND_OUT:
			var keep := _smooth(PATH_FLAT_OUT, PATH_BLEND_OUT, near.x)
			# (but not under the hot spring's pool, where the field's ground is dropped away)
			keep = maxf(keep, 1.0 - _smooth(SpringShape.DROP_R - 0.5, SpringShape.DROP_R + 0.5, SpringShape.distance(x, z)))
			h = lerpf(near.y, h, keep)
	return h


# The hills plus the hot spring's plateau (before the path is graded into them).
func _natural_height(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	# The hot spring's plateau, flattened into the mountainside where the stone path ends
	# (and under the pool itself the coarse ground drops away: the spring lays its own).
	var r := SpringShape.distance(x, z)
	if r < SpringShape.BLEND_R:
		h = lerpf(SpringShape.plateau_y, h, _smooth(SpringShape.FLAT_R, SpringShape.BLEND_R, r))
		if r < SpringShape.DROP_R:
			h -= SpringShape.DROP
	return h


func _raw_height(x: float, z: float) -> float:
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
	_outer_heights = heights
	# For shading, the ground under the hot spring's pool counts as not dropped (so the grass
	# round the plateau isn't shaded as if it sloped down into a hole).
	var shade := heights.duplicate()
	for k in shade.size():
		if SpringShape.distance(-half + (k % stride) * STEP, -half + (k / stride) * STEP) < SpringShape.DROP_R:
			shade[k] += SpringShape.DROP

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
			var hl := shade[j * stride + maxi(i - 1, 0)]
			var hr := shade[j * stride + mini(i + 1, n)]
			var hd := shade[maxi(j - 1, 0) * stride + i]
			var hu := shade[mini(j + 1, n) * stride + i]
			normals.append(Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized())
			colors.append(grass_color(x, z, h).srgb_to_linear())
	for j in n:
		for i in n:
			var x0 := -half + i * STEP
			var z0 := -half + j * STEP
			if x0 >= -INNER_HALF and x0 + STEP <= INNER_HALF and z0 >= -INNER_HALF and z0 + STEP <= INNER_HALF:
				continue  # the finer ground round the house covers this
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
		var gx := -half + (k % stride) * STEP
		var gz := -half + (k / stride) * STEP
		var deep := absf(gx) < INNER_HALF and absf(gz) < INNER_HALF
		# Inside the finer area the height map drops well below the moat, so the finer
		# ground's own collision (below) is what you walk on.
		scaled[k] = (-30.0 if deep else heights[k]) / STEP
	map.map_data = scaled
	shape.shape = map
	shape.scale = Vector3(STEP, STEP, STEP)
	body.add_child(shape)

	_build_inner(body)

	# The winding stone path from the bridge out into the mountains (it follows surface_at).
	var path := StonePath.new()
	path.name = "StonePath"
	path.field = self
	add_child(path)

	# The hot spring on its plateau at the end of the path.
	spring = HotSpring.new()
	spring.name = "HotSpring"
	spring.field = self
	add_child(spring)

	# Invisible walls just inside the edge.
	for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4, 400, SIZE) if side.x != 0 else Vector3(SIZE, 400, 4)
		wall.shape = box
		wall.position = side * (half - 8.0) + Vector3(0, 150, 0)
		body.add_child(wall)


# The ground round the house, at 1 stud detail, with the moat dug into it.
func _build_inner(body: StaticBody3D) -> void:
	var n := int(INNER_HALF * 2.0 / INNER_STEP)
	var stride := n + 1
	_inner_heights.resize(stride * stride)
	for j in stride:
		for i in stride:
			_inner_heights[j * stride + i] = _inner_height(-INNER_HALF + i * INNER_STEP, -INNER_HALF + j * INNER_STEP)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var e := 0.25
	for j in stride:
		for i in stride:
			var x := -INNER_HALF + i * INNER_STEP
			var z := -INNER_HALF + j * INNER_STEP
			var h := _inner_height(x, z)
			vertices.append(Vector3(x, h, z))
			var dx := _inner_height(x + e, z) - _inner_height(x - e, z)
			var dz := _inner_height(x, z + e) - _inner_height(x, z - e)
			normals.append(Vector3(-dx, 2.0 * e, -dz).normalized())
			var color := GRASS.lerp(GRASS_DARK, clampf(_tint.get_noise_2d(x, z) * 0.6, 0.0, 0.35))
			# Under the water the ground turns pale and sandy.
			var under := clampf((MoatShape.WATER_Y + 0.2 - h) / 0.8, 0.0, 1.0)
			color = color.lerp(BED_COLOR, under)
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
	instance.name = "GrassNearHouse"
	instance.mesh = mesh
	add_child(instance)

	var faces := PackedVector3Array()
	for k in indices:
		faces.append(vertices[k])
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)


func _inner_height(x: float, z: float) -> float:
	# Under the house the ground drops away out of sight (the house has its own floor, and
	# the platform's carved channels must not show grass through them).
	if pow(pow(absf(x), 6.0) + pow(absf(z), 6.0), 1.0 / 6.0) < 18.3:
		return -3.0
	return minf(height_at(x, z), MoatShape.ground_at(x, z))


# The height of the ground exactly as it is DRAWN (the grass meshes are flat triangles between
# grid points, so this can be a little off height_at between them). Things laid on the grass,
# like the stone path, use it so they never sink into it or float above it.
func surface_at(x: float, z: float) -> float:
	if SpringShape.distance(x, z) < SpringShape.PATCH_R:
		return SpringShape.ground_at(x, z) + HotSpring.PATCH_LIFT
	if absf(x) < INNER_HALF and absf(z) < INNER_HALF:
		return _on_grid(x, z, INNER_STEP, -INNER_HALF, true)
	return _on_grid(x, z, STEP, -SIZE / 2.0, false)


# Height inside one grid cell, split into two triangles the same way the meshes are
# ((i+1, j) - (i, j+1) is the diagonal).
func _on_grid(x: float, z: float, step: float, origin: float, inner: bool) -> float:
	var gx := (x - origin) / step
	var gz := (z - origin) / step
	var i := floorf(gx)
	var j := floorf(gz)
	var u := gx - i
	var v := gz - j
	var x0 := origin + i * step
	var z0 := origin + j * step
	var h00 := _grid_height(x0, z0, inner)
	var h10 := _grid_height(x0 + step, z0, inner)
	var h01 := _grid_height(x0, z0 + step, inner)
	if u + v <= 1.0:
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	var h11 := _grid_height(x0 + step, z0 + step, inner)
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)


func _grid_height(x: float, z: float, inner: bool) -> float:
	# (the grid points' heights are kept from building the meshes: much quicker)
	var step := INNER_STEP if inner else STEP
	var origin := -INNER_HALF if inner else -SIZE / 2.0
	var cache := _inner_heights if inner else _outer_heights
	var stride := int(round((INNER_HALF * 2.0 if inner else SIZE) / step)) + 1
	var i := int(round((x - origin) / step))
	var j := int(round((z - origin) / step))
	if i >= 0 and j >= 0 and i < stride and j < stride and cache.size() == stride * stride:
		return cache[j * stride + i]
	return _inner_height(x, z) if inner else height_at(x, z)


# Lighter grass up on the hills, a soft patchy tint everywhere (sRGB).
func grass_color(x: float, z: float, h: float) -> Color:
	var color := GRASS.lerp(GRASS_LIGHT, clampf((h - GROUND) / 40.0, 0.0, 1.0) * 0.7)
	return color.lerp(GRASS_DARK, clampf(_tint.get_noise_2d(x, z) * 0.6, 0.0, 0.35))


func _plan_path_grade() -> void:
	var dense := StonePath.route()
	var step := maxi(int(PATH_SAMPLE / StonePath.SPACING), 1)
	for k in range(0, dense.size(), step):
		_path_points.append(dense[k])
	if (dense.size() - 1) % step != 0:
		_path_points.append(dense[dense.size() - 1])
	var n := _path_points.size()
	# Natural height along the path, averaged so small bumps don't matter.
	var natural := PackedFloat32Array()
	for p in _path_points:
		natural.append(_natural_height(p.x, p.y))
	var reach := int(PATH_SMOOTH / PATH_SAMPLE / 2.0)
	var smoothed := PackedFloat32Array()
	for i in n:
		var total := 0.0
		var count := 0
		for j in range(maxi(i - reach, 0), mini(i + reach + 1, n)):
			total += natural[j]
			count += 1
		smoothed.append(total / count)
	# Limit the steepness: the highest profile under it and the lowest one over it that both
	# climb no faster than PATH_GRADE, averaged (cuts through the bumps, fills the dips).
	var along := PackedFloat32Array([0.0])
	for i in range(1, n):
		along.append(along[i - 1] + _path_points[i - 1].distance_to(_path_points[i]))
	for i in n:
		var low := -INF
		var high := INF
		for j in n:
			var slack := PATH_GRADE * absf(along[i] - along[j])
			low = maxf(low, smoothed[j] - slack)
			high = minf(high, smoothed[j] + slack)
		_path_heights.append((low + high) * 0.5)
	# Pin both ends (the bridge end stays as it is; on the plateau it's exactly the plateau's
	# height), then walk back and forth so no step between samples is steeper than the grade.
	for i in n:
		var p := _path_points[i]
		if SpringShape.distance(p.x, p.y) < SpringShape.FLAT_R:
			_path_heights[i] = SpringShape.plateau_y
		elif absf(p.x) < INNER_HALF and absf(p.y) < INNER_HALF:
			_path_heights[i] = natural[i]
	for i in range(n - 2, -1, -1):
		var slack := PATH_GRADE * (along[i + 1] - along[i])
		_path_heights[i] = clampf(_path_heights[i], _path_heights[i + 1] - slack, _path_heights[i + 1] + slack)
	for i in range(1, n):
		var slack := PATH_GRADE * (along[i] - along[i - 1])
		_path_heights[i] = clampf(_path_heights[i], _path_heights[i - 1] - slack, _path_heights[i - 1] + slack)
	# Buckets for the lookup, and the area the grading can touch.
	_grade_min = Vector2(INF, INF)
	_grade_max = Vector2(-INF, -INF)
	for i in n:
		var p := _path_points[i]
		_grade_min = _grade_min.min(p - Vector2.ONE * PATH_BLEND_OUT)
		_grade_max = _grade_max.max(p + Vector2.ONE * PATH_BLEND_OUT)
		var key := Vector2i(floori(p.x / BUCKET), floori(p.y / BUCKET))
		if not _path_buckets.has(key):
			_path_buckets[key] = []
		_path_buckets[key].append(i)


# (distance from (x, z) to the path's middle line, graded height there)
func _path_nearest(x: float, z: float) -> Vector2:
	var here := Vector2(x, z)
	var key := Vector2i(floori(x / BUCKET), floori(z / BUCKET))
	var span := int(ceilf(PATH_BLEND_OUT / BUCKET))
	var best := INF
	var best_h := 0.0
	for bx in range(key.x - span, key.x + span + 1):
		for bz in range(key.y - span, key.y + span + 1):
			var list = _path_buckets.get(Vector2i(bx, bz))
			if list == null:
				continue
			for i in list:
				# the segment from this sample to the next one
				var j := mini(i + 1, _path_points.size() - 1)
				var a := _path_points[i]
				var b := _path_points[j]
				var ab := b - a
				var t := 0.0
				if ab.length_squared() > 0.0001:
					t = clampf((here - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var d := here.distance_to(a + ab * t)
				if d < best:
					best = d
					best_h = lerpf(_path_heights[i], _path_heights[j], t)
	return Vector2(best, best_h)
