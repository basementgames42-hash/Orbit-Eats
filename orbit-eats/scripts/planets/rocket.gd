class_name Rocket
extends Node3D
## Launch pad rocket with fuel tank slots that fill as the fuel unlocks are
## bought. When the planet is complete it rumbles, ready for launch
## (the launch cutscene and planet transition come in milestone 10).

@export var tank_ids: Array[String] = ["fuel_1", "fuel_2", "fuel_3"]
@export var tank_radius: float = 0.85

@onready var body_root: Node3D = $Body

var _tanks: Dictionary = {}  # unlock id -> Node3D
var _ready_to_launch: bool = false
var _time: float = 0.0


func _ready() -> void:
	for i in tank_ids.size():
		var angle := PI * 0.5 + (float(i) - (tank_ids.size() - 1) * 0.5) * 0.9
		var pos := Vector3(cos(angle), 0.0, sin(angle)) * tank_radius + Vector3.UP * 0.2
		_set_tank(tank_ids[i], pos, GameState.is_unlocked(tank_ids[i]))
	EventBus.unlock_purchased.connect(_on_unlock)
	EventBus.planet_completed.connect(func(_id: String) -> void: _ready_to_launch = true)
	_ready_to_launch = GameState.planet_complete


func _set_tank(id: String, pos: Vector3, full: bool) -> void:
	if _tanks.has(id):
		_tanks[id].queue_free()
	var tank := ModelFactory.fuel_tank(full)
	tank.position = pos
	body_root.add_child(tank)
	_tanks[id] = tank


func _on_unlock(id: String) -> void:
	if not _tanks.has(id):
		return
	var pos: Vector3 = _tanks[id].position
	_set_tank(id, pos, true)
	var tank: Node3D = _tanks[id]
	tank.scale = Vector3(1.4, 0.4, 1.4)
	create_tween().tween_property(tank, "scale", Vector3.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not _ready_to_launch:
		return
	_time += delta
	body_root.position = Vector3(sin(_time * 40.0) * 0.03, absf(sin(_time * 3.0)) * 0.05, cos(_time * 37.0) * 0.03)
