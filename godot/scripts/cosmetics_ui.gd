extends CanvasLayer
# The buddy's shop and your wardrobe: one glass window with a card for each body colour.
# The shop (opened by talking to the buddy) sells colours for stars; the wardrobe (press I)
# lets you wear the ones you own. Both pause the game like the inventory does. Esc closes.

const Glass := preload("res://scripts/glass.gd")
const Cosmetics := preload("res://scripts/cosmetics.gd")
const BuddyPreview := preload("res://scripts/buddy_preview.gd")
const LanternPreview := preload("res://scripts/lantern_preview.gd")
const RacketPreview := preload("res://scripts/racket_preview.gd")
const Racket := preload("res://scripts/racket.gd")
const GunPreview := preload("res://scripts/gravity_gun_preview.gd")
const GravityGun := preload("res://scripts/gravity_gun.gd")
const Lantern := preload("res://scripts/lantern.gd")
const STAR_SOUND := preload("res://assets/sfx/star_collect.ogg")

const PANEL := Vector2(1160, 470)   # (wide enough for the colours and the gear)
const CARD := Vector2(172, 300)
const GAP := 12.0

var wallet: Node
var player: Node
var inventory: Node   # (the lantern is bought into it)
var sfx: Node

var _root: Control
var _panel: ColorRect
var _title: Label
var _subtitle: Label
var _message: Label
var _cards: Control
var _ting: AudioStreamPlayer
var _open := false
var _shop := false
var _message_tween: Tween
var _pop: Tween


func _ready() -> void:
	layer = 18
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	# A soft aqua haze over the world, which also stops clicks reaching it.
	var haze := ColorRect.new()
	haze.color = Color(0.45, 0.8, 1.0, 0.45)
	haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(haze)
	_panel = Glass.panel(_root, PANEL, Vector2.ZERO, {
		"top": Color8(245, 253, 255), "bottom": Color8(80, 190, 245), "opacity": 0.93, "radius": 36,
	})
	Glass.anchored(_panel, 0.5, 0.5, -PANEL.x / 2.0, -PANEL.y / 2.0, PANEL.x, PANEL.y)
	_panel.pivot_offset = PANEL / 2.0

	_title = _label(_panel, "", 36, Vector2(0, 16), Vector2(PANEL.x, 50))
	_subtitle = _label(_panel, "", 18, Vector2(0, 62), Vector2(PANEL.x, 26))
	_message = _label(_panel, "", 20, Vector2(0, PANEL.y - 54), Vector2(PANEL.x, 30))
	_message.modulate.a = 0.0
	var hint := _label(_panel, "Esc to close", 14, Vector2(PANEL.x - 140, PANEL.y - 28), Vector2(130, 20))
	hint.modulate.a = 0.8
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cards = Control.new()
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_cards)
	_build_close_button()

	_ting = AudioStreamPlayer.new()
	_ting.stream = STAR_SOUND
	_ting.volume_db = -6.0
	add_child(_ting)

	# A small reminder under your star count.
	var hint_layer := CanvasLayer.new()
	hint_layer.layer = 21
	add_child(hint_layer)
	var i_hint := _label(hint_layer, "I  -  wardrobe", 15, Vector2(22, 80), Vector2(150, 22))
	i_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	i_hint.modulate.a = 0.85


func _label(parent: Node, text: String, size: int, position: Vector2, extent: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = position
	label.size = extent
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.25, 0.5, 0.75))
	label.add_theme_constant_override("outline_size", maxi(4, size / 5))
	parent.add_child(label)
	return label


func _build_close_button() -> void:
	var s := 44.0
	var glass := Glass.panel(_panel, Vector2(s, s), Vector2(PANEL.x - s - 20.0, 16.0), {
		"top": Color8(240, 250, 255), "bottom": Color8(70, 170, 240), "opacity": 0.7, "radius": 999,
	})
	var icon := Control.new()
	icon.size = Vector2(s, s)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var c := Vector2(s, s) / 2.0
		icon.draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), Color.WHITE, 3.0, true)
		icon.draw_line(c + Vector2(-8, 8), c + Vector2(8, -8), Color.WHITE, 3.0, true))
	glass.add_child(icon)
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(s, s)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(close)
	glass.add_child(button)
	Glass.pressable(button, glass)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_I:
		if _open:
			close()
		else:
			open_wardrobe()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and _open:
		close()
		get_viewport().set_input_as_handled()


