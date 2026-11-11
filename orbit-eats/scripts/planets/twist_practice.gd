class_name TwistPractice
extends Node3D
## The one-step mini tutorial for a planet's new twist (design doc "Planet
## Transition" step 5): on the first visit, once the intro card is closed, a
## hint and a guide arrow send the captain to a target for a few seconds.
## Config: the new twist's block in the planet config → "practice"
## {text, target (node path from the planet root), seconds}.

@export var captain_path: NodePath

var _cfg: Dictionary
var _captain: Node3D
var _target: Node3D
var _arrows: GuideArrows
var _left: float = 0.0
var _started: bool = false


func _ready() -> void:
	var twist := str(BalanceDB.get_planet_value("twists", {}).get("new", ""))
	_cfg = BalanceDB.get_planet_value(twist, {}).get("practice", {}) if not twist.is_empty() else {}
	var key := "practice_" + BalanceDB.current_planet_id
	if _cfg.is_empty() or GameState.hints_seen.has(key):
		queue_free()
		return
	_captain = get_node(captain_path)
	_target = get_parent().get_node_or_null(str(_cfg.get("target", "")))
	_left = float(_cfg.get("seconds", 10.0))


func _physics_process(delta: float) -> void:
	# Runs only while the game is unpaused, i.e. after the intro card closes.
	if not _started:
		_started = true
		_arrows = GuideArrows.new()
		_arrows.captain = _captain
		_arrows.guide_distance = 2.5
		add_child(_arrows)
		_arrows.point_at(_target)
		EventBus.tutorial_guidance.emit(true)
		EventBus.tutorial_instruction.emit(str(_cfg.get("text", "")), false)
		return
	_left -= delta
	var reached := _target != null and _captain.global_position.distance_to(_target.global_position) < float(_cfg.get("reach_distance", 2.2))
	if _left <= 0.0 or reached:
		_finish()


func _finish() -> void:
	GameState.hints_seen["practice_" + BalanceDB.current_planet_id] = true
	EventBus.tutorial_guidance.emit(false)
	EventBus.tutorial_finished.emit()
	set_physics_process(false)
	queue_free()
