extends CharacterBody3D
# Third person, mouse and keyboard. 1 unit = 1 stud (about 28 cm).
#   WASD move (the way the camera faces), Space jump, Shift sprint, C crouch,
#   hold the left mouse button and drag to swing the camera round the character.
# The player is the glossy buddy, in gray. His round hands sway side to side and he
# hops up and down as he walks. A quick click (no drag) is passed on as `clicked`,
# so you can click things like the buddy to talk to them.

signal clicked(screen_position: Vector2)
signal ran_out_while_carrying   # stamina hit zero with a package in your hands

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
const JUMP_BUFFER := 0.15     # a press just before landing still counts
const STAND_HEIGHT := 5.0
const CROUCH_HEIGHT := 3.8
const RADIUS := 1.0
const MOUSE_SENSITIVITY := 0.005
# Two fingers gliding on a laptop trackpad (a "pan gesture") also turns the camera, the same
# as dragging with the mouse. On a Mac, Godot reports fingers-moved as -0.03 x pixels, so this
# turns it back into pixels. Raise TRACKPAD_SPEED for a faster camera, or make it negative
# to flip the direction.
const TRACKPAD_SPEED := 1.0
const TRACKPAD_PIXELS_PER_UNIT := 1.0 / 0.03
const FIELD_OF_VIEW := 70.0
const CAMERA_DISTANCE := 12.0    # how far behind the character the camera sits
const CAMERA_FOCUS := 4.0        # the camera looks at this height above his feet
const PITCH_MIN := deg_to_rad(-8.0)    # lowest the camera can go (just under looking level)
const PITCH_MAX := deg_to_rad(75.0)    # highest (looking nearly straight down)
const CLICK_DRAG_LIMIT := 6.0    # a press that moves less than this many pixels is a click

# The character.
const MODEL_PATH := "res://assets/Buddy.glb"
const BreathPuffs := preload("res://scripts/breath_puffs.gd")
const BUDDY_SHADER := preload("res://shaders/buddy_glass.gdshader")
const MODEL_SCALE := 0.8
# Gliding: he doesn't hop along, he slides, tipping forward into his movement.
const WALK_LEAN := deg_to_rad(11.0)     # forward tilt while walking
const RUN_LEAN := deg_to_rad(26.0)      # ...and while running
const LEAN_STIFFNESS := 90.0            # spring that pulls the tilt to where it should be
const LEAN_DAMPING_WALK := 9.0         # settles with a gentle bounce after a walk
const LEAN_DAMPING_RUN := 4.5           # ...and a livelier one after a run
const LEAN_KICK_WALK := 3.6             # extra backward push when he stops
const LEAN_KICK_RUN := 5.0
const HANDS_BACK_WALK := 0.35           # his hands trail behind a little when walking
const HANDS_BACK_RUN := 1.9             # ...and slide right back when running
# Tilting to his right when he swings the racket, then bouncing gently back upright.
const SIDE_TILT_STIFFNESS := 110.0
const SIDE_TILT_DAMPING := 8.0           # (a little under critical, so it bounces back softly)
const SWING_RADIUS := 2.95               # the right hand's distance from his middle, in model units
const WHOOSH_PATH := "res://assets/sfx/run_water.ogg"
const WHOOSH_DB := -18.0                # kept quiet

# Footsteps: one step every so many studs walked (walk / sprint / crouch).
const WADE_COUNT := 5
const SMALL_SPLASH_COUNT := 4
const WADE_STRIDE := 6.0
# Stamina: running (Shift) drains it, and it fills back up when you aren't running.
# Run it completely dry and you can't run for a while: it waits EXHAUST_DELAY before it
# starts to refill, and you can run again once it's back above RUN_AGAIN_AT and you've
# let go of Shift once.
const STAMINA_DRAIN := 0.2          # per second of running (5 seconds from full)
const STAMINA_REGEN := 0.3          # per second when resting
const REGEN_DELAY := 0.6            # a short pause after you stop running
const EXHAUST_DELAY := 2.5          # a longer pause after running out completely
const RUN_AGAIN_AT := 0.2
# Carrying a package (see delivery.gd): heavier is slower, drains stamina faster when you
# run, and you can't jump. His hands come round to the front to hold it.
const CARRY_SLOWEST := 0.45      # speed multiplier at 100 lbs
const CARRY_HOLD_DRAIN := 0.06  # stamina per second just for holding a 100 lb package (less for light ones), even standing still
const CARRY_DRAIN := 2.0         # extra stamina drain at 100 lbs (x3 in total)
const CARRY_AHEAD := 1.45        # gap from his middle to the package's near side
const CARRY_HEIGHT := 2.6
const BIG_SPLASH_SPEED := 17.0    # landing faster than this makes the big splash
const MEDIUM_SPLASH_SPEED := 10.0

