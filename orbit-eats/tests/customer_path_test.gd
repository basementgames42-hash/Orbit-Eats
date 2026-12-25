extends Node
## Headless test for how customers walk: on every map, the way from the door
## to each counter and seat, between them, and back out must go round tables,
## stalls, ponds and other solid things instead of through them.
## Run: godot --headless --path . res://tests/customer_path_test.tscn
## (add "-- --planets=coral,dune" to check only those)

const IDS := ["moon", "ice", "gas", "lava", "coral", "dune", "volt", "fungi", "gear", "candy", "bayou", "prism",
	"nebula", "horizon", "carnival", "drivein", "nightmarket"]

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	SaveManager.enabled = false
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--planets="):
			only = a.trim_prefix("--planets=").split(",")
	for id in IDS:
		if only.is_empty() or id in only:
			await _planet(id)
	print("CUSTOMER PATH TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _planet(id: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	var event := {}
	for m: Dictionary in WeekendEvent.maps():
		if str(m["planet"]) == id:
			event = m
	if event.is_empty():
		GameState.switch_planet(id)
	else:
		WeekendEvent.debug_open = true
		WeekendEvent.debug_map = str(event["id"])
		GameState.enter_event(id, WeekendEvent._state())
	GameState.intros_seen[id] = true
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(e)
	var scene: Node3D = (load("res://scenes/planets/%s.tscn" % id) as PackedScene).instantiate()
	add_child(scene)
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	spawner.set_process(false)
	spawner.set_physics_process(false)
	var nav: NavBaker = scene.find_children("*", "NavBaker", true, false)[0]
	for i in 60:
		await get_tree().physics_frame
		if i > 4 and nav.is_baked:
			break
	for i in 3:
		await get_tree().physics_frame
	var bad := 0
	var walks := 0
	for counter: Counter in scene.find_children("*", "Counter", true, false):
		var dock := counter.dock()
		var from: Vector3 = dock[0] if not dock.is_empty() else spawner.spawn_point.global_position
		var door: Vector3 = dock[1] if not dock.is_empty() else spawner.entry_point.global_position
		var front: Vector3 = counter._queue_spots[0]
		bad += _walks_through(scene, id, "door to counter", from, front, from, door, [])
		bad += _walks_through(scene, id, "counter to door", front, from, from, door, [])
		walks += 2
		var dining := counter.get_node_or_null(counter.dining_path) as Dining
		if dining == null:
			continue
		for table in dining.tables:
			for i in table.seats_root.get_child_count():
				var seat := table.seat_position(i)
				var name_of := "%s seat %d" % [table.name, i]
				bad += _walks_through(scene, id, "door to " + name_of, from, seat, from, door, dining.route_in())
				bad += _walks_through(scene, id, "counter to " + name_of, front, seat, from, door, dining.route_in())
				bad += _walks_through(scene, id, name_of + " to door", seat, from, from, door, dining.route_out())
				walks += 3
	check(bad == 0, "%s: customers walk round everything (%d of %d walks cut through something)" % [id, bad, walks])
	GameState.leave_event()
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Plans one walk and returns 1 if it cuts through something solid.
func _walks_through(scene: Node3D, id: String, what: String, from: Vector3, to: Vector3, spawn: Vector3, door: Vector3,
		lanes: Array[Vector3]) -> int:
	var c: Customer = (load("res://scenes/actors/customer.tscn") as PackedScene).instantiate()
	scene.add_child(c)
	var sp: String = BalanceDB.get_all_species()[0]["id"]
	c.start(sp, [] as Array[String], from, door, spawn)
	c._walk(to, Callable(), lanes)
	var way: Array[Vector3] = [from]
	way.append_array(c._path)
	c.queue_free()
	var space := scene.get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = 1
	for i in way.size() - 1:
		var a := way[i]
		var b := way[i + 1]
		var steps := maxi(1, ceili(Vector2(a.x - b.x, a.z - b.z).length() / 0.15))
		for s in steps:
			var p := a.lerp(b, float(s) / steps)
			q.position = Vector3(p.x, 0.45, p.z)
			for hit in space.intersect_point(q, 4):
				var body: Node = hit["collider"]
				if body is StaticBody3D:
					print("  %s, %s: through %s at %s" % [id, what, scene.get_path_to(body), q.position.snapped(Vector3.ONE * 0.1)])
					return 1
	return 0
