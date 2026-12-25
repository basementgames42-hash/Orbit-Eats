extends Node
## Headless test: the weekend event diner. Opening hours (Friday to Monday
## UTC), its own Credits and progress kept apart from the home planet, saves
## that always land back home, the Grand Prize (cosmetic + gems, once), a new
## weekend starting fresh, and the HUD button and map scene.
## Run: godot --headless --path . res://tests/weekend_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")
const CARNIVAL := preload("res://scenes/planets/carnival.tscn")

const FRI := 1797552000       # Fri 18 Dec 2026 00:00 UTC
const SUN_LATE := 1797811140  # Sun 20 Dec 23:59
const MON := 1797811200       # Mon 21 Dec 00:00
const TUE := 1797336000       # Tue 15 Dec 12:00

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	SaveManager.enabled = false
	GameState.reset()
	GameState.intros_seen["moon"] = true
	GameState.intros_seen["carnival"] = true
	GameState.title_seen = true
	GameState.tutorial_done = true
	await _run()
	WeekendEvent.now_override = -1
	print("WEEKEND TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	var we := WeekendEvent
	# --- Opening hours ---
	we.now_override = TUE
	check(not we.is_open(), "closed on a Tuesday")
	check(we.seconds_until_open() == FRI - TUE, "opens on Friday 00:00 UTC (in %s)" % we.time_text(we.seconds_until_open()))
	we.now_override = FRI
	check(we.is_open() and we.seconds_left() == 72 * 3600, "open from Friday for 72 hours")
	var first := we.instance()
	we.now_override = SUN_LATE
	check(we.is_open() and we.instance() == first, "still the same weekend late on Sunday")
	we.now_override = MON
	check(not we.is_open(), "closed from Monday 00:00 UTC")
	we.now_override = FRI + 604800
	check(we.instance() == first + 1, "next Friday is a new weekend")
	# Three maps take turns, one per weekend; find a Comet Carnival weekend.
	var seen := {}
	for k in 3:
		we.now_override = FRI + 3600 + k * 604800
		seen[we.planet_id()] = true
	check(seen.size() == 3 and seen.has("drivein") and seen.has("nightmarket"), "three event maps take turns")
	for k in 3:
		we.now_override = FRI + 3600 + k * 604800
		if we.planet_id() == "carnival":
			break
	var carn := we.now_override
	check(we.available() and we.planet_id() == "carnival", "the Comet Carnival is available")
	GameState.tutorial_done = false
	check(not we.available(), "not before the tutorial is done")
	GameState.tutorial_done = true
	check(WeekendEvent.time_text(2 * 86400 + 5 * 3600 + 60) == "2d 5h", "time text reads 2d 5h")

	# --- Home button on the planet ---
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	moon.get_node("CustomerSpawner").set_process(false)
	await get_tree().process_frame
	var hud: HUD = moon.find_child("HUD", true, false)
	var btn: Button = hud.get_node("WeekendButton")
	check(btn.visible and btn.text.contains("WEEKEND"), "the Weekend Diner button shows at home while open")
	hud.weekend_menu.show_mode(WeekendMenu.Mode.INFO)
	hud.open_menu(hud.weekend_menu)
	await get_tree().process_frame
	var labels := hud.weekend_menu.content.find_children("*", "Label", true, false)
	check(labels.any(func(l: Label) -> bool: return l.text.contains("Ringmaster Hat")), "the event card names the prize")
	hud.weekend_menu.close()
	get_tree().paused = false
	we.now_override = TUE
	hud._update_weekend_button()
	check(not btn.visible, "no button while the event is closed")
	we.now_override = carn
	moon.queue_free()
	await get_tree().process_frame

	# --- Its own money and progress ---
	GameState.credits = 5000
	var lifetime := GameState.lifetime_credits
	var home_unlocks := GameState.unlocked.size()
	GameState.enter_event(we.planet_id(), we._state())
	check(GameState.in_event() and GameState.current_planet == "carnival", "inside the carnival")
	check(BalanceDB.current_planet_id == "carnival", "the carnival's config is loaded")
	check(GameState.credits == 30, "the carnival starts with its own ₡30")
	check(GameState.is_unlocked("grill") and GameState.is_unlocked("soda"), "its free stations are open")
	GameState.add_credits(100)
	check(GameState.lifetime_credits == lifetime, "event Credits don't count toward Star Tokens")
	check(GameState.planet_chests().is_empty(), "no planet chests in the event")
	var d := GameState.to_dict()
	check(str(d["current_planet"]) == "moon" and int(d["credits"]) == 5000, "a save inside records the home planet and its Credits")
	check(not (d["planets"] as Dictionary).has("carnival"), "the event isn't saved as a planet")
	check(int(d["weekend"]["credits"]) == 130 and (d["weekend"]["planet"]["unlocked"] as Array).has("grill"), "the event's Credits and unlocks are saved in weekend")

	GameState.leave_event()
	check(not GameState.in_event() and GameState.current_planet == "moon", "back home")
	check(GameState.credits == 5000 and GameState.unlocked.size() == home_unlocks, "home Credits and unlocks are untouched")
	check(not GameState.planets.has("carnival"), "home has no carnival planet entry")
	check(BalanceDB.current_planet_id == "moon", "the Moon's config is back")

	GameState.enter_event(we.planet_id(), we._state())
	check(GameState.credits == 130 and GameState.is_unlocked("grill"), "coming back restores the carnival's ₡130")
	GameState.add_credits(60)
	# A restart while inside lands back home with everything kept.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(saved)
	check(GameState.current_planet == "moon" and not GameState.in_event() and GameState.credits == 5000, "loading a save made inside starts at home")
	GameState.enter_event(we.planet_id(), we._state())
	check(GameState.credits == 190, "the carnival's ₡190 survived the save")

	# --- Map scene ---
	var carnival: Node3D = CARNIVAL.instantiate()
	add_child(carnival)
	await get_tree().process_frame
	await get_tree().process_frame
	hud = carnival.find_child("HUD", true, false)
	btn = hud.get_node("WeekendButton")
	check(btn.visible and btn.text.contains("HOME"), "inside, the button is the way home")
	check(carnival.find_child("PrizeBooth", true, false) != null, "the Prize Booth stands in the diner")
	check(carnival.find_child("FerrisWheel", true, false) != null, "the Ferris wheel is up")
	var nav := carnival.get_node("Navigation") as NavBaker
	for i in 60:
		if nav.is_baked:
			break
		await get_tree().process_frame
	check(nav.is_baked, "the carnival's navmesh bakes")
	for i in 30:
		await get_tree().process_frame

	# --- Grand Prize ---
	var director := carnival.get_node("UnlockDirector") as UnlockDirector
	for entry: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		GameState.unlock_entry(entry)
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if str(entry["id"]) != "grand_prize":
			GameState.unlock_entry(entry)
	await get_tree().process_frame
	var prize_entry := director.current_entry()
	check(str(prize_entry.get("id", "")) == "grand_prize", "the Grand Prize comes last")
	check(director.has_fuel_pad(prize_entry), "it's bought on a floor circle")
	var pad: UnlockPad = carnival.get_node("UnlockPads/Pad_grand_prize")
	check(pad.visible, "the gold circle shows by the Prize Booth")
	var gems := GameState.gems
	var won := [0]
	we.prize_won.connect(func(_m: Dictionary) -> void: won[0] += 1)
	for entry: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		GameState.unlock_entry(entry)
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(entry)
	check(we.is_complete() and won[0] == 1, "buying the Grand Prize wins the event")
	check(GameState.cosmetics.has("ringmaster_hat"), "the Ringmaster Hat is unlocked")
	check(GameState.gems == gems + 25, "plus 25 Star Gems")
	EventBus.planet_completed.emit("carnival")
	check(won[0] == 1 and GameState.gems == gems + 25, "the prize is only given once")
	hud = carnival.find_child("HUD", true, false)
	hud.weekend_menu.show_mode(WeekendMenu.Mode.WON)
	hud.open_menu(hud.weekend_menu)
	await get_tree().process_frame
	var choices: Array = hud.weekend_menu.content.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	check(choices == ["Back home"] and not hud.weekend_menu.close_button.visible, "the \"Grand Prize won!\" card only offers Back home (%s)" % [choices])
	hud.weekend_menu.visible = false
	get_tree().paused = false
	var hat := Cosmetics.accessory("top_hat")
	check(hat != null, "the Ringmaster Hat has a model")
	if hat:
		hat.free()
	carnival.queue_free()
	await get_tree().process_frame
	GameState.leave_event()

	# --- Won: no way back in until next weekend ---
	moon = MOON.instantiate()
	add_child(moon)
	moon.get_node("CustomerSpawner").set_process(false)
	await get_tree().process_frame
	hud = moon.find_child("HUD", true, false)
	btn = hud.get_node("WeekendButton")
	check(we.is_open() and we.is_complete() and not btn.visible, "once it is won, the Weekend button is gone")

	# --- A new weekend starts fresh ---
	we.now_override = carn + 604800
	hud._update_weekend_button()
	check(btn.visible, "and next weekend's diner brings it back")
	moon.queue_free()
	await get_tree().process_frame
	check(not we.is_complete() and we.progress() == 0.0, "next weekend's diner starts over")
	check(int(we._state()["credits"]) == 30, "with fresh starting Credits")
	check(GameState.cosmetics.has("ringmaster_hat"), "the hat is kept for good")
