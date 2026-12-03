extends RefCounted
# Fewer draw calls with the very same picture: the still, solid (not see-through) pieces of a
# model that share one material are joined into ONE mesh. A house made of 46 pieces with 4
# materials is then drawn in a handful of calls instead of 46 (and the same again in every
# shadow pass), which is what costs the most on a phone.
#
# The points, normals and UVs are the same ones, only moved into the model's own space, so it
# looks the same. The far-away low-detail versions (LODs) the importer made are carried over:
# a joined mesh never shows LESS detail than its pieces did at the same distance.
#
# Left alone: see-through pieces (their draw order matters), shader materials, hidden pieces,
# skinned / blend-shape meshes, and anything that is not plain triangles.
# Only call it on pieces that never move on their own afterwards (the whole model may move).

const MAX_LODS := 32

# (tests switch this off to compare the picture with and without)
static var enabled := true


# Joins what can be joined under `root`. Returns how many pieces were replaced.
static func merge(root: Node3D) -> int:
	if not enabled:
		return 0
	var groups := {}
	var order: Array = []
	var taken: Array[MeshInstance3D] = []
	_collect(root, root, Transform3D.IDENTITY, groups, order, taken)
	var replaced := 0
	var number := 0
	for key in order:
		var group: Dictionary = groups[key]
		if group["parts"].size() < 2:
			continue
		var instance := _build(group)
		if instance == null:
			continue
		number += 1
		instance.name = "Merged_%d" % number
		root.add_child(instance)
		for mi in group["nodes"]:
			taken.append(mi)
		replaced += group["parts"].size()
	# The pieces that were joined go away (deepest first, so a parent is empty by its turn).
	for i in range(taken.size() - 1, -1, -1):
		var mi := taken[i]
		if mi.get_child_count() == 0:
			mi.get_parent().remove_child(mi)
			mi.free()
		else:
			mi.mesh = null
	return replaced


static func _mergeable(material: Material) -> bool:
	var m := material as BaseMaterial3D
	if m == null:
		return false
	return m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.next_pass == null \
		and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not m.grow \
		and not m.uv1_triplanar and not m.uv2_triplanar and not m.use_point_size \
		and not m.proximity_fade_enabled and m.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED \
		and not m.no_depth_test and not m.fixed_size


static func _plain(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or mi.skin != null or mi.top_level or mi.transparency != 0.0:
		return false
	if mi.material_overlay != null or mi.visibility_range_end != 0.0 or mi.visibility_range_begin != 0.0:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	return mi.mesh.get_surface_count() == 1   # (one material per piece: all the models are made that way)


static func _collect(node: Node, root: Node3D, to_root: Transform3D, groups: Dictionary, order: Array, taken: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if spatial == null or not spatial.visible:
			continue   # (hidden things, and what hangs under them, stay as they are)
		var xf := to_root * spatial.transform
		var mi := spatial as MeshInstance3D
		if mi != null and _plain(mi):
			_take(mi, xf, groups, order)
		_collect(spatial, root, xf, groups, order, taken)


# Adds every surface of one piece to its group, or none of them.
static func _take(mi: MeshInstance3D, xf: Transform3D, groups: Dictionary, order: Array) -> void:
	var mesh := mi.mesh
	var parts := []
	for s in mesh.get_surface_count():
		var material := mi.get_active_material(s)
		if not _mergeable(material):
			return
		var arrays := mesh.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_INDEX] == null:
			return
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return
		if arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_BONES] != null or arrays[Mesh.ARRAY_CUSTOM0] != null:
			return
		# Pieces only join others that carry the same kinds of data.
		var has := 0
		for channel in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if arrays[channel] != null and arrays[channel].size() > 0:
				has |= 1 << channel
		var key := "%d/%d/%d/%d/%d" % [material.get_instance_id(), mi.cast_shadow, mi.layers, has, mi.gi_mode]
		parts.append([key, material, arrays, _lods(mesh, s, arrays[Mesh.ARRAY_VERTEX].size())])
	for part in parts:
		var key: String = part[0]
		if not groups.has(key):
			groups[key] = {"material": part[1], "cast_shadow": mi.cast_shadow, "layers": mi.layers,
				"gi_mode": mi.gi_mode, "parts": [], "nodes": []}
			order.append(key)
		var group: Dictionary = groups[key]
		group["parts"].append({"arrays": part[2], "lods": part[3], "xf": xf})
		if not group["nodes"].has(mi):
			group["nodes"].append(mi)


# The importer's low-detail index lists of one surface: [[edge length, indices], ...], finest first.
static func _lods(mesh: Mesh, surface: int, vertex_count: int) -> Array:
	var out := []
	if not (mesh is ArrayMesh):
		return out
	var data := RenderingServer.mesh_get_surface(mesh.get_rid(), surface)
	var lods: Array = data.get("lods", [])
	if lods.is_empty():
		return out
	var wide: bool = vertex_count > 65536
	var index_count: int = data.get("index_count", 0)
	var main: PackedByteArray = data.get("index_data", PackedByteArray())
	if index_count > 0 and main.size() > 0:
		wide = main.size() / index_count >= 4
	for lod in lods:
		var bytes: PackedByteArray = lod["index_data"]
		var indices := PackedInt32Array()
		if wide:
			indices = bytes.to_int32_array()
		else:
			indices.resize(bytes.size() / 2)
			for i in indices.size():
				indices[i] = bytes.decode_u16(i * 2)
		if indices.size() >= 3:
			out.append([float(lod["edge_length"]), indices])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out


