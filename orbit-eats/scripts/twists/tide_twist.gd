class_name TideTwist
extends TwistModule
## Coral Cove: at high tide the captain wades at `slow` × speed anywhere
## off the boardwalks (TideWater does the cycle, the water and the pearls).

var _was_in: bool = false


func floor_height(world_pos: Vector3) -> float:
	var tide := TwistManager.get_tree().get_first_node_in_group("tide_water") as TideWater
	return tide.floor_height(world_pos) if tide else 0.0


func modify_velocity(captain: Captain, _desired: Vector3, current: Vector3, _delta: float) -> Vector3:
	var tide := captain.get_tree().get_first_node_in_group("tide_water") as TideWater
	if tide == null or not tide.is_flooded(captain.global_position):
		_was_in = false
		return current
	if not _was_in:
		_was_in = true
		TwistFx.first_contact(id, cfg, captain)
	return current.limit_length(captain.move_speed * float(cfg.get("slow", 0.5)))
