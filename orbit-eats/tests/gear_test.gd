extends Node
## Headless test for Captain Gear, short number formatting and onboarding
## hints: crates (gems, odds), new items and duplicates, levelling up,
## equipping, every gear effect, saving, Franchise keeping gear, the Gear
## menu and crate reveal, the Mystery Crate gear reward, HUD.format_number,
## and the one-time onboarding hint queue.
## Run: godot --headless --path . res://tests/gear_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var failures := 0


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()
	print("GEAR TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true

	# --- Short numbers ---
	check(HUD.format_number(99999) == "99,999", "below 100K: full number (99,999)")
	check(HUD.format_number(123456) == "123K", "123,456 → 123K")
	check(HUD.format_number(1234567) == "1.23M", "1,234,567 → 1.23M")
	check(HUD.format_number(1000000) == "1M", "1,000,000 → 1M")
	check(HUD.format_number(45_678_000_000) == "45.6B", "45,678,000,000 → 45.6B")
	check(HUD.format_number(999_999) == "999K", "999,999 rounds down to 999K (never 1000K)")
	check(HUD.format_full(1234567) == "1,234,567", "format_full keeps every digit")

	# --- Crates ---
	check(Gear.items().size() == 12 and Gear.slots().size() == 3, "12 gear items in 3 slots")
	check(Gear.buy_crate("gear_crate").is_empty() and GameState.gems == 20, "a 30-gem crate can't be bought with 20 gems")
	GameState.add_gems(30)
	var got := Gear.buy_crate("gear_crate")
	check(not got.is_empty() and got["new"] and GameState.gems == 20, "buying a Gear Crate spends 30 gems and gives a new item")
	var first: String = got["item"]
	check(Gear.level(first) == 1 and Gear.is_equipped(first), "a new item starts at Lv 1 and fills its empty slot")
	# Odds: a Super Crate never gives commons.
	var commons := 0
	for i in 200:
		var r := Gear.open_crate("super_crate")
		if Gear.item(r["item"])["rarity"] == "common":
			commons += 1
	check(commons == 0, "Super Crates never give Common items")
	check(GameState.gear.size() >= 6, "200 Super Crates found most rare+ items (%d owned)" % GameState.gear.size())

	# --- Duplicates and levelling ---
	GameState.gear = {}
	GameState.gear_equipped = {}
	Gear.grant("jet_boots")
	var dup := Gear.grant("jet_boots")
	check(not dup["new"] and Gear.copies("jet_boots") == 1, "a duplicate becomes a spare copy")
	check(Gear.copies_needed("jet_boots") == 1 and Gear.can_level_up("jet_boots"), "Lv 1 → 2 needs 1 copy")
	check(Gear.level_up("jet_boots") and Gear.level("jet_boots") == 2 and Gear.copies("jet_boots") == 0, "levelling up uses the copy")
	check(not Gear.level_up("jet_boots"), "can't level without enough copies (Lv 3 needs 2)")
	check(is_equal_approx(Gear.value_at("jet_boots", 2), 0.15 * 1.25), "each level adds 25% of the base bonus")
	check(is_equal_approx(Gear.value_at("pocket_apron", 1), 1.0) and is_equal_approx(Gear.value_at("pocket_apron", 5), 2.0),
		"Pocket Apron: +1 carry, +2 at Lv 5")

	# --- Effects ---
	GameState.gear = {}
	GameState.gear_equipped = {}
	check(is_equal_approx(Economy.income_multiplier(), 1.0), "no gear: no income bonus")
	Gear.grant("golden_spatula")
	check(is_equal_approx(Economy.income_multiplier(), 1.25), "Golden Spatula: +25% income")
	Gear.grant("star_chef_coat")
	check(is_equal_approx(Economy.income_multiplier(), 1.45), "Star Chef Coat adds on top (+25% +20% = +45%)")
	Gear.grant("plasma_whisk")
	check(Gear.equipped("tool") == "golden_spatula", "a new item doesn't replace an equipped one")
	check(Gear.equip("plasma_whisk") and is_equal_approx(GameState.station_time_multiplier("grill"), 1.0 / 1.15),
		"equipping the Plasma Whisk: cooks 15% faster (and swaps out the Spatula)")
	Gear.grant("robo_remote")
	check(is_equal_approx(Economy.staff_speed_multiplier(), 1.1), "Robo Remote: robots 10% faster")
	Gear.grant("time_crystal")
	Gear.equip("time_crystal")
	for id in GameState.planets.keys():
		if id != "moon":
			GameState.planets.erase(id)
	GameState.avg_income_per_min = 100.0
	check(Economy.offline_earnings(3600) == 2700, "Time Crystal: +50% offline earnings (1800 → 2700)")
	Gear.grant("chrome_ladle")
	Gear.equip("chrome_ladle")
	var pay := Economy.customer_payment({"tip": [0.5, 0.5]}, [{"product": "space_burger"}], 0.0)
	check(pay == roundi(5 * (1.0 + 0.5 * 1.1) * 1.2), "Chrome Ladle: tips +10%% (%d)" % pay)

	# --- Saving and Franchise ---
	var d := GameState.to_dict()
	GameState.reset()
	check(GameState.gear.is_empty(), "a fresh install has no gear")
	GameState.from_dict(d)
	check(Gear.owns("time_crystal") and Gear.equipped("gadget") == "time_crystal" and Gear.level("plasma_whisk") == 1,
		"gear and equipped slots are saved")
	GameState.franchise_unlocked = true
	GameState.lifetime_credits = 50000 * 4
	GameState.franchise_reset()
	check(Gear.owns("time_crystal") and Gear.equipped("gadget") == "time_crystal", "a Franchise reset keeps gear")

	# --- Mystery Crate reward ---
	var owned_before := 0
	for id in GameState.gear:
		owned_before += 1 + Gear.copies(str(id))
	var text := Daily.grant({"type": "gear_crate"})
	var owned_after := 0
	for id in GameState.gear:
		owned_after += 1 + Gear.copies(str(id))
	check(owned_after == owned_before + 1 and text.begins_with("a Gear Crate: "), "the Mystery Crate can give a Gear Crate (%s)" % text)

	# --- Menus ---
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	await get_tree().create_timer(0.6).timeout
	var hud: HUD = moon.get_node("HUD")
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	var captain: Captain = moon.get_node("Captain")
	var base_speed := captain.move_speed
	var base_carry := captain.carry.capacity
	Gear.grant("jet_boots")
	Gear.grant("pocket_apron")  # same slot: Jet Boots stays equipped
	check(is_equal_approx(captain.move_speed, base_speed * 1.15), "Jet Boots: captain 15% faster at once")
	Gear.equip("pocket_apron")
	check(captain.carry.capacity == base_carry + 1, "Pocket Apron: +1 tray space")
	hud.open_menu(hud.upgrades_menu)
	await _frames(3)
	var open_gear := hud.upgrades_menu.find_child("OpenGear", true, false) as Button
	check(open_gear != null, "Upgrades has a Captain Gear card")
	open_gear.pressed.emit()
	await _frames(3)
	check(hud.gear_menu.is_open() and not hud.upgrades_menu.is_open(), "it opens the Gear screen")
	var buy := hud.gear_menu.find_child("Buy_gear_crate", true, false) as Button
	check(buy != null and buy.disabled, "the Gear Crate button is greyed out without 30 gems")
	GameState.add_gems(100)
	await _frames(2)
	buy = hud.gear_menu.find_child("Buy_gear_crate", true, false) as Button
	check(not buy.disabled, "…and enabled with enough gems")
	buy.pressed.emit()
	await get_tree().create_timer(0.6).timeout
	var reveal := hud.gear_menu.find_child("Reveal", true, false)
	check(reveal != null, "opening a crate shows the reveal card")
	(reveal.find_child("RevealOk", true, false) as Button).pressed.emit()
	await _frames(3)
	check(hud.gear_menu.find_child("Reveal", true, false) == null, "Nice! closes the reveal")
	var equip_btn := hud.gear_menu.find_child("Equip_jet_boots", true, false) as Button
	check(equip_btn != null and not equip_btn.disabled and equip_btn.text == "Equip", "unequipped items offer Equip")
	equip_btn.pressed.emit()
	await _frames(2)
	check(Gear.equipped("outfit") == "jet_boots", "Equip from the menu swaps the outfit")
	Gear.grant("jet_boots")
	await _frames(2)
	check(hud.gear_menu.find_child("LevelUp_jet_boots", true, false) != null, "a spare copy shows Level up")
	check(UpgradesMenu.affordable_keys(null).has("gear"), "…and counts on the Upgrades button")
	hud.gear_menu.close()

	# --- Onboarding hints ---
	GameState.hints_seen["onboard_boost"] = true
	GameState.hints_seen["onboard_station_levels"] = true
	hud.onboarding_in_tests = true
	GameState.hints_seen.erase("onboard_gems")
	GameState.add_gems(5)
	await get_tree().create_timer(0.8).timeout
	check(hud.hint_bubble.visible and (hud.get_node("%HintLabel") as Label).text.contains("Star Gems"), "first gems show a one-time hint")
	check(GameState.hints_seen.has("onboard_gems"), "…remembered as seen")
	await get_tree().create_timer(6.0).timeout
	GameState.add_gems(5)
	await get_tree().create_timer(0.8).timeout
	check(not hud.hint_bubble.visible, "it never shows twice")
	hud.onboarding_in_tests = false
