extends Control
# The little pixel-art Earth used for the play icon and start orb.

const EARTH := [
	"....OOOO....",
	"..OOLLGOOO..",
	".OOLGGGGOOO.",
	".OGGGGOOOGO.",
	"OOOGGOOOGGGO",
	"OOOOGOOOGGGO",
	"OWOOOOOGGGOO",
	"OOGGOOOOGOOO",
	".OGGGOOOOOO.",
	".OOGGOOOOWO.",
	"..OOOOOOOO..",
	"....OOOO....",
]
const COLORS := {
	"O": Color8(38, 118, 222),  # ocean
	"L": Color8(140, 220, 110),  # sunlit land
	"G": Color8(62, 170, 64),  # land
	"W": Color8(245, 250, 255),  # cloud
}

var pixel := 4.0


func _ready() -> void:
	custom_minimum_size = Vector2(pixel * 12, pixel * 12)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	for row in EARTH.size():
		var line: String = EARTH[row]
		for column in line.length():
			var key := line[column]
			if not COLORS.has(key):
				continue
			var color: Color = COLORS[key]
			# Light from the top left.
			var shade := (column + 1 + row + 1) / 24.0
			if shade < 0.45:
				color = color.lerp(Color.WHITE, 0.18)
			elif shade > 0.8:
				color = color.lerp(Color(0, 0, 0.2), 0.2)
			draw_rect(Rect2(column * pixel, row * pixel, pixel, pixel), color)