var crouched := false
var water_depth := 0.0  # how deep in water your feet are (set by the moat)
var _height := STAND_HEIGHT

var _yaw := PI           # which way the camera looks (PI = toward +Z, like the old start)
var _pitch := deg_to_rad(18.0)
var _pressing := false   # left mouse button held
var _pan_frame := -1       # (the last trackpad gesture: its frame and size, to skip Godot's duplicate)
var _pan_delta := Vector2.ZERO
var _pan_was_copy := false
var _dragged := 0.0      # how far the mouse has moved since the press
var _walk_amount := 0.0
var _run_amount := 0.0   # 0 - 1: how much he's running (hands back, leans further)
var _lean := 0.0         # forward tilt in radians (a spring, so it bounces when he stops)
var _lean_speed := 0.0
var _right_pressing := false
var touch_mode := false        # (set by touch_controls.gd on a touchscreen)
var racket_phi := 0.0           # where the racket arm is in a swing (radians round his body: 0 = held out at his side)
var side_tilt_target := 0.0     # radians to lean to his right (racket.gd sets it); he springs there and back
var _side_tilt := 0.0
var _side_tilt_speed := 0.0
var _lean_damping := LEAN_DAMPING_WALK
var _was_gliding := false
var _whoosh_player: AudioStreamPlayer
var _whoosh_amount := 0.0
var _time := 0.0
var _facing := 0.0

var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _camera: Camera3D
var _model: Node3D
var _parts: Array = []   # [node, rest position, idle bob height, speed, phase, kind]

var _step_distance := 0.0
var _was_on_floor := true
var _coyote := 0.0
var _jump_buffer := 0.0
var _jump_held := false       # the jump button / Space is held (holding = a higher jump)
var _fall_speed := 0.0
var stamina := 1.0               # 0 - 1 (shown by the green bar, bottom left)
var exhausted := false           # ran out: can't run until it's back above RUN_AGAIN_AT
var sprinting := false           # running right now
var _regen_wait := 0.0
var carrying: Node3D = null      # the package in his hands (or null)
var input_locked := false        # (during the put-down skill check: stand still)
var _carry_anchor: Node3D
var _carry_amount := 0.0
var _wade_sounds: Array = []
var _small_splashes: Array = []
var _big_splash: AudioStream
var _exit_sound: AudioStream
var _water_players: Array = []
var _next_water := 0
var _last_wade := -1
var _last_splash_tick := -1000
var _body_material: ShaderMaterial
var _body_core := Color(0.66, 0.69, 0.74)
var _body_edge := Color(0.16, 0.17, 0.22)


func _ready() -> void:
	_add_inputs()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = RADIUS
	_capsule.height = STAND_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_HEIGHT / 2.0
	add_child(_shape)

	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW
	_camera.near = 0.2
	_camera.far = 4000.0
	_camera.top_level = true   # it hangs round the character, not inside his body
	add_child(_camera)
	_camera.make_current()
	_build_model()
	_carry_anchor = Node3D.new()
	_carry_anchor.name = "CarryAnchor"
	add_child(_carry_anchor)

	floor_snap_length = 0.5
	_load_sounds()
	_place_camera()
	var puffs := BreathPuffs.new()   # little puffs of air from his mouth when he's out of breath
	puffs.name = "BreathPuffs"
	puffs.player = self
	add_child(puffs)


