extends Control
# The retro desktop background: sky, sun glow, drifting clouds and rolling hills.

const CLOUDS := [[0.18, 0.2, 1.1, 0.006], [0.55, 0.12, 0.8, 0.004], [0.78, 0.32, 0.9, 0.007], [0.36, 0.4, 0.6, 0.005], [0.95, 0.08, 0.7, 0.005]]
const PUFFS := [[0.22, 0.62, 0.5], [0.42, 0.42, 0.8], [0.62, 0.5, 0.65], [0.8, 0.66, 0.42], [0.5, 0.72, 0.5]]
const SKY := [[0.0, Color8(16, 82, 196)], [0.5, Color8(80, 156, 236)], [0.78, Color8(182, 222, 252)], [1.0, Color8(214, 238, 255)]]

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func _sky_color(t: float) -> Color:
	for i in range(1, SKY.size()):
		var a: Array = SKY[i - 1]
		var b: Array = SKY[i]
		if t <= b[0]:
			return (a[1] as Color).lerp(b[1], (t - a[0]) / (b[0] - a[0]))
	return SKY[SKY.size() - 1][1]


func _draw() -> void:
	var w := size.x
	var h := size.y
	var bands := 48
	for i in bands:
		draw_rect(Rect2(0, h * i / bands, w, h / bands + 1.0), _sky_color((i + 0.5) / bands))

	# A soft glow where the sun would be.
	for layer in [[0.62, 0.9], [0.42, 0.84], [0.26, 0.74], [0.13, 0.5]]:
		draw_circle(Vector2(w * 0.84, h * 0.1), h * layer[0] * 0.5, Color(1.0, 0.99, 0.92, 1.0 - layer[1]))

	# Clouds drifting to the right.
	for cloud in CLOUDS:
		var ch: float = h * 0.16 * cloud[2]
		var cw := ch * 2.6
		var x := fposmod(cloud[0] + _time * cloud[3] + 0.25, 1.5) - 0.25
		var origin := Vector2(x * w - cw / 2.0, cloud[1] * h - ch / 2.0)
		for puff in PUFFS:
			var center := origin + Vector2(puff[0] * cw, puff[1] * ch)
			var radius: float = puff[2] * ch / 2.0
			draw_circle(center + Vector2(0, radius * 0.12), radius, Color(0.84, 0.91, 0.98, 0.96))
			draw_circle(center, radius * 0.95, Color(1, 1, 1, 0.96))

	# Rolling hills: the tops of three enormous circles.
	_hill(0.82, 0.55, 2.0, Color8(150, 214, 104), Color8(82, 160, 56))
	_hill(0.1, 0.62, 2.4, Color8(134, 214, 84), Color8(58, 150, 40))
	_hill(0.68, 0.76, 2.8, Color8(118, 206, 70), Color8(46, 136, 32))


func _hill(center_x: float, top: float, width: float, light: Color, dark: Color) -> void:
	var diameter := width * size.x
	var radius := diameter / 2.0
	var center := Vector2(center_x * size.x, top * size.y + radius)
	# Light grass at the crest fading into deeper green.
	for step in 7:
		var t := step / 6.0
		draw_circle(center + Vector2(0, t * 0.04 * diameter), radius, light.lerp(dark, t))
	draw_arc(center, radius, PI, TAU, 256, Color(0.78, 1.0, 0.59, 0.4), 2.0, true)
