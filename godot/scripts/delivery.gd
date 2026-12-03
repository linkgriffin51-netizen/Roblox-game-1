extends Node
# The delivery route in town. Each visit is one route: the truck holds as many packages as
# there are houses plus four. Walk up to the truck and take one (it gets a random weight,
# 1-100 lbs, and a random colour), carry it to a customer on their porch and hand it over:
# they pay you in stars for how quickly it got there and how battered it is.
#  - Heavy packages slow you down, drain stamina faster when you run, and you can't jump.
#    Just holding one tires you too (in proportion to its weight, but much slower than running).
#  - Run out of stamina while carrying and the same timing skill check starts: hit it and you
#    set the package down safely (no damage); miss it and it tumbles (a damage point).
#    Pick it up again from the ground. It survives three tumbles; the fourth bursts it.
#    You need a little stamina left (MIN_STAMINA_TO_LIFT) to lift a package.
#  - Tab: put it down on purpose, with the same timing skill check. Hit it and you set it down
#    gently; miss and it tumbles.
#  - Every customer served: a notification sends you home. Run out of packages before
#    everyone's served: a notification tells you to head home and try again later.
# Everything resets when you next drive to town (start_route).

const Package := preload("res://scripts/package.gd")
const SkillCheck := preload("res://scripts/skill_check.gd")
const DeliveryHud := preload("res://scripts/delivery_hud.gd")
const StarCoin := preload("res://scripts/star_coin.gd")

const EXTRA_PACKAGES := 4
const TRUCK_RANGE := 17.0
const PICKUP_RANGE := 6.5
const DELIVER_RANGE := 11.0
const MIN_STAMINA_TO_LIFT := 0.1   # (a tenth of the bar)
const BASE_STARS := 30
const ON_TIME := 45.0          # seconds: full pay up to here...
const LATE := 150.0            # ...dropping to LATE_PAY by here
const LATE_PAY := 0.35
const DAMAGE_PAY := [1.0, 0.7, 0.45, 0.25]   # by number of tumbles
const SOUNDS := ["package_take", "package_put", "package_drop", "package_break", "skill_start",
	"skill_success", "skill_fail", "deliver", "route_complete", "out_of_packages", "star_collect"]

var player: Node3D
var wallet: Node
var truck: Node3D
var area: Node3D                  # the town (loose packages live here)
var customers: Array = []         # customer nodes

var hud: CanvasLayer
var _check: CanvasLayer
var _sounds := {}
var _audio: Array = []
var _next_audio := 0
var _clock := 0.0
var _left := 0
var _delivered := {}               # customer -> package
var _loose: Array = []             # packages on the ground
var _done_notified := false
var _empty_notified := false
var _action := ""
var _action_target: Node = null
var _flights: Array = []


func _ready() -> void:
	hud = DeliveryHud.new()
	add_child(hud)
	hud.action_pressed.connect(_do_action)
	_check = SkillCheck.new()
	add_child(_check)
	_check.finished.connect(_on_check_finished)
	for key in SOUNDS:
		var path := "res://assets/sfx/%s.ogg" % key
		if ResourceLoader.exists(path):
			_sounds[key] = load(path)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_audio.append(p)
	if player and player.has_signal("ran_out_while_carrying"):
		player.ran_out_while_carrying.connect(_on_ran_out)


