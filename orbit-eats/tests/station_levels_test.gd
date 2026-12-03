extends Node
## Headless test for open-ended station levels: costs, milestone effects,
## price multipliers, menu bulk buys, chaining levels on the pad, and
## migrating old tier saves.
## Run: godot --headless --path . res://tests/station_levels_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("ok: ", what)
	else:
		failures += 1
		print("FAIL: ", what)


func _ready() -> void:
	GameState.reset()
	GameState.intros_seen["moon"] = true
	GameState.title_seen = true
	GameState.tutorial_done = true
	await _run()
	print("STATION LEVELS TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	# --- Pure maths ---
	check(GameState.station_level("grill") == 1, "stations start at Lv 1")
	var mult := float(BalanceDB.get_planet_value("station_level_cost_multiplier", 1.0))
	var ppl := float(BalanceDB.get_global("station_levels", {}).get("price_per_level", 0.1))
	check(GameState.station_level_cost("grill", 1) == maxi(1, roundi(100 * mult)), "Lv 1 -> 2 costs the base cost × the planet's multiplier")
	check(GameState.station_level_cost("combo", 10) == roundi(4000 * mult * pow(1.08, 9)), "costs grow by cost_growth per level")
	check(is_equal_approx(GameState.product_price_multiplier("space_burger"), 1.0), "Lv 1 price ×1")

	GameState.station_levels["grill"] = 4
	check(is_equal_approx(GameState.station_time_multiplier("grill"), 1.0), "no speed bonus before Lv 5")
	GameState.station_levels["grill"] = 5
	check(is_equal_approx(GameState.station_time_multiplier("grill"), 0.75), "Lv 5 milestone: 25% faster")
	GameState.station_levels["grill"] = 10
	check(GameState.station_capacity("grill", 6) == 10, "Lv 10 milestone: pile of 10")
	GameState.station_levels["grill"] = 25
	check(is_equal_approx(GameState.product_price_multiplier("space_burger"), (1.0 + ppl * 24) * 2.0),
		"Lv 25: per-level price plus the ×2 milestone")
	check(int(GameState.next_station_milestone("grill")["level"]) == 40, "next milestone after 25 is 40")
	GameState.station_levels["grill"] = GameState.station_max_level()
	check(GameState.next_station_milestone("grill").is_empty(), "no milestone left at max level")
	check(int(GameState.station_upgrade_quote("grill", 10)["levels"]) == 0, "nothing to buy at max level")
	GameState.upgrade_station("grill")
	check(GameState.station_level("grill") == GameState.station_max_level(), "can't level past max")
	GameState.station_levels.erase("grill")

	# --- Menu bulk buys, using a partial pad payment ---
	GameState.credits = 0
	GameState.pad_paid["upgrade_grill"] = 50
	var q := GameState.station_upgrade_quote("grill", 10)
	var expected := -50
	for lv in range(1, 11):
		expected += GameState.station_level_cost("grill", lv)
	check(int(q["levels"]) == 10 and int(q["cost"]) == expected, "×10 quote sums 10 levels minus the pad payment")
	check(GameState.buy_station_levels("grill", 10) == 0, "can't buy without the credits")
	GameState.add_credits(expected)
	var upgrades := [0]
	EventBus.station_upgraded.connect(func(_id: String, _lv: int) -> void: upgrades[0] += 1)
	check(GameState.buy_station_levels("grill", 10) == 10 and GameState.station_level("grill") == 11,
		"×10 buy adds 10 levels")
	check(GameState.credits == 0 and not GameState.pad_paid.has("upgrade_grill"), "spent exactly, pad payment used up")
	check(upgrades[0] == 10, "one station_upgraded signal per level (daily quests count each)")
	GameState.add_credits(GameState.station_level_cost("grill", 11) + GameState.station_level_cost("grill", 12) + 5)
	check(GameState.station_affordable_levels("grill") == 2, "Max buys as many as are affordable")
	GameState.credits = 0
	check(GameState.station_affordable_levels("grill") == 1, "Max still quotes 1 level when broke")

	# --- Old tier saves ---
	GameState.from_dict({"planets": {"moon": {"unlocked": ["grill", "counter"], "station_tiers": {"grill": 3, "soda": 1}}}})
	check(GameState.station_level("grill") == 25 and GameState.station_level("soda") == 5, "tiers 3/1 migrate to Lv 25/5")
	var saved := GameState.to_dict()
	check(saved["planets"]["moon"].has("station_levels") and not saved["planets"]["moon"].has("station_tiers"),
		"saves write station_levels")
	GameState.from_dict(saved)
	check(GameState.station_level("grill") == 25, "station_levels round-trip")

	# --- In the world: pad chaining and the station applying levels ---
	GameState.reset()
	GameState.intros_seen["moon"] = true
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.unlock_entry({"id": "soda", "cost": 150})  # station upgrades open after the soda machine
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	await get_tree().create_timer(0.5).timeout
	var grill: Station = moon.get_node("Stations/Grill")
	var captain: Node3D = moon.get_node("Captain")
	check(grill.upgrade_pad.visible and grill.upgrade_pad.title == "Lv 2", "grill pad sells Lv 2")
	check((grill.get_node("LevelBadge") as Label3D).text == "Lv 1", "level badge shows Lv 1")
	var three_levels := GameState.station_level_cost("grill", 1) + GameState.station_level_cost("grill", 2) \
		+ GameState.station_level_cost("grill", 3)
	GameState.add_credits(three_levels)
	captain.global_position = grill.upgrade_pad.global_position
	var t := 0.0
	while GameState.station_level("grill") < 4 and t < 10.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	check(GameState.station_level("grill") == 4, "standing on the pad chains 3 levels (%.1fs)" % t)
	check(grill.upgrade_pad.title == "Lv 5: Faster", "pad names the milestone it sells")
	GameState.add_credits(GameState.station_level_cost("grill", 4))
	t = 0.0
	while GameState.station_level("grill") < 5 and t < 5.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	check(is_equal_approx(grill.production_time, 3.0 * 0.75), "Lv 5 grill cooks 25% faster")
	captain.global_position = Vector3(-2, 0, -1)
	GameState.add_credits(100000)
	GameState.buy_station_levels("grill", 5)
	check(grill.capacity == 10 and (grill.get_node("LevelBadge") as Label3D).text == "Lv 10",
		"menu buy to Lv 10 updates the station (pile 10, badge)")
