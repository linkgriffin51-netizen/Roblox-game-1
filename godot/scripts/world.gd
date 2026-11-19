extends Node3D
# The whole scene: sky, light, the field, the glass house round the platform, and the player.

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
const CosmeticsUI := preload("res://scripts/cosmetics_ui.gd")
const Cosmetics := preload("res://scripts/cosmetics.gd")
const FALL_LIMIT := -70.0

var _player: CharacterBody3D
var _sfx: Node
var _moat: Node3D
var _buddy: Node3D
var wallet: Node  # the player's stars (saved)


func _ready() -> void:
	_add_environment()
	wallet = Wallet.new()
	wallet.name = "Wallet"
	add_child(wallet)
	add_child(Field.new())
	add_child(House.new())
	_moat = Moat.new()
	add_child(_moat)
	_buddy = Buddy.new()
	_buddy.position = BUDDY_SPOT
	add_child(_buddy)
	add_child(Platform.new())
	_player = Player.new()
	add_child(_player)
	_respawn()
	# The player waits behind the start menu.
	_player.set_active(false)
	_moat.player = _player
	_buddy.player = _player
	_player.clicked.connect(_buddy.on_click)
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
	add_child(inventory_ui)
	# The field and house soundtrack (it only plays while you're in that area).
	var music := AreaMusic.new()
	music.player = _player
	add_child(music)
	# The buddy's shop (after he's given you the stars) and your wardrobe (press I).
	var cosmetics := CosmeticsUI.new()
	cosmetics.wallet = wallet
	cosmetics.player = _player
	cosmetics.sfx = _sfx
	add_child(cosmetics)
	_buddy.shop_requested.connect(cosmetics.open_shop)
	# Your stars, top left.
	var hud := StarHud.new()
	hud.wallet = wallet
	add_child(hud)


func _respawn() -> void:
	# Arrive in the middle, the camera looking toward +Z (like the Roblox version).
	_player.global_position = Vector3(0, 0.5, 0)
	_player.face(PI)
	_player.velocity = Vector3.ZERO


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < FALL_LIMIT:
		_respawn()


# The painted sky (see assets/source/sky/): a 360 degree panorama made from the artwork,
# with the rest of the sky filled in the same style.
const SKY_PATH := "res://assets/sky/sky_panorama.jpg"
const SKY_YAW_DEG := 0.0  # turns the painted sky round so the painting is straight ahead
# Direction from the player to the sun painted in the sky (so shadows fall away from it).
const SUN_DIRECTION := Vector3(0.613, 0.4916, 0.6185)


func _make_sky() -> Sky:
	var sky := Sky.new()
	if ResourceLoader.exists(SKY_PATH):
		var texture := load(SKY_PATH) as Texture2D
		if texture != null:
			var painted := PanoramaSkyMaterial.new()
			painted.panorama = texture
			sky.sky_material = painted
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
	environment.sky = _make_sky()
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
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -SUN_DIRECTION)
