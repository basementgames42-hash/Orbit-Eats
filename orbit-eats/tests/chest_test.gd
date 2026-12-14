extends Node
## Headless test: planet progress chests (ready at their points, pay out once,
## survive a save), the planet bar on the HUD, the buy card's saving mode, and
## no attention badges during the tutorial.
## Run: godot --headless --path . res://tests/chest_test.tscn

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
	await _run()
	print("CHEST TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	# --- Tutorial: no red dots ---
	GameState.tutorial_done = false
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	moon.get_node("CustomerSpawner").set_process(false)
	await get_tree().process_frame
	var hud: HUD = moon.find_child("HUD", true, false)
	var dots := [hud.get_node("%ShopButton/Badge"), hud.get_node("%QuestsButton/Badge"), hud.get_node("%UpgradesButton/Badge")]
	check(dots.all(func(d: Control) -> bool: return not d.visible), "no attention badges during the tutorial")
	check(not hud.planet_bar.visible, "the planet bar waits until the tutorial is done")
	GameState.tutorial_done = true
	EventBus.tutorial_finished.emit()
	await get_tree().process_frame
	check(hud.get_node("%ShopButton/Badge").visible, "badges come back after the tutorial")
	check(hud.planet_bar.visible, "the planet bar shows after the tutorial")

	# --- Chests ---
	var chests := GameState.planet_chests()
	check(chests.size() == 3, "three chests per planet")
	check(not GameState.chest_ready(0), "no chest at the start")
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	var i := 0
	while GameState.planet_progress() < float(chests[0]["at"]) and i < order.size():
		GameState.unlock_entry(order[i])
		i += 1
	await get_tree().process_frame
	check(GameState.chest_ready(0) and not GameState.chest_ready(1), "the first chest is ready at %d%%" % roundi(float(chests[0]["at"]) * 100))
	var b0: Button = hud.planet_bar.get_node("Chest0")
	check(not b0.disabled, "its button can be tapped")
	var gems := GameState.gems
	b0.pressed.emit()
	await get_tree().process_frame
	check(GameState.gems == gems + int(chests[0]["gems"]), "tapping it pays %d gems" % int(chests[0]["gems"]))
	check(GameState.chest_claimed(0) and not GameState.chest_ready(0) and b0.disabled, "it opens only once")
	check(GameState.claim_chest(0).is_empty(), "claiming again gives nothing")
	while GameState.planet_progress() < float(chests[1]["at"]) and i < order.size():
		GameState.unlock_entry(order[i])
		i += 1
	var crates := int(Daily.state().get("crate_bonus", 0))
	check(not GameState.claim_chest(1).is_empty() and int(Daily.state().get("crate_bonus", 0)) == crates + 1, "the middle chest adds a Mystery Crate")
	while GameState.planet_progress() < float(chests[2]["at"]) and i < order.size():
		GameState.unlock_entry(order[i])
		i += 1
	var boost := Economy.boost_seconds_left()
	check(not GameState.claim_chest(2).is_empty() and Economy.boost_seconds_left() >= boost + 15 * 60 - 2, "the last chest adds 15 min of boost")
	var saved := GameState.to_dict()
	GameState.from_dict(JSON.parse_string(JSON.stringify(saved)))
	check(GameState.chest_claimed(0) and GameState.chest_claimed(1) and GameState.chest_claimed(2), "opened chests stay opened after a save")

	# --- Saving mode on the Upgrades count ---
	GameState.reset()
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	for e in [{"id": "cashier_bot", "cost": 60}]:
		GameState.unlock_entry(e)
	var director: UnlockDirector = moon.get_node("UnlockDirector")
	director._advance()
	var price := director.price_of(director.current_entry())
	var station_keys := func() -> int: return UpgradesMenu.affordable_keys(director).keys().filter(func(k: String) -> bool: return k.begins_with("station:")).size()
	GameState.credits = int(price * 0.3)
	check(station_keys.call() > 0, "with little saved, station levels count on the Upgrades button")
	GameState.credits = int(price * 0.7)
	check(station_keys.call() == 0, "with most of the next unlock saved, they step aside")
	GameState.credits = price
	check(UpgradesMenu.affordable_keys(director).has("unlock:" + str(director.current_entry()["id"])), "and the unlock counts once affordable")
