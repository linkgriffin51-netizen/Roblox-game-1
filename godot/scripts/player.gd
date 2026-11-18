extends CharacterBody3D
# First person, mouse and keyboard. 1 unit = 1 stud (about 28 cm), so the numbers
# match the Roblox version.
#   WASD move, mouse look, Space jump, Shift sprint, C crouch, Esc frees the mouse.

const WALK_SPEED := 16.0
const SPRINT_SPEED := 26.0
const CROUCH_SPEED := 8.0
const JUMP_SPEED := 50.0
const GRAVITY := 196.2
const STAND_HEIGHT := 5.0
const CROUCH_HEIGHT := 3.8
const RADIUS := 1.0
const EYE_BELOW_TOP := 0.5  # eyes sit this far below the top of the head
const MOUSE_SENSITIVITY := 0.0025
const FIELD_OF_VIEW := 80.0
const BOB_HEIGHT := 0.35
const BOB_SWAY := 0.08
const BOB_FREQUENCY := 0.4

var crouched := false
var _height := STAND_HEIGHT
var _pitch := 0.0
var _bob_phase := 0.0
var _bob_amount := 0.0

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _head: Node3D
var _camera: Camera3D


func _ready() -> void:
	_add_inputs()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = RADIUS
	_capsule.height = STAND_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_HEIGHT / 2.0
	add_child(_shape)

	_head = Node3D.new()
	_head.position.y = STAND_HEIGHT - EYE_BELOW_TOP
	add_child(_head)
	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW
	_camera.near = 0.1
	_camera.far = 4000.0
	_head.add_child(_camera)
	_camera.make_current()

	floor_snap_length = 0.5


# Switched off while the start menu is up, on when the game begins.
func set_active(active: bool) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE


func _add_inputs() -> void:
	var keys := {
		"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D,
		"jump": KEY_SPACE, "sprint": KEY_SHIFT, "crouch": KEY_C,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventKey.new()
			event.physical_keycode = keys[action]
			InputMap.action_add_event(action, event)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENSITIVITY, deg_to_rad(-89), deg_to_rad(89))
		_head.rotation.x = _pitch
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed("crouch"):
		crouched = not crouched


func _physics_process(delta: float) -> void:
	# Crouching lowers the head and shrinks the body (standing up needs room).
	var want := CROUCH_HEIGHT if crouched else STAND_HEIGHT
	if want > _height and _blocked_above(want):
		want = _height
	_height = move_toward(_height, want, 14.0 * delta)
	_capsule.height = _height
	_shape.position.y = _height / 2.0

	var speed := WALK_SPEED
	if crouched:
		speed = CROUCH_SPEED
	elif Input.is_action_pressed("sprint"):
		speed = SPRINT_SPEED

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var accel := 12.0 if is_on_floor() else 3.0
	var horizontal := Vector3(velocity.x, 0, velocity.z).lerp(direction * speed, minf(1.0, accel * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if is_on_floor():
		velocity.y = maxf(velocity.y, 0.0)
		if Input.is_action_just_pressed("jump") and not crouched:
			velocity.y = JUMP_SPEED
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	_update_camera(delta, input.length() > 0.1 and is_on_floor())


func _blocked_above(target_height: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := CapsuleShape3D.new()
	probe.radius = RADIUS * 0.9
	probe.height = target_height - 0.2
	query.shape = probe
	query.transform = Transform3D(global_transform.basis, global_position + Vector3(0, target_height / 2.0 + 0.1, 0))
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# Head height follows the crouch, with a little bob and sway when walking.
func _update_camera(delta: float, walking: bool) -> void:
	var speed := Vector3(velocity.x, 0, velocity.z).length()
	_bob_amount += ((1.0 if walking else 0.0) - _bob_amount) * minf(1.0, delta * 8.0)
	_bob_phase = fmod(_bob_phase + delta * speed * BOB_FREQUENCY, TAU)
	var dip := (absf(sin(_bob_phase)) - 0.5) * BOB_HEIGHT * _bob_amount
	var side := cos(_bob_phase) * BOB_SWAY * _bob_amount
	_head.position = Vector3(side, _height - EYE_BELOW_TOP + dip, 0)
