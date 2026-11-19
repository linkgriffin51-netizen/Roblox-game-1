extends Node3D
# A customer sitting on a front porch bench: the same glossy buddy as the player and the
# shop buddy, in their own colour. They bob gently like the buddy does and turn a little to
# watch you when you walk by. (No dialogue yet.) Add it as a child of a house's porch seat
# marker position; it sits with its front (+X) facing out of the porch.

const MODEL_PATH := "res://assets/Buddy.glb"
const BUDDY_SHADER := preload("res://shaders/buddy_glass.gdshader")
const MODEL_SCALE := 0.62
const WATCH_RANGE := 45.0
const MAX_TURN := 1.0      # radians they can turn away from facing straight out

var player: Node3D
var core_color := Color(1.0, 0.45, 0.7)
var edge_color := Color(0.55, 0.05, 0.3)

var _model: Node3D
var _parts: Array = []
var _time := randf() * 10.0
var _yaw := 0.0


func _ready() -> void:
	_model = Node3D.new()
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	if ResourceLoader.exists(MODEL_PATH):
		var scene := (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
		_model.add_child(scene)
		var material := ShaderMaterial.new()
		material.shader = BUDDY_SHADER
		material.set_shader_parameter("core_color", core_color)
		material.set_shader_parameter("edge_color", edge_color)
		# [height, speed, phase] for each part, like the buddy by the water.
		var motion := {"Body": [0.08, 1.5, 0.0], "Head": [0.12, 1.5, 0.5], "HandL": [0.22, 2.0, 1.3], "HandR": [0.22, 2.0, 2.4]}
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			mesh.material_override = material
			for key in motion:
				if String(mesh.name).contains(key):
					var m: Array = motion[key]
					_parts.append([mesh, mesh.position, m[0], m[1], m[2] + _time])
	# Solid, so you can't walk through the bench.
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 3.0, 2.8)
	shape.shape = box
	shape.position = Vector3(0, 1.5, 0)
	body.add_child(shape)


# A happy little double hop (when they get their package).
func cheer() -> void:
	if _model == null:
		return
	var tween := create_tween()
	for i in 2:
		tween.tween_property(_model, "position:y", 1.1, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_model, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _process(delta: float) -> void:
	_time += delta
	for part in _parts:
		var node: Node3D = part[0]
		var rest: Vector3 = part[1]
		node.position = rest + Vector3(0, sin(_time * part[3] + part[4]) * part[2], 0)
	# Turn a little to look at the player when they're near (in the porch's own space).
	var want := 0.0
	if player and is_inside_tree():
		var local := to_local(player.global_position)
		if Vector2(local.x, local.z).length() < WATCH_RANGE and local.x > -4.0:
			want = clampf(atan2(-local.z, local.x), -MAX_TURN, MAX_TURN)
	_yaw = lerp_angle(_yaw, want, minf(1.0, delta * 2.5))
	_model.rotation.y = _yaw
