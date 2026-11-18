extends Node
# Frutiger Aero interface sounds: one soft glass click (pitched up, down or quiet for
# different jobs) and a dreamy startup chime for the menu.

const CLICK_PATH := "res://assets/sfx/ui_click.ogg"
const STARTUP_PATH := "res://assets/sfx/startup_chime.ogg"

var _click: AudioStream
var _startup: AudioStream
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _startup_player: AudioStreamPlayer


func _ready() -> void:
	if ResourceLoader.exists(CLICK_PATH):
		_click = load(CLICK_PATH)
	if ResourceLoader.exists(STARTUP_PATH):
		_startup = load(STARTUP_PATH)
	# A few players, taking turns, so quick clicks overlap instead of cutting off.
	for i in 4:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_startup_player = AudioStreamPlayer.new()
	_startup_player.volume_db = -7.0
	add_child(_startup_player)


# A click. pitch > 1 is brighter, < 1 is lower and softer; volume_db is relative.
func click(pitch: float = 1.0, volume_db: float = -9.0) -> void:
	if _click == null:
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _click
	player.pitch_scale = pitch * randf_range(0.97, 1.03)
	player.volume_db = volume_db
	player.play()


func startup() -> void:
	if _startup == null:
		return
	_startup_player.stream = _startup
	_startup_player.play()
