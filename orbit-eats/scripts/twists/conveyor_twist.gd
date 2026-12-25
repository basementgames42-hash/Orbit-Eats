class_name ConveyorTwist
extends TwistModule
## Gearworks: on the conveyor loop the belt carries the captain along
## (ConveyorLoop does the belt, jams, lever and hatch).

var _was_on: bool = false


func push_velocity(captain: Captain) -> Vector3:
	var loop := captain.get_tree().get_first_node_in_group("conveyor_loop") as ConveyorLoop
	if loop == null:
		return Vector3.ZERO
	var push := loop.belt_velocity(captain.global_position)
	if push == Vector3.ZERO:
		_was_on = false
	elif not _was_on:
		_was_on = true
		TwistFx.first_contact(id, cfg, captain)
	return push