func open_shop() -> void:
	_show(true)


func open_wardrobe() -> void:
	_show(false)


func _show(shop: bool) -> void:
	if _open:
		return
	# Not while another window (the inventory, the menu) has the game paused.
	if player and player.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_open = true
	_shop = shop
	if player:
		player.set_active(false)
	_title.text = "Buddy's Shop" if shop else "My Wardrobe"
	_subtitle.text = "Colors and gear - tap one to buy it" if shop else "Body colors - tap one to wear it"
	_message.modulate.a = 0.0
	_build_cards()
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


func close() -> void:
	if not _open:
		return
	_open = false
	if sfx:
		sfx.click(0.85, -7.0)
	if player:
		player.set_active(true)
	if _pop:
		_pop.kill()
	_pop = create_tween().set_parallel(true)
	_pop.tween_property(_panel, "scale", Vector2(0.94, 0.94), 0.14)
	_pop.tween_property(_root, "modulate:a", 0.0, 0.14)
	_pop.chain().tween_callback(func() -> void: _root.visible = _open)


func _entries() -> Array:
	var list: Array = []
	for c in Cosmetics.COLORS:
		if _shop:
			if c["price"] > 0:   # the shop sells colours (gray is free and already yours)
				list.append(c)
		elif Cosmetics.owns(wallet, c["id"]):
			list.append(c)
	if _shop:
		# Gear: the lantern (it goes into your hotbar, where it hangs on your hip).
		list.append({"id": Lantern.ITEM_ID, "name": "Lantern", "price": Lantern.PRICE, "item": true, "preview": "lantern",
			"hint": "Press F to light it.", "core": Color(0.4, 0.95, 0.55), "edge": Color(0.1, 0.5, 0.9)})
		# ...and the tennis racket (held in his right hand when its slot is selected; R swings it).
		list.append({"id": Racket.ITEM_ID, "name": "Racket", "price": Racket.PRICE, "item": true, "preview": "racket",
			"hint": "Pick its hotbar slot and press R to swing.", "core": Color(0.3, 0.85, 0.95), "edge": Color(0.1, 0.5, 0.9)})
		# ...and the gravity gun (hold the left mouse to beam packages into a floating orb).
		list.append({"id": GravityGun.ITEM_ID, "name": "Gravity gun", "price": GravityGun.PRICE, "item": true, "preview": "gun",
			"hint": "Pick its hotbar slot, hold the left mouse over a package.", "core": Color(0.35, 0.75, 1.0), "edge": Color(0.1, 0.4, 0.9)})
	return list


func _find(id: String) -> Dictionary:
	for c in _entries():
		if c["id"] == id:
			return c
	return Cosmetics.get_color(id)


func _build_cards() -> void:
	for child in _cards.get_children():
		child.queue_free()
	var list := _entries()
	var total := list.size() * CARD.x + (list.size() - 1) * GAP
	var x := (PANEL.x - total) / 2.0
	for c in list:
		_build_card(c, Vector2(x, 100.0))
		x += CARD.x + GAP


func _build_card(c: Dictionary, position: Vector2) -> void:
	var id: String = c["id"]
	var is_item: bool = c.get("item", false)
	var owned: bool = (inventory != null and inventory.has_item(id)) if is_item else Cosmetics.owns(wallet, id)
	var worn := (not is_item) and Cosmetics.equipped(wallet) == id
	var card := Glass.panel(_cards, CARD, position, {
		"top": Color8(255, 255, 255), "bottom": (c["core"] as Color).lerp(Color.WHITE, 0.4), "opacity": 0.5, "radius": 26,
	})
	card.pivot_offset = CARD / 2.0
	if is_item:
		var item_preview: SubViewportContainer
		match c.get("preview", ""):
			"racket": item_preview = RacketPreview.new()
			"gun": item_preview = GunPreview.new()
			_: item_preview = LanternPreview.new()
		item_preview.setup(Vector2i(150, 170))
		item_preview.position = Vector2(11, 8)
		card.add_child(item_preview)
	else:
		var preview := BuddyPreview.new()
		preview.setup(c["core"], c["edge"], Vector2i(150, 170))
		preview.position = Vector2(11, 8)
		card.add_child(preview)
	_label(card, c["name"], 26, Vector2(0, 184), Vector2(CARD.x, 36))

	# The pill at the bottom: the price, or what state it's in.
	var pill_size := Vector2(128, 38)
	var pill_pos := Vector2((CARD.x - pill_size.x) / 2.0, 238.0)
	if _shop and not owned:
		_pill(card, pill_pos, pill_size, Color8(210, 255, 220), Color8(60, 190, 100), "%d" % c["price"], true)
	elif worn:
		_pill(card, pill_pos, pill_size, Color8(255, 250, 200), Color8(250, 190, 60), "Wearing", false)
	elif _shop:
		_pill(card, pill_pos, pill_size, Color8(225, 245, 255), Color8(90, 175, 235), "Owned", false)
	else:
		_pill(card, pill_pos, pill_size, Color8(210, 240, 255), Color8(50, 160, 240), "Wear", false)

	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.size = CARD
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(_on_card.bind(id, card))
	card.add_child(button)
	Glass.pressable(button, card)


