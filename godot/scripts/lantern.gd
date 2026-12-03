extends Node3D
# The lantern as a necklace. It is "equipped" while it is in the hotbar (any slot): it
# dangles on the front of his chest from a green chain round his neck, and swings on its
# own little physics (a stiff spring-pendulum that lags behind him, swings when he turns,
# bounces when he stops, and can't go through his body, head, hands or the ground).
# Press F to turn it on or off.
# The light is blue and reaches about 5 studs (about 5 feet).

const Model := preload("res://scripts/lantern_model.gd")
const ITEM_ID := "lantern"
const PRICE := 100
const AURA_HEIGHT := 2.2               # the aura of light sits this high above his feet

const CLIP := Vector3(1.66, 2.85, 0.0)  # where the chain meets the lantern: the front of his chest, in his model space
const STRAP := 0.1                     # gap between the clip and the lantern's ring
const HALF := -Model.CENTER_Y * Model.SCALE   # ring to the middle of the glass (after scaling)
const REACH := STRAP + HALF            # clip to the lantern's middle (the swinging mass)
const GRAVITY := 90.0                  # (strong pull down: it hangs calmly and only sways a little)
const SPRING := 900.0                  # how stiff the strap is (very little stretch)
const MAX_STRETCH := 0.06              # the strap can never stretch more than this (a hard limit)
const DAMPING := 7.0                   # swinging dies down quickly
const MAX_SWING_ANGLE := 55.0         # it never swings out more than this many degrees from hanging straight down
const MAX_SPEED := 12.0                # (so a sudden jump can't fling it)
const BODY_RADII := Vector3(2.15, 1.85, 2.15)  # an ellipsoid round his body (model space) it can't enter
const BODY_CENTER_Y := 1.65
const HEAD_CENTER := Vector3(0, 4.25, 0)     # ...and his head
const HEAD_RADIUS := 1.5
const HAND_RADIUS := 0.85              # ...and his hands (world studs, includes the lantern's own size)
const FLOOR_CLEARANCE := 0.55          # the lantern's middle never goes lower than this above his feet

var player: Node3D
var inventory: Node
var sfx: Node

var _model: Node3D
var _aura: OmniLight3D   # the steady glow of light round the player (not tied to where the lantern swings)
var _clip: MeshInstance3D
var _chain: Node3D   # the chain round his neck (a child of his model, so it moves with him)
var _pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _equipped := false
var _hint: Label
var _hint_tween: Tween


func _ready() -> void:
	top_level = true
	_model = Model.new()
	add_child(_model)
	_clip = MeshInstance3D.new()
	var bead := SphereMesh.new()
	bead.radius = 0.1
	bead.height = 0.2
	_clip.mesh = bead
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.2, 0.9, 0.35)
	green.roughness = 0.12
	_clip.material_override = green
	add_child(_clip)
	_build_chain()
	_build_aura()
	_build_hint()
	visible = false
	set_physics_process(false)
	inventory.changed.connect(_on_inventory_changed)
	_on_inventory_changed()


# The chain: little green links that follow the curve of his body from behind each
# shoulder, over it and down to the clip on his chest (built in his model space).
func _build_chain() -> void:
	_chain = Node3D.new()
	_chain.visible = false
	player.hip_node().add_child(_chain)
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.2, 0.9, 0.35)
	green.roughness = 0.12
	green.metallic = 0.2
	green.emission_enabled = true
	green.emission = Color(0.05, 0.55, 0.15)
	green.emission_energy_multiplier = 0.5
	for side in [-1.0, 1.0]:
		var previous := Vector3.ZERO
		var first := true
		for i in 11:
			var k := float(i) / 10.0
			var angle: float = lerpf(deg_to_rad(125.0), 0.0, k)   # round the body from behind the shoulder to the front
			var y := lerpf(3.1, CLIP.y, k)
			var ny := (y - BODY_CENTER_Y) / 1.65
			var radius := 1.95 * sqrt(maxf(1.0 - ny * ny, 0.0)) * 1.05
			var point := Vector3(radius * cos(angle), y, side * radius * sin(angle))
			if i == 10:
				point = CLIP   # (it ends exactly on the clip)
			if not first:
				_link(previous, point, green)
			previous = point
			first = false


