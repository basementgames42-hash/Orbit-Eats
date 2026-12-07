extends Node
## Headless test for Franchise Mode (Galactic Franchise prestige): the HQ
## beacon unlock, Star Tokens from lifetime Credits, the reset (what's kept
## and what restarts), the four boosts, Head Start robots on new planets,
## saving, old-save migration, and the Galaxy Map → Franchise menu.
## Run: godot --headless --path . res://tests/franchise_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []
var shots_dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	await _run()
	if failures.is_empty():
		print("FRANCHISE TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("FRANCHISE TEST FAILED")
		get_tree().quit(1)


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if shots_dir.is_empty():
		return
	await _frames(15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _skip_first_launch() -> void:
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true


func _labels(root: Node) -> String:
	var out := ""
	for l in root.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _run() -> void:
	GameState.reset()
	_skip_first_launch()

	# --- Locked until the Galactic HQ beacon ---
	check(not GameState.franchise_unlocked and not GameState.can_franchise(), "Franchise Mode starts locked")
	GameState.add_credits(100000)
	check(GameState.lifetime_credits == 100000 and GameState.pending_star_tokens() == 1, "lifetime Credits count towards Star Tokens (₡100k → 1)")
	GameState.try_spend(50000)
	check(GameState.lifetime_credits == 100000, "spending doesn't lower lifetime Credits")
	check(not GameState.can_franchise(), "…but you can't franchise before the beacon")
	for p in ["ice", "gas", "lava"]:
		GameState.switch_planet(p)
	var got_signal := [false]
	EventBus.franchise_unlocked.connect(func() -> void: got_signal[0] = true, CONNECT_ONE_SHOT)
	GameState.unlock_entry({"id": "hq_beacon", "cost": 1000000, "completes_planet": true})
	check(GameState.franchise_unlocked and got_signal[0], "lighting the Galactic HQ beacon unlocks Franchise Mode")

	# --- A full run's worth of progress ---
	GameState.captain_levels["move_speed"] = 3
	GameState.mark_served("blorp")
	GameState.mark_served("emberkin")
	GameState.cosmetics["parka_captain"] = true
	GameState.field_manual["heat_tiles"] = true
	GameState.discovered_recipes["moon_meal"] = true
	GameState.lifetime_credits = 5000000
	GameState.credits = 12345
	check(GameState.pending_star_tokens() == 10, "₡5M lifetime → 10 Star Tokens (√(5M / 50k))")

	# --- Franchise reset ---
	var gained := GameState.franchise_reset()
	check(gained == 10 and GameState.star_tokens == 10 and GameState.tokens_earned_total == 10 and GameState.franchise_count == 1, "franchising awards the Star Tokens")
	check(GameState.current_planet == "moon" and GameState.visited == ["moon"] and GameState.planets.keys() == ["moon"], "all planets restart from the Moon")
	check(GameState.credits == int(BalanceDB.get_global("starting_credits", 0)) and GameState.captain_levels["move_speed"] == 0, "Credits and captain upgrades restart")
	check(GameState.is_unlocked("grill") and GameState.is_unlocked("soda") and not GameState.is_unlocked("cashier_bot"), "the Moon starts fresh (Grill + Soda only)")
	check(GameState.codex_seen.has("emberkin") and GameState.cosmetics.has("parka_captain") and GameState.field_manual.has("heat_tiles") and GameState.discovered_recipes.has("moon_meal"),
		"Codex, outfits, Field Manual and recipes are kept")
	check(GameState.planets_reached.size() == 4, "the Codex still knows every planet reached")
	check(GameState.tutorial_done, "the Moon tutorial is skipped after a franchise")
	check(GameState.franchise_unlocked and GameState.pending_star_tokens() == 0 and not GameState.can_franchise(), "no more tokens until more Credits are earned")
	GameState.add_credits(5000000 * 21 / 100)  # lifetime 6.05M → √121 = 11 total
	check(GameState.pending_star_tokens() == 1, "earning more raises the next reward (+1 at ₡6.05M lifetime)")

	# --- Boosts ---
	check(GameState.buy_franchise_boost("income") and GameState.star_tokens == 9, "buy Galactic Income Lv 1 (★1)")
	check(is_equal_approx(Economy.income_multiplier(), 1.1), "+10% income")
	check(Economy.customer_payment({"tip": [0.0, 0.0]}, [{"product": "space_burger"}], 0.0) == roundi(float(BalanceDB.get_product("space_burger")["price"]) * 1.1), "payments include the income boost")
	check(GameState.buy_franchise_boost("robot_speed") and is_equal_approx(Economy.staff_speed_multiplier(), 1.1), "Turbo Robots: +10% robot speed")
	var cap_before := Economy.offline_cap_hours("moon")
	check(GameState.buy_franchise_boost("offline_cap") and is_equal_approx(Economy.offline_cap_hours("moon"), cap_before + 1.0), "Night Shift: +1 h offline cap")
	check(GameState.buy_franchise_boost("head_start") and GameState.franchise_start_robots() == ["waiter_bot"] and GameState.is_unlocked("waiter_bot"), "Head Start Crew hires a Waiter-bot right away")
	check(GameState.star_tokens == 3, "boost costs are spent (10 − 1 − 1 − 2 − 3 = 3)")
	check(not GameState.buy_franchise_boost("head_start"), "can't buy what you can't afford")
	GameState.switch_planet("ice")
	check(GameState.is_unlocked("waiter_bot") and GameState.next_unlock_entry().get("id") != "waiter_bot", "new planets start with the Head Start robot (its pad is skipped)")
	GameState.switch_planet("moon")

	# --- Save round trip and old saves ---
	var d := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(d)
	check(GameState.star_tokens == 3 and GameState.franchise_level("income") == 1 and GameState.franchise_unlocked
		and GameState.lifetime_credits == d["lifetime_credits"] and GameState.planets_reached.size() == 4 and GameState.franchise_count == 1,
		"tokens, boosts and lifetime Credits are saved")
	var old := d.duplicate(true)
	for k in ["franchise_unlocked", "star_tokens", "tokens_earned_total", "franchise_boosts", "lifetime_credits", "planets_reached", "franchise_count"]:
		old.erase(k)
	old["planets"]["lava"] = {"unlocked": ["lava_grill", "counter", "hq_beacon"], "complete": true}
	GameState.from_dict(old)
	check(GameState.franchise_unlocked, "older saves with a lit beacon unlock Franchise Mode")
	GameState.from_dict(d)
	_skip_first_launch()

	# --- In the game: Galaxy Map → Franchise menu ---
	var scene: Node3D = MOON.instantiate()
	add_child(scene)
	var hud: HUD = scene.get_node("HUD")
	await _frames(8)
	var bay: ChargingBay = scene.get_node("ChargingBay")
	check(bay.robots.has("waiter_bot"), "the Head Start Waiter-bot is at work on the Moon")
	hud._update_travel_buttons()
	check(hud.get_node("%GalaxyButton").visible, "the Galaxy button shows once Franchise Mode is unlocked")
	hud.open_menu(hud.galaxy_menu)
	await _frames(3)
	var open_btn := hud.galaxy_menu.find_child("OpenFranchise", true, false) as Button
	check(open_btn != null, "the Galaxy Map has a Galactic Franchise card")
	if open_btn:
		open_btn.pressed.emit()
	await _frames(3)
	var fm := hud.franchise_menu
	check(fm.is_open() and not hud.galaxy_menu.is_open() and get_tree().paused, "it opens the Franchise menu")
	var text := _labels(fm)
	check(text.contains("★ 3 Star Tokens") and text.contains("Galactic Income") and text.contains("Head Start Crew"), "the menu shows tokens and boosts")
	await _shot("franchise_menu")
	var buy := fm.find_child("Buy_income", true, false) as Button
	check(buy != null and not buy.disabled and buy.text.contains("2"), "the next Galactic Income level costs ★2")
	buy.pressed.emit()
	await _frames(2)
	check(GameState.franchise_level("income") == 2 and GameState.star_tokens == 1, "buying from the menu works")
	var fbtn := fm.find_child("FranchiseButton", true, false) as Button
	check(fbtn != null and not fbtn.disabled, "Franchise now is available with tokens to earn")
	fbtn.pressed.emit()
	check(fbtn.text.begins_with("Tap again"), "the first tap asks for confirmation")
	await _shot("franchise_confirm")
	fm.close()
	await _frames(2)
	hud.open_menu(hud.codex_menu)
	await _frames(3)
	check(_labels(hud.codex_menu).contains("Magma Market"), "the Codex keeps every planet's aliens after a franchise")
	hud.codex_menu.close()
