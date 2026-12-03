extends CanvasLayer
# The trip between areas: a 4 second loading screen in the style of the opening one, with
# the little delivery truck driving across the screen along a glassy road (wheels turning,
# bouncing on its springs, puffing bubbles), and a loading bar. The bubbly start-up sound
# plays as it sets off, and a pop when it arrives.
#   screen.start("town", switch_callable) -> fades in, calls switch (swap the areas while
#   the screen hides the world), drives for DRIVE_SECONDS, fades out, emits finished.

signal finished

const Glass := preload("res://scripts/glass.gd")
const AeroPalette := preload("res://scripts/aero_palette.gd")
const House := preload("res://scripts/house.gd")
const TRUCK_PATH := "res://assets/Truck.glb"
const START_SOUND := "res://assets/sfx/truck_start.ogg"
const ARRIVE_SOUND := "res://assets/sfx/truck_arrive.ogg"
const DRIVE_SECONDS := 4.0
const FADE_IN := 0.3
const FADE_OUT := 0.45
const TRUCK_VIEW := Vector2(560, 320)
const TRUCK_GROUND := 211.0   # where the wheels touch down inside the truck's view (pixels)
const ROAD_Y := 0.66     # the road, as a fraction of the screen height

var _root: Control
var _decor: Control
var _truck_holder: Control
var _truck_model: Node3D
var _wheels: Array = []
var _fill: ColorRect
var _fill_width := 0.0
var _label: Label
var _time := -1.0
var _driving := false
var _bubbles: Array = []   # [x, y, radius, age]


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.modulate.a = 0.0
	add_child(_root)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	gradient.colors = PackedColorArray([Color8(8, 52, 142), Color8(24, 118, 220), Color8(110, 196, 250)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 256
	var background := TextureRect.new()
	background.texture = texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(background)

	_decor = Control.new()
	_decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_decor.draw.connect(_draw_decor)
	_root.add_child(_decor)

	# The glass road across the screen.
	var road := Glass.panel(_root, Vector2(100, 30), Vector2.ZERO, {
		"top": Color8(235, 248, 255), "bottom": Color8(120, 196, 245), "opacity": 0.55, "radius": 15,
	})
	road.anchor_left = 0.0
	road.anchor_right = 1.0
	road.anchor_top = ROAD_Y
	road.anchor_bottom = ROAD_Y
	road.offset_left = -40.0
	road.offset_right = 40.0
	road.offset_top = -4.0
	road.offset_bottom = 26.0

	# The truck: the real model, side on, in its own little 3D world.
	_truck_holder = Control.new()
	_truck_holder.size = TRUCK_VIEW
	_truck_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_truck_holder)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size = TRUCK_VIEW
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_truck_holder.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(TRUCK_VIEW)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.position = Vector3(0, 4.0, 24.0)
	camera.rotation_degrees = Vector3(-4.0, 0, 0)
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 30, 0)
	viewport.add_child(light)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.82, 1.0)
	environment.ambient_light_energy = 0.9
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)
	if ResourceLoader.exists(TRUCK_PATH):
		_truck_model = (load(TRUCK_PATH) as PackedScene).instantiate() as Node3D
		viewport.add_child(_truck_model)
		House.style(_truck_model)
		AeroPalette.paint_truck(_truck_model)
		for wheel in _truck_model.find_children("*Wheel*", "MeshInstance3D", true, false):
			_wheels.append(wheel)

	# Loading bar and words, like the opening loading screen.
	var bar_width := 460.0
	var track := Glass.panel(_root, Vector2(bar_width, 22), Vector2.ZERO, {
		"top": Color8(230, 246, 255), "bottom": Color8(150, 206, 245), "opacity": 0.4, "radius": 11,
	})
	Glass.anchored(track, 0.5, 0.82, -bar_width / 2.0, 0.0, bar_width, 22.0)
	_fill_width = bar_width - 6.0
	_fill = Glass.panel(track, Vector2(0, 16), Vector2(3, 3), {
		"top": Color8(130, 214, 255), "bottom": Color8(12, 96, 210), "opacity": 1.0, "radius": 8,
	})
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.35))
	_label.add_theme_constant_override("outline_size", 6)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_label)
	Glass.anchored(_label, 0.5, 0.82, -200.0, 32.0, 400.0, 24.0)


func _sound(path: String, volume_db: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func start(destination: String, switch: Callable) -> void:
	_label.text = "driving to %s" % destination
	_sound(START_SOUND, -4.0)
	var fade := create_tween()
	fade.tween_property(_root, "modulate:a", 1.0, FADE_IN)
	await fade.finished
	_time = 0.0
	switch.call()   # (building an area can take a moment; the drive starts after it)
	_driving = true
	while _time < DRIVE_SECONDS:
		await get_tree().process_frame
	_sound(ARRIVE_SOUND, -6.0)
	var out := create_tween()
	out.tween_property(_root, "modulate:a", 0.0, FADE_OUT)
	await out.finished
	finished.emit()
	queue_free()


func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _process(delta: float) -> void:
	var size := _root.size
	var t := clampf(_time / DRIVE_SECONDS, 0.0, 1.0) if _time >= 0.0 else 0.0
	if _driving:
		_time += minf(delta, 0.1)   # (a long frame while the area was built doesn't skip the drive)
	# Drive across: in from the left edge, out past the right.
	var p := _ease(t)
	var x := lerpf(-TRUCK_VIEW.x * 0.8, size.x - TRUCK_VIEW.x * 0.2, p)
	var bounce := absf(sin(t * DRIVE_SECONDS * 7.0)) * 5.0
	_truck_holder.position = Vector2(x, size.y * ROAD_Y - TRUCK_GROUND - bounce)
	var speed := (6.0 * t * (1.0 - t)) / DRIVE_SECONDS   # derivative of the ease, screens per second
	for wheel in _wheels:
		(wheel as Node3D).rotation.z -= delta * (2.0 + speed * 40.0)
	if _truck_model:
		_truck_model.rotation.z = sin(_time * 9.0) * 0.012
	# Bubbles puffing from the back of the truck.
	if _time >= 0.0 and randf() < delta * 14.0:
		_bubbles.append([x + TRUCK_VIEW.x * 0.2, size.y * ROAD_Y - 40.0, randf_range(4.0, 11.0), 0.0])
	for b in _bubbles:
		b[3] += delta
		b[0] -= delta * 40.0
		b[1] -= delta * 55.0
	_bubbles = _bubbles.filter(func(b: Array) -> bool: return b[3] < 1.4)
	_fill.size.x = maxf(16.0, _fill_width * p)
	_decor.queue_redraw()


func _draw_decor() -> void:
	var size := _decor.size
	for ring in [[0.15, 1.15, 1.9], [0.95, 1.35, 2.3]]:
		_decor.draw_arc(Vector2(ring[0] * size.x, ring[1] * size.y), ring[2] * size.x / 2.0, 0.0, TAU, 160, Color(0.75, 0.93, 1.0, 0.18), 34.0, true)
	for b in _bubbles:
		var fade: float = 1.0 - b[3] / 1.4
		var c := Vector2(b[0], b[1])
		var r: float = b[2]
		_decor.draw_circle(c, r, Color(0.85, 0.96, 1.0, 0.18 * fade))
		_decor.draw_arc(c, r, 0.0, TAU, 24, Color(1, 1, 1, 0.75 * fade), 1.5, true)
		_decor.draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.8 * fade))
