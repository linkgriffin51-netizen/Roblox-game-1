extends CanvasLayer
# The glass hotbar along the bottom of the screen. Press 1-6 (or scroll the mouse
# wheel) to pick a slot; press the same number again to put it away. The slots are
# empty for now: items come in the next stage.

signal slot_changed(index: int)

const Glass := preload("res://scripts/glass.gd")

const SLOTS := 6
const SLOT := 64.0
const GAP := 10.0

var selected := -1
var _panels: Array[ColorRect] = []


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for i in SLOTS:
		var panel := Glass.panel(root, Vector2(SLOT, SLOT), Vector2.ZERO, {
			"top": Glass.ICE, "bottom": Glass.AERO_LIGHT, "opacity": 0.45, "radius": 18,
		})
		var x := (i - (SLOTS - 1) / 2.0) * (SLOT + GAP) - SLOT / 2.0
		Glass.anchored(panel, 0.5, 1.0, x, -SLOT - 14.0, SLOT, SLOT)
		panel.pivot_offset = Vector2(SLOT, SLOT) / 2.0
		var number := Label.new()
		number.text = str(i + 1)
		number.add_theme_font_size_override("font_size", 14)
		number.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		number.position = Vector2(8, 4)
		panel.add_child(number)
		_panels.append(panel)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < SLOTS:
			_select(-1 if selected == index else index)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select(posmod(selected - 1, SLOTS))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select(posmod(selected + 1, SLOTS))


func _select(index: int) -> void:
	selected = index
	_refresh()
	slot_changed.emit(selected)


func _refresh() -> void:
	for i in _panels.size():
		var on := i == selected
		Glass.set_look(_panels[i], {
			"top": Color.WHITE if on else Glass.ICE,
			"bottom": Color8(120, 205, 255) if on else Glass.AERO_LIGHT,
			"opacity": 0.8 if on else 0.45,
		})
		var tween := _panels[i].create_tween()
		var target := Vector2(1.12, 1.12) if on else Vector2.ONE
		tween.tween_property(_panels[i], "scale", target, 0.12)
