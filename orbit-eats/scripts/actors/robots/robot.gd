class_name Robot
extends CharacterBody3D
## Base class for robot staff. Moves with NavigationAgent3D and runs a job
## state machine in `_job()`, overridden by Cook/Waiter/Cashier/Busser bots.
## Robots interact with stations, the counter and cash piles exactly like the
## captain does: by standing in their zones (they are in the "carrier" group).

@export var staff_id: String = ""

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var model: Node3D = $Model
@onready var carry: CarryStack = $Model/CarryStack

## Interaction flags read by zones.
var is_robot: bool = true
var is_server: bool = false
var collects_cash: bool = false
var pickup_time: float = 0.3

var speed: float = 3.0
var acceleration: float = 20.0
var home: Vector3
var staff_cfg: Dictionary = {}
var robot_cfg: Dictionary = {}

## Drone-bots fly straight to their target over everything.
var fly_direct: bool = false
## Which robot of a multi-robot hire this is (Nimbus has 3 Cashier-bots).
var instance_index: int = 0
## Golem-bots stomp straight over hot magma tiles; other robots wait.
var heat_immune: bool = false
var waiting_for_heat: bool = false

var _moving: bool = false
var _deck: SkyDeck
var _art: Node3D
var _heat: HeatFloor
var _hover: float = 0.0  # extra height while flying over a gap
var _move_frames: int = 0  # physics frames since go_to (path isn't ready on frame 0)
var _target: Vector3
var _time: float = 0.0
var _think_timer: float = 0.0


func _ready() -> void:
	add_to_group("carrier")
	add_to_group("robots")
	robot_cfg = BalanceDB.get_global("robots", {})
	for s: Dictionary in BalanceDB.get_planet_value("staff", []):
		if s["id"] == staff_id:
			staff_cfg = s
	_art = ModelFactory.robot(staff_id)
	model.add_child(_art)
	Cosmetics.apply_robot(_art)
	# A bound method (not a lambda) so the connection goes away with the robot.
	EventBus.cosmetics_changed.connect(_on_cosmetics_changed)
	pickup_time = float(robot_cfg.get("pickup_time", pickup_time))
	acceleration = float(robot_cfg.get("acceleration", acceleration))
	_apply_stats()
	EventBus.robot_upgraded.connect(func(id: String, _lvl: int) -> void:
		if id == staff_id:
			_apply_stats())
	EventBus.boost_changed.connect(_apply_stats)
	_think_timer = randf() * 0.3
	_deck = get_tree().get_first_node_in_group("sky_deck") as SkyDeck
	_heat = get_tree().get_first_node_in_group("heat_floor") as HeatFloor
	heat_immune = heat_immune or bool(staff_cfg.get("heat_immune", false))
	if fly_direct:
		collision_mask = 0  # flies over stations, counters and tables


func _on_cosmetics_changed() -> void:
	if is_instance_valid(_art):
		Cosmetics.apply_robot(_art)


## Speed and carry from config plus robot upgrade levels.
func _apply_stats() -> void:
	var level := GameState.robot_level(staff_id)
	var speed_mod := 0.0
	var carry_bonus := 0
	for l: Dictionary in BalanceDB.get_global("robot_upgrade_levels", []):
		if int(l["level"]) > level:
			continue
		match l["effect"]:
			"speed":
				speed_mod += float(l["value"])
			"carry":
				carry_bonus += int(l["value"])
	speed = float(staff_cfg.get("speed", 3.0)) * (1.0 + speed_mod) * Economy.staff_speed_multiplier()
	var cap := int(staff_cfg.get("carry", 0))
	if cap > 0:
		carry.capacity = cap + carry_bonus
	elif carry:
		carry.queue_free()
		carry = null


# --- Movement ----------------------------------------------------------------

func go_to(pos: Vector3) -> void:
	_target = pos
	_moving = true
	_move_frames = 0
	agent.target_position = pos


func stop() -> void:
	_moving = false


func is_moving() -> bool:
	return _moving


func distance_to_target() -> float:
	var d := _target - global_position
	d.y = 0.0
	return d.length()


func _nav_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) > 0


func _physics_process(delta: float) -> void:
	_time += delta
	var desired := Vector3.ZERO
	if _moving and fly_direct:
		if distance_to_target() < 0.15:
			_moving = false
		else:
			var to := _target - global_position
			to.y = 0.0
			desired = to.normalized() * minf(speed, to.length() / maxf(delta, 0.001))
	elif _moving and _nav_ready():
		_move_frames += 1
		var finished := _move_frames > 2 and agent.is_navigation_finished()
		if finished or distance_to_target() < agent.target_desired_distance:
			_moving = false
		else:
			var next := agent.get_next_path_position()
			var dir := next - global_position
			dir.y = 0.0
			if dir.length() > 0.01:
				desired = dir.normalized() * speed
	waiting_for_heat = false
	if desired != Vector3.ZERO and _heat != null and not heat_immune and _heat.blocks(global_position, desired):
		desired = Vector3.ZERO  # wait for the magma ahead to cool
		waiting_for_heat = true
	var horizontal := Vector3(velocity.x, 0, velocity.z).move_toward(desired, acceleration * delta)
	velocity = Vector3(horizontal.x, 0.0, horizontal.z)
	move_and_slide()

	var spd := horizontal.length()
	if spd > 0.1:
		var yaw := atan2(-horizontal.x, -horizontal.z)
		model.rotation.y = lerp_angle(model.rotation.y, yaw, clampf(10.0 * delta, 0.0, 1.0))
	# Over open sky (Nimbus), robots lift up and fly across the gap.
	var over_gap := fly_direct or (_deck != null and _deck.is_over_gap(global_position))
	_hover = move_toward(_hover, 0.7 if over_gap else 0.0, delta * 2.5)
	model.position.y = 0.08 + sin(_time * 3.0) * 0.04 + _hover + TwistManager.floor_height(global_position)
	model.rotation.x = -clampf(spd / maxf(speed, 0.1), 0.0, 1.0) * 0.15
	if carry:
		carry.sway = clampf(spd / maxf(speed, 0.1), 0.0, 1.0)

	_think_timer -= delta
	_job(delta)


## Override in subclasses. Called every physics frame after movement.
func _job(_delta: float) -> void:
	pass


## True once every `think_interval` seconds, for cheap decision making.
func _should_think() -> bool:
	if _think_timer > 0.0:
		return false
	_think_timer = float(robot_cfg.get("think_interval", 0.5))
	return true


func _first_in_group(group: String) -> Node:
	return get_tree().get_first_node_in_group(group)
