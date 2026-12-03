extends Node3D
# A glossy blue buddy standing outside by the water. His head, body and floating round
# hands each bob gently on their own. Click him to talk: a soft white 3D speech bubble
# pops up and he types out his lines; click to go on to the next line, and after the last
# one the bubble shrinks away. He turns to face you.
# The first time you talk he gives you 50 stars for a head start: they fly from him to
# you in glittering arcs, and each one adds to your stars as it reaches you.

const MODEL_PATH := "res://assets/Buddy.glb"
const BUDDY_SHADER := preload("res://shaders/buddy_glass.gdshader")
const BUBBLE_SHADER := preload("res://shaders/chat_bubble.gdshader")
const GREETING := "Welcome to your world!"
const SHOP_LINE := "Welcome back! Take a look at my shop."
const HEAD_START_LINE := "Here, this will give you a head start."
const HEAD_START_STARS := 50
const HEAD_START_FLAG := "buddy_head_start"
const StarCoin := preload("res://scripts/star_coin.gd")
const STAR_SOUND := "res://assets/sfx/star_collect.ogg"
const FLYING_STARS := 25         # how many stars fly (each worth a share of the gift)
const TALK_RANGE := 16.0        # how close you need to be to talk
const AIM_RADIUS := 3.2         # how near the middle of the screen he must be
const TYPE_SPEED := 18.0        # letters per second when he speaks
const OPEN_SOUND := "res://assets/sfx/bubble_open.ogg"
const CLOSE_SOUND := "res://assets/sfx/bubble_close.ogg"
const TYPE_SOUND := "res://assets/sfx/bubble_type.ogg"

var player: Node3D
var sfx: Node
var wallet: Node

signal shop_requested   # he's done talking: open his shop

var _model: Node3D
var _parts: Array = []          # [node, rest position, bob height, speed, phase]
var _bubble: Node3D
var _bubble_label: Label3D
var _bubble_tween: Tween
var _talking := false
var _hint: Label
var _time := 0.0
var _line := ""
var _shown := 0.0               # how many letters are showing
var _sounds := {}
var _audio: Array[AudioStreamPlayer] = []
var _next_audio := 0
var _dialogue: Array = []        # this conversation: [{text, action}]
var _line_index := 0
var _action_done := false
var _flights: Array = []         # stars on their way to the player
var _stars_landed := 0


func _ready() -> void:
	_build_model()
	_build_bubble()
	_build_hint()
	_load_sounds()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 1.9
	capsule.height = 5.4
	shape.shape = capsule
	shape.position = Vector3(0, 2.7, 0)
	body.add_child(shape)
	add_child(body)


func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	if not ResourceLoader.exists(MODEL_PATH):
		push_warning("Buddy model not imported yet (%s)." % MODEL_PATH)
		return
	var scene := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
	_model.add_child(scene)
	var material := ShaderMaterial.new()
	material.shader = BUDDY_SHADER
	# How each part bobs: (height, speed, phase).
	var motion := {"Body": [0.12, 1.6, 0.0], "Head": [0.18, 1.6, 0.5], "HandL": [0.3, 2.1, 1.3], "HandR": [0.3, 2.1, 2.4]}
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = material
		for key in motion:
			if String(mesh.name).contains(key):
				var m: Array = motion[key]
				_parts.append([mesh, mesh.position, m[0], m[1], m[2]])


static func soft_box(size: Vector3, exponent: float, cuts: int) -> ArrayMesh:
	# A rounded "pillow" shape: a cube pushed out into a superellipsoid.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	var to_shape := func(c: Vector3) -> Vector3:
		var d := c.normalized()
		var p := Vector3(signf(d.x) * pow(absf(d.x), 2.0 / exponent), signf(d.y) * pow(absf(d.y), 2.0 / exponent), signf(d.z) * pow(absf(d.z), 2.0 / exponent))
		return p * size * 0.5
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		for j in cuts:
			for i in cuts:
				var corners := []
				for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var a: float = -1.0 + 2.0 * c[0] / cuts
					var b: float = -1.0 + 2.0 * c[1] / cuts
					corners.append(to_shape.call(n + v * a + u * b))
				for tri in [[0, 1, 2], [0, 2, 3]]:
					var a3: Vector3 = corners[tri[0]]
					var b3: Vector3 = corners[tri[1]]
					var c3: Vector3 = corners[tri[2]]
					# Keep every triangle wound the same way (facing outwards).
					if (b3 - a3).cross(c3 - a3).dot(a3 + b3 + c3) > 0.0:
						st.add_vertex(a3)
						st.add_vertex(c3)
						st.add_vertex(b3)
					else:
						st.add_vertex(a3)
						st.add_vertex(b3)
						st.add_vertex(c3)
	st.generate_normals()
	st.index()
	var mesh := st.commit()
	return mesh


