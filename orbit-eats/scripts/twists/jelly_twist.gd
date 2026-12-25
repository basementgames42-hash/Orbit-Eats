class_name JellyTwist
extends TwistModule
## Sugar Moon: the chocolate river and its jelly launch pads (JellyRiver
## does it all; the module marks the twist active for intros and hints and
## says how high the jelly and the bridges are).


func floor_height(world_pos: Vector3) -> float:
	var river := TwistManager.get_tree().get_first_node_in_group("jelly_river") as JellyRiver
	return river.floor_height(world_pos) if river else 0.0