# His body colour (a cosmetic from the shop). Gray until you buy something.
func set_body_color(core: Color, edge: Color) -> void:
	_body_core = core
	_body_edge = edge
	if _body_material:
		_body_material.set_shader_parameter("core_color", core)
		_body_material.set_shader_parameter("edge_color", edge)


# Wading slows you down, and your footsteps go quiet.
func set_water_depth(depth: float) -> void:
	water_depth = depth


# Switched off while the start menu is up, on when the game begins.
func set_active(active: bool) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pressing = false


# Point the camera (and the character) a given way, in radians.
func face(yaw: float) -> void:
	_yaw = yaw
	# He faces the way the camera looks.
	_facing = atan2(-(-cos(yaw)), -sin(yaw))
	_place_camera()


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


# The Jump button (touch_controls.gd) calls these straight away; Space does the same.
# Tap = a small hop, hold = higher (gentle gravity on the way up while it's held).
func press_jump() -> void:
	_jump_buffer = JUMP_BUFFER
	_jump_held = true


func release_jump() -> void:
	_jump_held = false


# (Space is caught here, before any on-screen button that has focus can swallow it)
func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo and event.is_action("jump"):
		if event.pressed:
			press_jump()
		else:
			release_jump()


func _unhandled_input(event: InputEvent) -> void:
	if touch_mode and event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return   # (on a touchscreen, touch_controls.gd turns the camera and sends the taps)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_dragged = 0.0
		elif _pressing:
			_pressing = false
			if _dragged < CLICK_DRAG_LIMIT:
				clicked.emit(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		# (the right button turns the camera too: the gravity gun uses the left one)
		_right_pressing = event.pressed
	elif event is InputEventMouseMotion and (_pressing or _right_pressing):
		_dragged += event.relative.length()
		_yaw -= event.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch + event.relative.y * MOUSE_SENSITIVITY, PITCH_MIN, PITCH_MAX)
	elif event is InputEventPanGesture:
		# Two fingers on the trackpad: the same as dragging (fingers right = drag right).
		# (Godot hands each pan gesture to the game twice, back to back in the same frame,
		# so the second copy is skipped, or the camera would turn twice as far.)
		var frame := Engine.get_process_frames()
		if not _pan_was_copy and frame == _pan_frame and event.delta == _pan_delta:
			_pan_was_copy = true
			return
		_pan_was_copy = false
		_pan_frame = frame
		_pan_delta = event.delta
		var pixels: Vector2 = -event.delta * TRACKPAD_PIXELS_PER_UNIT * TRACKPAD_SPEED
		_yaw -= pixels.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch + pixels.y * MOUSE_SENSITIVITY, PITCH_MIN, PITCH_MAX)
	elif event.is_action_pressed("crouch"):
		crouched = not crouched


# Turn the camera as if the mouse had been dragged this many pixels (touch_controls.gd).
func orbit_pixels(pixels: Vector2) -> void:
	_yaw -= pixels.x * MOUSE_SENSITIVITY
	_pitch = clampf(_pitch + pixels.y * MOUSE_SENSITIVITY, PITCH_MIN, PITCH_MAX)


