extends Node
## Headless test: on every planet the way to the next one (rocket fuel, or
## Magma Market's beacon) goes on sale only once everything the Upgrades menu
## sells there is at MAX: every unlock, station, robot and captain stat.
## Run: godot --headless --path . res://tests/max_out_test.tscn

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	SaveManager.enabled = false
	for id: String in BalanceDB.planet_ids():
		_rule(id)
	_captain()
	await _in_game("moon", "fuel_1")
	await _in_game("lava", "hq_beacon")
	print("MAX OUT TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _fresh(id: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.switch_planet(id)
	GameState.intros_seen[id] = true


## Everything but the captain, the captain but one level, and so on: only the
## very last level of the very last thing opens the finale.
func _rule(id: String) -> void:
	_fresh(id)
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not GameState.is_finale_entry(e):
			GameState.unlock_entry(e)
	var next := GameState.next_unlock_entry()
	var early := GameState.maxed_out()
	var kinds := {}
	for it in GameState.max_out_items():
		kinds[it["kind"]] = int(kinds.get(it["kind"], 0)) + 1
	for e: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		early = early or GameState.maxed_out()
		GameState.unlock_entry(e)
	var steps := 0
	for it in GameState.max_out_items():
		for i in int(it["need"]) - int(it["have"]):
			early = early or GameState.maxed_out()
			steps += 1
			match str(it["kind"]):
				"station": GameState.upgrade_station(it["id"])
				"robot": GameState.upgrade_robot(it["id"])
				"captain": GameState.captain_levels[it["id"]] = GameState.captain_level(it["id"]) + 1
	check(GameState.is_finale_entry(next) and not early and GameState.maxed_out() and steps > 20
		and kinds.get("station", 0) == BalanceDB.get_planet_value("stations", []).size() and kinds.get("robot", 0) >= 3 and kinds.get("captain", 0) == 3,
		"%s: %s waits for all %d levels of %d stations, %d robots and the captain" % [id, next.get("id", "?"), steps, kinds.get("station", 0), kinds.get("robot", 0)])


func _captain() -> void:
	check(GameState.captain_max_level("moon") == 3 and GameState.captain_max_level("ice") == 4 and GameState.captain_max_level("gas") == 5
		and GameState.captain_max_level("horizon") == 5, "the captain tops out at Lv 3 on the Moon, 4 on Ice, then 5")
	_fresh("moon")
	GameState.credits = 1000000
	for i in 6:
		GameState.buy_captain_upgrade("move_speed")
	check(GameState.captain_level("move_speed") == 3 and GameState.captain_upgrade_cost("move_speed") == -1, "no captain level past the Moon's cap can be bought")
	check(is_equal_approx(GameState.captain_stat("move_speed"), 5.2), "Lv 3 is still 3/5 of the way to top speed (%.2f)" % GameState.captain_stat("move_speed"))
	GameState.captain_levels["move_speed"] = 5  # an old save that went further
	check(is_equal_approx(GameState.captain_stat("move_speed"), 6.0), "levels an old save already bought keep working")


func _in_game(id: String, finale: String) -> void:
	_fresh(id)
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not GameState.is_finale_entry(e):
			GameState.unlock_entry(e)
	var goals: Array[String] = []
	var listen := func(text: String, _f: float) -> void: goals.append(text)
	EventBus.goal_changed.connect(listen)
	var scene: Node3D = (load("res://scenes/planets/%s.tscn" % id) as PackedScene).instantiate()
	add_child(scene)
	scene.get_node("CustomerSpawner").set_process(false)
	for i in 4:
		await get_tree().process_frame
	var director: UnlockDirector = scene.get_node("UnlockDirector")
	var hud: HUD = scene.find_child("HUD", true, false)
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	GameState.credits = 1 << 50
	var on_sale := func() -> bool: return director.offers().any(func(e: Dictionary) -> bool: return e["id"] == finale)
	check(not on_sale.call() and not director.buy(finale), "%s: %s can't be bought while things are left to upgrade" % [id, finale])
	check(not goals.is_empty() and goals.back().begins_with("MAX everything for"), "%s: the goal says to max everything (%s)" % [id, goals.back() if not goals.is_empty() else ""])
	hud.upgrades_menu.open()
	check(hud.upgrades_menu.find_child("FinaleCard", true, false) != null, "%s: Upgrades lists what's left" % id)
	hud.upgrades_menu.close()
	get_tree().paused = false
	# Buy it all the way a player would: from the Upgrades menu's own calls.
	for e: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		director.buy(str(e["id"]))
	for st: Dictionary in BalanceDB.get_planet_value("stations", []):
		GameState.buy_station_levels(st["id"], 200)
	for s: Dictionary in BalanceDB.get_planet_value("staff", []):
		while GameState.is_unlocked(s["id"]) and GameState.buy_robot_upgrade(s["id"]):
			pass
	check(not on_sale.call(), "%s: still not on sale with only the captain left" % id)
	for stat: String in GameState.captain_levels.keys():
		while GameState.buy_captain_upgrade(stat):
			pass
	await get_tree().process_frame
	check(on_sale.call(), "%s: %s goes on sale once everything is at MAX" % [id, finale])
	EventBus.goal_changed.disconnect(listen)
	scene.queue_free()
	await get_tree().process_frame