func _build_bubble() -> void:
	_bubble = Node3D.new()
	_bubble.position = Vector3(0, 8.0, 0)
	_bubble.visible = false
	_bubble.scale = Vector3.ONE * 0.01
	add_child(_bubble)
	var material := ShaderMaterial.new()
	material.shader = BUBBLE_SHADER
	var body := MeshInstance3D.new()
	body.mesh = soft_box(Vector3(10.4, 2.8, 1.3), 3.2, 10)
	body.material_override = material
	_bubble.add_child(body)
	var tail := MeshInstance3D.new()
	tail.mesh = soft_box(Vector3(0.9, 0.9, 0.7), 2.4, 6)
	tail.material_override = material
	tail.position = Vector3(-0.9, -1.35, 0)
	tail.rotation = Vector3(0, 0, PI / 4)
	_bubble.add_child(tail)
	var tail_tip := MeshInstance3D.new()
	tail_tip.mesh = soft_box(Vector3(0.45, 0.45, 0.5), 2.2, 5)
	tail_tip.material_override = material
	tail_tip.position = Vector3(-1.35, -1.95, 0)
	_bubble.add_child(tail_tip)
	_bubble_label = Label3D.new()
	_bubble_label.font_size = 72
	_bubble_label.pixel_size = 0.009
	_bubble_label.modulate = Color(0.06, 0.28, 0.6)
	_bubble_label.outline_size = 0
	_bubble_label.position = Vector3(0, 0.05, 0.71)
	# Typed out from the left, so the letters don't jump about as they appear.
	_bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bubble_label.text = ""
	_bubble.add_child(_bubble_label)


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color.WHITE)
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.85))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -200
	_hint.offset_right = 200
	_hint.offset_top = -130
	_hint.offset_bottom = -104
	_hint.visible = false
	layer.add_child(_hint)


# Is the player close enough to talk to him?
func _near_player() -> bool:
	return player != null and player.global_position.distance_to(global_position) <= TALK_RANGE


# A click on the screen: if it lands on him (and you're close), start or end the chat.
# (Clicking anywhere ends a chat that's open.)
# The Interact button: talk to him when you're close, or go on with what he's saying.
func can_interact() -> bool:
	return is_inside_tree() and (_talking or _near_player())


func interact() -> void:
	if not is_inside_tree():
		return
	if _talking:
		advance()
	elif _near_player():
		toggle_talk()


func interact_label() -> String:
	if not _talking:
		return "Talk"
	if _line_index >= _dialogue.size() - 1:
		return "Shop" if _dialogue[_line_index]["action"] == "shop" else "Bye"
	return "Next"


func distance_to_player() -> float:
	return player.global_position.distance_to(global_position) if player else INF


func on_click(screen_position: Vector2) -> void:
	# The hub is taken out of the tree while you're in the town, but the player's
	# click signal stays connected, so ignore clicks then.
	if not is_inside_tree():
		return
	if _talking:
		advance()
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or not _near_player():
		return
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	# He is about a 3-stud-wide figure standing on the ground.
	for height in [1.6, 3.0, 4.6]:
		var centre := global_position + Vector3(0, height, 0)
		var along := (centre - origin).dot(direction)
		if along > 0.0 and (centre - (origin + direction * along)).length() < 2.2:
			toggle_talk()
			return


