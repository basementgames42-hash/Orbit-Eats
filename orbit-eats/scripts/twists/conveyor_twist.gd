class_name ConveyorTwist
extends TwistModule
## Gearworks: on the conveyor loop the belt carries the captain along
## (ConveyorLoop does the belt, jams, lever and hatch).

var _was_on: bool = false


func modify_velocity(captain: Captain, _desired: Vector3, current: Vector3, _delta: float) -> Vector3:
	var loop := captain.get_tree().get_first_node_in_group("conveyor_loop") as ConveyorLoop
	if loop == null:
		return current
	var push := loop.belt_velocity(captain.global_position)
	if push == Vector3.ZERO:
		_was_on = false
		return current
	if not _was_on:
		_was_on = true
		TwistFx.first_contact(id, cfg, captain)
	return current + push
