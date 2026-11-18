extends Control
# The inventory as a glass orb, drawn in real 3D. Item slots sit on its surface;
# drag to spin it any way you like (it keeps drifting after you let go). Slots
# near the middle rise off the glass into little glass bubbles, and the nearer
# the middle, the higher they rise. Click a slot to pick its item.

signal tapped(index: int)

const SLOT_COUNT := 24
const RADIUS := 1.0
const CAMERA_DISTANCE := 6.0
const CAMERA_FOV := 30.0
const SLOT_RADIUS := 0.22
const LIFT_START := 0.68  # slots rise once they're this far round to the front
const LIFT_SCALE := 0.2   # a fully lifted slot is this much bigger
const MODEL_PATH := "res://assets/InventoryOrb.glb"

const FRONT_SHADER := preload("res://shaders/orb_glass_front.gdshader")
const BACK_SHADER := preload("res://shaders/orb_glass_back.gdshader")

# How each part of the model looks, by the start of its name.
const LOOKS := [
	["Pearlescent_Liquid_Glass", "shell"],
	["Translucent_Aqua_Core", "core"],
	["Bubble_Glass", "bubbles"],
	["Clownfish_Body", Color8(255, 100, 10)],
	["Clownfish_Stripes", Color8(250, 250, 250)],
	["Clownfish_FinEdges", Color8(18, 18, 22)],
	["Clownfish_Edges", Color8(18, 18, 22)],
	["Clownfish_Fins", Color8(255, 120, 20)],
	["Clownfish_EyeWhites", Color8(245, 245, 245)],
	["Clownfish_Pupils", Color8(10, 10, 12)],
]

var _rot := Basis.from_euler(Vector3(0.35, -0.4, 0.0))
var _spin := Vector2.ZERO  # radians per second: x tips up/down, y turns left/right
var _idle_for := 0.0
var _scale := 1.0
var _open := false

var _points: Array[Vector3] = []
var _slots: Array = []
var _infos: Array = []
var _pivot: Node3D
var _camera: Camera3D
var _scale_tween: Tween
var _container: SubViewportContainer

var _dragging := false
var _moved := 0.0
var _last_move_at := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_points = _fibonacci_points(SLOT_COUNT)

	# A square window onto the 3D orb, kept as tall as the screen and centred.
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.size = Vector2(720, 720)
	add_child(_container)
	var viewport := SubViewport.new()
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.size = Vector2i(720, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(viewport)

	_add_world(viewport)
	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	_build_contents()
	_build_slots()
	_apply_rotation()
	print("[Orb] built with %d slots" % _slots.size())


# Evenly spread points over a sphere (a "Fibonacci sphere").
static func _fibonacci_points(count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var golden := PI * (3.0 - sqrt(5.0))
	for i in count:
		var y := 1.0 - (i + 0.5) / count * 2.0
		var ring := sqrt(1.0 - y * y)
		var theta := golden * i
		points.append(Vector3(cos(theta) * ring, y, sin(theta) * ring))
	return points


static func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _add_world(viewport: SubViewport) -> void:
	_camera = Camera3D.new()
	_camera.fov = CAMERA_FOV
	_camera.position = Vector3(0, 0, CAMERA_DISTANCE)
	viewport.add_child(_camera)

	# Soft, bright, bluish light from every side.
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.78, 0.88, 1.0)
	environment.ambient_light_energy = 0.9
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	# Key light from the top left, and a cool light from behind for a bright rim.
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, -35, 0)
	key.light_energy = 1.3
	viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(20, 160, 0)
	rim.light_color = Color(0.7, 0.88, 1.0)
	rim.light_energy = 0.9
	viewport.add_child(rim)


