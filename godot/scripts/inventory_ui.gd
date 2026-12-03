extends Node
# Ties the inventory together: the data, the hotbar, the glass orb, the blurred
# backdrop and the glass button (top right). Click the button to open the
# orb; Esc or the button closes it. While it's open the game pauses and the world blurs into bokeh.

const Glass := preload("res://scripts/glass.gd")
const Inventory := preload("res://scripts/inventory.gd")
const OrbView := preload("res://scripts/orb_view.gd")
const Hotbar := preload("res://scripts/hotbar.gd")
const BLUR_SHADER := preload("res://shaders/bokeh_blur.gdshader")

var player: Node  # told to stop moving while the orb is open
var sfx: Node  # interface sounds (set by world.gd)
var wallet: Node  # saves what you own (set by world.gd)

var inventory: Node
var hotbar: CanvasLayer
var _orb: Control
var _blur: ColorRect
var _blur_material: ShaderMaterial
var _hint: Label
var _open := false
var _hint_tween: Tween


func _ready() -> void:
	inventory = Inventory.new()
	inventory.wallet = wallet
	add_child(inventory)
	inventory.load_saved()

	# Blurred backdrop, then the orb on top of it.
	var blur_layer := CanvasLayer.new()
	blur_layer.layer = 15
	add_child(blur_layer)
	_blur = ColorRect.new()
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blur_material = ShaderMaterial.new()
	_blur_material.shader = BLUR_SHADER
	_blur_material.set_shader_parameter("amount", 0.0)
	_blur.material = _blur_material
	_blur.visible = false
	blur_layer.add_child(_blur)

	var orb_layer := CanvasLayer.new()
	orb_layer.layer = 16
	add_child(orb_layer)
	_orb = OrbView.new()
	orb_layer.add_child(_orb)
	_orb.tapped.connect(_on_orb_tapped)

	hotbar = Hotbar.new()
	hotbar.inventory = inventory
	add_child(hotbar)
	hotbar.slot_pressed.connect(_on_hotbar_pressed)
	hotbar.slot_changed.connect(func(_i: int) -> void: _click(1.1, -13.0))

	_build_button()
	_build_hint()
	inventory.changed.connect(_refresh_orb)
	_refresh_orb()
	_warm_up()


# Draw the orb and blur once, invisibly, so Godot compiles their shaders now
# instead of stalling the first time you press Tab.
func _warm_up() -> void:
	_orb.modulate.a = 0.0
	_orb.visible = true
	_blur.visible = true
	for i in 3:
		await get_tree().process_frame
	_orb.visible = false
	_orb.modulate.a = 1.0
	_blur.visible = false


func _build_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 21
	add_child(layer)
	var size := 56.0
	var button_glass := Glass.panel(layer, Vector2(size, size), Vector2.ZERO, {
		"top": Color8(240, 250, 255), "bottom": Color8(70, 170, 240), "opacity": 0.6, "radius": 999,
	})
	Glass.anchored(button_glass, 1.0, 0.0, -size - 18.0, 18.0, size, size)
	# A little orb drawn on the button.
	var icon := Control.new()
	icon.size = Vector2(size, size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var center := Vector2(size, size) / 2.0
		icon.draw_arc(center, 13.0, 0.0, TAU, 32, Color.WHITE, 2.5, true)
		icon.draw_circle(center + Vector2(-4, -4), 3.5, Color(1, 1, 1, 0.85))
		for dot in [Vector2(6, 3), Vector2(-2, 7), Vector2(7, -5)]:
			icon.draw_circle(center + dot, 2.0, Color(1, 1, 1, 0.7)))
	button_glass.add_child(icon)
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(size, size)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(toggle)
	button_glass.add_child(button)
	Glass.pressable(button, button_glass)


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 22
	add_child(layer)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.8))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.modulate.a = 0.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hint)
	Glass.anchored(_hint, 0.5, 1.0, -300.0, -120.0, 600.0, 24.0)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _open:
			toggle()
			get_viewport().set_input_as_handled()


func _click(pitch: float = 1.0, volume_db: float = -9.0) -> void:
	if sfx:
		sfx.click(pitch, volume_db)


func toggle() -> void:
	# Not while the shop or wardrobe is up (they pause the game too).
	if not _open and player and player.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_open = not _open
	_click(1.2 if _open else 0.85, -7.0)
	# Free (or take back) the mouse first, so it reacts at once.
	if player and player.has_method("set_active"):
		player.set_active(not _open)
	_orb.set_open(_open)
	var tween := create_tween()
	if _open:
		_blur.visible = true
		tween.tween_property(_blur_material, "shader_parameter/amount", 1.0, 0.12)
	else:
		tween.tween_property(_blur_material, "shader_parameter/amount", 0.0, 0.1)
		tween.tween_callback(func() -> void: _blur.visible = _open)


func _refresh_orb() -> void:
	var infos: Array = []
	for id in inventory.stored:
		infos.append(inventory.info(id))
	_orb.set_items(infos)


func _on_orb_tapped(index: int) -> void:
	if inventory.move_to_hotbar(index):
		_click(1.4, -8.0)
	else:
		_click(0.6, -9.0)
		hotbar.shake()
		_say("your hotbar is full - put something away first")


func _on_hotbar_pressed(slot: int) -> void:
	if not _open:
		# (inventory closed: tapping or clicking a slot picks it, like its number key; again to put it down)
		hotbar._select(-1 if hotbar.selected == slot else slot)
		return
	if inventory.hotbar[slot] != "":
		if inventory.put_away(slot):
			_click(0.85, -8.0)
		else:
			_click(0.6, -9.0)
			_say("your inventory is full")


func _say(text: String) -> void:
	_hint.text = text
	if _hint_tween:
		_hint_tween.kill()
	_hint.modulate.a = 1.0
	_hint_tween = create_tween()
	_hint_tween.tween_interval(1.6)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.6)
