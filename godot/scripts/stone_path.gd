extends MeshInstance3D
# A winding grey stone path from the end of the house's bridge out across the meadows and up
# into the mountains at the far edge of the field. It's a ribbon laid on the grass (following
# `field.surface_at`, so it hugs the ground exactly), drawn by shaders/stone_path.gdshader as
# bubbly, rounded, glossy grey pebble-stones with dark gaps between them and a ragged edge.

const POINTS := [                 # the route (x, z), smoothed into a curve
	Vector2(0, -45.5), Vector2(0, -58), Vector2(5, -76), Vector2(17, -100), Vector2(14, -126),
	Vector2(-4, -148), Vector2(-20, -172), Vector2(-18, -200), Vector2(-2, -222),
	Vector2(16, -246), Vector2(16, -262), Vector2(11, -272),   # (ends at the hot spring's plateau)
]
const HALF_WIDTH := 2.9           # the ribbon's half-width (the stones stop a bit inside it)
const ACROSS := 13                 # vertices across the ribbon
const SPACING := 0.4              # studs between rows along the path
const LIFT := 0.14                # how far above the grass it floats (no flicker, no gaps)
const SHADER := preload("res://shaders/stone_path.gdshader")

var field: Node                   # the field (for surface_at)


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _build_mesh(route())
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("path_length", float(mesh.get_meta("length")))
	material_override = material


# The route as evenly spaced points (Catmull-Rom through POINTS). The field also uses it, to
# grade the ground under the path into a gentle, walkable climb.
static func route() -> PackedVector2Array:
	var dense := PackedVector2Array()
	for k in POINTS.size() - 1:
		var p0: Vector2 = POINTS[maxi(k - 1, 0)]
		var p1: Vector2 = POINTS[k]
		var p2: Vector2 = POINTS[k + 1]
		var p3: Vector2 = POINTS[mini(k + 2, POINTS.size() - 1)]
		for s in 40:
			var t := s / 40.0
			var t2 := t * t
			var t3 := t2 * t
			dense.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	dense.append(POINTS[POINTS.size() - 1])
	var even := PackedVector2Array([dense[0]])
	var carried := 0.0
	for k in range(1, dense.size()):
		var a := dense[k - 1]
		var b := dense[k]
		var length := a.distance_to(b)
		var d := SPACING - carried
		while d <= length:
			even.append(a.lerp(b, d / length))
			d += SPACING
		carried = length - (d - SPACING)
	return even


func _build_mesh(route: PackedVector2Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var along := 0.0
	for k in route.size():
		var here := route[k]
		var ahead := route[mini(k + 1, route.size() - 1)] - route[maxi(k - 1, 0)]
		var side := Vector2(-ahead.y, ahead.x).normalized()
		if k > 0:
			along += route[k - 1].distance_to(here)
		for c in ACROSS:
			var across := lerpf(-HALF_WIDTH, HALF_WIDTH, float(c) / (ACROSS - 1))
			var p := here + side * across
			var y: float = field.surface_at(p.x, p.y) + LIFT
			vertices.append(Vector3(p.x, y, p.y))
			var e := 0.3
			var dx: float = field.surface_at(p.x + e, p.y) - field.surface_at(p.x - e, p.y)
			var dz: float = field.surface_at(p.x, p.y + e) - field.surface_at(p.x, p.y - e)
			normals.append(Vector3(-dx, 2.0 * e, -dz).normalized())
			uvs.append(Vector2(across, along))
	for k in route.size() - 1:
		for c in ACROSS - 1:
			var a := k * ACROSS + c
			var b := a + ACROSS
			indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.set_meta("length", along)
	return result
