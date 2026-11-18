extends CanvasLayer
# The glass hotbar along the bottom of the screen. Press 1-6 (or scroll the mouse
# wheel) to pick a slot; press the same number again to put it away. While the
# inventory orb is open, clicking a slot puts that item back in the inventory.

signal slot_changed(index: int)
signal slot_pressed(index: int)

const Glass := preload("res://scripts/glass.gd")

const SLOT := 64.0
const GAP := 10.0

var inventory: Node
var selected := -1
var _panels: Array[ColorRect] = []
var _icons: Array[ColorRect] = []
var _names: Array[Label] = []
var _root: Control


func _ready() -> void:
	layer = 20
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var slots: int = inventory.HOTBAR_SLOTS
	for i in slots:
		var panel := Glass.panel(_root, Vector2(SLOT, SLOT), Vector2.ZERO, {
			"top": Glass.ICE, "bottom": Glass.AERO_LIGHT, "opacity": 0.45, "radius": 18,
		})
		var x := (i - (slots - 1) / 2.0) * (SLOT + GAP) - SLOT / 2.0
		Glass.anchored(panel, 0.5, 1.0, x, -SLOT - 14.0, SLOT, SLOT)
		panel.pivot_offset = Vector2(SLOT, SLOT) / 2.0

		# The item: a little glass gem with its name underneath.
		var icon := Glass.panel(panel, Vector2(30, 30), Vector2((SLOT - 30) / 2.0, 8), {"radius": 999, "opacity": 0.95})
		var item_name := Label.new()
		item_name.add_theme_font_size_override("font_size", 10)
		item_name.add_theme_color_override("font_color", Color.WHITE)
		item_name.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.8))
		item_name.add_theme_constant_override("outline_size", 4)
		item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item_name.position = Vector2(0, SLOT - 22)
		item_name.size = Vector2(SLOT, 16)
		item_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(item_name)

		var number := Label.new()
		number.text = str(i + 1)
		number.add_theme_font_size_override("font_size", 12)
		number.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
		number.position = Vector2(7, 2)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(number)

		var button := Button.new()
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.size = Vector2(SLOT, SLOT)
		button.pressed.connect(func() -> void: slot_pressed.emit(i))
		panel.add_child(button)

		_panels.append(panel)
		_icons.append(icon)
		_names.append(item_name)
	inventory.changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var slots: int = _panels.size()
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < slots:
			_select(-1 if selected == index else index)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_select(posmod(selected - 1, slots))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_select(posmod(selected + 1, slots))


func _select(index: int) -> void:
	selected = index
	_refresh()
	slot_changed.emit(selected)


# A short shake, for "can't do that".
func shake() -> void:
	var tween := _root.create_tween()
	for offset in [-8.0, 8.0, -5.0, 5.0, 0.0]:
		tween.tween_property(_root, "position:x", offset, 0.05)


func _refresh() -> void:
	for i in _panels.size():
		var on := i == selected
		Glass.set_look(_panels[i], {
			"top": Color.WHITE if on else Glass.ICE,
			"bottom": Color8(120, 205, 255) if on else Glass.AERO_LIGHT,
			"opacity": 0.8 if on else 0.45,
		})
		var tween := _panels[i].create_tween()
		tween.tween_property(_panels[i], "scale", Vector2(1.12, 1.12) if on else Vector2.ONE, 0.12)

		var id: String = inventory.hotbar[i]
		var info: Dictionary = inventory.info(id)
		_icons[i].visible = not info.is_empty()
		_names[i].text = info.get("name", "")
		if not info.is_empty():
			Glass.set_look(_icons[i], {"top": info["top"], "bottom": info["bottom"]})
