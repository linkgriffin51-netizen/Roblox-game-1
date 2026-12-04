extends Node3D
# The whole scene: sky, light, the player, and the two areas: the hub (the field, the glass
# house, the moat, the buddy and the delivery truck) and the town (built the first time you
# drive there). Only the area you're in is in the scene tree; the other waits on the side.

const Platform := preload("res://scripts/platform.gd")
const House := preload("res://scripts/house.gd")
const Field := preload("res://scripts/field.gd")
const Moat := preload("res://scripts/moat.gd")
const Buddy := preload("res://scripts/buddy.gd")
const BUDDY_SPOT := Vector3(10.0, -0.35, -48.0)  # outside, by the water at the end of the bridge
const Player := preload("res://scripts/player.gd")
const Menu := preload("res://scripts/menu.gd")
const UiSound := preload("res://scripts/ui_sound.gd")
const InventoryUI := preload("res://scripts/inventory_ui.gd")
const AreaMusic := preload("res://scripts/area_music.gd")
const Wallet := preload("res://scripts/wallet.gd")
const StarHud := preload("res://scripts/star_hud.gd")
const StaminaHud := preload("res://scripts/stamina_hud.gd")
const CosmeticsUI := preload("res://scripts/cosmetics_ui.gd")
const Cosmetics := preload("res://scripts/cosmetics.gd")
const Lantern := preload("res://scripts/lantern.gd")
const Racket := preload("res://scripts/racket.gd")
const GravityGun := preload("res://scripts/gravity_gun.gd")
const TouchControls := preload("res://scripts/touch_controls.gd")
const PerfOverlay := preload("res://scripts/perf_overlay.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const DayNight := preload("res://scripts/day_night.gd")
const PerformanceMode := preload("res://scripts/performance_mode.gd")
const Truck := preload("res://scripts/truck.gd")
const Town := preload("res://scripts/town.gd")
const TravelScreen := preload("res://scripts/travel_screen.gd")
const NpcChat := preload("res://scripts/llm/npc_chat.gd")
const NpcChatUI := preload("res://scripts/llm/npc_chat_ui.gd")
const CHAT_RANGE := 7.0     # how close you need to be to a customer to chat
const TRUCK_SPOT := Vector3(-17.0, -0.35, -57.0)   # left of the bridge as you come out of the house
const HUB_RETURN_SPOT := Vector3(-8.0, 0.5, -50.0)  # where you step out of the truck at home
const FALL_LIMIT := -70.0

var _player: CharacterBody3D
var _sfx: Node
var _moat: Node3D
var _buddy: Node3D
var wallet: Node  # the player's stars (saved)
var _hub: Node3D
var _town: Node3D
var _hub_truck: Node3D
var npc_chat: Node        # the characters' chat brain (scripts/llm/npc_chat.gd)
var chat_ui: CanvasLayer
var _music: Node
var _music_night: Node
var _town_music: Node
var _in_town := false
var _sky_material: ShaderMaterial
var _sky: Sky
var _environment: Environment
var _sun: DirectionalLight3D
var _day_night: Node
var _travelling := false


func _ready() -> void:
	DayNight.ensure_globals()
	_add_environment()
	wallet = Wallet.new()
	wallet.name = "Wallet"
	add_child(wallet)
	_hub = Node3D.new()
	_hub.name = "Hub"
	add_child(_hub)
	var field := Field.new()
	_hub.add_child(field)
	_hub.add_child(House.new())
	_moat = Moat.new()
	_moat.spring = field.spring
	_hub.add_child(_moat)
	_buddy = Buddy.new()
	_buddy.position = BUDDY_SPOT
	_hub.add_child(_buddy)
	_hub.add_child(Platform.new())
	_player = Player.new()
	add_child(_player)
	_respawn()
	# The player waits behind the start menu.
	_player.set_active(false)
	_moat.player = _player
	_buddy.player = _player
	# (you talk to him with the Interact button: see interact())
	# The delivery truck: click it to drive to town.
	_hub_truck = Truck.new()
	_hub_truck.position = TRUCK_SPOT
	_hub_truck.rotation.y = PI / 2.0   # nose pointing away from the house (-Z)
	_hub_truck.player = _player
	_hub.add_child(_hub_truck)
	_hub_truck.travel_requested.connect(_travel.bind(true))
	Cosmetics.apply(_player, wallet)   # the colour you were wearing last time
	_sfx = UiSound.new()
	add_child(_sfx)
	_buddy.sfx = _sfx
	_buddy.wallet = wallet
	var menu := Menu.new()
	menu.sfx = _sfx
	add_child(menu)
	menu.finished.connect(_on_menu_finished)


func _on_menu_finished() -> void:
	_player.set_active(true)
	var inventory_ui := InventoryUI.new()
	inventory_ui.player = _player
	inventory_ui.sfx = _sfx
	inventory_ui.wallet = wallet
	add_child(inventory_ui)
	# The day-night cycle (5 minutes of day, 5 of night, with 30 second fades): it starts now.
	_day_night = DayNight.new()
	_day_night.name = "DayNight"
	_day_night.environment = _environment
	_day_night.sky = _sky
	_day_night.sky_material = _sky_material
	_day_night.sun = _sun
	add_child(_day_night)
	# F3 shows or hides a small performance read-out (fps, draw calls, resolution).
	add_child(PerfOverlay.new())
	# Esc: the pause menu (resume, performance mode, quit to the desktop). Performance mode
	# is off unless you switched it on before.
	PerformanceMode.apply(get_viewport(), PerformanceMode.is_saved_on(wallet))
	var pause_menu := PauseMenu.new()
	pause_menu.wallet = wallet
	pause_menu.player = _player
	pause_menu.sfx = _sfx
	pause_menu.world = self
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	# The lantern: hangs on your hip while it's in your hotbar (F to light it).
	var lantern := Lantern.new()
	lantern.player = _player
	lantern.inventory = inventory_ui.inventory
	lantern.sfx = _sfx
	lantern.name = "Lantern"
	add_child(lantern)
	# The tennis racket: held in his right hand while its hotbar slot is selected (R swings).
	var racket := Racket.new()
	racket.player = _player
	racket.inventory = inventory_ui.inventory
	racket.hotbar = inventory_ui.hotbar
	racket.sfx = _sfx
	racket.name = "Racket"
	add_child(racket)

	# The gravity gun: held in his right hand while its slot is selected (hold the left mouse).
	var gravity_gun := GravityGun.new()
	gravity_gun.player = _player
	gravity_gun.inventory = inventory_ui.inventory
	gravity_gun.hotbar = inventory_ui.hotbar
	gravity_gun.sfx = _sfx
	gravity_gun.name = "GravityGun"
	add_child(gravity_gun)
	# The field and house soundtrack (it only plays while you're in that area).
	_music = AreaMusic.new()
	_music.player = _player
	add_child(_music)
	# The night version of the same song: it takes over from the day song as the sky fades
	# to night (day_night.gd crossfades their `gain`), and it's only for the field and the house too.
	_music_night = AreaMusic.new()
	_music_night.stream_path = "res://assets/music/main_area_night.ogg"
	_music_night.volume_db = -12.5
	_music_night.gain = 0.0
	_music_night.player = _player
	add_child(_music_night)
	_day_night.music_day = _music
	_day_night.music_night = _music_night
	# The town has its own livelier, mall-style soundtrack (only plays while you're there).
	_town_music = AreaMusic.new()
	_town_music.stream_path = "res://assets/music/town_area.ogg"
	_town_music.player = _player
	_town_music.active = false
	add_child(_town_music)
	# The buddy's shop (after he's given you the stars) and your wardrobe (press I).
	var cosmetics := CosmeticsUI.new()
	cosmetics.wallet = wallet
	cosmetics.player = _player
	cosmetics.sfx = _sfx
	cosmetics.inventory = inventory_ui.inventory
	add_child(cosmetics)
	_buddy.shop_requested.connect(cosmetics.open_shop)
	# Chatting with the characters in your own words (the Chat button, or C): the replies come
	# from the Gemma 3 language model running on the phone's GPU (scripts/llm/).
	npc_chat = NpcChat.new()
	npc_chat.name = "NpcChat"
	npc_chat.day_night = _day_night
	add_child(npc_chat)
	chat_ui = NpcChatUI.new()
	chat_ui.name = "ChatWindow"
	chat_ui.brain = npc_chat
	chat_ui.player = _player
	chat_ui.sfx = _sfx
	chat_ui.keep_playing = [_music, _music_night, _town_music, _sfx]
	add_child(chat_ui)
	npc_chat.auto_start()   # (downloads the model the first time, loads it every time)
	# On a touchscreen (iPhone / iPad): a joystick, buttons, drag to look, tap to click.
	if TouchControls.wanted():
		var touch := TouchControls.new()
		touch.player = _player
		touch.inventory = inventory_ui.inventory
		touch.hotbar = inventory_ui.hotbar
		touch.gravity_gun = gravity_gun
		touch.shop = cosmetics
		touch.inventory_ui = inventory_ui
		touch.pause_menu = pause_menu
		touch.chat_ui = chat_ui
		chat_ui.hide_while_open.append(touch)
		touch.world = self
		touch.name = "TouchControls"
		add_child(touch)
	# Your stamina, bottom left.
	var stamina_hud := StaminaHud.new()
	stamina_hud.player = _player
	add_child(stamina_hud)
	# Your stars, top left.
	var hud := StarHud.new()
	hud.wallet = wallet
	add_child(hud)


func _respawn() -> void:
	if _in_town:
		_player.global_position = Town.SPAWN
		_player.face(Town.SPAWN_YAW)
	else:
		# Arrive in the middle, the camera looking toward +Z (like the Roblox version).
		_player.global_position = Vector3(0, 0.5, 0)
		_player.face(PI)
	_player.velocity = Vector3.ZERO


# ---------------------------------------------------------------------------
# The Interact button (or E): the only way to talk to the buddy, use the truck and handle
# packages (tapping things in the world does nothing). It does whatever is closest:
#   hub:  talk to the buddy (then Next / Shop / Bye), or drive the truck to town;
#   town: take a package from the truck, pick one up, deliver one to a customer, or (once every
#         customer has theirs, or the truck is empty) drive home.
# ---------------------------------------------------------------------------
func interact() -> void:
	match _interact_target():
		"buddy":
			_buddy.interact()
		"truck":
			_travel(true)
		"package":
			_town.delivery.do_action()
		"home":
			_travel(false)


# The word on the Interact button right now ("" = nothing to do here).
func interact_label() -> String:
	match _interact_target():
		"buddy":
			return _buddy.interact_label()
		"truck":
			return "Drive"
		"home":
			return "Home"
		"package":
			var action: String = _town.delivery.current_action()
			if action.begins_with("take"):
				return "Take"
			if action.begins_with("pick"):
				return "Pick up"
			return "Deliver"
	return ""


func _interact_target() -> String:
	if _travelling or _player == null or _player.input_locked:
		return ""
	if not _in_town:
		var buddy_distance: float = _buddy.distance_to_player() if _buddy.can_interact() else INF
		if _buddy._talking:
			return "buddy"
		var truck_distance: float = _hub_truck.global_position.distance_to(_player.global_position) if _hub_truck.near_player() else INF
		if buddy_distance < INF and buddy_distance <= truck_distance:
			return "buddy"
		if truck_distance < INF:
			return "truck"
		return ""
	if _town == null or _town.delivery == null:
		return ""
	if _town.truck.near_player() and _town.delivery.can_go_home() and _player.carrying == null:
		return "home"
	if _town.delivery.current_action() != "":
		return "package"
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		if _interact_target() != "":
			get_viewport().set_input_as_handled()
			interact()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		if chat_target() != "":
			get_viewport().set_input_as_handled()
			open_chat()


# ---------------------------------------------------------------------------
# The Chat button (or C): talk to the buddy or a town customer in your own words.
# ---------------------------------------------------------------------------
# The id of the character you can chat with right now (npc_personas.gd), or "".
func chat_target() -> String:
	return _chat_who()[0]


func open_chat() -> void:
	var who: Array = _chat_who()
	if who[0] != "" and chat_ui:
		chat_ui.open(who[0], who[1])


func _chat_who() -> Array:
	if _travelling or _player == null or _player.input_locked or chat_ui == null or chat_ui.is_open():
		return ["", null]
	if not _in_town:
		if _buddy and _buddy.is_inside_tree() and _buddy._near_player():
			return ["buddy", _buddy]
		return ["", null]
	if _town == null:
		return ["", null]
	var best: Node3D = null
	var best_d := CHAT_RANGE
	for c in _town._customers:
		var d: float = c.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = c
	if best == null:
		return ["", null]
	return ["customer_" + String(best.name).trim_prefix("Customer_"), best]


func _process(_delta: float) -> void:
	# The town's truck only offers to drive home once the route is done.
	if _in_town and _town and _town.delivery:
		_town.truck.enabled = _town.delivery.can_go_home()


# The truck: the bubbly start-up sound, the loading screen with the truck driving
# across, and the areas swap while the screen covers the world.
func _travel(to_town: bool) -> void:
	if _travelling or to_town == _in_town:
		return
	if _player.carrying:
		if _town and _town.delivery:
			_town.delivery.hud.notify("Hands full!", "Put the package down before you drive home.", 3.0)
		return
	_travelling = true
	_player.set_active(false)
	var screen := TravelScreen.new()
	add_child(screen)
	screen.start("town" if to_town else "home", _switch_area.bind(to_town))
	await screen.finished
	_player.set_active(true)
	_travelling = false


# The area waiting out of the tree isn't freed with the scene, so free it ourselves.
func _exit_tree() -> void:
	for area in [_hub, _town]:
		if area and not area.is_inside_tree():
			area.free()


func _switch_area(to_town: bool) -> void:
	_in_town = to_town
	if to_town:
		if _town == null:
			_town = Town.new()
			_town.name = "Town"
			_town.player = _player
			_town.wallet = wallet
		remove_child(_hub)
		add_child(_town)
		_respawn()
		_town.delivery.start_route()
	else:
		remove_child(_town)
		add_child(_hub)
		_player.global_position = HUB_RETURN_SPOT
		_player.face(0.0)
		_player.velocity = Vector3.ZERO
	_player.set_water_depth(0.0)
	if _music:
		_music.active = not to_town
	if _music_night:
		_music_night.active = not to_town
	if _town_music:
		_town_music.active = to_town


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < FALL_LIMIT:
		_respawn()


# The painted sky (see assets/source/sky/): a 360 degree panorama made from the artwork,
# with the rest of the sky filled in the same style.
const SKY_PATH := "res://assets/sky/sky_panorama.jpg"
const NIGHT_SKY_PATH := "res://assets/sky/sky_panorama_night.jpg"
const SKY_SHADER := preload("res://shaders/day_night_sky.gdshader")
const SKY_YAW_DEG := 0.0  # turns the painted sky round so the painting is straight ahead
# Direction from the player to the sun painted in the sky (so shadows fall away from it).
const SUN_DIRECTION := Vector3(0.613, 0.4916, 0.6185)


func _make_sky() -> Sky:
	var sky := Sky.new()
	if ResourceLoader.exists(SKY_PATH) and ResourceLoader.exists(NIGHT_SKY_PATH):
		var day := load(SKY_PATH) as Texture2D
		var night := load(NIGHT_SKY_PATH) as Texture2D
		if day != null and night != null:
			# The day and night panoramas, faded into each other by day_night.gd.
			_sky_material = ShaderMaterial.new()
			_sky_material.shader = SKY_SHADER
			_sky_material.set_shader_parameter("day_sky", day)
			_sky_material.set_shader_parameter("night_sky", night)
			_sky_material.set_shader_parameter("night", 0.0)
			sky.sky_material = _sky_material
			sky.radiance_size = Sky.RADIANCE_SIZE_32  # the sky only needs to be looked at, not to light things
			return sky
	# No painting found: a plain soft blue sky.
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color8(95, 160, 235)
	sky_material.sky_horizon_color = Color8(200, 226, 250)
	sky_material.ground_horizon_color = Color8(200, 226, 250)
	sky_material.ground_bottom_color = Color8(150, 190, 235)
	sky.sky_material = sky_material
	return sky


func _add_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	_sky = _make_sky()
	environment.sky = _sky
	_environment = environment
	environment.sky_rotation = Vector3(0, deg_to_rad(SKY_YAW_DEG), 0)
	# Soft even light from every side (not taken from the painting, so the platform keeps its colour).
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.80, 0.88, 1.0)
	environment.ambient_light_energy = 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.9  # the painted sun is lower than the old one, so a little stronger
	sun.shadow_enabled = true
	_sun = sun
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -SUN_DIRECTION)