func _load_sounds() -> void:
	for key in [OPEN_SOUND, CLOSE_SOUND, TYPE_SOUND, STAR_SOUND]:
		if ResourceLoader.exists(key):
			_sounds[key] = load(key)
	# A few players, so quick typing blips overlap instead of cutting off.
	for i in 8:
		var player_node := AudioStreamPlayer.new()
		add_child(player_node)
		_audio.append(player_node)


func _play(key: String, volume_db: float, pitch: float) -> bool:
	if not _sounds.has(key):
		return false
	var p := _audio[_next_audio]
	_next_audio = (_next_audio + 1) % _audio.size()
	p.stream = _sounds[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()
	return true


func _start_line(text: String) -> void:
	_line = text
	_shown = 0.0
	_bubble_label.text = ""
	var font: Font = _bubble_label.font if _bubble_label.font else ThemeDB.fallback_font
	var raw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _bubble_label.font_size).x
	# Long lines get slightly smaller letters so they stay inside the bubble.
	_bubble_label.pixel_size = minf(0.009, 9.0 / maxf(raw, 1.0))
	_bubble_label.position.x = -raw * _bubble_label.pixel_size / 2.0


# What he says this time. The first time, he also hands over a head start.
func _conversation() -> Array:
	var lines := [{"text": GREETING, "action": ""}]
	if wallet and not wallet.has_flag(HEAD_START_FLAG):
		lines.append({"text": HEAD_START_LINE, "action": "head_start"})
	elif wallet:
		# He's already given you the head start: now he's selling things.
		lines = [{"text": SHOP_LINE, "action": "shop"}]
	return lines


