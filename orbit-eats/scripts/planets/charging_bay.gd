class_name ChargingBay
extends Node3D
## Robot charging bay (staff hire point). Each hired robot spawns here, and
## idle robots come back to their slot.

const ROBOT_SCENES := {
	"cook_bot": preload("res://scenes/actors/robots/cook_bot.tscn"),
	"waiter_bot": preload("res://scenes/actors/robots/waiter_bot.tscn"),
	"cashier_bot": preload("res://scenes/actors/robots/cashier_bot.tscn"),
	"busser_bot": preload("res://scenes/actors/robots/busser_bot.tscn"),
	"plow_bot": preload("res://scenes/actors/robots/plow_bot.tscn"),
	"drone_bot": preload("res://scenes/actors/robots/drone_bot.tscn"),
	"golem_bot": preload("res://scenes/actors/robots/golem_bot.tscn"),
}

@export var slot_offsets: Array[Vector3] = [
	Vector3(-0.8, 0, -0.5), Vector3(0.8, 0, -0.5), Vector3(-0.8, 0, 0.6), Vector3(0.8, 0, 0.6), Vector3(0, 0, 0)]

## staff_id -> Robot. Hires with "count" > 1 (Nimbus's three Cashier-bots)
## add the extra robots as "<staff_id>_2", "<staff_id>_3".
var robots: Dictionary = {}


func _ready() -> void:
	EventBus.unlock_purchased.connect(_on_unlock)
	for staff: Dictionary in BalanceDB.get_planet_value("staff", []):
		if GameState.is_unlocked(staff["id"]):
			_spawn.call_deferred(staff["id"], false)


func _on_unlock(id: String) -> void:
	if ROBOT_SCENES.has(id):
		_spawn(id, true)


func _spawn(staff_id: String, animate: bool) -> void:
	if robots.has(staff_id) or not ROBOT_SCENES.has(staff_id):
		return
	var count := 1
	for s: Dictionary in BalanceDB.get_planet_value("staff", []):
		if s["id"] == staff_id:
			count = maxi(1, int(s.get("count", 1)))
	for i in count:
		_spawn_one(staff_id, i, animate)


func _spawn_one(staff_id: String, index: int, animate: bool) -> void:
	var robot: Robot = ROBOT_SCENES[staff_id].instantiate()
	robot.instance_index = index
	var slot := to_global(slot_offsets[robots.size() % slot_offsets.size()])
	robot.home = slot
	get_parent().add_child(robot)
	robot.global_position = slot
	robots[staff_id if index == 0 else "%s_%d" % [staff_id, index + 1]] = robot
	if animate:
		robot.model.scale = Vector3.ONE * 0.1
		robot.create_tween().tween_property(robot.model, "scale", Vector3.ONE, 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
