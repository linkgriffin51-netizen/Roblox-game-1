extends Control
# The retro desktop background: the painted sky-and-hills picture. The sky and the
# clouds are separate layers, so the clouds still drift slowly to the right (and come
# back in on the left) behind the hills, like before.
# Layers (cut from assets/source/menu_bg/MenuArt.png by build.py + sprites.py):
#   plate.jpg  = the whole picture with the clouds painted out
#   cloud_N.png = each cloud on its own, with soft edges
#   foreground.png = just the hills and water, so clouds pass behind them

const FOLDER := "res://assets/menu/"
const PLATE_SIZE := Vector2(1672, 941)
# Each cloud: [file number, left, top, width, height] in picture pixels, and how fast it
# drifts (fractions of the picture's width per second, like the old clouds).
const CLOUDS := [
	[0, 8, 355, 675, 257, 0.004],
	[1, 191, 96, 453, 188, 0.0045],
	[2, 597, 308, 235, 87, 0.0075],
	[3, 860, 50, 282, 118, 0.006],
	[4, 1114, 388, 552, 108, 0.0065],
	[5, 1284, 213, 329, 136, 0.005],
	[6, 1606, 56, 66, 67, 0.0055],
]
const SKY := [[0.0, Color8(16, 82, 196)], [0.5, Color8(80, 156, 236)], [0.78, Color8(182, 222, 252)], [1.0, Color8(214, 238, 255)]]

var _time := 0.0
var _plate: Texture2D
var _foreground: Texture2D
var _clouds: Array = []   # [texture, left, top, width, height, speed]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(FOLDER + "plate.jpg"):
		_plate = load(FOLDER + "plate.jpg") as Texture2D
	if ResourceLoader.exists(FOLDER + "foreground.png"):
		_foreground = load(FOLDER + "foreground.png") as Texture2D
	for c in CLOUDS:
		var path := FOLDER + "cloud_%d.png" % c[0]
		if ResourceLoader.exists(path):
			_clouds.append([load(path), c[1], c[2], c[3], c[4], c[5]])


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
	if _plate == null:
		# The picture hasn't been imported yet: a plain blue sky.
		for i in 48:
			draw_rect(Rect2(0, size.y * i / 48.0, size.x, size.y / 48.0 + 1.0), _sky_color((i + 0.5) / 48.0))
		return
	# Fit the picture so it covers the whole screen (cropping a little if the shape differs).
	var scale := maxf(size.x / PLATE_SIZE.x, size.y / PLATE_SIZE.y)
	var shown := PLATE_SIZE * scale
	var origin := (size - shown) / 2.0
	draw_texture_rect(_plate, Rect2(origin, shown), false)

	# Clouds drifting to the right, wrapping round (the same motion as before).
	for cloud in _clouds:
		var tex: Texture2D = cloud[0]
		var cloud_w: float = cloud[3] * scale
		var cloud_h: float = cloud[4] * scale
		var home: float = (cloud[1] + cloud[3] / 2.0) / PLATE_SIZE.x
		var x := fposmod(home + _time * cloud[5] + 0.25, 1.5) - 0.25
		var center_x := origin.x + x * shown.x
		draw_texture_rect(tex, Rect2(center_x - cloud_w / 2.0, origin.y + cloud[2] * scale, cloud_w, cloud_h), false)

	# The hills and water in front of the clouds.
	if _foreground:
		draw_texture_rect(_foreground, Rect2(origin, shown), false)