func _physics_process(delta: float) -> void:
	# Crouching lowers the head and shrinks the body (standing up needs room).
	var want := CROUCH_HEIGHT if crouched else STAND_HEIGHT
	if want > _height and _blocked_above(want):
		want = _height
	_height = move_toward(_height, want, 14.0 * delta)
	_capsule.height = _height
	_shape.position.y = _height / 2.0

	var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.1 and not input_locked
	_update_stamina(delta, moving)
	var speed := WALK_SPEED
	if crouched:
		speed = CROUCH_SPEED
	elif sprinting:
		speed = SPRINT_SPEED
	speed *= lerpf(1.0, 0.5, clampf(water_depth / 2.5, 0.0, 1.0))
	if carrying:
		speed *= lerpf(1.0, CARRY_SLOWEST, _carry_load())

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_locked:
		input = Vector2.ZERO
	var direction := (Basis(Vector3.UP, _yaw) * Vector3(input.x, 0, input.y)).normalized()
	var accel := 12.0 if is_on_floor() else 3.0
	var horizontal := Vector3(velocity.x, 0, velocity.z).lerp(direction * speed, minf(1.0, accel * delta))
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else _coyote - delta
	# (the press itself is caught the moment it happens, in press_jump(), so even the
	# quickest tap is never missed between physics ticks)
	_jump_buffer -= delta
	if on_floor:
		velocity.y = maxf(velocity.y, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0 and not crouched and carrying == null and not input_locked:
		velocity.y = JUMP_SPEED
		_jump_buffer = 0.0
		_coyote = 0.0
	# Gravity: gentle while you hold Space on the way up, firm once you let go.
	if not on_floor or velocity.y > 0.0:
		var gravity := FALL_GRAVITY
		if velocity.y > 0.0:
			gravity = HOLD_GRAVITY if _jump_held else CUT_GRAVITY
		velocity.y -= gravity * delta
	_fall_speed = -velocity.y
	move_and_slide()
	_update_move_sounds(delta, input.length() > 0.1)

	_update_character(delta, input.length() > 0.1, direction)
	_place_camera()


# ---------------------------------------------------------------------------
# Carrying packages
# ---------------------------------------------------------------------------
func _carry_load() -> float:
	return clampf(float(carrying.weight) / 100.0, 0.0, 1.0) if carrying else 0.0


# Which way he's facing (radians; his front is +X turned by this).
# His right hand (the racket is held in it).
func right_hand_node() -> Node3D:
	for part in _parts:
		if part[5] == "hand" and float(part[6]) < 0.0:
			return part[0]
	return null


# His head (the breath puffs come out of the front of it).
func head_node() -> Node3D:
	for part in _parts:
		if part[5] == "head":
			return part[0]
	return null


# His model node (front is +X, scaled): things hung on him (the lantern's chain) are children of it.
func hip_node() -> Node3D:
	return _model


# His model's transform (front is +X, scaled): used to hang things on him (the lantern).
func hip_transform() -> Transform3D:
	return _model.global_transform


func facing() -> float:
	return _facing


# Take a package into his hands (it rides on an anchor in front of him).
func hold(package: Node3D) -> void:
	carrying = package
	if package.get_parent():
		package.get_parent().remove_child(package)
	_carry_anchor.add_child(package)
	package.transform = Transform3D.IDENTITY
	package.set_carried(true)


# Let go of the package (the caller decides where it goes). Returns it, out of the tree,
# with its `transform` set to where it was in the world.
func release() -> Node3D:
	var package := carrying
	carrying = null
	if package:
		var at := package.global_transform
		_carry_anchor.remove_child(package)
		package.transform = at
	return package


# Running costs stamina; resting gives it back (after a pause, longer if you ran dry).
func _update_stamina(delta: float, moving: bool) -> void:
	if carrying == null:
		exhausted = false   # (empty-handed you never get out of breath: running is free)
	sprinting = Input.is_action_pressed("sprint") and moving and not crouched and not exhausted
	var heft := _carry_load()
	var before := stamina
	if sprinting and carrying:
		# Running costs the most (a heavy package makes it cost up to 3 times more).
		var drain := STAMINA_DRAIN * (1.0 + CARRY_DRAIN * heft if carrying else 1.0)
		stamina = maxf(stamina - drain * delta, 0.0)
		_regen_wait = REGEN_DELAY
	elif carrying:
		# Holding a package tires you out, even when you're only walking or standing,
		# in proportion to its weight (but much more slowly than running).
		stamina = maxf(stamina - CARRY_HOLD_DRAIN * heft * delta, 0.0)
		_regen_wait = REGEN_DELAY
	elif _regen_wait > 0.0 and not sprinting:
		_regen_wait -= delta
	else:
		stamina = minf(stamina + STAMINA_REGEN * delta, 1.0)
		if exhausted and stamina >= RUN_AGAIN_AT and not Input.is_action_pressed("sprint"):
			exhausted = false   # (you have to let go of Shift once, so holding it doesn't flicker)
	if stamina <= 0.0 and before > 0.0:
		exhausted = true
		sprinting = false
		_regen_wait = EXHAUST_DELAY
		if carrying:
			ran_out_while_carrying.emit()


func _blocked_above(target_height: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var probe := CapsuleShape3D.new()
	probe.radius = RADIUS * 0.9
	probe.height = target_height - 0.2
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, target_height / 2.0 + 0.1, 0))
	query.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


