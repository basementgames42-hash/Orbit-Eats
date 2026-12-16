extends Node
## Headless test for the progression update: Star Tokens for upgrade levels,
## permanent ad boost upgrades, the rocket fuel level gate per planet, and
## table service (customers ordering at a table, Waiter-bots bringing the
## food to their seat and serving the counter queue).
## Run: godot --headless --path . res://tests/progression_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")
const CUSTOMER_SCENE := preload("res://scenes/actors/customer.tscn")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	GameState.reset()
	GameState.intros_seen["moon"] = true
	GameState.title_seen = true
	GameState.tutorial_done = true
	await _run()
	print("PROGRESSION TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	# --- Upgrade Stars ---
	check(GameState.levels_per_star() == 50, "a Star Token every 50 upgrade levels…")
	check(GameState.star_tokens == 0 and GameState.levels_to_next_star() == 25, "…but the first 5 come every 25 levels")
	for i in 24:
		GameState.upgrade_station("grill")
	check(GameState.star_tokens == 0 and GameState.levels_to_next_star() == 1, "24 levels: no token yet")
	GameState.add_credits(GameState.captain_upgrade_cost("move_speed"))
	GameState.buy_captain_upgrade("move_speed")
	check(GameState.star_tokens == 1 and GameState.upgrade_stars_awarded == 1, "the 25th level (a captain upgrade) gives a Star Token")
	check(GameState.tokens_earned_total == 0, "upgrade tokens don't shrink later franchise rewards")
	check(GameState.stars_for_levels(125) == 5 and GameState.stars_for_levels(174) == 5 and GameState.stars_for_levels(175) == 6,
		"after 5 early tokens (125 levels) it's one per 50")
	for i in 24:
		GameState.upgrade_station("soda")  # the Moon's stations top out at Lv 25
	check(GameState.station_level("soda") == 25 and GameState.station_max_level() == 25, "Moon stations stop at Lv 25")
	GameState.upgrade_station("soda")
	check(GameState.station_level("soda") == 25, "…no level past the cap")
	GameState.add_credits(GameState.captain_upgrade_cost("move_speed"))
	GameState.buy_captain_upgrade("move_speed")
	check(GameState.star_tokens == 2 and GameState.upgrade_levels_total == 50, "50 levels: 2 tokens")
	GameState.star_tokens = 0
	GameState.upgrade_stars_awarded = 2

	# --- Ad boost upgrades ---
	GameState.star_tokens = 19
	check(is_equal_approx(Economy.ad_boost_multiplier(), 2.0) and Economy.ad_boost_text() == "×2", "the ad boost starts at ×2")
	check(GameState.ad_boost_upgrade_cost() == 20, "the first upgrade costs 20 Star Tokens")
	check(not GameState.buy_ad_boost_upgrade() and GameState.ad_boost_level == 0, "can't buy it with 19")
	GameState.star_tokens = 20
	check(GameState.buy_ad_boost_upgrade() and GameState.star_tokens == 0, "buying it spends 20")
	check(is_equal_approx(Economy.ad_boost_multiplier(), 2.1) and Economy.ad_boost_text() == "×2.1", "…and makes the boost ×2.1")
	check(GameState.ad_boost_upgrade_cost() > 20, "each upgrade costs more than the last (%d)" % GameState.ad_boost_upgrade_cost())
	Economy.start_boost()
	check(is_equal_approx(Economy.income_multiplier(), 2.1), "boosted earnings use the upgraded multiplier")
	check(Economy.boost_seconds_left() == 300, "an ad boost lasts 5 minutes (%d)" % Economy.boost_seconds_left())
	GameState.boost_until = 0

	# --- Saving ---
	var d := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(d)
	check(GameState.ad_boost_level == 1 and GameState.upgrade_levels_total == 50 and GameState.upgrade_stars_awarded == 2,
		"ad boost level and upgrade counts are saved")
	var old := {"current_planet": "lava", "planets": {"lava": {"unlocked": ["lava_grill", "counter"], "station_levels": {"lava_grill": 31, "press": 21}}}}
	GameState.from_dict(old)
	check(GameState.upgrade_levels_total == 50, "old saves count the station levels already bought")
	GameState.upgrade_station("lava_grill")
	check(GameState.star_tokens == 2, "…and pay out the Star Tokens they earned on the next level")

	# --- Rocket fuel gate ---
	check(GameState.fuel_level_required("moon") == 25 and GameState.fuel_level_required("ice") == 35
		and GameState.fuel_level_required("gas") == 45 and GameState.fuel_level_required("lava") == 55,
		"fuel needs every station at Lv 25, then +10 per planet")
	GameState.reset()
	check(not GameState.fuel_unlocked(), "a new Moon can't buy fuel")
	for st: Dictionary in BalanceDB.get_planet_value("stations", []):
		GameState.station_levels[st["id"]] = 25
	check(GameState.fuel_unlocked(), "every station at Lv 25 opens fuel")
	GameState.station_levels["soda"] = 24
	check(GameState.fuel_level_progress() == Vector2i(1, 2), "progress counts stations at the level (1/2)")
	check(GameState.station_max_level("ice") == 35 and GameState.station_max_level("gas") == 45 and GameState.station_max_level("horizon") == 100,
		"the level cap grows +10 per planet: Ice 35, Nimbus 45, up to 100")

	# --- Orders ---
	var mixed := CustomerSpawner._mixed(["space_burger", "cosmic_soda"] as Array[String], 2)
	check(mixed.has("space_burger") and mixed.has("cosmic_soda"), "two-item orders mix different foods")
	check(GameState.station_level_cost("combo", 3) == GameState.station_level_cost("grill", 3), "every station's level costs the same")

	# --- Table service ---
	GameState.reset()
	GameState.intros_seen["moon"] = true
	GameState.title_seen = true
	GameState.tutorial_done = true
	for id in ["soda", "tables_1", "waiter_bot"]:
		for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
			if e["id"] == id:
				GameState.unlock_entry(e)
	Engine.time_scale = 4.0
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	moon.get_node("CustomerSpawner").set_process(false)  # only our customers
	var bay: ChargingBay = moon.get_node("ChargingBay")
	var dining: Dining = moon.get_node("Dining")
	await _until(func() -> bool: return (moon.get_node("Navigation") as NavBaker).is_baked and bay.robots.has("waiter_bot"), 10.0)
	var waiter: WaiterBot = bay.robots.get("waiter_bot")
	check(waiter != null and waiter.is_server, "the Waiter-bot can serve customers itself")
	check(Dining.has_table_staff(get_tree()), "table service opens once a Waiter-bot is hired")
	moon.get_node("Captain").global_position = Vector3(-4.5, 0, 2.5)  # away from the tables

	var spawner: CustomerSpawner = moon.get_node("CustomerSpawner")
	var c: Customer = Pools.acquire(CUSTOMER_SCENE, spawner)
	var order: Array[String] = ["space_burger"]
	c.start("blorp", order, spawner.spawn_point.global_position, spawner.entry_point.global_position, spawner.spawn_point.global_position)
	c.despawned.connect(func(cust: Customer) -> void: Pools.release(cust))
	c.group = [c] as Array[Customer]
	check(dining.seat_table_customer(c), "a customer can be seated for table service")
	await _until(func() -> bool: return c.state == Customer.State.TABLE_WAIT and c.is_waiting_at_table(), 20.0)
	check(c.state == Customer.State.TABLE_WAIT and c.bubble.visible, "they walk to the table and order from the seat")
	check(dining.waiting_customers().has(c), "the dining room lists the waiting table order")
	var served := [0]
	EventBus.customer_served.connect(func(_s: String, _a: int) -> void: served[0] += 1)
	await _until(func() -> bool: return c.state == Customer.State.EATING, 30.0)
	check(c.state == Customer.State.EATING and served[0] == 1, "the Waiter-bot brings the burger to the table and they eat")
	var table_cash := func() -> int:
		var total := 0
		for t: Table in get_tree().get_nodes_in_group("tables"):
			total += t.cash_pile.total
		return total
	await _until(func() -> bool: return table_cash.call() > 0, 15.0)
	check(table_cash.call() > 0, "they leave the payment on the table")
	# --- Cash left lying around gets swiped ---
	var pile: CashPile = null
	for t: Table in get_tree().get_nodes_in_group("tables"):
		if t.cash_pile.total > 0:
			pile = t.cash_pile
	var before := pile.total if pile else 0
	check(pile != null and pile.seconds_until_stolen() > 0.0, "table cash has a theft countdown")
	if pile:
		pile._steal_left = 0.2
		await _until(func() -> bool: return pile.total < before, 3.0)
		check(pile.total < before and pile.total >= before / 2 - 1, "when it runs out, about half the pile is swiped (%d -> %d)" % [before, pile.total])
	Engine.time_scale = 1.0


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
