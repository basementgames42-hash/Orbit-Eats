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


func _ready() -> void:
	_target = get_node_or_null(target_path)
	var pitch := deg_to_rad(pitch_degrees)
	camera.position = Vector3(0, sin(pitch), cos(pitch)) * distance
	camera.rotation = Vector3(-pitch, 0, 0)
	_base_cam_pos = camera.position
	EventBus.camera_shake.connect(func(strength: float) -> void:
		if not bool(GameState.get_setting("reduce_motion", false)):
			_shake = maxf(_shake, strength))
	if _target:
		global_position = _focus()


func _focus() -> Vector3:
	var p := _target.global_position + look_offset
	p.x = clampf(p.x, bounds_min.x, bounds_max.x)
	p.z = clampf(p.z, bounds_min.y, bounds_max.y)
	p.y = 0.0
	return p


func _process(delta: float) -> void:
	if _target:
		global_position = global_position.lerp(_focus(), clampf(follow_speed * delta, 0.0, 1.0))
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 0.8)
		camera.position = _base_cam_pos + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake
	else:
		camera.position = _base_cam_pos
