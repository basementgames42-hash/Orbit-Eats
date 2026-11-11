extends Node
## Headless test for Planet Three (Nimbus Station): low gravity platforms and
## Jump Pads, items floating away, Gravity Boots, Sky Bridges, the three
## counters and their docks, Floatlings, Puffers, the Storm Baron, the
## Drone-bot and robots crossing gaps, three Cashier-bots, the Lightning Rush
## and the Codex rewards.
## Run: godot --headless --path . res://tests/gas_test.tscn [-- --shots=<dir>]

const GAS := preload("res://scenes/planets/gas.tscn")

var failures: Array[String] = []
var shots_dir := ""
var scene: Node3D
var hud: HUD
var captain: Captain
var deck: SkyDeck


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	await _run()
	Engine.time_scale = 1.0
	if failures.is_empty():
		print("GAS TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("GAS TEST FAILED")
		get_tree().quit(1)


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _wait(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


func _shot(name: String) -> void:
	if shots_dir.is_empty():
		return
	await _frames(15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _hold(dir: Vector2, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		EventBus.joystick_input.emit(dir)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	EventBus.joystick_input.emit(Vector2.ZERO)


func _place(pos: Vector3) -> void:
	captain.global_position = pos
	captain.velocity = Vector3.ZERO
	await get_tree().physics_frame


func _clear_tray() -> void:
	while not captain.carry.is_empty():
		captain.carry.take().release()


func _run() -> void:
	GameState.switch_planet("ice")
	GameState.switch_planet("gas")
	check(GameState.current_planet == "gas" and GameState.is_unlocked("oven"), "switched to Nimbus Station (Cloud Oven free)")
	check(TwistManager.is_new_twist("low_gravity") and TwistManager.is_active("hot_food"), "low gravity (new) + hot food (returning)")
	check(is_equal_approx(TwistManager.hot_food().warmth_time(), 14.0), "hot food cools 30% faster than Frostbite (14 s)")

	scene = GAS.instantiate()
	add_child(scene)
	hud = scene.get_node("HUD")
	captain = scene.get_node("Captain")
	deck = scene.get_node("SkyDeck")
	await _frames(5)

	# --- Intro card and the jump practice ---
	check(hud.recap_menu.is_open(), "first visit shows the intro card")
	var intro := ""
	for l in hud.recap_menu.find_children("*", "Label", true, false):
		intro += (l as Label).text + "\n"
	check(intro.contains("Nimbus Station") and intro.contains("Low Gravity") and intro.contains("RETURNING"), "intro shows Low Gravity (new) and Hot Food (returning)")
	await _shot("gas_intro")
	hud.recap_menu.close()
	await _frames(3)
	check(hud.tutorial_panel.visible and hud.get_node("%TutorialLabel").text.contains("Jump Pad"), "practice hint: walk into the Jump Pad")
	var pad_w: JumpPad = scene.get_node("JumpPads/LaneW_A")
	check(captain.global_position.distance_to(pad_w.global_position) < 2.5, "the first jump pad is right next to the spawn point")
	await _shot("gas_start")

	# --- Platforms ---
	check(deck.platforms.size() == 3, "three floating platforms")
	check(deck.is_over_gap(Vector3(0, 0, -0.2)) and not deck.is_over_gap(Vector3(0, 0, 3)) and not deck.is_over_gap(Vector3(-8, 0, -5)), "gaps are told apart from platforms")
	var nav: NavBaker = scene.get_node("Navigation")
	check(await _wait(func() -> bool: return nav.is_baked, 10.0), "navmesh baked")
	await _place(Vector3(0, 0, 2.5))
	await _hold(Vector2(0, -1), 1.2)
	check(captain.global_position.z > 0.9 and captain.global_position.y > -0.2 and not captain.jumping, "the platform edge stops the captain walking off (z %.2f)" % captain.global_position.z)

	# --- Jump pads ---
	var times := {}  # lambdas capture locals by value, so record into a dictionary
	EventBus.captain_jumped.connect(func(_a: Vector3, _b: Vector3) -> void: times["jump"] = Time.get_ticks_msec() / 1000.0, CONNECT_ONE_SHOT)
	EventBus.captain_landed.connect(func(_p: Vector3) -> void: times["land"] = Time.get_ticks_msec() / 1000.0, CONNECT_ONE_SHOT)
	await _place(pad_w.global_position + Vector3(0, 0, 1.3))
	await _hold(Vector2(0, -1), 0.4)
	check(captain.jumping, "walking into a Jump Pad starts a float")
	var peak := 0.0
	while captain.jumping:
		peak = maxf(peak, captain.global_position.y)
		await get_tree().physics_frame
	var float_time: float = times.get("land", 0.0) - times.get("jump", 0.0)
	check(float_time > 1.0 and float_time < 1.45, "the float lasts about 1.2 s (%.2f s)" % float_time)
	check(peak > 1.0, "the captain floats up in an arc (peak %.2f m)" % peak)
	check(deck.platform_index(captain.global_position) == 1, "landed on Platform 2")
	check(GameState.field_manual.has("low_gravity"), "the first jump earns the Low Gravity Field Manual card")
	check(await _wait(func() -> bool: return GameState.hints_seen.has("practice_gas"), 2.0), "jumping finishes the practice")
	await _frames(10)
	check(not captain.jumping and deck.platform_index(captain.global_position) == 1, "landing doesn't bounce straight back")
	# Jumping back the other way.
	var pad_wb: JumpPad = scene.get_node("JumpPads/LaneW_B")
	await _place(pad_wb.global_position + Vector3(0, 0, -1.3))
	await _hold(Vector2(0, 1), 0.4)
	check(await _wait(func() -> bool: return not captain.jumping, 2.0) and deck.platform_index(captain.global_position) == 0, "the paired pad floats the captain back")

	# --- Items float away (and can be caught) ---
	var lg: LowGravityTwist = TwistManager.modules["low_gravity"]
	lg.cfg["float_away_chance"] = 1.0
	captain.carry.capacity = 10
	_clear_tray()
	for i in 9:
		captain.carry.push(FoodItem.spawn("puff_pizza", scene))
	await _seconds(0.4)
	await _place(pad_w.global_position + Vector3(0, 0, 1.3))
	await _hold(Vector2(0, -1), 0.3)
	await _wait(func() -> bool: return not captain.jumping, 2.0)
	await _frames(1)
	var floater := scene.get_node_or_null("FloatingItem") as FloatingItem
	check(captain.carry.count() == 8 and floater != null, "landing with more than 8 items can float one away")
	check(Engine.time_scale < 1.0 and GameState.hints_seen.has("float_away"), "the first float-away slows time and shows 'Grab it before it drifts off!'")
	await _shot("gas_float_away")
	await _seconds(1.0)
	check(is_equal_approx(Engine.time_scale, 1.0), "time goes back to normal speed")
	if floater:
		await _place(Vector3(floater.global_position.x, 0, floater.global_position.z))
		await _frames(3)
	check(captain.carry.count() == 9, "walking under the floating item catches it")
	await _place(pad_wb.global_position + Vector3(0, 0, -1.3))
	await _hold(Vector2(0, 1), 0.3)
	await _wait(func() -> bool: return not captain.jumping, 2.0)
	check(captain.carry.count() == 8, "another landing floats one away")
	await _seconds(3.2)
	check(scene.get_node_or_null("FloatingItem") == null and captain.carry.count() == 8, "left alone, it drifts off after 2 s")

	# --- Gravity Boots ---
	GameState.unlock_entry({"id": "gravity_boots", "cost": 40000})
	check(absf(lg.float_time() - 0.72) < 0.01, "Gravity Boots cut float time by 40%")
	captain.carry.push(FoodItem.spawn("puff_pizza", scene))
	await _place(pad_w.global_position + Vector3(0, 0, 1.3))
	await _hold(Vector2(0, -1), 0.3)
	await _wait(func() -> bool: return not captain.jumping, 2.0)
	check(captain.carry.count() == 9 and scene.get_node_or_null("FloatingItem") == null, "with Gravity Boots nothing floats away")
	lg.cfg["float_away_chance"] = 0.1
	_clear_tray()

	# --- Lightning Rush: pads launch farther ---
	var rush: RushManager = scene.get_node("RushManager")
	var normal := lg.landing_point(pad_w.global_position, pad_wb.global_position)
	rush._cfg["duration"] = 1.0
	EventBus.debug_rush_requested.emit()
	await _frames(2)
	var far := lg.landing_point(pad_w.global_position, pad_wb.global_position)
	var dist := pad_w.global_position.distance_to(pad_wb.global_position)
	check(rush.active and rush.display_name() == "Lightning Rush", "Lightning Rush starts")
	check(absf((far - normal).length() - dist * 0.2) < 0.01, "during the storm, pads launch 20% farther")
	await _shot("gas_lightning")
	await _seconds(1.5)
	check(not Economy.rush_active, "Lightning Rush ends")

	# --- Counters and customers ---
	var main: Counter = scene.get_node("Counter")
	var west: Counter = scene.get_node("CounterWest")
	var east: Counter = scene.get_node("CounterEast")
	check(main.is_open() and not west.is_open() and not east.is_open() and not west.visible, "side counters start closed")
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	check(Counter.open_counters(get_tree()) == [main], "only the main counter takes customers at first")
	GameState.unlock_entry({"id": "vapour", "cost": 2500})
	GameState.unlock_entry({"id": "platform_2", "cost": 18000, "grants": ["star_fryer", "counter_2"]})
	await _frames(2)
	check(west.is_open() and west.visible and not east.is_open(), "Platform 2 opens the west counter")
	GameState.unlock_entry({"id": "platform_3", "cost": 35000, "grants": ["spinner", "counter_3"]})
	await _frames(2)
	var floatling := BalanceDB.get_species("floatling")
	var blorpish := BalanceDB.get_species("shiverling")
	var picked := {}
	for i in 60:
		picked[spawner._choose_counter(Counter.open_counters(get_tree()), floatling, 1)] = true
	check(picked.has(west) and picked.has(east) and picked.has(main), "Floatlings drift to any counter")
	check(spawner._choose_counter(Counter.open_counters(get_tree()), blorpish, 1) == main, "other customers head for the main counter while it has room")
	var dock := west.dock()
	check(not dock.is_empty() and dock[0].x < -15.0, "the west counter has its own cloud dock")
	# Puffers and the Storm Baron.
	var puffer := BalanceDB.get_species("puffer")
	check(Economy.customer_payment(puffer, [{"product": "fizzy_fog"}], 0.0) == 80, "a Puffer served instantly tips 60% (50 × 1.6)")
	check(Economy.customer_payment(puffer, [{"product": "fizzy_fog"}], 25.0) == 50, "a Puffer served at the last second doesn't tip")
	var baron_order := spawner._build_order(BalanceDB.get_species("storm_baron"))
	check(baron_order.size() == 3 and (baron_order.has("storm_platter") or (baron_order.has("puff_pizza") and baron_order.has("comet_wings"))),
		"the Storm Baron orders a combo plus extras (%s)" % str(baron_order))

	# --- Robots cross the gaps ---
	# Only the test's own customers from here on, so robots aren't pulled
	# away by random arrivals.
	spawner.set_process(false)
	for counter: Counter in [main, west, east]:
		for c in counter.queue + counter.waiting:
			counter._remove(c)
			c.leave(true)
	var vapour: Station = scene.get_node("Stations/VapourTap")
	GameState.unlock_entry({"id": "waiter_bot", "cost": 12800})
	await _frames(3)
	var bay: ChargingBay = scene.get_node("ChargingBay")
	var waiter: WaiterBot = bay.robots.get("waiter_bot")
	var c1: Customer = Pools.acquire(CustomerSpawner.CUSTOMER_SCENE, spawner)
	c1.start("floatling", ["fizzy_fog"] as Array[String], Vector3(0, 0, 13), Vector3(0, 0, 10.5), Vector3(0, 0, 14))
	c1.patience_total = 999.0  # these checks are about the robots, not patience
	c1.patience_left = 999.0
	main.admit(c1)
	var hovered := [false]
	var delivered := await _wait(func() -> bool:
		if waiter._hover > 0.3:
			hovered[0] = true
		return main.stock.any(func(it: FoodItem) -> bool: return it.product_id == "fizzy_fog") or c1.order.is_empty(), 40.0)
	check(delivered, "the Waiter-bot fetches Fizzy Fog from Platform 2 for the main counter")
	check(hovered[0], "robots fly across gaps that have no bridge")
	GameState.unlock_entry({"id": "drone_bot", "cost": 30000})
	await _frames(3)
	var drone: DroneBot = bay.robots.get("drone_bot")
	check(drone != null and drone.fly_direct and drone.carry.capacity >= 3, "Drone-bot hired (flies, carries 3)")
	var c2: Customer = Pools.acquire(CustomerSpawner.CUSTOMER_SCENE, spawner)
	c2.start("floatling", ["puff_pizza"] as Array[String], dock[0], dock[1], dock[0])
	c2.patience_total = 999.0
	c2.patience_left = 999.0
	east.admit(c2)
	var drone_delivered := await _wait(func() -> bool:
		return east.stock.any(func(it: FoodItem) -> bool: return it.product_id == "puff_pizza") or c2.order.is_empty(), 40.0)
	check(drone_delivered, "the Drone-bot flies Puff Pizza to the Platform 3 counter")
	await _shot("gas_robots")

	# --- Sky Bridges and Cashier-bots ---
	GameState.unlock_entry({"id": "pack_bridges", "cost": 54000, "grants": ["sky_bridge_1", "sky_bridge_2", "cashier_bot"]})
	await _frames(3)
	check(deck.has_bridge("lane_w") and deck.has_bridge("lane_e") and not deck.has_bridge("lane_x"), "Sky Bridges 1–2 built")
	check(not pad_w.active and not pad_w.visible and (scene.get_node("JumpPads/LaneX_A") as JumpPad).active, "bridges replace their jump pads")
	await _place(pad_w.global_position + Vector3(0, 0, 0.8))
	await _hold(Vector2(0, -1), 1.6)
	check(not captain.jumping and deck.platform_index(captain.global_position) == 1 and captain.global_position.y > -0.2, "the captain walks across a Sky Bridge (no jump)")
	check(bay.robots.has("cashier_bot") and bay.robots.has("cashier_bot_2") and bay.robots.has("cashier_bot_3"), "one Cashier-bot per counter")
	check(await _wait(func() -> bool:
		return west.serve_zone.has_server() and east.serve_zone.has_server() and main.serve_zone.has_server(), 30.0), "every counter gets its own cashier")
	await _shot("gas_bridges")

	# --- Codex rewards and save ---
	for sp in ["floatling", "shiverling", "puffer", "storm_baron"]:
		GameState.mark_served(sp)
	check(GameState.cosmetics.has("astronaut_captain") and GameState.cosmetics.has("cloud_robot_skin"), "completing the Nimbus cards unlocks the Astronaut Captain and cloud-white robot skin")
	var d := GameState.to_dict()
	check(d["planets"].has("gas") and d["current_planet"] == "gas", "save holds Nimbus Station")
