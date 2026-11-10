class_name PlowBot
extends Robot
## Frostbite Station robot: sweeps up shattered items and keeps one ice lane
## gritted (the IceFloor grits the planet's "plow_lane" as soon as a Plow-bot
## is hired). With nothing to sweep it patrols that lane.

var _target_shards: Node3D
var _patrol_index: int = 0


func _job(_delta: float) -> void:
	if _target_shards and not is_instance_valid(_target_shards):
		_target_shards = null
	if _target_shards:
		if not is_moving() and distance_to_target() < 0.6:
			(_target_shards as Shards).clear()
			_target_shards = null
		return
	if not _should_think():
		return
	_target_shards = _nearest_shards()
	if _target_shards:
		go_to(_target_shards.global_position)
		return
	if not is_moving():
		_patrol()


func _nearest_shards() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for s: Node3D in get_tree().get_nodes_in_group("shards"):
		var d := global_position.distance_to(s.global_position)
		if d < best_d:
			best_d = d
			best = s
	return best


func _patrol() -> void:
	var ice := get_tree().get_first_node_in_group("ice_floor") as IceFloor
	if ice == null:
		return
	var lane := ice.plow_lane()
	if lane.is_empty():
		return
	# Walk end to end along the gritted lane.
	_patrol_index = (_patrol_index + 1) % 2
	go_to(ice.cell_center(lane[0] if _patrol_index == 0 else lane[lane.size() - 1]))