# ---------------------------------------------------------------------------
# The character and the camera
# ---------------------------------------------------------------------------
func _build_model() -> void:
	_model = Node3D.new()
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	if not ResourceLoader.exists(MODEL_PATH):
		push_warning("Buddy model not imported yet (%s)." % MODEL_PATH)
		return
	var scene := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	_model.add_child(scene)
	# Gray glossy glass (the buddy by the water is blue).
	_body_material = ShaderMaterial.new()
	_body_material.shader = BUDDY_SHADER
	_body_material.set_shader_parameter("core_color", _body_core)
	_body_material.set_shader_parameter("edge_color", _body_edge)
	# [idle bob height, idle speed, phase, kind]
	var motion := {"Body": [0.1, 1.6, 0.0, "body"], "Head": [0.14, 1.6, 0.5, "head"], "HandL": [0.22, 2.1, 1.3, "hand"], "HandR": [0.22, 2.1, 2.4, "hand"]}
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = _body_material
		for key in motion:
			if String(mesh.name).contains(key):
				var m: Array = motion[key]
				_parts.append([mesh, mesh.position, m[0], m[1], m[2], m[3], 1.0 if key == "HandL" else -1.0])


# Turn him toward where he's going and glide him along, tipping forward into the movement.
# The tilt is a spring: when he stops it springs back past upright and settles (bigger
# after a run). His hands trail behind him, and slide right back when he runs.
func _update_character(delta: float, moving: bool, direction: Vector3) -> void:
	_time += delta
	var flat_speed := Vector3(velocity.x, 0, velocity.z).length()
	var walking := moving and is_on_floor() and flat_speed > 2.0
	_walk_amount = move_toward(_walk_amount, 1.0 if walking else 0.0, delta * 7.0)
	var running := walking and sprinting
	_run_amount = move_toward(_run_amount, 1.0 if running else 0.0, delta * 6.0)
	if direction.length() > 0.1:
		var want := atan2(-direction.z, direction.x)   # his front is his +X
		_facing = lerp_angle(_facing, want, minf(1.0, delta * 12.0))
	_model.rotation.y = _facing

	# The forward tilt (his front is +X, so tipping forward is a negative turn about Z).
	var speed_fraction := clampf(flat_speed / SPRINT_SPEED, 0.0, 1.0)
	var target := 0.0
	if walking:
		target = lerpf(WALK_LEAN, RUN_LEAN, _run_amount) * clampf(speed_fraction * 2.2, 0.0, 1.0)
		target *= lerpf(1.0, 0.3, _carry_amount)   # carrying a package: stay more upright
	if walking:
		_lean_damping = lerpf(LEAN_DAMPING_WALK, LEAN_DAMPING_RUN, _run_amount)
	if _was_gliding and not walking:
		# He just stopped: a push back past upright, harder after a run.
		_lean_speed -= _lean * lerpf(LEAN_KICK_WALK, LEAN_KICK_RUN, _run_amount)
	_was_gliding = walking
	_lean_speed += (LEAN_STIFFNESS * (target - _lean) - _lean_damping * _lean_speed) * delta
	_lean += _lean_speed * delta
	_lean = clampf(_lean, -0.7, 0.9)

	# No hopping: he stays level, only squashing when he crouches.
	var crouch_squash := clampf(_height / STAND_HEIGHT, 0.6, 1.0)
	_model.position.y = 0.0
	_model.scale = Vector3(MODEL_SCALE * (1.0 + 0.04 * (1.0 - crouch_squash)), MODEL_SCALE * crouch_squash, MODEL_SCALE)
	# The sideways tilt to his right (a spring: it overshoots a little and settles back).
	_side_tilt_speed += (SIDE_TILT_STIFFNESS * (side_tilt_target - _side_tilt) - SIDE_TILT_DAMPING * _side_tilt_speed) * delta
	_side_tilt += _side_tilt_speed * delta
	_model.rotation.x = _side_tilt
	_model.rotation.z = -_lean

	# Holding a package: it sits in front of him.
	_carry_amount = move_toward(_carry_amount, 1.0 if carrying else 0.0, delta * 6.0)
	var half_width := 1.2
	var ahead := CARRY_AHEAD + 1.0
	if carrying:
		half_width = carrying.size.z / 2.0
		ahead = CARRY_AHEAD + carrying.size.x / 2.0
	var turn := Basis(Vector3.UP, _facing)
	_carry_anchor.transform = Transform3D(turn, turn * Vector3(ahead, CARRY_HEIGHT, 0))
	var trail := lerpf(HANDS_BACK_WALK, HANDS_BACK_RUN, _run_amount) * _walk_amount
	for part in _parts:
		var node: Node3D = part[0]
		var rest: Vector3 = part[1]
		var idle: float = sin(_time * float(part[3]) + float(part[4])) * float(part[2]) * (1.0 - _walk_amount)
		var offset := Vector3(0, idle, 0)
		if part[5] == "hand":
			# His hands trail behind (his back is -X), sliding right back when he runs.
			offset += Vector3(-trail, 0.1 * _run_amount, 0)
		var pose := rest + offset
		if part[5] == "hand" and float(part[6]) < 0.0 and not is_zero_approx(racket_phi):
			# Swinging the racket: the right hand goes round his body on an arc (front is +X, right is +Z).
			var arc := Vector3(SWING_RADIUS * sin(racket_phi), 0.0, SWING_RADIUS * cos(racket_phi)) - Vector3(0, 0, SWING_RADIUS)
			pose += arc
		if part[5] == "hand" and _carry_amount > 0.0:
			# Hands round to the front, hugging the package's sides (in model space).
			var hold := Vector3(ahead / MODEL_SCALE, (CARRY_HEIGHT - 0.2) / MODEL_SCALE + idle, float(part[6]) * -1.0 * (half_width / MODEL_SCALE + 0.55))
			pose = pose.lerp(hold, _carry_amount)
		node.position = pose


