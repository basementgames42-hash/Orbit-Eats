extends Node
## Headless soak test for planets 5-14: unlocks everything, then a bot walks
## the captain between the stations and the counter for a while (sped up),
## with every twist running. Checks the captain never falls off or gets
## stuck, food gets cooked and sold, customers come and go, and nothing
## ends up at a NaN position. Script errors show in the output.
## Run: godot --headless --path . res://tests/soak_test.tscn

const IDS := ["coral", "dune", "volt", "fungi", "gear", "candy", "bayou", "prism", "nebula", "horizon"]
const SIM_SECONDS := 150.0

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	SaveManager.enabled = false
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 16
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():  # "-- --planets=coral,dune" checks only those
		if a.begins_with("--planets="):
			only = a.trim_prefix("--planets=").split(",")
	for id in IDS:
		if only.is_empty() or id in only:
			await _soak(id)
	Engine.time_scale = 1.0
	print("SOAK TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _soak(id: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.switch_planet(id)
	GameState.intros_seen[id] = true
	GameState.hints_seen["practice_" + id] = true
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(e)
	var scene: Node3D = (load("res://scenes/planets/%s.tscn" % id) as PackedScene).instantiate()
	add_child(scene)
	for i in 30:
		await get_tree().physics_frame
	var cap := get_tree().get_first_node_in_group("captain") as CharacterBody3D
	if cap == null:
		cap = scene.find_child("Captain", true, false) as CharacterBody3D
	check(cap != null, "%s: captain found" % id)
	if cap == null:
		scene.queue_free()
		return
	var targets: Array[Node3D] = []
	for s in get_tree().get_nodes_in_group("stations"):
		if scene.is_ancestor_of(s) and (s as Station).is_active():
			targets.append((s as Station).zone)
	for c in get_tree().get_nodes_in_group("counter"):
		if scene.is_ancestor_of(c):
			targets.append(c)
	check(targets.size() >= 3, "%s: has stations and a counter to walk to (%d)" % [id, targets.size()])
	var map := cap.get_world_3d().navigation_map
	var credits0 := GameState.credits
	var sold := [0]
	var on_sold := func(_a = null, _b = null) -> void: sold[0] += 1
	if EventBus.has_signal("customer_served"):
		EventBus.customer_served.connect(on_sold)
	var start := Time.get_ticks_msec()
	var t := 0.0
	var ti := 0
	var path := PackedVector3Array()
	var leg_t := 0.0
	var replan := 0.0
	var goal := Vector3.ZERO
	var stuck_legs := 0
	var falls := 0
	var nan := false
	var max_customers := 0
	var last_pos := cap.global_position
	while t < SIM_SECONDS:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		leg_t += dt
		replan += dt
		if not path.is_empty() and replan > 1.5:
			# Conveyors, tides and wormholes move the captain: re-plan.
			replan = 0.0
			path = NavigationServer3D.map_get_path(map, cap.global_position, goal, true)
			if path.size() > 0:
				path.remove_at(0)
			if path.is_empty():
				path = PackedVector3Array([goal])
		if path.is_empty():
			goal = targets[ti % targets.size()].global_position
			replan = 0.0
			path = NavigationServer3D.map_get_path(map, cap.global_position, goal, true)
			if path.size() > 0:
				path.remove_at(0)
			leg_t = 0.0
		if not path.is_empty():
			var to := path[0] - cap.global_position
			to.y = 0.0
			if to.length() < 0.35:
				path.remove_at(0)
				if path.is_empty():
					ti += 1
					cap.set("_joystick", Vector2.ZERO)
					for k in 20:  # stand on the zone a moment to pick up / hand over
						await get_tree().physics_frame
			else:
				cap.set("_joystick", Vector2(to.x, to.z).normalized())
		if leg_t > 14.0:
			stuck_legs += 1
			print("    stuck at %s heading for %s (%s)" % [cap.global_position.snapped(Vector3.ONE * 0.1), goal.snapped(Vector3.ONE * 0.1), targets[ti % targets.size()].get_parent().name])
			path = PackedVector3Array()
			ti += 1
		if cap.global_position.y < -1.0:
			falls += 1
		if not cap.global_position.is_finite():
			nan = true
			break
		max_customers = maxi(max_customers, scene.find_children("*", "Customer", true, false).size())
		last_pos = cap.global_position
	cap.set("_joystick", Vector2.ZERO)
	var bad_nodes := 0
	for n in scene.find_children("*", "Node3D", true, false):
		if not (n as Node3D).global_position.is_finite():
			bad_nodes += 1
	print("  %s: %.0fs real, +%d credits, %d served, stuck %d, falls %d, max customers %d" % [
		id, (Time.get_ticks_msec() - start) / 1000.0, GameState.credits - credits0, sold[0], stuck_legs, falls, max_customers])
	check(not nan, "%s: captain position stays valid" % id)
	check(bad_nodes == 0, "%s: no node at a NaN position (%d)" % [id, bad_nodes])
	check(falls == 0, "%s: captain never falls through the floor" % id)
	check(stuck_legs <= 2, "%s: captain doesn't get stuck walking between stations (%d)" % [id, stuck_legs])
	check(sold[0] > 0, "%s: customers got served (%d)" % [id, sold[0]])
	if EventBus.customer_served.is_connected(on_sold):
		EventBus.customer_served.disconnect(on_sold)
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
