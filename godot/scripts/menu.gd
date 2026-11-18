extends CanvasLayer
# The start menu: a retro computer desktop with a liquid-glass "play" app. Click
# play for a 5 second loading screen (a bobbing, spinning Earth orb and a blue
# loading bar), then it flashes white and fades into the game.

signal finished

var sfx: Node  # plays the startup chime and clicks (set by world.gd)

const Glass := preload("res://scripts/glass.gd")
const Backdrop := preload("res://scripts/backdrop.gd")
const PixelEarth := preload("res://scripts/pixel_earth.gd")

const LOADING_SECONDS := 5.0
const BAR_HEIGHT := 48.0
const ICON := 76.0
const ORB := 300.0

var _root: Control
var _desktop: Control
var _loading: Control
var _flash: ColorRect
var _selection: ColorRect
var _clock: Label
var _orb_holder: Control
var _orb_mesh: MeshInstance3D
var _shadow: Control
var _fill: ColorRect
var _fill_track_width := 0.0
var _loading_text: Label
var _launched := false
var _loading_at := -1.0
var _bob := 0.0


func _ready() -> void:
	layer = 100
	if sfx:
		# The "boot up" chime, a moment after the desktop appears.
		get_tree().create_timer(0.35).timeout.connect(sfx.startup)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build_desktop()
	_build_loading()
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)


func _make_label(parent: Node, text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.2, 0.43, 0.35))
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


# ---------------------------------------------------------------------------
# Desktop
# ---------------------------------------------------------------------------
func _build_desktop() -> void:
	_desktop = Backdrop.new()
	_desktop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_desktop)

	# Taskbar along the bottom.
	var bar := Glass.panel(_desktop, Vector2(100, BAR_HEIGHT), Vector2.ZERO, {
		"top": Color8(120, 196, 250), "bottom": Color8(14, 92, 196), "opacity": 0.85, "radius": 0,
	})
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 0.0
	bar.offset_right = 0.0
	bar.offset_top = -BAR_HEIGHT
	bar.offset_bottom = 0.0

	var start_size := BAR_HEIGHT + 8.0
	var start_orb := Glass.panel(bar, Vector2(start_size, start_size), Vector2(12, (BAR_HEIGHT - start_size) / 2.0), {
		"top": Color8(170, 240, 170), "bottom": Color8(30, 150, 60), "opacity": 0.95, "radius": 999,
	})
	var small_earth := PixelEarth.new()
	small_earth.pixel = floorf((BAR_HEIGHT - 6.0) / 12.0)
	small_earth.position = (Vector2(start_size, start_size) - Vector2(small_earth.pixel * 12, small_earth.pixel * 12)) / 2.0
	start_orb.add_child(small_earth)

	var clock_box := Glass.panel(bar, Vector2(84, BAR_HEIGHT - 12), Vector2.ZERO, {
		"top": Color8(150, 210, 250), "bottom": Color8(40, 120, 210), "opacity": 0.6, "radius": 10,
	})
	Glass.anchored(clock_box, 1.0, 0.5, -96.0, -(BAR_HEIGHT - 12) / 2.0, 84.0, BAR_HEIGHT - 12)
	_clock = _make_label(clock_box, "", 17)
	_clock.set_anchors_preset(Control.PRESET_FULL_RECT)

	# The "play" app icon.
	var area := Control.new()
	area.position = Vector2(36, 80)
	area.size = Vector2(ICON + 30, ICON + 34)
	_desktop.add_child(area)
	_selection = ColorRect.new()
	_selection.color = Color(0.47, 0.75, 1.0, 0.0)
	_selection.size = area.size
	_selection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(_selection)
	var shell := Glass.panel(area, Vector2(ICON, ICON), Vector2((area.size.x - ICON) / 2.0, 4), {
		"top": Color8(240, 250, 255), "bottom": Color8(120, 196, 250), "opacity": 0.55, "radius": 20,
	})
	var earth := PixelEarth.new()
	earth.pixel = floorf(ICON * 0.62 / 12.0)
	earth.position = (Vector2(ICON, ICON) - Vector2(earth.pixel * 12, earth.pixel * 12)) / 2.0
	shell.add_child(earth)
	var caption := _make_label(area, "play", 19)
	caption.position = Vector2(0, ICON + 8)
	caption.size = Vector2(area.size.x, 24)
	var tap := Button.new()
	tap.flat = true
	tap.size = area.size
	tap.focus_mode = Control.FOCUS_NONE
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.pressed.connect(_on_play)
	area.add_child(tap)
	Glass.pressable(tap, shell)


