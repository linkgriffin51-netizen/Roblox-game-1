extends Node3D
# The tennis racket's look (no logic). Frutiger Aero: a glossy aqua frame, a lime-green
# grip with a little glass bead on the end, a faintly tinted glass net with white strings.
# Built in his model units (the player model is scaled 0.8) with its origin at the middle of
# the grip, which is where his hand holds it:
#   +Y = up the handle toward the head, the net faces +Z (the swing direction).
# The handle runs THROUGH his round hand (the hand is about 0.78 across) and the bead sticks
# out the other side.

const HEAD_CENTER := Vector3(0, 2.85, 0)
const HEAD_HALF := Vector2(1.05, 1.35)   # half width and half height of the oval frame
const FRAME_TUBE := 0.085
const GRIP_BOTTOM := -1.15               # the handle sticks out below the hand
const GRIP_TOP := 0.95
const STRINGS_ACROSS := 9
const STRINGS_UP := 11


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
	var lime := StandardMaterial3D.new()
	lime.albedo_color = Color(0.45, 0.95, 0.25)
	lime.roughness = 0.14
	lime.emission_enabled = true
	lime.emission = Color(0.15, 0.55, 0.05)
	lime.emission_energy_multiplier = 0.5
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(1, 1, 1)
	white.roughness = 0.2
	white.emission_enabled = true
	white.emission = Color(0.7, 0.9, 1.0)
	white.emission_energy_multiplier = 0.4
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.7, 0.95, 1.0, 0.16)
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var string_material := StandardMaterial3D.new()
	string_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	string_material.albedo_color = Color(0.95, 1.0, 1.0, 0.9)
	string_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	string_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	# The oval frame.
	var ring := PackedVector3Array()
	for i in 49:
		var a := float(i) / 48.0 * TAU
		ring.append(HEAD_CENTER + Vector3(sin(a) * HEAD_HALF.x, -cos(a) * HEAD_HALF.y, 0.0))
	_add(_tube(ring, FRAME_TUBE, 8), aqua)

	# The throat: two arms from the bottom of the frame down into the grip.
	for side in [-1.0, 1.0]:
		var angle := deg_to_rad(36.0)
		var start := HEAD_CENTER + Vector3(side * sin(angle) * HEAD_HALF.x, -cos(angle) * HEAD_HALF.y, 0.0)
		var arm := PackedVector3Array()
		for i in 9:
			var k := float(i) / 8.0
			var p := start.lerp(Vector3(side * 0.12, GRIP_TOP, 0.0), k)
			p.x += side * sin(k * PI) * 0.1   # a slight curve
			arm.append(p)
		_add(_tube(arm, FRAME_TUBE * 0.9, 8), aqua)
	# A little bridge across the bottom of the frame.
	var bridge := PackedVector3Array()
	for i in 13:
		var k := float(i) / 12.0
		var x := lerpf(-0.62, 0.62, k)
		bridge.append(Vector3(x, HEAD_CENTER.y - HEAD_HALF.y + 0.28 + (1.0 - cos(k * PI * 2.0 - PI)) * 0.0 - 0.0, 0.0))
	_add(_tube(bridge, FRAME_TUBE * 0.7, 6), aqua)

	# The grip (through the hand), its white bands, and the bead on the end.
	var grip := CylinderMesh.new()
	grip.top_radius = 0.17
	grip.bottom_radius = 0.19
	grip.height = GRIP_TOP - GRIP_BOTTOM
	grip.radial_segments = 14
	_add(grip, lime, Vector3(0, (GRIP_TOP + GRIP_BOTTOM) / 2.0, 0))
	for y in [-0.75, -0.35, 0.05, 0.45]:
		var band := CylinderMesh.new()
		band.top_radius = 0.2
		band.bottom_radius = 0.2
		band.height = 0.06
		band.radial_segments = 14
		_add(band, white, Vector3(0, y, 0))
	var bead := SphereMesh.new()
	bead.radius = 0.24
	bead.height = 0.48
	_add(bead, glass_bead(), Vector3(0, GRIP_BOTTOM - 0.06, 0))

	# The net: a faint glass tint inside the frame, and white strings.
	var tint := CylinderMesh.new()
	tint.top_radius = 1.0
	tint.bottom_radius = 1.0
	tint.height = 0.012
	tint.radial_segments = 40
	var tint_node := _add(tint, glass, HEAD_CENTER)
	tint_node.rotation_degrees = Vector3(90, 0, 0)
	tint_node.scale = Vector3(HEAD_HALF.x - FRAME_TUBE, 1.0, HEAD_HALF.y - FRAME_TUBE)
	_add(_strings(), string_material)


func glass_bead() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.7, 1.0, 0.8, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.emission_enabled = true
	m.emission = Color(0.3, 0.9, 0.6)
	m.emission_energy_multiplier = 0.8
	return m


func _add(mesh: Mesh, material: Material, position: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


# A smooth tube along a path (a round "pipe"), as one mesh.
static func _tube(points: PackedVector3Array, radius: float, sides: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var count := points.size()
	for i in count:
		var tangent: Vector3
		if i == 0:
			tangent = points[1] - points[0]
		elif i == count - 1:
			tangent = points[i] - points[i - 1]
		else:
			tangent = points[i + 1] - points[i - 1]
		tangent = tangent.normalized()
		var side := tangent.cross(Vector3.BACK)
		if side.length() < 0.01:
			side = tangent.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(tangent).normalized()
		for j in sides:
			var a := float(j) / float(sides) * TAU
			var n := side * cos(a) + up * sin(a)
			vertices.append(points[i] + n * radius)
			normals.append(n)
	for i in count - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			var c := (i + 1) * sides + j
			var d := (i + 1) * sides + (j + 1) % sides
			indices.append_array([a, c, b, b, c, d])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# All the net's strings as thin flat ribbons, in one mesh.
func _strings() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var half := HEAD_HALF - Vector2(FRAME_TUBE, FRAME_TUBE)
	var width := 0.022
	# Strings running up the racket (their length follows the oval).
	for i in STRINGS_ACROSS:
		var k := (float(i) + 1.0) / (STRINGS_ACROSS + 1.0) * 2.0 - 1.0
		var x := k * half.x
		var h := half.y * sqrt(maxf(1.0 - k * k, 0.0))
		_ribbon(vertices, indices, Vector3(x, HEAD_CENTER.y - h, 0.0), Vector3(x, HEAD_CENTER.y + h, 0.0), Vector3(width, 0, 0))
	# Strings running across.
	for i in STRINGS_UP:
		var k := (float(i) + 1.0) / (STRINGS_UP + 1.0) * 2.0 - 1.0
		var y := k * half.y
		var w := half.x * sqrt(maxf(1.0 - k * k, 0.0))
		_ribbon(vertices, indices, Vector3(-w, HEAD_CENTER.y + y, 0.0), Vector3(w, HEAD_CENTER.y + y, 0.0), Vector3(0, width, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _ribbon(vertices: PackedVector3Array, indices: PackedInt32Array, a: Vector3, b: Vector3, across: Vector3) -> void:
	var base := vertices.size()
	vertices.append_array([a - across, a + across, b - across, b + across])
	indices.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])
