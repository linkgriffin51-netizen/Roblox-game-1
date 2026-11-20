extends Node3D
# The lantern's look (no physics): a glass pill with glossy green rims, a clip ring on top
# and a blue glowing core. Hangs down from its origin (the clip ring). Frutiger Aero:
# translucent glass, bubbly gloss, green and blue.
#   lantern.lit = true  ->  the core glows and the blue light comes on (it fades in/out).
# Used by lantern.gd (on the hip) and by the shop card (with_light = false).

const SCALE := 0.55               # the model is built big, then shrunk to hang at his hip
const LIGHT_COLOR := Color(0.3, 0.58, 1.0)
const LIGHT_ENERGY := 3.0
const LIGHT_RANGE := 5.5          # studs: about 5 feet (he's about 5 studs tall)
const CENTER_Y := -0.92           # the glass body's middle, below the clip ring

var lit := false
var with_light := true            # false for the little shop preview

var _glow := 0.0
var _time := randf() * 6.0
var _core_material: StandardMaterial3D
var _halo_material: StandardMaterial3D
var _flare_material: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	var visual := Node3D.new()
	visual.scale = Vector3.ONE * SCALE
	add_child(visual)

	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.2, 0.9, 0.35)
	green.roughness = 0.12
	green.metallic = 0.15
	green.emission_enabled = true
	green.emission = Color(0.05, 0.55, 0.15)
	green.emission_energy_multiplier = 0.6
	green.rim_enabled = true
	green.rim = 0.4
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.72, 0.92, 1.0, 0.26)
	glass.roughness = 0.04
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.8
	glass.rim_tint = 0.3
	_core_material = StandardMaterial3D.new()
	_core_material.emission_enabled = true
	_core_material.emission = LIGHT_COLOR
	_halo_material = StandardMaterial3D.new()
	_halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_material.albedo_color = Color(LIGHT_COLOR.r, LIGHT_COLOR.g, LIGHT_COLOR.b, 0.0)

	# The clip ring and neck (green).
	var ring := TorusMesh.new()
	ring.inner_radius = 0.07
	ring.outer_radius = 0.17
	_add(visual, ring, green, Vector3(0, 0.0, 0), Vector3(90, 0, 0))
	var neck := CylinderMesh.new()
	neck.top_radius = 0.09
	neck.bottom_radius = 0.2
	neck.height = 0.2
	_add(visual, neck, green, Vector3(0, -0.2, 0))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.3
	cap.bottom_radius = 0.38
	cap.height = 0.14
	_add(visual, cap, green, Vector3(0, -0.37, 0))
	# The glass body.
	var body := CapsuleMesh.new()
	body.radius = 0.36
	body.height = 0.95
	_add(visual, body, glass, Vector3(0, CENTER_Y, 0))
	# The glowing core and its soft halo.
	var core := SphereMesh.new()
	core.radius = 0.19
	core.height = 0.38
	_add(visual, core, _core_material, Vector3(0, CENTER_Y, 0))
	var halo := SphereMesh.new()
	halo.radius = 0.3
	halo.height = 0.6
	_add(visual, halo, _halo_material, Vector3(0, CENTER_Y, 0))
	# The green rims round the glass, and the base.
	for y in [-0.47, -1.37]:
		var rim := TorusMesh.new()
		rim.inner_radius = 0.27
		rim.outer_radius = 0.39
		_add(visual, rim, green, Vector3(0, y, 0))
	var base := CylinderMesh.new()
	base.top_radius = 0.32
	base.bottom_radius = 0.2
	base.height = 0.12
	_add(visual, base, green, Vector3(0, -1.46, 0))

	# A soft blue flare that always faces the camera (so it looks like glowing light).
	var gradient := Gradient.new()
	gradient.set_color(0, Color(LIGHT_COLOR.r, LIGHT_COLOR.g, LIGHT_COLOR.b, 0.65))
	gradient.set_color(1, Color(LIGHT_COLOR.r, LIGHT_COLOR.g, LIGHT_COLOR.b, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	_flare_material = StandardMaterial3D.new()
	_flare_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flare_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flare_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flare_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_flare_material.albedo_texture = texture
	_flare_material.albedo_color = Color(1, 1, 1, 0.0)
	_flare_material.no_depth_test = true   # a soft halo that is never cut by his body
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 3.4)
	_add(visual, quad, _flare_material, Vector3(0, CENTER_Y, 0))

	if with_light:
		_light = OmniLight3D.new()
		_light.light_color = LIGHT_COLOR
		_light.omni_range = LIGHT_RANGE
		_light.omni_attenuation = 1.0
		_light.light_energy = 0.0
		_light.shadow_enabled = false
		_light.visible = false
		_light.position = Vector3(0, CENTER_Y * SCALE, 0)
		add_child(_light)
	_apply()


func _add(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, rotation_degrees_value: Vector3 = Vector3.ZERO) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation_degrees_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _process(delta: float) -> void:
	_time += delta
	_glow = move_toward(_glow, 1.0 if lit else 0.0, delta * 7.0)
	_apply()


func _apply() -> void:
	if _core_material == null:
		return
	var flicker := 1.0 + 0.04 * sin(_time * 9.0) + 0.02 * sin(_time * 23.0)
	_core_material.albedo_color = Color(0.1, 0.18, 0.3).lerp(Color(0.85, 0.95, 1.0), _glow)
	_core_material.emission_energy_multiplier = lerpf(0.12, 3.2, _glow) * flicker
	_halo_material.albedo_color.a = 0.22 * _glow * flicker
	_flare_material.albedo_color.a = 0.5 * _glow * flicker
	if _light:
		_light.visible = _glow > 0.01
		_light.light_energy = LIGHT_ENERGY * _glow * flicker
