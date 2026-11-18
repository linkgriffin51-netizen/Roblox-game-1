extends Node3D
# The whole scene: sky, light, the platform and the player.

const Platform := preload("res://scripts/platform.gd")
const Player := preload("res://scripts/player.gd")
const Menu := preload("res://scripts/menu.gd")
const UiSound := preload("res://scripts/ui_sound.gd")
const InventoryUI := preload("res://scripts/inventory_ui.gd")
const FALL_LIMIT := -70.0

var _player: CharacterBody3D
var _sfx: Node


func _ready() -> void:
	_add_environment()
	add_child(Platform.new())
	_player = Player.new()
	add_child(_player)
	_respawn()
	# The player waits behind the start menu.
	_player.set_active(false)
	_sfx = UiSound.new()
	add_child(_sfx)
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


func _respawn() -> void:
	# Arrive in the middle, looking toward +Z (like the Roblox version).
	_player.global_position = Vector3(0, 0.5, 0)
	_player.rotation = Vector3(0, PI, 0)
	_player.velocity = Vector3.ZERO


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < FALL_LIMIT:
		_respawn()


func _add_environment() -> void:
	# Soft, bright sky.
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color8(95, 160, 235)
	sky_material.sky_horizon_color = Color8(200, 226, 250)
	sky_material.ground_horizon_color = Color8(200, 226, 250)
	sky_material.ground_bottom_color = Color8(150, 190, 235)
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color8(200, 226, 250)
	environment.fog_density = 0.0008
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.45
	sun.shadow_enabled = true
	add_child(sun)