static func _build(group: Dictionary) -> MeshInstance3D:
	var parts: Array = group["parts"]
	var first: Array = parts[0]["arrays"]
	var with_tangent: bool = first[Mesh.ARRAY_TANGENT] != null and first[Mesh.ARRAY_TANGENT].size() > 0
	var with_color: bool = first[Mesh.ARRAY_COLOR] != null and first[Mesh.ARRAY_COLOR].size() > 0
	var with_uv: bool = first[Mesh.ARRAY_TEX_UV] != null and first[Mesh.ARRAY_TEX_UV].size() > 0
	var with_uv2: bool = first[Mesh.ARRAY_TEX_UV2] != null and first[Mesh.ARRAY_TEX_UV2].size() > 0
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	# Each piece's own index lists, already shifted to its place in the joined mesh:
	# [base, [[edge, indices], ...]].
	var shifted := []
	var edges := []
	for part in parts:
		var arrays: Array = part["arrays"]
		var xf: Transform3D = part["xf"]
		var basis := xf.basis
		var normal_basis := basis.inverse().transposed()
		var mirrored := basis.determinant() < 0.0
		var size := absf(basis.determinant()) ** (1.0 / 3.0)
		var offset := vertices.size()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var turned := not basis.is_equal_approx(Basis.IDENTITY)
		vertices.append_array(xf * v)
		if not turned:
			normals.append_array(n)
		elif basis.is_equal_approx(basis.orthonormalized()):
			normals.append_array(Transform3D(normal_basis, Vector3.ZERO) * n)
		else:
			for i in n.size():
				normals.append((normal_basis * n[i]).normalized())
		if with_tangent:
			var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			if not turned:
				tangents.append_array(t)
			else:
				for i in v.size():
					var dir := (basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized()
					tangents.append(dir.x)
					tangents.append(dir.y)
					tangents.append(dir.z)
					tangents.append(-t[i * 4 + 3] if mirrored else t[i * 4 + 3])
		if with_color:
			colors.append_array(arrays[Mesh.ARRAY_COLOR])
		if with_uv:
			uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
		if with_uv2:
			uv2s.append_array(arrays[Mesh.ARRAY_TEX_UV2])
		var base := _shift(arrays[Mesh.ARRAY_INDEX], offset, mirrored)
		indices.append_array(base)
		var own := []
		for lod in part["lods"]:
			var edge: float = lod[0] * size
			own.append([edge, _shift(lod[1], offset, mirrored)])
			if not edges.has(edge):
				edges.append(edge)
		shifted.append([base, own])
	if vertices.is_empty() or indices.is_empty():
		return null

	# Low-detail versions: a few levels; at each one every piece uses the roughest of its own
	# versions that is allowed at that level (so never rougher than it was on its own).
	edges.sort()
	var levels := []
	if edges.size() <= MAX_LODS:
		levels = edges
	else:
		for k in MAX_LODS:
			var edge: float = edges[int(round(float(k) * (edges.size() - 1) / (MAX_LODS - 1)))]
			if not levels.has(edge):
				levels.append(edge)
	var lods := {}
	var smallest := indices.size()
	for level in levels:
		var list := PackedInt32Array()
		for entry in shifted:
			var pick: PackedInt32Array = entry[0]
			for lod in entry[1]:
				if lod[0] <= level:
					pick = lod[1]
			list.append_array(pick)
		if list.size() < smallest:
			smallest = list.size()
			lods[level] = list

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	if with_tangent:
		arrays[Mesh.ARRAY_TANGENT] = tangents
	if with_color:
		arrays[Mesh.ARRAY_COLOR] = colors
	if with_uv:
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if with_uv2:
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(0, group["material"])
	# The shadow passes only need the positions.
	var shadow_arrays := []
	shadow_arrays.resize(Mesh.ARRAY_MAX)
	shadow_arrays[Mesh.ARRAY_VERTEX] = vertices
	shadow_arrays[Mesh.ARRAY_INDEX] = indices
	var shadow := ArrayMesh.new()
	shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shadow_arrays, [], lods)
	mesh.shadow_mesh = shadow

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = group["cast_shadow"]
	instance.layers = group["layers"]
	instance.gi_mode = group["gi_mode"]
	return instance


static func _shift(source: PackedInt32Array, offset: int, mirrored: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(source.size())
	if mirrored:   # (a mirrored piece's triangles face the other way: turn them back)
		for i in range(0, source.size() - 2, 3):
			out[i] = source[i] + offset
			out[i + 1] = source[i + 2] + offset
			out[i + 2] = source[i + 1] + offset
	else:
		for i in source.size():
			out[i] = source[i] + offset
	return out