# One piece of chain between two points (model space).
func _link(a: Vector3, b: Vector3, material: Material) -> void:
	var length := (b - a).length()
	if length < 0.001:
		return
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.05
	mesh.bottom_radius = 0.05
	mesh.height = length
	mesh.radial_segments = 6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var y_axis := (b - a).normalized()
	var helper := Vector3.UP if absf(y_axis.y) < 0.95 else Vector3.RIGHT
	var x_axis := helper.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	instance.transform = Transform3D(Basis(x_axis, y_axis, -z_axis), (a + b) / 2.0)
	_chain.add_child(instance)


# The light is an aura round the player, as long as the lantern is on: a blue light that
# stays with him (at about chest height) no matter how the lantern swings.
func _build_aura() -> void:
	_aura = OmniLight3D.new()
	_aura.top_level = true   # (it follows the player, not the swinging lantern it is a child of)
	_aura.light_color = Model.LIGHT_COLOR
	_aura.omni_range = Model.LIGHT_RANGE
	_aura.omni_attenuation = 1.0
	_aura.light_energy = 0.0
	_aura.shadow_enabled = false
	_aura.visible = false
	add_child(_aura)


func _process(_delta: float) -> void:
	if _aura == null or player == null:
		return
	var glow: float = _model.glow()
	_aura.visible = _equipped and glow > 0.01
	if _aura.visible:
		_aura.light_energy = Model.LIGHT_ENERGY * glow * _model.flicker()


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	_hint = Label.new()
	_hint.text = "Light  -  turn the lantern on / off"
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.85))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -250
	_hint.offset_right = 250
	_hint.offset_top = -130
	_hint.offset_bottom = -104
	_hint.modulate.a = 0.0
	layer.add_child(_hint)


func is_equipped() -> bool:
	return _equipped


func is_lit() -> bool:
	return _model.lit


func _on_inventory_changed() -> void:
	var now: bool = inventory.hotbar.has(ITEM_ID)
	if now == _equipped:
		return
	_equipped = now
	visible = now
	_chain.visible = now
	set_physics_process(now)
	if now:
		_reset()
		_show_hint()
	else:
		_model.lit = false


# Start hanging still from the clip.
func _reset() -> void:
	var anchor: Vector3 = player.hip_transform() * CLIP
	_pos = anchor + Vector3(0, -REACH, 0)
	_vel = Vector3.ZERO


func _show_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
	_hint.modulate.a = 1.0
	_hint_tween = create_tween()
	_hint_tween.tween_interval(4.0)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.8)


func _unhandled_input(event: InputEvent) -> void:
	if not _equipped or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode != KEY_F:
		return
	# Not while the shop, the inventory or the menu has the game paused.
	if player.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	toggle()
	get_viewport().set_input_as_handled()


func toggle() -> void:
	_model.lit = not _model.lit
	if sfx:
		sfx.click(1.6 if _model.lit else 0.9, -9.0)


func _physics_process(delta: float) -> void:
	# The aura stays with the player (moved in the same physics step as he is, so it never lags).
	_aura.global_position = player.global_position + Vector3(0, AURA_HEIGHT, 0)
	var t: Transform3D = player.hip_transform()
	var anchor: Vector3 = t * CLIP
	var to := _pos - anchor
	if to.length() > 6.0:   # he teleported (drove to town, respawned): hang from him again
		_reset()
		to = _pos - anchor
	var dist := maxf(to.length(), 0.001)
	var dir := to / dist
	# Gravity, plus a stiff strap that pulls it back to its length.
	var accel := Vector3(0, -GRAVITY, 0) - dir * SPRING * (dist - REACH)
	_vel += accel * delta
	_vel *= maxf(1.0 - DAMPING * delta, 0.0)
	_vel = _vel.limit_length(MAX_SPEED)
	_pos += _vel * delta

	# Hard limits: it can't pass through his body, head or hands, or the ground, and the
	# strap can't stretch past its limit. A few passes so they agree with each other.
	for pass_index in 3:
		_collide(t)
		_limit_strap(anchor)
		_limit_swing(anchor)
	var floor_y: float = player.global_position.y + FLOOR_CLEARANCE
	if _pos.y < floor_y:
		_pos.y = floor_y
		_vel.y = maxf(_vel.y, 0.0) * 0.3
		_limit_strap(anchor)

	# Hang from the clip: its top is toward the clip, turned to face the way he does.
	var up := (anchor - _pos).normalized()
	var forward: Vector3 = t.basis.x.normalized()
	var x_axis := (forward - up * forward.dot(up)).normalized()
	var z_axis := x_axis.cross(up)
	var basis := Basis(x_axis, up, z_axis)
	global_transform = Transform3D(basis, _pos + up * HALF)
	_clip.global_position = anchor