# A click while he's talking: finish typing the line, or go on to the next, or close.
func advance() -> void:
	if not _talking:
		return
	if _bubble_label.text.length() < _line.length():
		_bubble_label.text = _line
		_shown = _line.length()
		_line_finished()
		return
	if _line_index < _dialogue.size() - 1:
		_line_index += 1
		_show_line()
		# a little bounce for the new line
		if _bubble_tween:
			_bubble_tween.kill()
		_bubble_tween = create_tween()
		_bubble.scale = Vector3.ONE * 0.9
		_bubble_tween.tween_property(_bubble, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_play(TYPE_SOUND, -8.0, 0.8)
		return
	var open_shop: bool = _dialogue[_line_index]["action"] == "shop"
	toggle_talk()
	if open_shop:
		shop_requested.emit()


func _show_line() -> void:
	_start_line(_dialogue[_line_index]["text"])
	_action_done = false


# Runs a line's action (once) when it has been typed out.
func _line_finished() -> void:
	if _action_done:
		return
	_action_done = true
	if _dialogue[_line_index]["action"] == "head_start":
		give_stars(HEAD_START_STARS)


func toggle_talk() -> void:
	_talking = not _talking
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble_tween = create_tween()
	if _talking:
		_bubble.visible = true
		_bubble.scale = Vector3.ONE * 0.01
		_dialogue = _conversation()
		_line_index = 0
		_show_line()
		_shown = -0.35 * TYPE_SPEED  # wait for the bubble to open before typing
		_bubble_tween.tween_property(_bubble, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if not _play(OPEN_SOUND, -6.0, 1.0) and sfx:
			sfx.click(1.25, -7.0)
	else:
		_bubble_tween.tween_property(_bubble, "scale", Vector3.ONE * 0.01, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_bubble_tween.tween_callback(func() -> void: _bubble.visible = _talking)
		if not _play(CLOSE_SOUND, -6.0, 1.0) and sfx:
			sfx.click(0.85, -9.0)


# ---------------------------------------------------------------------------
# Giving stars: they burst out of him and fly in arcs to the player.
# ---------------------------------------------------------------------------
func give_stars(amount: int) -> void:
	if wallet == null or player == null:
		return
	wallet.set_flag(HEAD_START_FLAG)   # only ever once
	_stars_landed = 0
	var count := mini(FLYING_STARS, amount)
	var start := global_position + Vector3(0, 3.0, 0)
	for i in count:
		# Share the amount out, so the stars add up exactly.
		var value := amount / count + (1 if i < amount % count else 0)
		var star := StarCoin.make()
		star.visible = false
		star.top_level = true
		add_child(star)
		var burst := Vector3(randf_range(-1.0, 1.0), randf_range(0.6, 1.4), randf_range(-1.0, 1.0)).normalized()
		_flights.append({
			"node": star, "value": value, "age": 0.0, "delay": i * 0.055,
			"duration": randf_range(0.75, 1.0), "start": start + burst * 0.6,
			"lift": burst * randf_range(3.0, 5.0) + Vector3(0, 3.0, 0), "spin": randf_range(5.0, 9.0),
		})


func _fly_stars(delta: float) -> void:
	if _flights.is_empty():
		return
	var target := player.global_position + Vector3(0, 3.0, 0) if player else global_position
	for flight in _flights.duplicate():
		flight["age"] += delta
		var star: MeshInstance3D = flight["node"]
		var t: float = (flight["age"] - flight["delay"]) / flight["duration"]
		if t < 0.0:
			continue
		star.visible = true
		if t >= 1.0:
			# It reaches you: the stars go into your wallet with a glassy ting.
			wallet.add(flight["value"])
			_play(STAR_SOUND, -11.0, minf(1.0 + _stars_landed * 0.025, 1.6))
			_stars_landed += 1
			star.queue_free()
			_flights.erase(flight)
			continue
		var e := t * t * (3.0 - 2.0 * t)
		var start: Vector3 = flight["start"]
		var control: Vector3 = (start + target) * 0.5 + flight["lift"]
		var a := start.lerp(control, e)
		var b := control.lerp(target, e)
		star.global_position = a.lerp(b, e)
		star.rotation = Vector3(0.25, flight["age"] * flight["spin"], 0.0)
		var grow := clampf(t / 0.15, 0.0, 1.0)
		var shrink := clampf((1.0 - t) / 0.2, 0.0, 1.0)
		star.scale = Vector3.ONE * (0.4 + 1.1 * grow) * (0.35 + 0.65 * shrink)


func _type(delta: float) -> void:
	if not _talking or _bubble_label.text.length() >= _line.length():
		return
	var before := int(maxf(_shown, 0.0))
	_shown += delta * TYPE_SPEED
	var now := clampi(int(maxf(_shown, 0.0)), 0, _line.length())
	if now >= _line.length():
		_bubble_label.text = _line
		_line_finished()
		return
	if now > before:
		_bubble_label.text = _line.substr(0, now)
		var letter := _line[now - 1]
		if letter != " ":
			# A tiny bubble for each letter, each a slightly different pitch.
			if not _play(TYPE_SOUND, -12.0, randf_range(0.9, 1.25)) and sfx:
				sfx.click(randf_range(1.5, 1.9), -20.0)


func _process(delta: float) -> void:
	_time += delta
	_type(delta)
	_fly_stars(delta)
	# Every part bobs on its own.
	for part in _parts:
		var node: Node3D = part[0]
		var rest: Vector3 = part[1]
		node.position = rest + Vector3(0, sin(_time * part[3] + part[4]) * part[2], 0)
	# Turn to face the player (his front is his +X; the hands are at his sides).
	if player:
		var to_player := player.global_position - global_position
		to_player.y = 0
		if to_player.length() > 0.5 and to_player.length() < 40.0:
			var want := atan2(-to_player.z, to_player.x)
			_model.rotation.y = lerp_angle(_model.rotation.y, want, minf(1.0, delta * 3.0))
	# The bubble always faces the camera, and floats a little.
	var camera := get_viewport().get_camera_3d()
	if _bubble.visible and camera:
		var look := camera.global_position - _bubble.global_position
		_bubble.rotation.y = atan2(look.x, look.z)
		_bubble.position.y = 8.0 + sin(_time * 1.8) * 0.12
	# A hint when you can talk.
	var near := _near_player()
	_hint.visible = near or _talking
	_hint.text = (("Interact to open the shop" if _dialogue[_line_index]["action"] == "shop" else "Interact to close") if _line_index >= _dialogue.size() - 1 else "Interact to continue") if _talking else "Interact to talk"
	# Walk away and the chat closes by itself.
	if _talking and player and player.global_position.distance_to(global_position) > TALK_RANGE * 1.6:
		toggle_talk()
