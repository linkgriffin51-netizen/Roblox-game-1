extends CanvasLayer
# The pause menu (Esc): Resume, Performance mode (on/off) and Quit to the desktop (the
# start screen). The whole game is paused while it's open. Esc opens and closes it, but
# not while the shop, wardrobe or inventory is open (Esc closes those first).

const Glass := preload("res://scripts/glass.gd")
const PerformanceMode := preload("res://scripts/performance_mode.gd")

const PANEL := Vector2(460, 470)
const BUTTON := Vector2(340, 64)

var wallet: Node
var player: Node
var sfx: Node
var world: Node   # (asks whether the truck is driving)

var _root: Control
var _panel: ColorRect
var _performance_label: Label
var _performance_note: Label
var _performance_pill: ColorRect
var _open := false
var _pop: Tween


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps working while the game is paused
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	# A soft aqua haze over the world, which also stops clicks reaching it.
	var haze := ColorRect.new()
	haze.color = Color(0.45, 0.8, 1.0, 0.5)
	haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(haze)
	_panel = Glass.panel(_root, PANEL, Vector2.ZERO, {
		"top": Color8(245, 253, 255), "bottom": Color8(80, 190, 245), "opacity": 0.93, "radius": 36,
	})
	Glass.anchored(_panel, 0.5, 0.5, -PANEL.x / 2.0, -PANEL.y / 2.0, PANEL.x, PANEL.y)
	_panel.pivot_offset = PANEL / 2.0
	_label(_panel, "Paused", 42, Vector2(0, 22), Vector2(PANEL.x, 56))

	var x := (PANEL.x - BUTTON.x) / 2.0
	_pill(Vector2(x, 100), "Resume", Color8(215, 255, 225), Color8(60, 195, 105), _resume)
	_performance_pill = _pill(Vector2(x, 186), "", Color8(225, 245, 255), Color8(90, 175, 235), _toggle_performance)
	_performance_label = _performance_pill.get_child(0) as Label
	_performance_note = _label(_panel, "", 15, Vector2(30, 254), Vector2(PANEL.x - 60, 44))
	_performance_note.modulate.a = 0.9
	_pill(Vector2(x, 336), "Quit to desktop", Color8(255, 236, 225), Color8(240, 130, 90), _quit)
	var hint := _label(_panel, "Esc to resume", 14, Vector2(0, PANEL.y - 38), Vector2(PANEL.x, 22))
	hint.modulate.a = 0.8

	# A small reminder under the star count and the wardrobe hint.
	var hint_layer := CanvasLayer.new()
	hint_layer.layer = 21
	add_child(hint_layer)
	var esc_hint := _label(hint_layer, "Esc  -  pause", 15, Vector2(22, 102), Vector2(150, 22))
	esc_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	esc_hint.modulate.a = 0.85
	_refresh()


func _label(parent: Node, text: String, size: int, position: Vector2, extent: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.25, 0.5, 0.75))
	label.add_theme_constant_override("outline_size", maxi(4, size / 5))
	parent.add_child(label)
	return label


# A big glass pill button. (Its first child is its text label.)
func _pill(position: Vector2, text: String, top: Color, bottom: Color, action: Callable) -> ColorRect:
	var pill := Glass.panel(_panel, BUTTON, position, {"top": top, "bottom": bottom, "opacity": 0.9, "radius": 32})
	pill.pivot_offset = BUTTON / 2.0
	_label(pill, text, 26, Vector2.ZERO, BUTTON)
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = BUTTON
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	pill.add_child(button)
	Glass.pressable(button, pill)
	return pill


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if _open:
		_resume()
	elif _can_open():
		_show()
	else:
		return
	get_viewport().set_input_as_handled()


# Not while another window has the game stopped (they close with Esc themselves), or while
# the truck is driving.
func _can_open() -> bool:
	if player and player.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	if world and world.get("_travelling"):
		return false
	return true


func _show() -> void:
	_open = true
	_refresh()
	get_tree().paused = true
	_root.visible = true
	if sfx:
		sfx.click(1.2, -7.0)
	if _pop:
		_pop.kill()
	_panel.scale = Vector2(0.9, 0.9)
	_root.modulate.a = 0.0
	_pop = create_tween().set_parallel(true)
	_pop.tween_property(_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_property(_root, "modulate:a", 1.0, 0.18)


func _resume() -> void:
	if not _open:
		return
	_open = false
	get_tree().paused = false
	if sfx:
		sfx.click(0.85, -7.0)
	if _pop:
		_pop.kill()
	_pop = create_tween().set_parallel(true)
	_pop.tween_property(_panel, "scale", Vector2(0.94, 0.94), 0.14)
	_pop.tween_property(_root, "modulate:a", 0.0, 0.14)
	_pop.chain().tween_callback(func() -> void: _root.visible = _open)


func _toggle_performance() -> void:
	var on := not PerformanceMode.is_saved_on(wallet)
	wallet.set_value(PerformanceMode.SAVE_KEY, on)
	PerformanceMode.apply(get_viewport(), on)
	if sfx:
		sfx.click(1.5 if on else 0.9, -7.0)
	_refresh()


# Back to the desktop (the start screen). Everything you own is already saved.
func _quit() -> void:
	_open = false
	get_tree().paused = false
	if sfx:
		sfx.click(0.8, -7.0)
	get_tree().reload_current_scene()


func _refresh() -> void:
	var on := PerformanceMode.is_saved_on(wallet)
	_performance_label.text = "Performance mode: %s" % ("On" if on else "Off")
	_performance_label.add_theme_font_size_override("font_size", 23)
	Glass.set_look(_performance_pill, {
		"top": Color8(255, 250, 200) if on else Color8(225, 245, 255),
		"bottom": Color8(250, 190, 60) if on else Color8(90, 175, 235),
	})
	_performance_note.text = "A slightly softer picture and lighter shadows, so it runs smoother on older laptops." if not on else "On: the world is drawn a little smaller and the shadows are lighter."
