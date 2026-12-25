extends Node
## Headless test for twists that shove the captain (Dune Diner's sandstorm,
## Gearworks' belt): the shove is a steady drift, never builds up, and the
## captain can always walk out of it, even when blown against a wall. Also
## checks Coral Cove's high tide leaves the food stalls' platforms clear of
## the water's surface (level surfaces flicker).
## Run: godot --headless --path . res://tests/twist_push_test.tscn

var failures := 0
var scene: Node3D
var cap: Captain


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	SaveManager.enabled = false
	await _storm()
	await _belt()
	await _tide()
	EventBus.joystick_input.emit(Vector2.ZERO)
	print("TWIST PUSH TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _open(id: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.switch_planet(id)
	GameState.intros_seen[id] = true
	GameState.hints_seen["practice_" + id] = true
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		var uid := str(e["id"])
		if not uid.begins_with("sandstorm") and not uid.begins_with("fuel"):
			GameState.unlock_entry(e)
	scene = (load("res://scenes/planets/%s.tscn" % id) as PackedScene).instantiate()
	add_child(scene)
	await _frames(20)
	cap = scene.get_node("Captain")


func _close() -> void:
	EventBus.joystick_input.emit(Vector2.ZERO)
	scene.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## Moves with the stick held at `dir` for `n` frames; returns the distance
## covered along `dir`.
func _walk(dir: Vector2, n: int) -> float:
	var from := cap.global_position
	EventBus.joystick_input.emit(dir)
	await _frames(n)
	EventBus.joystick_input.emit(Vector2.ZERO)
	return _flat(cap.global_position - from).dot(Vector3(dir.x, 0, dir.y))


func _storm() -> void:
	await _open("dune")
	var storm := scene.get_node("Sandstorm") as Sandstorm
	storm.cfg = storm.cfg.duplicate()
	storm.cfg["storm_time"] = 60.0
	storm._windbreak = false
	storm.force_phase(Sandstorm.Phase.STORM)
	var push := storm.push_velocity().length()
	var wind := storm.wind_dir()
	# Standing still in the open: a steady drift at the storm's own speed.
	cap.global_position = Vector3(5.5, 0.1, 1.4)
	cap.halt()
	await _frames(10)
	var from := cap.global_position
	await _frames(30)
	var speed := _flat(cap.global_position - from).length() / 0.5
	check(speed > push * 0.6 and speed < push * 1.4, "storm: an idle captain drifts at %.1f m/s (the wind is %.1f)" % [speed, push])
	# Blown into the wall downwind, then walking straight back out.
	cap.global_position = Vector3(-7.0, 0.1, 5.0)
	await _frames(240)
	var pinned := cap.global_position
	await _frames(20)
	check(_flat(cap.global_position - pinned).length() < 1.2, "storm: the wind has blown the captain to a wall (%.1f, %.1f)" % [pinned.x, pinned.z])
	var out := await _walk(Vector2(-wind.x, -wind.z).normalized(), 60)
	check(out > 0.8, "storm: the captain can walk back out against the wind (%.2f m in 1 s)" % out)
	# And from every wall and corner, in the direction away from it.
	for spot: Array in [[Vector3(-9.2, 0.1, 7.2), Vector2(1, -1)], [Vector3(-9.2, 0.1, -2.0), Vector2(1, 0)], [Vector3(0, 0.1, 7.2), Vector2(0, -1)], [Vector3(-9.2, 0.1, 3.0), Vector2(1, 0)]]:
		cap.global_position = spot[0]
		cap.halt()
		await _frames(45)
		var went := await _walk((spot[1] as Vector2).normalized(), 60)
		check(went > 0.8, "storm: walks away from (%.0f, %.0f): %.2f m in 1 s" % [(spot[0] as Vector3).x, (spot[0] as Vector3).z, went])
	storm.force_phase(Sandstorm.Phase.CALM)
	await _frames(20)
	from = cap.global_position
	await _frames(20)
	check(_flat(cap.global_position - from).length() < 0.05, "storm: the captain stands still once it is over")
	await _close()


func _belt() -> void:
	await _open("gear")
	var loop := get_tree().get_first_node_in_group("conveyor_loop") as ConveyorLoop
	var on := Vector3.INF
	for i in 80:
		var p := Vector3(loop._centre.x + loop._half.x, 0.1, loop._centre.y - 1.0 + i * 0.025)
		if loop.belt_velocity(p) != Vector3.ZERO:
			on = p
			break
	check(on != Vector3.INF, "belt: found the belt")
	cap.global_position = on
	cap.halt()
	await _frames(8)
	var speed := _flat(cap.velocity).length()
	var top := 0.0
	for i in 40:
		await get_tree().physics_frame
		top = maxf(top, _flat(cap.velocity).length())
	check(top < loop.speed() * 1.5, "belt: riding it stays at the belt's speed (%.1f, top %.1f, belt %.1f)" % [speed, top, loop.speed()])
	cap.global_position = on
	cap.halt()
	var went := await _walk(Vector2(1, 0), 60)
	check(went > 0.8, "belt: the captain can step off sideways (%.2f m)" % went)
	await _close()


func _tide() -> void:
	await _open("coral")
	var tide := get_tree().get_first_node_in_group("tide_water") as TideWater
	tide.force_phase(TideWater.Phase.HIGH)
	await _frames(5)
	var water := tide._water.global_position.y
	for s in get_tree().get_nodes_in_group("stations"):
		var st := s as Station
		if st == null or not scene.is_ancestor_of(st):
			continue
		var plinth := st._dress.get_node("Plinth") as MeshInstance3D
		var top := (plinth.global_transform * plinth.get_aabb()).end.y
		check(absf(top - water) > 0.02, "tide: %s's platform (%.3f) clears the water (%.3f)" % [st.station_id, top, water])
	await _close()
