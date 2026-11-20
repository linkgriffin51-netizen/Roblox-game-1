extends Node
# The day-night cycle. One full cycle is 10 minutes: 5 minutes of day, then 5 of night.
# The last 30 seconds of each phase fade into the next one: the sky fades from the day
# panorama into the night panorama (or back), and the lighting of the whole world fades
# with it (sun -> moonlight, bright blue ambient -> deep night blue).
#
#   0:00 - 4:30   full day
#   4:30 - 5:00   fading to night           (the day sky dissolves into the night sky)
#   5:00 - 9:30   full night
#   9:30 - 10:00  fading back to day
#
# It starts at the beginning of the day. The game pausing (Esc) pauses the clock too.

const DAY_SECONDS := 300.0
const NIGHT_SECONDS := 300.0
const FADE_SECONDS := 30.0

const GLOBAL_NIGHT := "night_amount"   # a shader value other shaders can read (0 day, 1 night)

# The look of the day (these are the numbers the game always used) and of the night.
const DAY_LIGHT_COLOR := Color(1.0, 1.0, 1.0)
const DAY_LIGHT_ENERGY := 0.9
const DAY_AMBIENT_COLOR := Color(0.80, 0.88, 1.0)
const DAY_AMBIENT_ENERGY := 0.5
const NIGHT_LIGHT_COLOR := Color(0.56, 0.68, 1.0)    # moonlight: cool blue
const NIGHT_LIGHT_ENERGY := 0.38
const NIGHT_AMBIENT_COLOR := Color(0.22, 0.32, 0.78)
const NIGHT_AMBIENT_ENERGY := 0.30
# Where the sun and the moon are painted in the skies (almost the same spot).
const SUN_DIRECTION := Vector3(0.613, 0.4916, 0.6185)
const MOON_DIRECTION := Vector3(0.607, 0.4805, 0.633)

var environment: Environment
var sky: Sky
var sky_material: ShaderMaterial
var sun: DirectionalLight3D
var music_day: Node     # the hub's day song and night song (area_music.gd): crossfaded with the sky
var music_night: Node

var time := 0.0             # seconds into the 10 minute cycle (0 = the start of the day)
var night_amount := 0.0     # 0 = full day ... 1 = full night
var _extra_radiance_frames := 0


# Make the shader value that dims the glowing glass at night. (Needs to exist before any
# shader that reads it is used, so the world calls this first thing.)
static var _globals_added := false


static func ensure_globals() -> void:
	if _globals_added:
		return
	_globals_added = true
	RenderingServer.global_shader_parameter_add(GLOBAL_NIGHT, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)


func cycle_length() -> float:
	return DAY_SECONDS + NIGHT_SECONDS


# 0..1 for a time in the cycle (smooth fades, so there is no sudden change).
static func night_at(t: float) -> float:
	t = fposmod(t, DAY_SECONDS + NIGHT_SECONDS)
	if t < DAY_SECONDS:
		var into_fade := t - (DAY_SECONDS - FADE_SECONDS)
		return smoothstep(0.0, 1.0, into_fade / FADE_SECONDS) if into_fade > 0.0 else 0.0
	var left := (DAY_SECONDS + NIGHT_SECONDS) - t
	return smoothstep(0.0, 1.0, left / FADE_SECONDS) if left < FADE_SECONDS else 1.0


# "day" or "night", and how long until the fade into the next phase begins.
func describe() -> String:
	var t := fposmod(time, cycle_length())
	var in_day := t < DAY_SECONDS
	var until_fade := (DAY_SECONDS - FADE_SECONDS - t) if in_day else (cycle_length() - FADE_SECONDS - t)
	var fading := until_fade <= 0.0
	var phase := ("dusk" if in_day else "dawn") if fading else ("day" if in_day else "night")
	var left := (DAY_SECONDS - t) if in_day else (cycle_length() - t)
	return "%s  (%d:%02d until %s)" % [phase, int(left) / 60, int(left) % 60, "night" if in_day else "day"]


func _ready() -> void:
	ensure_globals()
	_apply()


func _process(delta: float) -> void:
	time = fposmod(time + delta, cycle_length())
	_apply()


# F4 (a helper for looking at the night): jump to the start of the next fade.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		skip_to_next_fade()
		get_viewport().set_input_as_handled()


func skip_to_next_fade() -> void:
	var t := fposmod(time, cycle_length())
	var day_fade := DAY_SECONDS - FADE_SECONDS
	var night_fade := cycle_length() - FADE_SECONDS
	time = day_fade if t < day_fade else (night_fade if t < night_fade else day_fade)
	_apply()


func set_time(seconds: float) -> void:
	time = fposmod(seconds, cycle_length())
	_apply()


func _apply() -> void:
	var n := night_at(time)
	if is_equal_approx(n, night_amount) and _extra_radiance_frames <= 0 and sky_material != null and n == night_amount:
		return
	var changed := not is_equal_approx(n, night_amount)
	night_amount = n
	RenderingServer.global_shader_parameter_set(GLOBAL_NIGHT, n)
	if sky_material:
		sky_material.set_shader_parameter("night", n)
	if sky:
		# The sky's reflections (in the glass) need redrawing while the sky changes.
		if changed:
			_extra_radiance_frames = 4
			sky.process_mode = Sky.PROCESS_MODE_REALTIME
		elif _extra_radiance_frames > 0:
			_extra_radiance_frames -= 1
			if _extra_radiance_frames == 0:
				sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	# The songs crossfade over the same 30 seconds, with equal power so the music never dips.
	if music_day:
		music_day.gain = cos(n * PI / 2.0)
	if music_night:
		music_night.gain = sin(n * PI / 2.0)
	if environment:
		environment.ambient_light_color = DAY_AMBIENT_COLOR.lerp(NIGHT_AMBIENT_COLOR, n)
		environment.ambient_light_energy = lerpf(DAY_AMBIENT_ENERGY, NIGHT_AMBIENT_ENERGY, n)
	if sun:
		sun.light_color = DAY_LIGHT_COLOR.lerp(NIGHT_LIGHT_COLOR, n)
		sun.light_energy = lerpf(DAY_LIGHT_ENERGY, NIGHT_LIGHT_ENERGY, n)
		if changed:
			var direction := SUN_DIRECTION.normalized().slerp(MOON_DIRECTION.normalized(), n)
			sun.look_at_from_position(Vector3.ZERO, -direction)