func _play(key: String, volume_db := -4.0, pitch := 1.0) -> void:
	if not _sounds.has(key):
		return
	var p: AudioStreamPlayer = _audio[_next_audio]
	_next_audio = (_next_audio + 1) % _audio.size()
	p.stream = _sounds[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


# A fresh route (called each time you arrive in town).
func start_route() -> void:
	for package in _loose:
		if is_instance_valid(package):
			package.queue_free()
	for customer in _delivered:
		var package: Node = _delivered[customer]
		if is_instance_valid(package):
			package.queue_free()
	_loose.clear()
	_delivered.clear()
	_left = customers.size() + EXTRA_PACKAGES
	_done_notified = false
	_empty_notified = false
	_clock = 0.0
	_update_route()


func _update_route() -> void:
	hud.set_route(_delivered.size(), customers.size(), _left)
	hud.set_carried(player.carrying if player else null)


func _process(delta: float) -> void:
	_clock += delta
	_fly_stars(delta)
	if player == null:
		return
	# Which action is on offer right now?
	var action := ""
	var target: Node = null
	if _check.is_active():
		action = ""
	elif player.carrying:
		var best := DELIVER_RANGE
		for customer in customers:
			if _delivered.has(customer):
				continue
			var d := _flat_distance(customer.global_position, player.global_position)
			if d < best:
				best = d
				target = customer
		if target:
			action = "deliver package"
	else:
		var best := PICKUP_RANGE
		for package in _loose:
			if not is_instance_valid(package) or package.has_meta("gun_held"):
				continue
			var d: float = package.global_position.distance_to(player.global_position + Vector3(0, 1.5, 0))
			if d < best:
				best = d
				target = package
		if target:
			action = "pick up package  (%d lbs)" % target.weight
		elif _left > 0 and not _done_notified and truck and _flat_distance(truck.global_position, player.global_position) < TRUCK_RANGE:
			action = "take package"
	_action = action
	_action_target = target
	hud.set_prompt(action)
	_check_route_end()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		if player and player.carrying and not _check.is_active() and player.process_mode != Node.PROCESS_MODE_DISABLED:
			get_viewport().set_input_as_handled()
			_start_check()


# What the Interact button would do here ("" = nothing): "take package", "pick up package (N lbs)"
# or "deliver package".
func current_action() -> String:
	return _action


func do_action() -> void:
	_do_action()


# The truck drives you home once every customer has their package (or the truck is empty and
# nothing is left to deliver).
func can_go_home() -> bool:
	return _done_notified or _empty_notified


func _do_action() -> void:
	if _action == "take package":
		_take_package()
	elif _action.begins_with("pick up") and is_instance_valid(_action_target):
		_pick_up(_action_target)
	elif _action == "deliver package" and _action_target:
		_deliver(_action_target)


# You need a little breath left to lift a package (otherwise you'd be out of stamina at once).
func _too_tired() -> bool:
	if player.stamina < MIN_STAMINA_TO_LIFT:
		hud.notify("Too tired!", "Catch your breath for a moment before you lift a package.", 2.5)
		return true
	return false


func _take_package() -> void:
	if _left <= 0 or player.carrying or _too_tired():
		return
	_left -= 1
	var package := Package.new()
	# A random bright glossy colour every time.
	var tint := Color.from_hsv(randf(), randf_range(0.5, 0.8), randf_range(0.85, 1.0))
	package.setup(randi_range(1, 100), tint, _clock)
	player.hold(package)
	package.grow()
	_play("package_take", -3.0)
	_update_route()


func _pick_up(package: Node) -> void:
	if player.carrying or _too_tired():
		return
	_loose.erase(package)
	player.hold(package)
	package.grow()
	_play("package_take", -6.0, 1.15)
	_update_route()


# Out of the hands and onto the ground: gently, or tumbling (a damage point).
func _drop(tumble: bool) -> void:
	var package: Node3D = player.release()
	if package == null:
		return
	var at := package.transform
	area.add_child(package)
	package.global_transform = at
	package.set_carried(false)
	var forward := Vector3(cos(player.facing()), 0, -sin(player.facing()))
	if tumble:
		if not package.damage():
			_burst(package)
			_update_route()
			return
		package.apply_central_impulse((forward * 4.0 + Vector3(randf_range(-2, 2), 5.0, randf_range(-2, 2))) * package.mass)
		package.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * package.mass * 6.0)
		_play("package_drop", -3.0)
		var left: int = Package.MAX_DROPS - package.drops
		var warning := "It can take %d more tumble%s." % [left, "" if left == 1 else "s"] if left > 0 else "One more tumble and it will burst!"
		hud.notify("Whoops!", "The package tumbled out of your hands. Walk up and pick it up again. " + warning, 3.5)
	else:
		# Set it on the ground in front of you.
		var ground := _ground_below(package.global_position)
		package.global_position = Vector3(package.global_position.x, ground + package.size.y / 2.0 + 0.05, package.global_position.z)
		package.rotation = Vector3(0, package.rotation.y, 0)
		_play("package_put", -3.0)
	_loose.append(package)
	_update_route()


func _ground_below(from: Vector3) -> float:
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from + Vector3(0, 2, 0), from - Vector3(0, 30, 0))
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	return hit.position.y if hit else player.global_position.y


# Too many tumbles: it bursts into bubbles.
func _burst(package: Node3D) -> void:
	var at := package.global_position
	var bubbles := CPUParticles3D.new()
	bubbles.one_shot = true
	bubbles.amount = 40
	bubbles.lifetime = 1.2
	bubbles.explosiveness = 0.95
	bubbles.direction = Vector3.UP
	bubbles.spread = 70.0
	bubbles.initial_velocity_min = 4.0
	bubbles.initial_velocity_max = 10.0
	bubbles.gravity = Vector3(0, 3.0, 0)
	bubbles.scale_amount_min = 0.4
	bubbles.scale_amount_max = 1.1
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(package.color.r, package.color.g, package.color.b, 0.55)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.05
	material.emission_enabled = true
	material.emission = package.color
	material.emission_energy_multiplier = 0.4
	sphere.material = material
	bubbles.mesh = sphere
	area.add_child(bubbles)
	bubbles.global_position = at
	bubbles.emitting = true
	get_tree().create_timer(2.0).timeout.connect(bubbles.queue_free)
	package.queue_free()
	_play("package_break", -2.0)
	hud.notify("The package burst!", "It took one tumble too many. Grab another from the truck.", 3.5)


