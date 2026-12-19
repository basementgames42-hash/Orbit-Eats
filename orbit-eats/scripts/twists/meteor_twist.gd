class_name MeteorTwist
extends TwistModule
## Nebula Night: a meteor hit stuns the captain for a moment (MeteorStorm
## does the showers, domes and stardust).


func modify_velocity(captain: Captain, _desired: Vector3, current: Vector3, _delta: float) -> Vector3:
	var sh := captain.get_tree().get_first_node_in_group("meteor_storm") as MeteorStorm
	if sh and sh.stunned_left > 0.0:
		return Vector3.ZERO
	return current