func _pill(parent: Control, position: Vector2, extent: Vector2, top: Color, bottom: Color, text: String, with_star: bool) -> void:
	var pill := Glass.panel(parent, extent, position, {"top": top, "bottom": bottom, "opacity": 0.85, "radius": 19})
	var label := _label(pill, text, 22, Vector2.ZERO, extent)
	if with_star:
		label.position.x = 14.0
		var star := Control.new()
		star.size = Vector2(28, 28)
		star.position = Vector2(26, 5)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.draw.connect(func() -> void:
			var points := PackedVector2Array()
			for k in 10:
				var r := 13.0 if k % 2 == 0 else 6.0
				var a := -PI / 2.0 + k * PI / 5.0
				points.append(Vector2(14, 15) + Vector2(cos(a), sin(a)) * r)
			star.draw_colored_polygon(points, Color(0.25, 0.95, 0.35))
			points.append(points[0])
			star.draw_polyline(points, Color(1, 1, 1, 0.95), 2.0, true))
		pill.add_child(star)


func _on_card(id: String, card: Control) -> void:
	var c := _find(id)
	if c.get("item", false):
		_on_item_card(c, card)
		return
	if Cosmetics.owns(wallet, id):
		if _shop:
			_say("You already have %s" % c["name"])
			_ting_sound(0.6)
			return
		_wear(id)
		_say("%s it is!" % c["name"])
		if sfx:
			sfx.click(1.4, -7.0)
		return
	if not wallet.can_afford(c["price"]):
		_say("You need %d stars for that" % c["price"])
		_ting_sound(0.55)
		_shake(card)
		return
	wallet.spend(c["price"])
	wallet.set_flag("own_color_" + id)
	_wear(id)
	_say("%s is yours!" % c["name"])
	_ting.pitch_scale = 1.0
	_ting.play()


func _on_item_card(c: Dictionary, card: Control) -> void:
	if inventory.has_item(c["id"]):
		_say("You already have the %s" % c["name"].to_lower())
		_ting_sound(0.6)
		return
	if not wallet.can_afford(c["price"]):
		_say("You need %d stars for that" % c["price"])
		_ting_sound(0.55)
		_shake(card)
		return
	var where: String = inventory.add_item(c["id"])
	if where == "full":
		_say("Your hotbar and inventory are full")
		_ting_sound(0.55)
		_shake(card)
		return
	wallet.spend(c["price"])
	wallet.set_flag("own_item_" + c["id"])
	_say("The %s is yours! %s" % [c["name"].to_lower(), c.get("hint", "")] if where == "hotbar" else "The %s is in your inventory." % c["name"].to_lower())
	_ting.pitch_scale = 1.0
	_ting.play()
	_build_cards()


func _wear(id: String) -> void:
	wallet.set_value("body_color", id)
	Cosmetics.apply(player, wallet)
	_build_cards()


func _ting_sound(pitch: float) -> void:
	if sfx:
		sfx.click(pitch, -9.0)


func _say(text: String) -> void:
	_message.text = text
	if _message_tween:
		_message_tween.kill()
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(1.6)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)


func _shake(card: Control) -> void:
	var home := card.position
	var tween := create_tween()
	for dx in [-9.0, 9.0, -6.0, 6.0, 0.0]:
		tween.tween_property(card, "position:x", home.x + dx, 0.05)