# The camera hangs behind the character and swings round him as you drag.
func _place_camera() -> void:
	if _camera == null:
		return
	var focus := global_position + Vector3(0, CAMERA_FOCUS * clampf(_height / STAND_HEIGHT, 0.8, 1.0), 0)
	var offset := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch) * Vector3(0, 0, CAMERA_DISTANCE)
	var wanted := focus + offset
	# Don't let walls or hills get between you and him: pull in if something is in the way.
	var query := PhysicsRayQueryParameters3D.create(focus, wanted)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		wanted = hit.position + (focus - wanted).normalized() * 0.6
	_camera.global_position = wanted
	_camera.look_at(focus)


# ---------------------------------------------------------------------------
# Footsteps
# ---------------------------------------------------------------------------
func _load_sounds() -> void:
	_load_water_sounds()
	# The soft rush of air while he runs (loops while you run).
	if ResourceLoader.exists(WHOOSH_PATH):
		var stream := load(WHOOSH_PATH) as AudioStreamOggVorbis
		if stream:
			stream.loop = true
			_whoosh_player = AudioStreamPlayer.new()
			_whoosh_player.stream = stream
			_whoosh_player.volume_db = -60.0
			add_child(_whoosh_player)


func _load_water_sounds() -> void:
	for i in WADE_COUNT:
		var path := "res://assets/sfx/water_wade_%d.ogg" % (i + 1)
		if ResourceLoader.exists(path):
			_wade_sounds.append(load(path))
	for i in SMALL_SPLASH_COUNT:
		var path := "res://assets/sfx/water_splash_small_%d.ogg" % (i + 1)
		if ResourceLoader.exists(path):
			_small_splashes.append(load(path))
	if ResourceLoader.exists("res://assets/sfx/water_splash_big.ogg"):
		_big_splash = load("res://assets/sfx/water_splash_big.ogg")
	if ResourceLoader.exists("res://assets/sfx/water_exit.ogg"):
		_exit_sound = load("res://assets/sfx/water_exit.ogg")
	# A few players, so a splash and the sloshing round it can overlap.
	for i in 4:
		var water_player := AudioStreamPlayer.new()
		add_child(water_player)
		_water_players.append(water_player)


