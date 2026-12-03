extends RefCounted
# The town's Frutiger Aero colours: glossy WHITE, sky BLUE and that bright Aero LIME GREEN.
# House.style() gives every part its basic material by name (White_, Aqua_, Bondi_...); these
# functions then repaint chosen parts of the truck and the town houses blue or green, so the
# three colours share the work instead of everything being white with a thin aqua trim.
# Parts are picked by their name without the trailing number ("Aqua_Swoosh3" -> "Aqua_Swoosh");
# `nth` counts the copies of a part inside one model (0, 1, 2...) so stripes can alternate.

const BLUE := Color8(20, 120, 225)
const GREEN := Color8(64, 185, 24)       # the Frutiger Aero lime green

static var _cache := {}


static func blue() -> StandardMaterial3D:
	return _glossy("blue", BLUE, 0.1)


static func green() -> StandardMaterial3D:
	return _glossy("green", GREEN, 0.08)


static func _glossy(key: String, color: Color, glow: float) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.08
	m.metallic_specular = 0.85
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.06
	m.rim_enabled = true
	m.rim = 0.2
	m.rim_tint = 0.6
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = glow
	_cache[key] = m
	return m


# See-through coloured plastic (like the Bondi_ parts, but blue or green).
static func clear(key: String) -> StandardMaterial3D:
	if _cache.has("clear_" + key):
		return _cache["clear_" + key]
	var color := GREEN if key == "green" else BLUE
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission = color * 0.7
	m.emission_energy_multiplier = 0.3
	_cache["clear_" + key] = m
	return m


static func _base(mesh_name: String) -> String:
	var s := mesh_name
	while s.length() > 0 and s[s.length() - 1] >= "0" and s[s.length() - 1] <= "9":
		s = s.substr(0, s.length() - 1)
	return s


static func _meshes(root: Node) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false)


# The delivery truck: white cab, a glossy blue cargo box, green swooshes down its sides, a green
# belt line, fin, hubs and skirt, blue wheel arches, and its bubbles alternating green and blue.
static func paint_truck(root: Node) -> void:
	var counts := {}
	for mi in _meshes(root):
		var base := _base(String(mi.name))
		var nth: int = counts.get(base, 0)
		counts[base] = nth + 1
		var m: Material = null
		match base:
			"White_Cargo":
				m = blue()
			"Aqua_Swoosh":
				m = green()
			"Aqua_Belt", "Aqua_Fin", "Aqua_HubWheel", "White_Skirt":
				m = green()
			"White_Arch":
				_make_half_arch(mi)
				m = blue()
			"Aqua_Grille", "Aqua_DoorSeam":
				m = blue()
			"Aqua_Bubble":
				m = green() if nth % 2 == 0 else blue()
			"Bondi_Bubble":
				m = clear("green" if nth % 2 == 1 else "blue")
		if m:
			mi.material_override = m


# The wheel arch in the model is a FULL ring round the axle, wider than the tyre, so its bottom
# half sank into the ground. Swap it for the top part only: an arc over the wheel from a little
# below the axle on one side to the other, with round ends. (Same sizes as build_truck.py:
# ring radius ARCH_RADIUS, tube ARCH_TUBE, in the node's XY plane round its origin = the axle.)
const ARCH_RADIUS := 1.55
const ARCH_TUBE := 0.3
const ARCH_FROM := -0.3        # radians; 0 = level with the axle at the front, PI = at the back
const ARCH_TO := PI + 0.3


static func _make_half_arch(mi: MeshInstance3D) -> void:
	if mi.has_meta("half_arch"):
		return
	mi.set_meta("half_arch", true)
	if not _cache.has("arch_mesh"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg := 32
		var ring := 12
		for i in seg:
			for k in ring:
				for corner in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
					var u := lerpf(ARCH_FROM, ARCH_TO, float(i + corner[0]) / seg)
					var v := TAU * float(k + corner[1]) / ring
					var out := Vector3(cos(u), sin(u), 0.0)
					var normal := out * cos(v) + Vector3(0, 0, 1) * sin(v)
					st.set_normal(normal)
					st.add_vertex(out * ARCH_RADIUS + normal * ARCH_TUBE)
		_cache["arch_mesh"] = st.commit()
	mi.mesh = _cache["arch_mesh"]
	for u in [ARCH_FROM, ARCH_TO]:
		var cap := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = ARCH_TUBE
		ball.height = ARCH_TUBE * 2.0
		ball.radial_segments = 12
		ball.rings = 6
		cap.mesh = ball
		cap.position = Vector3(cos(u), sin(u), 0.0) * ARCH_RADIUS
		cap.material_override = blue()
		mi.add_child(cap)


# One town house (number 1-6). White base with a coloured upper tier, pod and porch canopy, and glossy blue and green bands, doors, bench
# seats, rails and ribbons; odd and even houses swap which colour goes where, so the street
# alternates.
static func paint_house(root: Node, number: int) -> void:
	var odd := number % 2 == 1
	var main := green() if odd else blue()
	var other := blue() if odd else green()
	var counts := {}
	for mi in _meshes(root):
		var base := _base(String(mi.name))
		var nth: int = counts.get(base, 0)
		counts[base] = nth + 1
		var m: Material = null
		match base:
			"Aqua_Band":
				m = main if nth % 2 == 0 else other
			"Aqua_Door", "Aqua_BenchSeat":
				m = other
			"Aqua_DeckEdge", "Lime_PodBand":
				m = main
			"Chrome_Rail":
				m = green()
			"White_Tier":
				m = main if nth >= 1 else null   # (the bottom tier stays white)
			"White_Pod":
				m = [main, null, other][nth % 3]   # (house 2's three pods: colour, white, colour)
			"Lime_Band", "Aqua_SlabTrim":
				m = main if nth % 2 == 0 else other
			"White_WaveRoof", "White_Saucer", "Aqua_AtriumRing":
				m = main
			"White_Portal", "Aqua_Stripe", "Aqua_Foot", "Aqua_DomeRing":
				m = other
			"Bondi_SaucerWindows":
				m = clear("blue" if odd else "green")
			"White_Slab":
				m = main if nth == 1 else null      # (house 6: the middle slab)
			"Lime_TreeTop", "Lime_Garden":
				m = green()
			"White_Canopy":
				m = other
			"Bondi_Ribbon":
				m = clear("green" if nth % 2 == 0 else "blue")
		if m:
			mi.material_override = m
