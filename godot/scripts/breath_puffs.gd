extends Node3D
# Out-of-breath puffs: little soft clouds of air from his mouth when his stamina is low.
# They start once stamina is down to START_AT (10%) and keep coming while he gets his breath
# back, until it has refilled to STOP_AT; the lower his stamina, the quicker and bigger the
# puffs. Each puff is a few small white translucent balls that blow forward out of the front of
# his head, drift up a little, swell and fade. (A child of the player, made in player._ready.)

const START_AT := 0.10        # stamina left when the puffing starts
const STOP_AT := 0.5          # ...and when it stops again
const GAP_TIRED := 0.45       # seconds between puffs at 0 stamina
const GAP_RESTED := 1.0       # ...and when nearly recovered
const LIFE := 0.8             # how long one puff lasts
const MOUTH_FORWARD := 0.85   # out from the head's centre (fraction of its radius, toward his front)
const MOUTH_DOWN := 0.3       # below the head's centre (fraction of its radius)

var player: Node3D

var _active := false
var _timer := 0.0
var _puffs: Array = []        # [MeshInstance3D, velocity, age, start size, end size]
var _material: StandardMaterial3D
var _mesh: SphereMesh


func _ready() -> void:
	top_level = true
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(0.96, 0.99, 1.0, 0.65)
	_material.vertex_color_use_as_albedo = false
	_mesh = SphereMesh.new()
	_mesh.radius = 0.5
	_mesh.height = 1.0
	_mesh.radial_segments = 10
	_mesh.rings = 6


func _process(delta: float) -> void:
	_move_puffs(delta)
	if player == null or not player.is_inside_tree():
		return
	var stamina: float = player.stamina
	if stamina <= START_AT:
		_active = true
	elif stamina >= STOP_AT:
		_active = false
	if not _active:
		_timer = 0.0
		return
	_timer -= delta
	if _timer <= 0.0:
		var tired := clampf(1.0 - stamina / STOP_AT, 0.0, 1.0)
		_timer = lerpf(GAP_RESTED, GAP_TIRED, tired) * randf_range(0.85, 1.15)
		_puff(tired)


func _puff(tired: float) -> void:
	var head: MeshInstance3D = player.head_node()
	if head == null:
		return
	var box: AABB = head.global_transform * head.get_aabb()
	var radius := box.size.y * 0.5
	var front: Vector3 = player.hip_transform().basis.x.normalized()
	var mouth := box.get_center() + front * radius * MOUTH_FORWARD + Vector3.DOWN * radius * MOUTH_DOWN
	var scale_up := lerpf(0.7, 1.1, tired)
	for i in randi_range(2, 3):
		var ball := MeshInstance3D.new()
		ball.mesh = _mesh
		ball.material_override = _material.duplicate()
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ball)
		ball.global_position = mouth + Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.03), randf_range(-0.04, 0.04))
		var side := front.cross(Vector3.UP).normalized()
		var velocity := front * randf_range(0.9, 1.4) + Vector3.UP * randf_range(0.15, 0.4) + side * randf_range(-0.25, 0.25)
		var size := randf_range(0.08, 0.13) * scale_up
		ball.scale = Vector3.ONE * size
		_puffs.append([ball, velocity, -0.04 * i, size, size * randf_range(2.6, 3.4)])


func _move_puffs(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var p: Array = _puffs[i]
		var ball: MeshInstance3D = p[0]
		p[2] += delta
		var age: float = p[2]
		if age < 0.0:
			ball.visible = false
			continue
		ball.visible = true
		if age >= LIFE:
			ball.queue_free()
			_puffs.remove_at(i)
			continue
		var t := age / LIFE
		var velocity: Vector3 = p[1]
		ball.global_position += velocity * delta
		p[1] = velocity * pow(0.08, delta)           # the air slows quickly
		ball.scale = Vector3.ONE * lerpf(p[3], p[4], 1.0 - pow(1.0 - t, 2.0))
		var mat := ball.material_override as StandardMaterial3D
		mat.albedo_color.a = 0.65 * (1.0 - t) * minf(age / 0.06, 1.0)
