extends Node
## Headless test for milestone 2: unlock pads, pacing chain, seating,
## combo station discovery and the rocket finale.
## Run: godot --headless --path . res://tests/unlock_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var moon: Node3D
var captain: Captain
var counter: Counter
var steps: Array[Dictionary] = []
var step := 0
var elapsed := 0.0
var seated := 0
var shots_dir := ""


func _ready() -> void:
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	Engine.time_scale = 2.0 if shots_dir else 4.0
	moon = MOON.instantiate()
	add_child(moon)
	captain = moon.get_node("Captain")
	counter = moon.get_node("Counter")
	var soda_pad: Vector3 = moon.get_node("UnlockPads/Pad_soda").global_position
	var grill_zone: Vector3 = moon.get_node("Stations/Grill/PickupZone").global_position
	var serve_zone: Vector3 = counter.serve_zone.global_position
	var combo_input: Vector3 = moon.get_node("Stations/Combo/InputZone").global_position
	var combo_pickup: Vector3 = moon.get_node("Stations/Combo/PickupZone").global_position
	var table1: Table = moon.get_node("Dining/Table1")
	var table2: Table = moon.get_node("Dining/Table2")

	steps = [
		{"name": "only soda pad visible", "until": func() -> bool:
			return moon.get_node("UnlockPads/Pad_soda").visible and not moon.get_node("UnlockPads/Pad_fryer").visible},
		{"name": "give 100 credits (partial)", "do": func() -> void: GameState.add_credits(100)},
		{"name": "walk to soda pad", "goto": soda_pad},
		{"name": "partial payment kept", "until": func() -> bool:
			return GameState.credits == 0 and GameState.pad_paid.get("soda", 0) == 100},
		{"name": "top up 60 credits", "do": func() -> void: GameState.add_credits(60)},
		{"name": "soda unlocked", "until": func() -> bool: return GameState.is_unlocked("soda")},
		{"name": "change returned correctly", "until": func() -> bool: return GameState.credits == 10},
		{"name": "soda station active", "until": func() -> bool: return moon.get_node("Stations/Soda/Visual").visible},
		{"name": "tables pad shown", "until": func() -> bool: return moon.get_node("UnlockPads/Pad_tables_1").visible},
		{"name": "debug-buy tables 1-2", "do": func() -> void: EventBus.debug_unlock_next_requested.emit()},
		{"name": "tables active", "until": func() -> bool: return table1.active and table2.active and GameState.is_unlocked("table_2")},
		{"name": "waiter pad shown", "until": func() -> bool: return moon.get_node("UnlockPads/Pad_waiter_bot").visible},
		{"name": "debug-buy waiter", "do": func() -> void: EventBus.debug_unlock_next_requested.emit()},
		{"name": "walk to grill", "goto": grill_zone},
		{"name": "pick up burgers", "until": func() -> bool: return captain.carry.count() == captain.carry.capacity},
		{"name": "walk to counter", "goto": serve_zone},
		{"name": "a served customer sits down", "until": func() -> bool: return seated >= 1},
		{"name": "cash appears on a table", "until": func() -> bool: return table1.cash_pile.total + table2.cash_pile.total > 0},
		{"name": "walk to table with cash", "goto_fn": func() -> Vector3:
			var t := table1 if table1.cash_pile.total > 0 else table2
			return t.global_position + Vector3(0, 0, 0.8)},
		{"name": "collect table cash", "until": func() -> bool: return table1.cash_pile.total + table2.cash_pile.total == 0},
		{"name": "debug-buy tables 3-4..combo", "do": func() -> void: _debug_buy_until("combo")},
		{"name": "combo active", "until": func() -> bool: return GameState.is_unlocked("combo") and moon.get_node("Stations/Combo/InputZone").visible},
		{"name": "load tray with burger + fries", "do": func() -> void:
			while captain.carry.count() > 0:
				captain.carry.take().release()
			captain.carry.push(FoodItem.spawn("space_burger", moon))
			captain.carry.push(FoodItem.spawn("moon_fries", moon))},
		{"name": "walk to combo input", "goto": combo_input},
		{"name": "inputs dropped", "until": func() -> bool: return captain.carry.is_empty()},
		{"name": "moon meal discovered", "until": func() -> bool: return GameState.discovered_recipes.has("moon_meal")},
		{"name": "walk to combo pickup", "goto": combo_pickup},
		{"name": "picked up a moon meal", "until": func() -> bool: return captain.carry.has_product("moon_meal")},
		{"name": "fuel waits for every station at Lv 25", "until": func() -> bool:
			return GameState.next_unlock_entry().get("id", "") == "fuel_1" and not moon.get_node("UnlockPads/Pad_fuel_1").visible and not GameState.fuel_unlocked()},
		{"name": "levelling every station to 25 puts fuel on sale", "do": func() -> void:
			for st: Dictionary in BalanceDB.get_planet_value("stations", []):
				while GameState.station_level(st["id"]) < 25:
					GameState.upgrade_station(st["id"])},
		{"name": "fuel pad shown", "until": func() -> bool: return moon.get_node("UnlockPads/Pad_fuel_1").visible},
		{"name": "debug-buy rest", "do": func() -> void: _debug_buy_until("")},
		{"name": "planet complete", "until": func() -> bool: return GameState.planet_complete},
	]


func _debug_buy_until(stop_after: String) -> void:
	# Buys entries one by one (the director advances on a short timer).
	while true:
		var next := GameState.next_unlock_entry()
		if next.is_empty():
			return
		EventBus.debug_unlock_next_requested.emit()
		await get_tree().create_timer(0.6).timeout
		if next["id"] == stop_after:
			return


func _physics_process(delta: float) -> void:
	elapsed += delta
	for c: Customer in _all_customers():
		if c.state == Customer.State.EATING and not c.has_meta("counted"):
			c.set_meta("counted", true)
			seated += 1
	if step >= steps.size():
		print("UNLOCK TEST PASSED: credits=", GameState.credits, " progress=", GameState.planet_progress())
		get_tree().quit(0)
		return
	if elapsed > 90.0:
		print("UNLOCK TEST FAILED at step: ", steps[step]["name"], " credits=", GameState.credits,
			" next=", GameState.next_unlock_entry().get("id", ""), " carry=", captain.carry.count())
		get_tree().quit(1)
		return
	var s: Dictionary = steps[step]
	if s.has("do"):
		(s["do"] as Callable).call()
		_next()
	elif s.has("goto") or s.has("goto_fn"):
		var target: Vector3 = s["goto"] if s.has("goto") else (s["goto_fn"] as Callable).call()
		var to: Vector3 = target - captain.global_position
		to.y = 0
		if to.length() < 0.25:
			EventBus.joystick_input.emit(Vector2.ZERO)
			_next()
		else:
			var d := to.normalized()
			EventBus.joystick_input.emit(Vector2(d.x, d.z))
	elif (s["until"] as Callable).call():
		_next()


func _all_customers() -> Array:
	return moon.get_node("CustomerSpawner").get_children().filter(func(n: Node) -> bool: return n is Customer)


func _next() -> void:
	print("ok: ", steps[step]["name"], " (t=%.1fs)" % elapsed)
	step += 1
	elapsed = 0.0
	if shots_dir:
		var shot := shots_dir.path_join("u_%02d.png" % (step - 1))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