func _play_water(stream: AudioStream, volume_db: float, pitch: float) -> void:
	if stream == null:
		return
	var water_player: AudioStreamPlayer = _water_players[_next_water]
	_next_water = (_next_water + 1) % _water_players.size()
	water_player.stream = stream
	water_player.volume_db = volume_db
	water_player.pitch_scale = pitch
	water_player.play()


# Landing in the water (called by the moat): the faster you land, the bigger the splash.
# A fall makes the deep heavy splash; a hop in makes a lighter, brighter one.
func water_splash(speed: float) -> void:
	var now := Engine.get_physics_frames()
	if now - _last_splash_tick < 30:
		return   # bobbing at the water's edge shouldn't splash again and again
	_last_splash_tick = now
	if speed >= BIG_SPLASH_SPEED and _big_splash:
		var heavy := clampf((speed - BIG_SPLASH_SPEED) / 20.0, 0.0, 1.0)
		_play_water(_big_splash, lerpf(-4.0, 0.0, heavy), lerpf(1.0, 0.88, heavy) * randf_range(0.97, 1.03))
		if not _small_splashes.is_empty():
			_play_water(_small_splashes[randi() % _small_splashes.size()], -9.0, 0.8)
	elif not _small_splashes.is_empty():
		if speed >= MEDIUM_SPLASH_SPEED:
			# The longer takes (the first is a quick light plop), a bit lower.
			_play_water(_small_splashes[1 + randi() % maxi(_small_splashes.size() - 1, 1)], -3.0, randf_range(0.88, 0.97))
		else:
			_play_water(_small_splashes[randi() % _small_splashes.size()], -9.0, randf_range(1.05, 1.2))


# Climbing back out of deeper water: the water pours off you.
func water_exit(depth: float) -> void:
	if depth > 0.8:
		_play_water(_exit_sound, -8.0, randf_range(0.95, 1.05))


# One step through water: light in the shallows, heavier and lower when it's deep or you run.
func _play_wade_step(depth: float, sprinting: bool) -> void:
	if _wade_sounds.is_empty():
		return
	var index := randi() % _wade_sounds.size()
	if index == _last_wade:
		index = (index + 1) % _wade_sounds.size()
	_last_wade = index
	var deep := clampf(depth / 2.5, 0.0, 1.0)
	var volume := lerpf(-9.0, -2.0, deep)
	var pitch := lerpf(1.1, 0.82, deep)
	if sprinting:
		volume += 3.0
		pitch *= 0.93
	if crouched:
		volume -= 6.0
	_play_water(_wade_sounds[index], volume + randf_range(-1.0, 1.0), pitch * randf_range(0.94, 1.08))


func _update_move_sounds(delta: float, moving: bool) -> void:
	var on_floor := is_on_floor()
	var flat_speed := Vector3(velocity.x, 0, velocity.z).length()
	var gliding := on_floor and moving and flat_speed > 2.0
	# (No footsteps: he glides. Only the water sloshes, and the wind rushes when he runs.)
	if gliding and water_depth > 0.15:
		_step_distance += flat_speed * delta
		if _step_distance >= WADE_STRIDE * (0.85 if sprinting else 1.0):
			_step_distance = 0.0
			_play_wade_step(water_depth, sprinting)
	else:
		_step_distance = maxf(_step_distance, WADE_STRIDE * 0.7)
	_was_on_floor = on_floor
	if _whoosh_player == null:
		return
	var running := gliding and sprinting and water_depth < 0.15 and flat_speed > 12.0
	_whoosh_amount = move_toward(_whoosh_amount, 1.0 if running else 0.0, delta * (3.0 if running else 4.0))
	if _whoosh_amount > 0.01:
		if not _whoosh_player.playing:
			_whoosh_player.play()
		_whoosh_player.volume_db = lerpf(-50.0, WHOOSH_DB, _whoosh_amount)
		_whoosh_player.pitch_scale = lerpf(0.9, 1.08, clampf(flat_speed / SPRINT_SPEED, 0.0, 1.0))
	elif _whoosh_player.playing:
		_whoosh_player.stop()