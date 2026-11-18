extends CharacterBody3D
# First person, mouse and keyboard. 1 unit = 1 stud (about 28 cm), so the numbers
# match the Roblox version.
#   WASD move, mouse look, Space jump, Shift sprint, C crouch, Esc frees the mouse.

const WALK_SPEED := 16.0
const SPRINT_SPEED := 26.0
const CROUCH_SPEED := 8.0

# Jumping: tap Space for a small hop, hold it for a bigger one, up to a limit.
# (Roblox gravity is 196 studs/s^2.) Holding makes gravity gentler while you rise;
# letting go (or reaching the top) switches to firmer gravity, so the jump height is
# capped by JUMP_SPEED and HOLD_GRAVITY: 42^2 / (2 * 108) = about 8 studs at most.
const JUMP_SPEED := 42.0
const HOLD_GRAVITY := 108.0   # rising while Space is held
const CUT_GRAVITY := 314.0    # rising after Space is let go (a small hop)
const FALL_GRAVITY := 235.0   # coming down
const COYOTE_TIME := 0.08     # you can still jump this long after walking off an edge
const JUMP_BUFFER := 0.10     # a press just before landing still counts
const JUMP_VOLUME_DB := -9.0
const STAND_HEIGHT := 5.0
const CROUCH_HEIGHT := 3.8
const RADIUS := 1.0
const EYE_BELOW_TOP := 0.5  # eyes sit this far below the top of the head
const MOUSE_SENSITIVITY := 0.0025
const FIELD_OF_VIEW := 80.0
const BOB_HEIGHT := 0.35
const BOB_SWAY := 0.08
const BOB_FREQUENCY := 0.4

# Footsteps: one step every so many studs walked (walk / sprint / crouch).
const STEP_COUNT := 32  # most clips to look for (it loads however many exist)
const STEP_STRIDE := 7.5
const SPRINT_STRIDE := 8.7
const CROUCH_STRIDE := 5.0
const STEP_VOLUME_DB := -15.0      # walking
const SPRINT_VOLUME_DB := -11.0
const CROUCH_VOLUME_DB := -23.0
const LAND_VOLUME_DB := -10.0

var crouched := false
var water_depth := 0.0  # how deep in water your feet are (set by the moat)
var _height := STAND_HEIGHT
var _pitch := 0.0
var _bob_phase := 0.0
var _bob_amount := 0.0

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _head: Node3D
var _camera: Camera3D

var _steps: Array[AudioStream] = []
var _step_players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _last_step := -1
var _step_distance := 0.0
var _was_on_floor := true
var _coyote := 0.0
var _jump_buffer := 0.0
var _jump_sound: AudioStream
var _jump_player: AudioStreamPlayer
var _fall_speed := 0.0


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
	_load_footsteps()


# Wading slows you down, and your footsteps go quiet.
func set_water_depth(depth: float) -> void:
	water_depth = depth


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
	speed *= lerpf(1.0, 0.5, clampf(water_depth / 2.5, 0.0, 1.0))

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var accel := 12.0 if is_on_floor() else 3.0
	var horizontal := Vector3(velocity.x, 0, velocity.z).lerp(direction * speed, minf(1.0, accel * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else _coyote - delta
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer -= delta
	if on_floor:
		velocity.y = maxf(velocity.y, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0 and not crouched:
		velocity.y = JUMP_SPEED
		_jump_buffer = 0.0
		_coyote = 0.0
		_play_jump()
	# Gravity: gentle while you hold Space on the way up, firm once you let go.
	if not on_floor or velocity.y > 0.0:
		var gravity := FALL_GRAVITY
		if velocity.y > 0.0:
			gravity = HOLD_GRAVITY if Input.is_action_pressed("jump") else CUT_GRAVITY
		velocity.y -= gravity * delta
	_fall_speed = -velocity.y
	move_and_slide()
	_update_footsteps(delta, speed, input.length() > 0.1)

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


# ---------------------------------------------------------------------------
# Footsteps
# ---------------------------------------------------------------------------
func _load_footsteps() -> void:
	for i in STEP_COUNT:
		var path := "res://assets/sfx/footstep_%02d.ogg" % (i + 1)
		if not ResourceLoader.exists(path):
			break
		_steps.append(load(path))
	if ResourceLoader.exists("res://assets/sfx/jump.ogg"):
		_jump_sound = load("res://assets/sfx/jump.ogg")
	_jump_player = AudioStreamPlayer.new()
	add_child(_jump_player)
	# Two players, taking turns, so quick steps never cut each other off.
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_step_players.append(player)


func _play_jump() -> void:
	if _jump_sound == null:
		return
	_jump_player.stream = _jump_sound
	_jump_player.volume_db = JUMP_VOLUME_DB
	_jump_player.pitch_scale = randf_range(0.97, 1.05)
	_jump_player.play()


func _play_step(volume_db: float, pitch: float) -> void:
	if _steps.is_empty():
		return
	# Never the same clip twice in a row.
	var index := randi() % _steps.size()
	if index == _last_step:
		index = (index + 1) % _steps.size()
	_last_step = index
	var player := _step_players[_next_player]
	_next_player = (_next_player + 1) % _step_players.size()
	player.stream = _steps[index]
	player.volume_db = volume_db + randf_range(-1.5, 1.0)
	player.pitch_scale = pitch * randf_range(0.94, 1.08)
	player.play()


func _update_footsteps(delta: float, _speed: float, moving: bool) -> void:
	var on_floor := is_on_floor()
	# A heavier step when you land from a jump or a fall.
	if on_floor and not _was_on_floor and _fall_speed > 18.0:
		_play_step(LAND_VOLUME_DB, 0.85)
		_step_distance = 0.0
	_was_on_floor = on_floor

	var flat_speed := Vector3(velocity.x, 0, velocity.z).length()
	if not on_floor or not moving or flat_speed < 2.0 or water_depth > 0.3:
		# Standing still: the next move starts with a step soon after.
		_step_distance = maxf(_step_distance, STEP_STRIDE * 0.7)
		return

	var stride := STEP_STRIDE
	var volume := STEP_VOLUME_DB
	var pitch := 1.0
	if crouched:
		stride = CROUCH_STRIDE
		volume = CROUCH_VOLUME_DB
		pitch = 0.92
	elif Input.is_action_pressed("sprint"):
		stride = SPRINT_STRIDE
		volume = SPRINT_VOLUME_DB
		pitch = 1.05
	_step_distance += flat_speed * delta
	if _step_distance >= stride:
		_step_distance = 0.0
		_play_step(volume, pitch)
