extends Node3D
# The bubbly Frutiger Aero delivery truck (model: assets/Truck.glb, built by
# assets/source/town/build_truck.py). It stands parked; walk up and click it to drive to
# the other area (the world handles the trip and the loading screen).

signal travel_requested

const MODEL_PATH := "res://assets/Truck.glb"
const AeroPalette := preload("res://scripts/aero_palette.gd")
const House := preload("res://scripts/house.gd")
const MeshMerge := preload("res://scripts/mesh_merge.gd")
const CLICK_RANGE := 22.0
const WHEEL_LIFT := 0.04   # raise the model so the tyres rest ON the ground instead of sinking in

var player: Node3D
var destination := "to town"    # shown in the hint: "click the truck to drive <destination>"

var _hint: Label
var _model: Node3D
var _time := 0.0


func _ready() -> void:
	if ResourceLoader.exists(MODEL_PATH):
		_model = (load(MODEL_PATH) as PackedScene).instantiate() as Node3D
		add_child(_model)
		_model.position.y = WHEEL_LIFT   # (the tyres reach 2 cm below the model's base)
		House.style(_model)
		AeroPalette.paint_truck(_model)   # (blue, white and Aero green)
		MeshMerge.merge(_model)   # (parked: its pieces never move on their own)
	# Solid: a box round the body (front is +X).
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(14.0, 7.2, 6.6)
	shape.shape = box
	shape.position = Vector3(0, 3.8, 0)
	body.add_child(shape)
	_build_hint()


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
	_hint.offset_left = -220
	_hint.offset_right = 220
	_hint.offset_top = -160
	_hint.offset_bottom = -134
	_hint.visible = false
	layer.add_child(_hint)


var enabled := true     # (the town's truck only drives home once the route is done)


func near_player() -> bool:
	return _near_player()


func _near_player() -> bool:
	return player != null and is_inside_tree() and player.global_position.distance_to(global_position) <= CLICK_RANGE


# A click in the world (from the player): did it land on the truck?
func on_click(screen_position: Vector2) -> void:
	if not _near_player():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	# A row of spheres along the truck, from the back to the cab.
	for x in [-4.5, -1.5, 1.5, 4.5]:
		var center := global_transform * Vector3(x, 3.6, 0)
		var to_center := center - origin
		var along := to_center.dot(direction)
		if along > 0.0 and (to_center - direction * along).length() <= 3.8:
			travel_requested.emit()
			return


func _process(delta: float) -> void:
	_time += delta
	var near := _near_player()
	_hint.visible = near and enabled
	if near:
		_hint.text = "Interact to drive %s" % destination
	# A gentle idle bounce on its springs, like it's eager to go.
	if _model:
		_model.position.y = sin(_time * 2.4) * 0.05
