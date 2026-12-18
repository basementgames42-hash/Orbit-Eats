class_name SandstormTwist
extends TwistModule
## Dune Diner: during a sandstorm the wind shoves the captain along
## (Sandstorm does the weather, burying and awnings).

var _was_in: bool = false


func modify_velocity(captain: Captain, _desired: Vector3, current: Vector3, _delta: float) -> Vector3:
	var storm := captain.get_tree().get_first_node_in_group("sandstorm") as Sandstorm
	if storm == null or not storm.is_storming():
		_was_in = false
		return current
	if not _was_in:
		_was_in = true
		TwistFx.first_contact(id, cfg, captain)
	return current + storm.push_velocity()