# Out of stamina with a package in your hands: the same timing check as pressing Tab.
# Hit it and you set the package down safely (no damage); miss it and it tumbles.
func _on_ran_out() -> void:
	if player.carrying and not _check.is_active():
		hud.notify("Out of breath!", "Quick, set it down gently: tap when the marker is in the green.", 3.0)
		_start_check()


func _start_check() -> void:
	player.input_locked = true
	_check.start(player.carrying.weight)
	_play("skill_start", -6.0)


func _on_check_finished(success: bool) -> void:
	player.input_locked = false
	_play("skill_success" if success else "skill_fail", -4.0)
	if player.carrying:
		_drop(not success)


# Hand it over: it moves down onto the porch beside them, and they pay in stars.
func _deliver(customer: Node3D) -> void:
	var package: Node3D = player.release()
	if package == null:
		return
	var at := package.transform
	var house: Node3D = customer.get_parent()
	house.add_child(package)
	package.global_transform = at
	package.set_resting()
	var spot: Vector3 = customer.position + Vector3(1.9, -1.8 + package.size.y / 2.0, -1.4)
	var tween := package.create_tween().set_parallel(true)
	tween.tween_property(package, "position", spot, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(package, "rotation", Vector3.ZERO, 0.6)
	_delivered[customer] = package
	var elapsed: float = _clock - package.pulled_at
	var time_pay := 1.0 - clampf((elapsed - ON_TIME) / (LATE - ON_TIME), 0.0, 1.0) * (1.0 - LATE_PAY)
	var damage_pay: float = DAMAGE_PAY[mini(package.drops, DAMAGE_PAY.size() - 1)]
	var stars := maxi(3, roundi(BASE_STARS * time_pay * damage_pay))
	_give_stars(customer.global_position + Vector3(0, 3, 0), stars)
	if customer.has_method("cheer"):
		customer.cheer()
	_play("deliver", -3.0)
	var timing := "right on time" if elapsed <= ON_TIME else ("a little late" if time_pay > 0.7 else "late")
	var state := "in perfect shape" if package.drops == 0 else ("with %d tumble%s" % [package.drops, "" if package.drops == 1 else "s"])
	hud.notify("Delivered!  +%d stars" % stars, "%d lbs, %s (%d s), %s." % [package.weight, timing, roundi(elapsed), state], 3.5)
	_update_route()


func _check_route_end() -> void:
	if not _done_notified and customers.size() > 0 and _delivered.size() >= customers.size():
		_done_notified = true
		_play("route_complete", -2.0)
		hud.notify("Every customer has their package!", "Great job. Head back to the truck and drive home.", 6.0)
		return
	var any_loose := false
	for package in _loose:
		if is_instance_valid(package):
			any_loose = true
	if not _empty_notified and not _done_notified and _left <= 0 and player.carrying == null and not any_loose:
		_empty_notified = true
		_play("out_of_packages", -3.0)
		hud.notify("Out of packages", "The truck is empty and %d customer%s still waiting. Head home for now and try again later." % [customers.size() - _delivered.size(), " is" if customers.size() - _delivered.size() == 1 else "s are"], 6.0)


# Stars fly from the customer to you; each adds to your wallet as it lands.
func _give_stars(from: Vector3, amount: int) -> void:
	var count := mini(amount, 12)
	for i in count:
		var value := amount / count + (1 if i < amount % count else 0)
		var star := StarCoin.make()
		star.visible = false
		star.top_level = true
		add_child(star)
		var burst := Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1)).normalized()
		_flights.append({"node": star, "value": value, "age": 0.0, "delay": i * 0.06,
			"duration": randf_range(0.7, 0.95), "start": from + burst * 0.5,
			"lift": burst * randf_range(2.5, 4.0) + Vector3(0, 2.5, 0), "spin": randf_range(5.0, 9.0), "index": i})


func _fly_stars(delta: float) -> void:
	if _flights.is_empty():
		return
	var target := player.global_position + Vector3(0, 3.0, 0)
	for flight in _flights.duplicate():
		flight["age"] += delta
		var star: MeshInstance3D = flight["node"]
		var t: float = (flight["age"] - flight["delay"]) / flight["duration"]
		if t < 0.0:
			continue
		star.visible = true
		if t >= 1.0:
			if wallet:
				wallet.add(flight["value"])
			_play("star_collect", -11.0, minf(1.0 + flight["index"] * 0.04, 1.6))
			star.queue_free()
			_flights.erase(flight)
			continue
		var e := t * t * (3.0 - 2.0 * t)
		var start: Vector3 = flight["start"]
		var control: Vector3 = (start + target) * 0.5 + flight["lift"]
		star.global_position = start.lerp(control, e).lerp(control.lerp(target, e), e)
		star.rotation = Vector3(0.25, flight["age"] * flight["spin"], 0.0)
		var grow := clampf(t / 0.15, 0.0, 1.0)
		var shrink := clampf((1.0 - t) / 0.2, 0.0, 1.0)
		star.scale = Vector3.ONE * (0.4 + 1.1 * grow) * (0.35 + 0.65 * shrink)
