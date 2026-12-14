extends Node
## Headless test for milestone 2: buying from the Upgrades menu (no floor pads), pacing chain, seating,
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
var director: UnlockDirector
var hud: HUD
var _paid_from := -1
var _wait := 0.0


func _ready() -> void:
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	Engine.time_scale = 2.0 if shots_dir else 4.0
	GameState.pad_paid["soda"] = 40  # an old save that had started paying a floor pad
	moon = MOON.instantiate()
	add_child(moon)
	director = moon.get_node("UnlockDirector")
	hud = moon.get_node("HUD")
	# No customers until the credit checks are done (walk-outs cost money).
	moon.get_node("CustomerSpawner").set_process(false)
	captain = moon.get_node("Captain")
	counter = moon.get_node("Counter")
	var soda_pad: Vector3 = moon.get_node("UnlockPads/Pad_soda").global_position
	var grill_zone: Vector3 = moon.get_node("Stations/Grill/PickupZone").global_position
	var soda_zone: Vector3 = moon.get_node("Stations/Soda/PickupZone").global_position
	var serve_zone: Vector3 = counter.serve_zone.global_position
	var combo_input: Vector3 = moon.get_node("Stations/Combo/InputZone").global_position
	var combo_pickup: Vector3 = moon.get_node("Stations/Combo/PickupZone").global_position
	var table1: Table = moon.get_node("Dining/Table1")
	var table2: Table = moon.get_node("Dining/Table2")

	var cash_table := {}  # the table the captain collects from
	steps = [
		{"name": "start with Grill + Soda, no floor pads", "until": func() -> bool:
			return GameState.is_unlocked("soda") and moon.get_node("Stations/Soda/Visual").visible \
				and moon.get_node("UnlockPads").get_children().all(func(p: Node) -> bool: return not (p as Node3D).visible)},
		{"name": "money paid into old pads is refunded", "until": func() -> bool: return GameState.credits == 40 and GameState.pad_paid.is_empty()},
		{"name": "the Cashier-bot is offered first", "until": func() -> bool:
			return director.current_entry().get("id", "") == "cashier_bot"},
		{"name": "give 110 credits", "do": func() -> void: GameState.add_credits(110)},
		{"name": "walk over the old soda pad spot", "goto": soda_pad},
		{"name": "walking never spends money", "until": func() -> bool:
			_wait += get_physics_process_delta_time()
			return _wait > 1.5 and GameState.credits == 150},
		{"name": "top up 60 credits", "do": func() -> void: GameState.add_credits(60)},
		{"name": "open Upgrades", "do": func() -> void: hud.upgrades_menu.open()},
		{"name": "Upgrades shows an enabled Buy button", "until": func() -> bool:
			var b := hud.upgrades_menu.find_child("Buy_cashier_bot", true, false) as Button
			return hud.upgrades_menu.is_open() and b != null and not b.disabled},
		{"name": "tap Buy", "do": func() -> void:
			_paid_from = GameState.credits - director.price_of(director.current_entry())
			(hud.upgrades_menu.find_child("Buy_cashier_bot", true, false) as Button).pressed.emit()},
		{"name": "the menu closes to show it off", "until": func() -> bool: return not hud.upgrades_menu.is_open()},
		{"name": "Cashier-bot hired, change kept", "until": func() -> bool: return GameState.is_unlocked("cashier_bot") and GameState.credits == _paid_from},
		{"name": "tables offered next", "until": func() -> bool: return director.current_entry().get("id", "") == "tables_1"},
		{"name": "debug-buy tables 1-2", "do": func() -> void: EventBus.debug_unlock_next_requested.emit()},
		{"name": "tables active", "until": func() -> bool: return table1.active and table2.active and GameState.is_unlocked("table_2")},
		{"name": "waiter offered right after the tables", "until": func() -> bool: return director.current_entry().get("id", "") == "waiter_bot"},
		{"name": "debug-buy waiter", "do": func() -> void: EventBus.debug_unlock_next_requested.emit()},
		{"name": "customers start arriving", "do": func() -> void: moon.get_node("CustomerSpawner").set_process(true)},
		{"name": "walk to grill", "goto": grill_zone},
		{"name": "pick up burgers", "until": func() -> bool: return captain.carry.count() >= captain.carry.capacity / 2},
		{"name": "walk to soda machine", "goto": soda_zone},
		{"name": "pick up sodas", "until": func() -> bool: return captain.carry.count() == captain.carry.capacity},
		{"name": "walk to counter", "goto": serve_zone},
		{"name": "a served customer sits down", "until": func() -> bool: return seated >= 1},
		{"name": "cash appears on a table", "until": func() -> bool: return table1.cash_pile.total + table2.cash_pile.total > 0},
		{"name": "walk to table with cash", "goto_fn": func() -> Vector3:
			var t := table1 if table1.cash_pile.total > 0 else table2
			cash_table["t"] = t
			return t.global_position + Vector3(0, 0, 0.8)},
		# Only the table walked to: a second customer may pay at the other one.
		{"name": "collect table cash", "until": func() -> bool:
			return cash_table["t"].cash_pile.total == 0},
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
			return GameState.next_unlock_entry().get("id", "") == "fuel_1" and director.current_entry().is_empty() and not GameState.fuel_unlocked()},
		{"name": "levelling every station to 25 puts fuel on sale", "do": func() -> void:
			for st: Dictionary in BalanceDB.get_planet_value("stations", []):
				while GameState.station_level(st["id"]) < 25:
					GameState.upgrade_station(st["id"])},
		{"name": "fuel offered", "until": func() -> bool: return director.current_entry().get("id", "") == "fuel_1"},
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