# ---------------------------------------------------------------------------
# Loading screen
# ---------------------------------------------------------------------------
func _build_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.visible = false
	_root.add_child(_loading)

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
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading.add_child(background)

	# Aero light bands and the orb's shadow are drawn on one full-screen layer.
	var decor := Control.new()
	decor.set_anchors_preset(Control.PRESET_FULL_RECT)
	decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading.add_child(decor)
	_shadow = decor
	decor.draw.connect(_draw_decor)

	# The orb: a real spinning sphere in its own little 3D world.
	_orb_holder = Control.new()
	_orb_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Glass.anchored(_orb_holder, 0.5, 0.44, -ORB / 2.0, -ORB / 2.0, ORB, ORB)
	_loading.add_child(_orb_holder)
	var container := SubViewportContainer.new()
	container.stretch = true
	container.size = Vector2(ORB, ORB)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orb_holder.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(ORB), int(ORB))
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	_build_planet(viewport)
	var rim := Control.new()
	rim.size = Vector2(ORB, ORB)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orb_holder.add_child(rim)
	rim.draw.connect(func() -> void: _draw_glass_on_orb(rim))

	# Loading bar.
	var bar_width := 460.0
	var track := Glass.panel(_loading, Vector2(bar_width, 22), Vector2.ZERO, {
		"top": Color8(230, 246, 255), "bottom": Color8(150, 206, 245), "opacity": 0.4, "radius": 11,
	})
	Glass.anchored(track, 0.5, 0.44, -bar_width / 2.0, ORB * 0.62 + 35.0, bar_width, 22.0)
	_fill_track_width = bar_width - 6.0
	_fill = Glass.panel(track, Vector2(0, 16), Vector2(3, 3), {
		"top": Color8(130, 214, 255), "bottom": Color8(12, 96, 210), "opacity": 1.0, "radius": 8,
	})
	_loading_text = _make_label(_loading, "loading", 18)
	Glass.anchored(_loading_text, 0.5, 0.44, -150.0, ORB * 0.62 + 66.0, 300.0, 24.0)


func _draw_decor() -> void:
	var size := _shadow.size
	for ring in [[0.15, 1.15, 1.9], [0.95, 1.35, 2.3]]:
		_shadow.draw_arc(Vector2(ring[0] * size.x, ring[1] * size.y), ring[2] * size.x / 2.0, 0.0, TAU, 160, Color(0.75, 0.93, 1.0, 0.18), 34.0, true)
	# The orb's shadow on the "floor" below it: grows as the orb dips.
	var center := Vector2(size.x * 0.5, size.y * 0.44 + ORB * 0.62)
	var width := ORB * (0.7 + _bob / ORB * 0.8)
	var points := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		points.append(center + Vector2(cos(angle) * width / 2.0, sin(angle) * ORB * 0.06))
	_shadow.draw_colored_polygon(points, Color(0.016, 0.12, 0.35, 0.35 + _bob / ORB * 0.8))


func _draw_glass_on_orb(canvas: Control) -> void:
	var center := Vector2(ORB, ORB) / 2.0
	canvas.draw_arc(center, ORB / 2.0 - 2.0, 0.0, TAU, 96, Color(0.82, 0.96, 1.0, 0.8), 2.5, true)
	# A glossy highlight near the top left.
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var shine_center := Vector2(ORB * 0.42, ORB * 0.25)
	for i in 32:
		var angle := TAU * i / 32.0
		var offset := Vector2(cos(angle) * ORB * 0.31, sin(angle) * ORB * 0.18).rotated(deg_to_rad(-20.0))
		points.append(shine_center + offset)
		colors.append(Color(1, 1, 1, 0.35 if offset.y < 0 else 0.0))
	canvas.draw_polygon(points, colors)


