extends Node
# Background music for one area of the world (right now the field and the house).
# It fades in when the player is inside the area and fades out when they leave it,
# and loops seamlessly (the track's end is blended into its start when it's made).

const FADE_SECONDS := 3.0

var stream_path := "res://assets/music/main_area.ogg"
var volume_db := -14.0        # full volume for this track
var area_half_size := 320.0   # the area: a square this far each way from area_center
var area_center := Vector3.ZERO
var player: Node3D
var active := true            # off while the player is in another area (e.g. the town)
var gain := 1.0               # 0-1 (amplitude): the day and night songs crossfade with this

var _player: AudioStreamPlayer
var _level := 0.0             # 0 = silent, 1 = full


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	if not ResourceLoader.exists(stream_path):
		push_warning("Music not imported yet (%s)." % stream_path)
		return
	var stream: AudioStream = load(stream_path)
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_player.stream = stream
	_player.volume_db = -80.0
	_player.play()


func _inside() -> bool:
	if player == null or not active:
		return false
	var offset := player.global_position - area_center
	return absf(offset.x) <= area_half_size and absf(offset.z) <= area_half_size


func _process(delta: float) -> void:
	if _player.stream == null:
		return
	var target := 1.0 if _inside() else 0.0
	_level = move_toward(_level, target, delta / FADE_SECONDS)
	# Fade on a curve that sounds even to the ear.
	var quiet := _level <= 0.0 or gain <= 0.001
	_player.volume_db = -80.0 if quiet else lerpf(-60.0, volume_db, sqrt(_level)) + linear_to_db(gain)
	_player.stream_paused = quiet
