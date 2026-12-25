class_name CameraRig
extends Node3D
## Fixed isometric-style camera (45° pitch) that smoothly follows a target.
## The player has no camera control.

@export var target_path: NodePath
@export var pitch_degrees: float = 45.0
@export var distance: float = 17.0
@export var follow_speed: float = 6.0
@export var look_offset: Vector3 = Vector3(0, 0.5, -0.5)
## Keep the camera inside these XZ bounds (centre of view).
@export var bounds_min: Vector2 = Vector2(-5.0, -5.0)
@export var bounds_max: Vector2 = Vector2(5.0, 6.0)

@onready var camera: Camera3D = $Camera3D
var _target: Node3D
var _shake: float = 0.0
var _base_cam_pos: Vector3
## Cutscenes (the rocket launch): follow this node instead, ignoring the
## bounds and its height, at `_cine_distance`.
var _cine_target: Node3D
var _cine_distance: float = -1.0
var _distance_now: float = -1.0


## Points the camera at `node` for a cutscene, optionally closer or further
## (distance in metres). Pass null to go back to following the captain.
func cinematic(node: Node3D, cine_distance: float = -1.0) -> void:
	_cine_target = node
	_cine_distance = cine_distance


func _ready() -> void:
	_target = get_node_or_null(target_path)
	var pitch := deg_to_rad(pitch_degrees)
	camera.position = Vector3(0, sin(pitch), cos(pitch)) * distance
	camera.rotation = Vector3(-pitch, 0, 0)
	# Nothing ever comes this close, and a near plane at a few centimetres
	# makes level surfaces a little apart flicker.
	camera.near = 1.0
	_base_cam_pos = camera.position
	EventBus.camera_shake.connect(func(strength: float) -> void:
		if not bool(GameState.get_setting("reduce_motion", false)):
			_shake = maxf(_shake, strength))
	if _target:
		global_position = _focus()


func _focus() -> Vector3:
	if _cine_target and is_instance_valid(_cine_target):
		var c := _cine_target.global_position
		return Vector3(c.x, c.y * 0.85, c.z) + look_offset
	var p := _target.global_position + look_offset
	p.x = clampf(p.x, bounds_min.x, bounds_max.x)
	p.z = clampf(p.z, bounds_min.y, bounds_max.y)
	p.y = 0.0
	return p


func _process(delta: float) -> void:
	if _target or _cine_target:
		var speed := follow_speed * (0.6 if _cine_target else 1.0)
		global_position = global_position.lerp(_focus(), clampf(speed * delta, 0.0, 1.0))
	# Ease the camera distance towards the cutscene's (or the normal) value.
	var want := _cine_distance if _cine_target and _cine_distance > 0.0 else distance
	if _distance_now < 0.0:
		_distance_now = distance
	if not is_equal_approx(_distance_now, want):
		_distance_now = move_toward(_distance_now, want, absf(want - _distance_now) * 3.0 * delta + 0.01)
		var pitch := deg_to_rad(pitch_degrees)
		_base_cam_pos = Vector3(0, sin(pitch), cos(pitch)) * _distance_now
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 0.8)
		camera.position = _base_cam_pos + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
	else:
		camera.position = _base_cam_pos
