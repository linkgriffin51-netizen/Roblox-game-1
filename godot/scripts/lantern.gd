extends Node3D
# The lantern on the player's hip. It is "equipped" while it is in the hotbar (any slot):
# it hangs from his right hip on a short strap and swings on its own little physics (a
# spring-pendulum that lags behind him, swings when he turns, bounces when he jumps or
# stops, and can't go through his body or the ground). Press F to turn it on or off.
# The light is blue and reaches about 5 studs (about 5 feet).

const Model := preload("res://scripts/lantern_model.gd")
const ITEM_ID := "lantern"
const PRICE := 100

const HIP := Vector3(-0.4, 1.25, 1.95)   # where it clips on, in his model space (his right hip)
const STRAP := 0.1                     # gap between the clip and the lantern's ring
const HALF := -Model.CENTER_Y * Model.SCALE   # ring to the middle of the glass (after scaling)
const REACH := STRAP + HALF            # clip to the lantern's middle (the swinging mass)
const GRAVITY := 28.0
const SPRING := 170.0                  # how stiff the strap is (higher = less stretchy)
const DAMPING := 1.7                   # how quickly the swinging dies down
const BODY_RADII := Vector3(2.2, 1.9, 2.2)   # an ellipsoid round his body (model space) it can't enter
const BODY_CENTER_Y := 1.65
const FLOOR_CLEARANCE := 0.55          # the lantern's middle never goes lower than this above his feet

var player: Node3D
var inventory: Node
var sfx: Node

var _model: Node3D
var _clip: MeshInstance3D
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
	_build_hint()
	visible = false
	set_physics_process(false)
	inventory.changed.connect(_on_inventory_changed)
	_on_inventory_changed()


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	_hint = Label.new()
	_hint.text = "F  -  turn the lantern on / off"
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
	set_physics_process(now)
	if now:
		_reset()
		_show_hint()
	else:
		_model.lit = false


# Start hanging still from the clip.
func _reset() -> void:
	var anchor: Vector3 = player.hip_transform() * HIP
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
	var t: Transform3D = player.hip_transform()
	var anchor: Vector3 = t * HIP
	var to := _pos - anchor
	if to.length() > 6.0:   # he teleported (drove to town, respawned): hang from him again
		_reset()
		to = _pos - anchor
	var dist := maxf(to.length(), 0.001)
	var dir := to / dist
	# Gravity, plus a stiff elastic strap that pulls it back to its length.
	var accel := Vector3(0, -GRAVITY, 0) - dir * SPRING * (dist - REACH)
	_vel += accel * delta
	_vel *= maxf(1.0 - DAMPING * delta, 0.0)
	_pos += _vel * delta

	# It can't pass through his body (an ellipsoid, checked in his own model space).
	var inverse := t.affine_inverse()
	var q: Vector3 = inverse * _pos
	var n := Vector3(q.x / BODY_RADII.x, (q.y - BODY_CENTER_Y) / BODY_RADII.y, q.z / BODY_RADII.z)
	if n.length() < 1.0:
		var out := n.normalized() if n.length() > 0.001 else Vector3(0, 0, 1)
		var pushed: Vector3 = t * Vector3(out.x * BODY_RADII.x, BODY_CENTER_Y + out.y * BODY_RADII.y, out.z * BODY_RADII.z)
		var outward := (pushed - _pos).normalized()
		_pos = pushed
		var speed_in := _vel.dot(outward)
		if speed_in < 0.0:
			_vel -= outward * speed_in * 1.3   # a little bounce off him
	# ...or the ground.
	var floor_y: float = player.global_position.y + FLOOR_CLEARANCE
	if _pos.y < floor_y:
		_pos.y = floor_y
		_vel.y = absf(_vel.y) * 0.3

	# Hang from the clip: its top is toward the clip, turned to face the way he does.
	var up := (anchor - _pos).normalized()
	var forward: Vector3 = t.basis.x.normalized()
	var x_axis := (forward - up * forward.dot(up)).normalized()
	var z_axis := x_axis.cross(up)
	var basis := Basis(x_axis, up, z_axis)
	global_transform = Transform3D(basis, _pos + up * HALF)
	_clip.global_position = anchor


