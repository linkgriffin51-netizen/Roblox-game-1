extends Node
# The gravity gun. Held in his RIGHT hand while its hotbar slot is selected (and his hands are
# free). HOLD the left mouse button: a thin blue rope shoots from the muzzle to wherever the
# cursor points on the ground, and a see-through orb opens at its end. Slide the orb over a
# loose package: the orb resists (the longer it takes, the heavier the box), caving in where the
# package presses on it, until the package POPS inside. A package in the orb follows it around
# without costing stamina or slowing him (he isn't carrying it). Let go of the button and the
# orb pops, setting the package down (with a little of the orb's motion).
# While it's equipped the left mouse is the gun's; drag with the RIGHT button (or the trackpad)
# to turn the camera.

const Model := preload("res://scripts/gravity_gun_model.gd")
const OrbShader := preload("res://shaders/gravity_orb.gdshader")
const ITEM_ID := "gravity_gun"
const PRICE := 1000
const START_SOUND := "res://assets/sfx/gravity_beam_start.ogg"
const HUM_SOUND := "res://assets/sfx/gravity_beam_hum.ogg"
const POP_SOUND := "res://assets/sfx/gravity_pop.ogg"

const RANGE := 34.0               # how far from him the orb can go
const ORB_RADIUS := 1.5
const SHOOT_TIME := 0.16          # seconds for the rope to reach the orb
const RESIST_BASE := 0.35         # seconds of pushing it takes to swallow a 1 lb box...
const RESIST_PER_LB := 0.011      # ...plus this much more per pound (about 1.4 s at 100 lb)
const PRESSURE_DECAY := 1.8       # per second when the orb slides off
const ORB_FOLLOW := 16.0          # how snappily the orb follows the cursor
const ROPE_SEGMENTS := 22
const DENT_SPRING := 260.0
const DENT_DAMPING := 12.0

var player: Node3D
var inventory: Node
var hotbar: Node
var sfx: Node
var aim_override := Vector2(-1, -1)   # (tests set a screen position here)
var touch_mode := false           # (touchscreen: touch_controls.gd fires it with its Beam button...)
var touch_firing := false
var touch_aim := Vector2.ZERO     # (...aimed at this screen point)

var _gun: Node3D
var _equipped := false
var _armed := false               # the left button went down on the game (not on a menu)
var _firing := false
var _extend := 0.0                # 0..1: how far the rope has shot out
var _time := 0.0
var _aim_point := Vector3.ZERO
var _orb: MeshInstance3D
var _orb_material: ShaderMaterial
var _orb_pos := Vector3.ZERO
var _orb_vel := Vector3.ZERO
var _radius := ORB_RADIUS
var _pulse := 0.0
var _pulse_vel := 0.0
var _rope: MeshInstance3D
var _rope_mesh: ImmediateMesh
var _held: RigidBody3D
var _target: RigidBody3D
var _pressure := 0.0
var _dent := 0.0
var _dent_vel := 0.0
var _dent_dir := Vector3.FORWARD
var _hum: AudioStreamPlayer
var _start: AudioStreamPlayer
var _pop: AudioStreamPlayer
var _hint: Label
var _hint_tween: Tween


func _ready() -> void:
	_gun = Model.new()
	_gun.visible = false
	player.right_hand_node().add_child(_gun)

	_orb = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	_orb.mesh = sphere
	_orb_material = ShaderMaterial.new()
	_orb_material.shader = OrbShader
	_orb.material_override = _orb_material
	_orb.top_level = true
	_orb.visible = false
	add_child(_orb)

	_rope = MeshInstance3D.new()
	_rope_mesh = ImmediateMesh.new()
	_rope.mesh = _rope_mesh
	_rope.top_level = true
	_rope.visible = false
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rope)

	_start = _sound(START_SOUND, -7.0)
	_hum = _sound(HUM_SOUND, -17.0)
	_pop = _sound(POP_SOUND, -5.0)
	if _hum.stream is AudioStreamOggVorbis:
		(_hum.stream as AudioStreamOggVorbis).loop = true
	_build_hint()


func _sound(path: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = db
	add_child(p)
	return p


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	_hint = Label.new()
	_hint.text = "Hold Beam  -  slide the orb over a package"
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.85))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -300
	_hint.offset_right = 300
	_hint.offset_top = -130
	_hint.offset_bottom = -104
	_hint.modulate.a = 0.0
	layer.add_child(_hint)


func is_equipped() -> bool:
	return _equipped


func is_firing() -> bool:
	return _firing


func held_package() -> RigidBody3D:
	return _held


func _wants_gun() -> bool:
	if hotbar == null or hotbar.selected < 0 or hotbar.selected >= inventory.hotbar.size():
		return false
	return inventory.hotbar[hotbar.selected] == ITEM_ID and player.carrying == null


