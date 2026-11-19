extends CanvasLayer
# The stamina bar, bottom left: a glass track with a glossy green fill that shrinks as you
# run and grows back when you rest. It fades back when full so it stays out of the way, and
# pulses softly while you're out of breath.

const Glass := preload("res://scripts/glass.gd")
const WIDTH := 260.0
const HEIGHT := 26.0

var player: Node

var _root: Control
var _track: ColorRect
var _fill: ColorRect
var _shown := 1.0
var _time := 0.0


func _ready() -> void:
	layer = 21
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_track = Glass.panel(_root, Vector2(WIDTH, HEIGHT), Vector2.ZERO, {
		"top": Color8(235, 255, 240), "bottom": Color8(120, 205, 150), "opacity": 0.4, "radius": 13,
	})
	Glass.anchored(_track, 0.0, 1.0, 22.0, -HEIGHT - 22.0, WIDTH, HEIGHT)
	_fill = Glass.panel(_track, Vector2(WIDTH - 6.0, HEIGHT - 6.0), Vector2(3, 3), {
		"top": Color8(190, 255, 170), "bottom": Color8(30, 170, 70), "opacity": 1.0, "radius": 10,
	})


func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	var stamina: float = player.stamina
	_shown = lerpf(_shown, stamina, minf(1.0, delta * 14.0))
	_fill.size.x = maxf((WIDTH - 6.0) * _shown, 0.0)
	_fill.visible = _fill.size.x > 8.0
	var full: bool = stamina >= 0.999 and not player.exhausted
	var target := 0.4 if full else 1.0
	_root.modulate.a = lerpf(_root.modulate.a, target, minf(1.0, delta * 4.0))
	# Out of breath: the bar breathes in and out until you can run again.
	if player.exhausted:
		_track.modulate.a = 0.65 + 0.35 * sin(_time * 9.0)
	else:
		_track.modulate.a = 1.0