func _glass(back: bool, tint: Color, base_alpha: float, edge_alpha: float, power: float, iridescence: float, glow: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BACK_SHADER if back else FRONT_SHADER
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("base_alpha", base_alpha)
	material.set_shader_parameter("edge_alpha", edge_alpha)
	material.set_shader_parameter("fresnel_power", power)
	material.set_shader_parameter("iridescence", iridescence)
	material.set_shader_parameter("glow", glow)
	material.render_priority = -1 if back else 1
	return material


func _shell_materials() -> Array:
	var tint := Color8(176, 222, 255)
	return [
		_glass(true, tint, 0.08, 0.55, 2.2, 0.3, 0.4),
		_glass(false, tint, 0.12, 0.85, 2.6, 0.45, 0.7),
	]


func _core_material() -> ShaderMaterial:
	var material := _glass(false, Color8(58, 150, 240), 0.1, 0.55, 2.0, 0.25, 0.5)
	material.render_priority = 0
	return material


func _bubble_material() -> ShaderMaterial:
	var material := _glass(false, Color8(205, 238, 255), 0.12, 0.85, 2.0, 0.5, 0.7)
	material.render_priority = 0
	return material


func _fish_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.45
	return material


# The model from Studio (the shell, aqua core, bubbles and clownfish), re-skinned
# with real glass. Falls back to a plain glass ball if the file isn't imported yet.
func _build_contents() -> void:
	var model: Node3D = null
	if ResourceLoader.exists(MODEL_PATH):
		var scene := load(MODEL_PATH)
		if scene is PackedScene:
			model = scene.instantiate()
	if model == null:
		push_warning("Inventory orb model not imported yet (%s); using a plain glass ball." % MODEL_PATH)
		_build_fallback()
		return
	_pivot.add_child(model)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	for mesh in meshes:
		for look in LOOKS:
			if mesh.name.begins_with(look[0]):
				_apply_look(mesh, look[1])
				break

	# Fit the model to the orb's size, centred.
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for mesh in meshes:
		var box := mesh.global_transform * mesh.get_aabb()
		low = low.min(box.position)
		high = high.max(box.end)
	var extent := high - low
	var fit := RADIUS / maxf(maxf(extent.x, extent.y), extent.z) * 2.0
	model.scale = Vector3.ONE * fit
	model.position = -(low + high) / 2.0 * fit


func _collect_meshes(node: Node, into: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		into.append(node)
	for child in node.get_children():
		_collect_meshes(child, into)


func _apply_look(mesh: MeshInstance3D, look: Variant) -> void:
	if look is Color:
		mesh.material_override = _fish_material(look)
	elif look == "shell":
		var materials := _shell_materials()
		mesh.material_override = materials[1]
		# A second copy draws the inside of the glass behind everything else.
		var back := MeshInstance3D.new()
		back.mesh = mesh.mesh
		back.transform = mesh.transform
		back.material_override = materials[0]
		mesh.get_parent().add_child(back)
	elif look == "core":
		mesh.material_override = _core_material()
	elif look == "bubbles":
		mesh.material_override = _bubble_material()


func _build_fallback() -> void:
	var shell := SphereMesh.new()
	shell.radius = RADIUS
	shell.height = RADIUS * 2.0
	var materials := _shell_materials()
	for pass_index in 2:
		var mesh := MeshInstance3D.new()
		mesh.mesh = shell
		mesh.material_override = materials[pass_index]
		_pivot.add_child(mesh)
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = RADIUS * 0.55
	core_mesh.height = RADIUS * 1.1
	core.mesh = core_mesh
	core.material_override = _core_material()
	_pivot.add_child(core)
	var fish := MeshInstance3D.new()
	var fish_mesh := SphereMesh.new()
	fish_mesh.radius = 0.2
	fish_mesh.height = 0.4
	fish.mesh = fish_mesh
	fish.scale = Vector3(1.6, 1.0, 0.6)
	fish.material_override = _fish_material(Color8(255, 100, 10))
	_pivot.add_child(fish)


# The slots on the orb: a flat disc on the glass that rises into a glass bubble.
func _build_slots() -> void:
	var plate_mesh := SphereMesh.new()
	plate_mesh.radius = SLOT_RADIUS
	plate_mesh.height = SLOT_RADIUS * 2.0
	plate_mesh.radial_segments = 24
	plate_mesh.rings = 12
	var plate_material := StandardMaterial3D.new()
	plate_material.albedo_color = Color(0.92, 0.97, 1.0, 0.65)
	plate_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plate_material.roughness = 0.15
	plate_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	for i in SLOT_COUNT:
		var normal := _points[i]
		var x := Vector3.UP.cross(normal)
		if x.length() < 0.01:
			x = Vector3.RIGHT.cross(normal)
		x = x.normalized()
		var y := normal.cross(x)
		var base := Basis(x, y, normal)

		var node := Node3D.new()
		node.position = normal * RADIUS
		_pivot.add_child(node)

		var plate := MeshInstance3D.new()
		plate.mesh = plate_mesh
		plate.scale = Vector3(1, 1, 0.1)
		plate.material_override = plate_material
		node.add_child(plate)

		var bubble_mesh := SphereMesh.new()
		bubble_mesh.radius = SLOT_RADIUS * 0.92
		bubble_mesh.height = SLOT_RADIUS * 1.84
		bubble_mesh.radial_segments = 32
		bubble_mesh.rings = 16
		var bubble := MeshInstance3D.new()
		bubble.mesh = bubble_mesh
		var bubble_material := _glass(false, Color8(150, 222, 255), 0.12, 0.9, 1.8, 0.5, 0.8)
		bubble.material_override = bubble_material
		node.add_child(bubble)

		# The item inside the bubble (a glowing gem until the real models arrive).
		var icon_mesh := SphereMesh.new()
		icon_mesh.radius = SLOT_RADIUS * 0.45
		icon_mesh.height = SLOT_RADIUS * 0.9
		var icon := MeshInstance3D.new()
		icon.mesh = icon_mesh
		var icon_material := StandardMaterial3D.new()
		icon_material.roughness = 0.2
		icon_material.emission_enabled = true
		icon.material_override = icon_material
		icon.visible = false
		node.add_child(icon)

		var label := Label3D.new()
		label.pixel_size = 0.004
		label.font_size = 40
		label.outline_size = 10
		label.outline_modulate = Color(0.04, 0.2, 0.43, 0.8)
		label.modulate = Color.WHITE
		label.no_depth_test = false
		label.position = Vector3(0, -SLOT_RADIUS * 1.15, 0.05)
		label.visible = false
		node.add_child(label)

		_slots.append({
			"node": node, "base": base, "plate": plate, "bubble": bubble, "bubble_material": bubble_material,
			"icon": icon, "icon_material": icon_material, "label": label,
		})
	_infos.resize(SLOT_COUNT)
	for i in SLOT_COUNT:
		_infos[i] = {}


# Show these items in the slots, in order. Each is a dictionary (empty = no item).
func set_items(infos: Array) -> void:
	for i in SLOT_COUNT:
		var info: Dictionary = infos[i] if i < infos.size() else {}
		_infos[i] = info
		var slot: Dictionary = _slots[i]
		var has_item := not info.is_empty()
		(slot["icon"] as MeshInstance3D).visible = has_item
		(slot["label"] as Label3D).visible = has_item
		if has_item:
			(slot["label"] as Label3D).text = info["name"]
			var icon_material := slot["icon_material"] as StandardMaterial3D
			icon_material.albedo_color = info["bottom"]
			icon_material.emission = info["top"]
			icon_material.emission_energy_multiplier = 0.5
			(slot["bubble_material"] as ShaderMaterial).set_shader_parameter("tint", (info["top"] as Color).lerp(Color8(150, 222, 255), 0.5))


func set_open(open: bool) -> void:
	_open = open
	if open:
		print("[Orb] opening: window %s, view %s" % [size, _container.size])
	if _scale_tween:
		_scale_tween.kill()
	_scale_tween = create_tween()
	if open:
		visible = true
		_scale = 0.75
		_spin.y = 1.6  # a little welcome spin
		_scale_tween.tween_property(self, "_scale", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_dragging = false
		_scale_tween.tween_property(self, "_scale", 0.75, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_scale_tween.tween_callback(func() -> void: visible = _open)


# Pixels per unit at the orb's centre (so dragging matches the glass under your finger).
func _radius_px() -> float:
	return RADIUS * size.y / 2.0 / (CAMERA_DISTANCE * tan(deg_to_rad(CAMERA_FOV / 2.0)))


func _apply_rotation() -> void:
	_pivot.basis = _rot.scaled(Vector3.ONE * _scale)


func _fit_container() -> void:
	var side := maxf(size.y, 64.0)
	var want := Vector2(side, side)
	if _container.size != want:
		_container.size = want
	_container.position = (size - want) / 2.0


func _process(delta: float) -> void:
	if not visible:
		return
	_fit_container()
	# Leftover spin slowly dies away; when nobody's touching it, it idles round.
	_spin *= exp(-2.5 * delta)
	_idle_for += delta
	var idle := 0.18 if _idle_for > 2.0 else 0.0
	_rot = (Basis(Vector3.RIGHT, _spin.x * delta) * Basis(Vector3.UP, (_spin.y + idle) * delta) * _rot).orthonormalized()
	_apply_rotation()
	_update_slots()
	queue_redraw()


func _update_slots() -> void:
	for i in SLOT_COUNT:
		var depth := (_rot * _points[i]).z  # +Z points toward the viewer
		var lift := _smooth((depth - LIFT_START) / (1.0 - LIFT_START))
		var alpha := _smooth((depth + 0.05) / 0.3)
		var slot: Dictionary = _slots[i]
		var node: Node3D = slot["node"]
		node.visible = alpha > 0.01
		if not node.visible:
			continue
		var shrink := (0.72 + 0.28 * maxf(depth, 0.0)) * (1.0 + LIFT_SCALE * lift) * alpha
		node.basis = (slot["base"] as Basis) * Basis.from_scale(Vector3.ONE * shrink)
		var rise := 0.02 + lift * 0.13
		var bubble: MeshInstance3D = slot["bubble"]
		bubble.visible = lift > 0.01
		bubble.position = Vector3(0, 0, rise)
		bubble.scale = Vector3(1, 1, lerpf(0.2, 1.0, lift))
		(slot["icon"] as MeshInstance3D).position = Vector3(0, 0, rise)
		(slot["label"] as Label3D).position = Vector3(0, -SLOT_RADIUS * 1.15, rise + 0.03)


# A soft shadow on the "floor" below the orb.
func _draw() -> void:
	var center := size / 2.0 + Vector2(0, _radius_px() * 1.12)
	var points := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		points.append(center + Vector2(cos(angle) * _radius_px() * 0.78 * _scale, sin(angle) * _radius_px() * 0.12 * _scale))
	draw_colored_polygon(points, Color(0.04, 0.16, 0.31, 0.2))


func _gui_input(event: InputEvent) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_moved = 0.0
			_spin = Vector2.ZERO
			_last_move_at = now
		elif _dragging:
			_dragging = false
			if now - _last_move_at > 0.08:
				_spin = Vector2.ZERO  # stopped before letting go: no fling
			if _moved < 10.0:
				_tap_at(event.position)
	elif event is InputEventMouseMotion and _dragging:
		var delta: Vector2 = event.relative
		_moved += delta.length()
		var k := 1.0 / maxf(_radius_px(), 1.0)
		_rot = (Basis(Vector3.RIGHT, delta.y * k) * Basis(Vector3.UP, delta.x * k) * _rot).orthonormalized()
		# Remember the drag speed so the orb keeps turning after you let go.
		var dt := maxf(now - _last_move_at, 1.0 / 120.0)
		_last_move_at = now
		_spin = _spin * 0.5 + Vector2(delta.y * k / dt, delta.x * k / dt) * 0.5
		_idle_for = 0.0


# Which item (if any) is under a click.
func _tap_at(position_on_screen: Vector2) -> void:
	var best := -1
	var best_depth := 0.2  # only slots facing you can be picked
	for i in SLOT_COUNT:
		var depth := (_rot * _points[i]).z
		if depth <= best_depth or (_infos[i] as Dictionary).is_empty():
			continue
		var node: Node3D = _slots[i]["node"]
		var center := _camera.unproject_position(node.global_position) + _container.position
		var edge := _camera.unproject_position(node.global_position + _camera.global_basis.x * SLOT_RADIUS * node.scale.x) + _container.position
		if position_on_screen.distance_to(center) < center.distance_to(edge) * 1.15:
			best = i
			best_depth = depth
	if best >= 0:
		tapped.emit(best)