func _unhandled_input(event: InputEvent) -> void:
	if not _equipped:
		return
	if touch_mode and event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if player.input_locked or player.process_mode == Node.PROCESS_MODE_DISABLED:
			return
		_armed = true
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _armed:
		_armed = false
		get_viewport().set_input_as_handled()


func _mouse() -> Vector2:
	if aim_override.x >= 0.0:
		return aim_override
	if touch_firing:
		return touch_aim
	return get_viewport().get_mouse_position()


# Every loose package the orb could take (not carried, not delivered, not in someone's orb).
func _free_packages() -> Array:
	var list: Array = []
	for p in get_tree().get_nodes_in_group("packages"):
		if is_instance_valid(p) and p != _held and not p.freeze and p.collision_layer != 0:
			list.append(p)
	return list


func _muzzle() -> Vector3:
	return _gun.global_transform * Model.MUZZLE


func _physics_process(delta: float) -> void:
	var wants := _wants_gun()
	if wants != _equipped:
		_equipped = wants
		_gun.visible = wants
		if wants:
			_show_hint()
		else:
			_armed = false
	if _armed and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and aim_override.x < 0.0:
		_armed = false
	_firing = _equipped and (_armed or (touch_firing and not player.input_locked))
	if not _firing:
		if _held:
			_let_go()
		_pressure = 0.0
		_target = null
		return

	# Where the cursor points.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse := _mouse()
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * 400.0)
	var exclude: Array[RID] = [(player as CollisionObject3D).get_rid()]
	query.exclude = exclude
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = from + dir * RANGE
	if hit:
		# (pointing at a package puts the orb against the face you point at, so it presses on it)
		var on_package: bool = (hit["collider"] as Node).is_in_group("packages")
		point = hit["position"] + (hit["normal"] as Vector3) * _radius * (0.55 if _held else (0.5 if on_package else 0.4))
	var flat: Vector3 = point - player.global_position
	flat.y = 0.0
	if flat.length() > RANGE:
		point = player.global_position + flat.normalized() * RANGE + Vector3(0, point.y - player.global_position.y, 0)
	_aim_point = point

	# Pushing on a package.
	if _held == null and _extend >= 0.999:
		_push_packages(delta)
	else:
		_pressure = maxf(_pressure - PRESSURE_DECAY * delta, 0.0)


func _push_packages(delta: float) -> void:
	var best: RigidBody3D = null
	var best_depth := 0.0
	for p in _free_packages():
		var to: Vector3 = p.global_position - _orb_pos
		var reach: float = _radius + p.size.length() * 0.4
		var depth: float = reach - to.length()
		if depth > best_depth:
			best_depth = depth
			best = p
	if best != _target:
		_target = best
		_pressure = 0.0
	if best == null:
		_pressure = maxf(_pressure - PRESSURE_DECAY * delta, 0.0)
		return
	_dent_dir = (best.global_position - _orb_pos).normalized()
	var resist: float = RESIST_BASE + float(best.weight) * RESIST_PER_LB
	_pressure += delta / resist
	if _pressure >= 1.0:
		_capture(best)


func _capture(package: RigidBody3D) -> void:
	_held = package
	_target = null
	_pressure = 0.0
	package.set_carried(true)
	package.set_meta("gun_held", true)
	_dent_vel = -4.5            # the dent springs back and bulges out a little
	_pulse_vel = 3.0
	_play_pop(1.0)


func _let_go() -> void:
	var package := _held
	_held = null
	if is_instance_valid(package):
		package.remove_meta("gun_held")
		package.set_carried(false)
		package.linear_velocity = _orb_vel.limit_length(10.0)
		package.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.5
	_pulse_vel = 2.0
	_play_pop(0.8)


func _play_pop(pitch: float) -> void:
	if _pop.stream:
		_pop.pitch_scale = pitch * randf_range(0.97, 1.03)
		_pop.play()