# The lantern sways gently: it can swing out in any direction (forward, sideways) but never
# more than MAX_SWING_ANGLE away from hanging straight down, which also means it can't flip up
# and flail. Past that it is held at the edge and loses its speed, so it settles.
func _limit_swing(anchor: Vector3) -> void:
	var to := _pos - anchor
	var dist := to.length()
	if dist < 0.001:
		return
	var dir := to / dist
	var angle := acos(clampf(-dir.y, -1.0, 1.0))
	var widest := deg_to_rad(MAX_SWING_ANGLE)
	if angle <= widest:
		return
	var flat := Vector2(dir.x, dir.z)
	if flat.length() < 0.001:
		flat = Vector2(1, 0)   # (straight up: choose a side)
	flat = flat.normalized()
	var held := Vector3(flat.x * sin(widest), -cos(widest), flat.y * sin(widest))
	_pos = anchor + held * dist
	# Stop it going further out, and take some of the swing out of it.
	var outward := held.cross(Vector3.UP).cross(held).normalized()   # (away from straight down, along the surface of the cone)
	var speed_out := _vel.dot(outward)
	if speed_out > 0.0:
		_vel -= outward * speed_out
	_vel *= 0.8


# Keep the strap within its limit (no more than MAX_STRETCH longer than REACH).
func _limit_strap(anchor: Vector3) -> void:
	var to := _pos - anchor
	var longest := REACH + MAX_STRETCH
	if to.length() > longest:
		var dir := to.normalized()
		_pos = anchor + dir * longest
		var outward := _vel.dot(dir)
		if outward > 0.0:
			_vel -= dir * outward   # (it stops dead at the end of the strap)


# Push the lantern out of his body, head and hands. It's tested at its middle, near the top
# and near the bottom, so no part of the glass goes inside him.
func _collide(t: Transform3D) -> void:
	var axis := (_pos - (t * CLIP)).normalized()   # from the clip down the lantern
	var inverse := t.affine_inverse()
	var worst := Vector3.ZERO
	for offset in [0.0, -HALF * 0.8, HALF * 0.8]:
		var point: Vector3 = _pos + axis * offset
		# His body: an ellipsoid, checked in his own model space.
		var q: Vector3 = inverse * point
		var n := Vector3(q.x / BODY_RADII.x, (q.y - BODY_CENTER_Y) / BODY_RADII.y, q.z / BODY_RADII.z)
		if n.length() < 1.0:
			var out := n.normalized() if n.length() > 0.001 else Vector3(0, 0, 1)
			var pushed: Vector3 = t * Vector3(out.x * BODY_RADII.x, BODY_CENTER_Y + out.y * BODY_RADII.y, out.z * BODY_RADII.z)
			if (pushed - point).length() > worst.length():
				worst = pushed - point
		# His head.
		var head: Vector3 = t * HEAD_CENTER
		var from_head := point - head
		var head_radius := HEAD_RADIUS * t.basis.get_scale().x
		if from_head.length() < head_radius:
			var pushed_head := head + from_head.normalized() * head_radius
			if (pushed_head - point).length() > worst.length():
				worst = pushed_head - point
		# His hands.
		for part in player._parts:
			if part[5] != "hand":
				continue
			var hand: Vector3 = (part[0] as Node3D).global_position
			var from_hand := point - hand
			if from_hand.length() < HAND_RADIUS:
				var pushed_hand := hand + from_hand.normalized() * HAND_RADIUS
				if (pushed_hand - point).length() > worst.length():
					worst = pushed_hand - point
	if worst != Vector3.ZERO:
		_pos += worst
		var push_dir := worst.normalized()
		var into := _vel.dot(push_dir)
		if into < 0.0:
			_vel -= push_dir * into * 1.2   # a little bounce off him
