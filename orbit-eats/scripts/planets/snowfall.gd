class_name Snowfall
extends Node3D
## Gentle snowfall that follows the camera, much heavier during a Blizzard.

@export var follow_path: NodePath
@export var light_amount: int = 160
@export var heavy_amount: int = 420

var _follow: Node3D
var _light: CPUParticles3D
var _heavy: CPUParticles3D


func _ready() -> void:
	_follow = get_node_or_null(follow_path)
	_light = _make(light_amount, 1.2, 0.08)
	_heavy = _make(heavy_amount, 3.0, 0.1)
	_heavy.emitting = Economy.rush_active
	EventBus.rush_changed.connect(func(on: bool) -> void: _heavy.emitting = on)
	if bool(GameState.get_setting("battery_saver", false)):
		_light.amount = light_amount / 2


func _make(amount: int, wind: float, flake: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(12, 0.5, 12)
	p.direction = Vector3(wind * 0.2, -1, 0.1)
	p.spread = 15.0
	p.gravity = Vector3(wind, -1.5, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.0
	var q := QuadMesh.new()
	q.size = Vector2(flake, flake) * 1.7
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = PropKit.dot_texture()  # round and soft
	m.albedo_color = Color(1, 1, 1, 0.9)
	q.material = m
	p.mesh = q
	p.position = Vector3(0, 9, 0)
	add_child(p)
	return p


func _process(_delta: float) -> void:
	if _follow:
		global_position = Vector3(_follow.global_position.x, 0, _follow.global_position.z)
