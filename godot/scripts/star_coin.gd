extends RefCounted
# The star coin's look: a puffy, rounded five-point star (thick in the middle, soft
# rounded points, like a glass sweet) in glossy green glass. Made in code, no image.
#   var star := StarCoin.make()   # a MeshInstance3D, about 1.3 studs across

const SHADER := preload("res://shaders/star_glass.gdshader")

static var _mesh: ArrayMesh
static var _material: ShaderMaterial


static func mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var radius := 0.65
	var inner := 0.5          # how deep the dips between the points go
	var thickness := 0.3
	var rings := 8
	var segments := 80
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := func(theta: float) -> float:
		# Points straight up (+Y), with soft rounded tips.
		var c := 0.5 + 0.5 * cos(5.0 * (theta - PI / 2.0))
		return radius * lerpf(inner, 1.0, pow(c, 1.4))
	var point := func(u: float, theta: float, side: float) -> Vector3:
		var r: float = shape.call(theta) * u
		var z := side * thickness * sqrt(maxf(1.0 - u * u, 0.0)) * (0.75 + 0.25 * (r / radius))
		return Vector3(cos(theta) * r, sin(theta) * r, z)
	for side in [1.0, -1.0]:
		for ring in rings:
			var u0 := float(ring) / rings
			var u1 := float(ring + 1) / rings
			for k in segments:
				var t0 := TAU * k / segments
				var t1 := TAU * (k + 1) / segments
				var quad := [point.call(u0, t0, side), point.call(u1, t0, side), point.call(u1, t1, side), point.call(u0, t1, side)]
				for tri in [[0, 1, 2], [0, 2, 3]]:
					var a: Vector3 = quad[tri[0]]
					var b: Vector3 = quad[tri[1]]
					var c: Vector3 = quad[tri[2]]
					if (b - a).cross(c - a).length() < 1e-7:
						continue
					# Keep each face pointing out of its own side.
					if (b - a).cross(c - a).z * side > 0.0:
						st.add_vertex(a)
						st.add_vertex(c)
						st.add_vertex(b)
					else:
						st.add_vertex(a)
						st.add_vertex(b)
						st.add_vertex(c)
	st.index()
	st.generate_normals()
	_mesh = st.commit()
	return _mesh


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


static func make() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh()
	node.material_override = material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