func _build_planet(viewport: SubViewport) -> void:
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.position = Vector3(0, 0, 3.9)
	viewport.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 35, 0)
	viewport.add_child(light)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.65, 0.85)
	environment.ambient_light_energy = 0.8
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	_orb_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	_orb_mesh.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_texture = _earth_texture()
	material.roughness = 0.4
	_orb_mesh.material_override = material
	viewport.add_child(_orb_mesh)


# Ocean, continents and cloud wisps, painted from noise.
func _earth_texture() -> ImageTexture:
	var width := 256
	var height := 128
	var land_noise := FastNoiseLite.new()
	land_noise.seed = 7
	land_noise.frequency = 0.012
	var land: Image = land_noise.get_seamless_image(width, height)
	var cloud_noise := FastNoiseLite.new()
	cloud_noise.seed = 21
	cloud_noise.frequency = 0.03
	var clouds: Image = cloud_noise.get_seamless_image(width, height)
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y in height:
		var shade := 1.0 - absf(y - height / 2.0) / height * 0.4
		for x in width:
			var color := Color8(30, 110, 215).lerp(Color8(60, 150, 240), float(y) / height)
			var l := land.get_pixel(x, y).r
			if l > 0.56:
				color = Color8(76, 186, 72).lerp(Color8(140, 220, 110), clampf((l - 0.56) * 5.0, 0.0, 1.0))
			var c := clouds.get_pixel(x, y).r
			if c > 0.64:
				color = color.lerp(Color.WHITE, clampf((c - 0.64) * 4.0, 0.0, 0.8))
			image.set_pixel(x, y, Color(color.r * shade, color.g * shade, color.b * shade, 1.0))
	return ImageTexture.create_from_image(image)


# ---------------------------------------------------------------------------
# Animation
# ---------------------------------------------------------------------------
func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _process(delta: float) -> void:
	if _desktop.visible:
		_clock.text = Time.get_time_string_from_system().substr(0, 5)
	if _loading_at >= 0.0:
		var lt := Time.get_ticks_msec() / 1000.0 - _loading_at
		# Bob gently up and down.
		_bob = sin(lt * 2.4) * ORB * 0.06
		Glass.anchored(_orb_holder, 0.5, 0.44, -ORB / 2.0, -ORB / 2.0 + _bob, ORB, ORB)
		# Turn slowly, with a quick spin every couple of seconds.
		var cycle := fmod(lt, 2.2)
		var burst := sin((cycle - 1.6) / 0.6 * PI) if cycle > 1.6 else 0.0
		_orb_mesh.rotation.y += delta * (0.05 + burst * 1.4) * TAU * 0.5
		_shadow.queue_redraw()
		# The loading bar.
		var progress := _ease(lt / LOADING_SECONDS)
		_fill.size = Vector2(_fill_track_width * progress, 16)
		_loading_text.text = "loading %d%%" % int(progress * 100.0)


# ---------------------------------------------------------------------------
# Play
# ---------------------------------------------------------------------------
func _on_play() -> void:
	if _launched:
		return
	_launched = true
	if sfx:
		sfx.click(1.0, -6.0)
	_selection.color.a = 0.6  # highlighted, like a selected desktop icon
	await get_tree().create_timer(0.25).timeout
	var flash_in := create_tween()
	flash_in.tween_property(_flash, "color:a", 0.8, 0.2)
	await flash_in.finished
	_desktop.visible = false
	_loading.visible = true
	_loading_at = Time.get_ticks_msec() / 1000.0
	create_tween().tween_property(_flash, "color:a", 0.0, 0.5)
	await get_tree().create_timer(LOADING_SECONDS).timeout
	_finish()


func _finish() -> void:
	var flash_up := create_tween()
	flash_up.tween_property(_flash, "color:a", 1.0, 0.4)
	await flash_up.finished
	_loading.visible = false
	_desktop.visible = false
	finished.emit()
	var flash_down := create_tween()
	flash_down.tween_property(_flash, "color:a", 0.0, 0.9)
	await flash_down.finished
	queue_free()
