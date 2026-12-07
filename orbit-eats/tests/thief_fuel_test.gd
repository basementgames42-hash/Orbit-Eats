extends Node
## Headless test: a thief walks up to swipe uncollected cash (and runs off
## empty-handed if the captain grabs it first), and the last rocket fuel is
## always the last purchase on a planet (side unlocks come first).
## Run: godot --headless --path . res://tests/thief_fuel_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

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
	print("THIEF FUEL TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _run() -> void:
	for e in [{"id": "cashier_bot", "cost": 200}, {"id": "tables_1", "cost": 400}]:
		GameState.unlock_entry(e)
	check(GameState.penalties_active(), "penalties are on after the first tables")
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	moon.get_node("CustomerSpawner").set_process(false)
	await get_tree().process_frame
	var counter: Counter = moon.get_node("Counter")
	var pile: CashPile = counter.cash_pile
	var cap: Node3D = moon.get_node("Captain")
	cap.global_position = counter.global_position + Vector3(-5, 0, 3)

	# --- The thief walks up, takes half, and leaves ---
	pile.add(40)
	pile._steal_left = 0.05
	await _until(func() -> bool: return pile._thief != null, 1.0)
	check(pile._thief != null, "a thief appears when the countdown runs out")
	check(pile.total == 40, "nothing is taken until it reaches the pile")
	var start_d := pile._thief.global_position.distance_to(pile.global_position + pile.pile_offset) if pile._thief else 0.0
	check(start_d > 2.0, "it starts a few metres away (%.1f m)" % start_d)
	await _until(func() -> bool: return pile.total < 40, 5.0)
	check(pile.total == 20, "it swipes half the pile when it gets there (%d left)" % pile.total)
	await _until(func() -> bool: return pile.find_child("Thief", false, false) == null, 6.0)
	check(pile.find_child("Thief", false, false) == null, "then it runs off and disappears")

	# --- Beat it to the cash ---
	pile._steal_left = 0.05
	await _until(func() -> bool: return pile._thief != null, 1.0)
	check(pile._thief != null, "another thief comes for the rest")
	var before := GameState.credits
	cap.global_position = pile.global_position + pile.pile_offset
	await _until(func() -> bool: return pile.total == 0, 2.0)
	check(pile.total == 0 and GameState.credits == before + 20, "the captain grabs it first and keeps every credit")
	check(pile._thief == null, "the thief gives up and runs off empty-handed")
	await get_tree().create_timer(3.0).timeout
	check(GameState.credits == before + 20, "nothing is taken afterwards")
	cap.global_position = counter.global_position + Vector3(-5, 0, 3)

	# --- Each fuel level is bought on its floor circle by the rocket ---
	var director: UnlockDirector = moon.get_node("UnlockDirector")
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not str(e["id"]).begins_with("fuel_"):
			GameState.unlock_entry(e)
	var pad1: UnlockPad = moon.get_node("UnlockPads/Pad_fuel_1")
	director._advance()
	check(not pad1.visible, "no fuel circle while the stations are below the fuel level")
	for st: Dictionary in BalanceDB.get_planet_value("stations", []):
		while GameState.station_level(st["id"]) < GameState.fuel_level_required():
			GameState.upgrade_station(st["id"])
	await get_tree().process_frame
	check(director.current_entry().get("id", "") == "fuel_1", "fuel 1 goes on sale once the stations are levelled")
	check(pad1.visible and pad1.cost == director.price_of(director.current_entry()), "its circle appears on the floor by the rocket")
	var card := moon.find_child("BuyCard", true, false)
	if card:
		GameState.credits = 1000000
		check(not card.items().any(func(r: Dictionary) -> bool: return str(r["id"]).begins_with("fuel")), "fuel isn't on the buy card (the circle sells it)")
	GameState.credits = 1000000
	cap.global_position = pad1.global_position
	await _until(func() -> bool: return GameState.is_unlocked("fuel_1"), 6.0)
	check(GameState.is_unlocked("fuel_1"), "standing on the circle fills fuel 1")
	await get_tree().process_frame
	var pad2: UnlockPad = moon.get_node("UnlockPads/Pad_fuel_2")
	check(not pad1.visible and pad2.visible, "then the circle for fuel 2 appears")
	await _until(func() -> bool: return GameState.is_unlocked("fuel_2"), 6.0)
	check(GameState.is_unlocked("fuel_2"), "staying on it keeps filling: fuel 2")
	cap.global_position = counter.global_position + Vector3(-5, 0, 3)
	await get_tree().process_frame
	var pad3: UnlockPad = moon.get_node("UnlockPads/Pad_fuel_3")

	# --- The last rocket fuel waits for the side unlocks ---
	check(not pad3.visible, "no circle for the last fuel while side unlocks are unbought")
	var extras: Array = BalanceDB.get_planet_value("side_unlocks", [])
	check(not extras.is_empty(), "the Moon has side unlocks")
	check(GameState.next_unlock_entry().get("id", "") == "fuel_3", "only the last fuel is left in the chain")
	check(director.current_entry().is_empty(), "the last fuel isn't on sale while side unlocks are unbought")
	check(not director.offers().any(func(e: Dictionary) -> bool: return e["id"] == "fuel_3"), "…and it's not on the buy card")
	GameState.credits = 1000000
	for i in extras.size():
		var e: Dictionary = extras[i]
		check(director.buy(str(e["id"])), "buying the %s" % e.get("name", e["id"]))
		await get_tree().process_frame
		var last := i == extras.size() - 1
		check(director.current_entry().get("id", "") == ("fuel_3" if last else ""),
			"the last fuel goes on sale only after the final side unlock" if last else "still waiting after %d/%d" % [i + 1, extras.size()])
	check(pad3.visible, "and its circle appears")
	cap.global_position = pad3.global_position
	await _until(func() -> bool: return GameState.planet_complete, 6.0)
	check(GameState.is_unlocked("fuel_3") and GameState.planet_complete, "filling it on the circle completes the planet")