func _process(delta: float) -> void:
	_time += delta
	var was_visible := _rope.visible
	if _firing:
		if _extend <= 0.0:
			_orb_pos = _aim_point
			_orb_vel = Vector3.ZERO
			if _start.stream:
				_start.play()
			if _hum.stream:
				_hum.play()
		_extend = minf(_extend + delta / SHOOT_TIME, 1.0)
	else:
		_extend = maxf(_extend - delta / (SHOOT_TIME * 0.6), 0.0)
		if _hum.playing:
			_hum.stop()
	_orient_gun(delta)
	if _extend <= 0.0:
		_rope.visible = false
		_orb.visible = false
		_radius = ORB_RADIUS
		return
	_rope.visible = true

	# The orb follows the cursor with a little lag.
	if _firing:
		var before := _orb_pos
		_orb_pos = _orb_pos.lerp(_aim_point, 1.0 - exp(-ORB_FOLLOW * delta))
		_orb_vel = (_orb_pos - before) / maxf(delta, 0.0001)
	var want_radius := ORB_RADIUS
	if _held:
		want_radius = maxf(ORB_RADIUS, _held.size.length() * 0.5 * 0.95)
	_radius = lerpf(_radius, want_radius, 1.0 - exp(-8.0 * delta))

	# The dent: pushes in as the package presses, springs back (and bulges) at the pop.
	var dent_target := 0.0
	if _target and _held == null:
		dent_target = pow(clampf(_pressure, 0.0, 1.0), 0.75) * 0.95
	_dent_vel += ((dent_target - _dent) * DENT_SPRING - _dent_vel * DENT_DAMPING) * delta
	_dent += _dent_vel * delta
	_pulse_vel += ((0.0 - _pulse) * 220.0 - _pulse_vel * 11.0) * delta
	_pulse += _pulse_vel * delta

	var open := smoothstep(0.7, 1.0, _extend)
	var size := _radius * open * (1.0 + _pulse * 0.12)
	_orb.visible = open > 0.01
	_orb.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(size, 0.001)), _orb_pos + Vector3(0, sin(_time * 2.2) * 0.05, 0))
	_orb_material.set_shader_parameter("dent_dir", _dent_dir)
	_orb_material.set_shader_parameter("dent_amount", _dent)
	_orb_material.set_shader_parameter("glow", 1.0 + _pressure * 0.8 + (0.4 if _held else 0.0))

	# A held package rides in the middle of the orb.
	if _held and is_instance_valid(_held):
		_held.global_position = _held.global_position.lerp(_orb_pos, 1.0 - exp(-14.0 * delta))
		var target_basis := Basis(Vector3.UP, _held.global_transform.basis.get_euler().y + delta * 0.6)
		_held.global_transform.basis = _held.global_transform.basis.slerp(target_basis, 1.0 - exp(-5.0 * delta)).orthonormalized()
	_build_rope()


# The gun turns to point down the rope.
func _orient_gun(delta: float) -> void:
	if not _equipped:
		return
	var want := Quaternion(Vector3.RIGHT, Vector3(1, 0.15, 0).normalized())
	if _extend > 0.0:
		var parent := _gun.get_parent() as Node3D
		var local: Vector3 = parent.global_transform.basis.orthonormalized().inverse() * (_orb_pos - _gun.global_position).normalized()
		want = Quaternion(Vector3.RIGHT, local.normalized())
	var now := Quaternion(_gun.basis.orthonormalized())
	_gun.basis = Basis(now.slerp(want, 1.0 - exp(-16.0 * delta)))


func _build_rope() -> void:
	var start := _muzzle()
	var end := start.lerp(_orb_pos, _extend)
	var axis := (end - start)
	var length := axis.length()
	if length < 0.01:
		return
	var along := axis / length
	var side := along.cross(Vector3.UP)
	if side.length() < 0.05:
		side = along.cross(Vector3.RIGHT)
	side = side.normalized()
	var up := side.cross(along).normalized()
	var points := PackedVector3Array()
	for i in ROPE_SEGMENTS + 1:
		var t := float(i) / ROPE_SEGMENTS
		var envelope := sin(t * PI)
		var wobble := (side * sin(t * 13.0 - _time * 17.0) + up * cos(t * 9.0 - _time * 13.0)) * 0.1 * envelope
		points.append(start + axis * t + wobble + Vector3(0, -0.25 * envelope * (1.0 - _extend * 0.7), 0))
	_rope_mesh.clear_surfaces()
	_tube(points, 0.045, Color(0.75, 0.92, 1.0, 1.0))
	_tube(points, 0.12, Color(0.15, 0.5, 1.0, 0.4))


func _tube(points: PackedVector3Array, radius: float, color: Color) -> void:
	var sides := 6
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rings: Array = []
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var a := tangent.cross(Vector3.UP)
		if a.length() < 0.05:
			a = tangent.cross(Vector3.RIGHT)
		a = a.normalized()
		var b := tangent.cross(a).normalized()
		var r := radius * (0.7 + 0.3 * sin(float(i) / (points.size() - 1) * PI))
		var ring := PackedVector3Array()
		for s in sides:
			var ang := float(s) / sides * TAU
			ring.append(points[i] + (a * cos(ang) + b * sin(ang)) * r)
		rings.append(ring)
	_rope_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in rings.size() - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			var p0: Vector3 = rings[i][s]
			var p1: Vector3 = rings[i][s2]
			var p2: Vector3 = rings[i + 1][s]
			var p3: Vector3 = rings[i + 1][s2]
			for v in [p0, p1, p2, p1, p3, p2]:
				_rope_mesh.surface_add_vertex(v)
	_rope_mesh.surface_end()


func _show_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
	_hint.modulate.a = 1.0
	_hint_tween = create_tween()
	_hint_tween.tween_interval(4.0)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.8)
