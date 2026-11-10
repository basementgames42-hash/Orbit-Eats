class_name Rocket
extends Node3D
## Launch pad rocket with fuel tank slots that fill as the fuel unlocks are
## bought. When the planet is complete it rumbles, ready for launch. The HUD's
## Launch button (EventBus.launch_requested) plays the cutscene: the captain
## and robots board, the rocket lifts off in a cloud of smoke, then the
## travel screen takes over.

@export var tank_ids: Array[String] = ["fuel_1", "fuel_2", "fuel_3"]
@export var tank_radius: float = 0.85

@onready var body_root: Node3D = $Body

var _tanks: Dictionary = {}  # unlock id -> Node3D
var _ready_to_launch: bool = false
var _launching: bool = false
var _time: float = 0.0


func _ready() -> void:
	for i in tank_ids.size():
		var angle := PI * 0.5 + (float(i) - (tank_ids.size() - 1) * 0.5) * 0.9
		var pos := Vector3(cos(angle), 0.0, sin(angle)) * tank_radius + Vector3.UP * 0.2
		_set_tank(tank_ids[i], pos, GameState.is_unlocked(tank_ids[i]))
	EventBus.unlock_purchased.connect(_on_unlock)
	EventBus.planet_completed.connect(func(_id: String) -> void: _ready_to_launch = true)
	_ready_to_launch = GameState.planet_complete
	EventBus.launch_requested.connect(launch)


## Destination of this planet's rocket ("" if the next planet isn't out yet).
static func next_planet() -> String:
	var next := str(BalanceDB.get_planet_value("next_planet", ""))
	return next if bool(BalanceDB.planet_info(next).get("available", false)) else ""


func launch() -> void:
	var dest := next_planet()
	if _launching or dest.is_empty() or not GameState.planet_complete:
		return
	_launching = true
	_ready_to_launch = false
	body_root.position = Vector3.ZERO
	Analytics.log_event("planet_launch", {"from": BalanceDB.current_planet_id, "to": dest})
	# 1. Everyone boards.
	var door := global_position + Vector3(0, 0.3, 0.8)
	var boarding: Array[Node3D] = []
	var captain := get_tree().get_first_node_in_group("captain") as Node3D
	if captain:
		captain.set_physics_process(false)
		boarding.append(captain)
	for r: Node3D in get_tree().get_nodes_in_group("robots"):
		r.set_physics_process(false)
		boarding.append(r)
	var tw := create_tween().set_parallel()
	for n in boarding:
		tw.tween_property(n, "global_position", door, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.9).set_delay(0.3)
	await tw.finished
	for n in boarding:
		n.visible = false
	# 2. Lift-off: rumble, smoke, up and away.
	EventBus.sfx_requested.emit("unlock")
	for i in 6:
		Juice.dust_puff(get_parent(), global_position, 1.6, 12)
		EventBus.camera_shake.emit(0.25)
		await get_tree().create_timer(0.12).timeout
	var up := create_tween()
	up.tween_property(body_root, "position:y", 45.0, 2.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for i in 10:
		Juice.dust_puff(get_parent(), body_root.global_position, 0.8, 6)
		await get_tree().create_timer(0.15).timeout
	await up.finished
	# 3. Fly to the next planet.
	EventBus.fade_out_requested.emit()
	await get_tree().create_timer(0.45).timeout
	Travel.begin(get_tree(), dest)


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
	if not _ready_to_launch or _launching:
		return
	_time += delta
	body_root.position = Vector3(sin(_time * 40.0) * 0.03, absf(sin(_time * 3.0)) * 0.05, cos(_time * 37.0) * 0.03)
