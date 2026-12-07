extends Node
## Headless test for Star Gems, the stacking ×2 boost and the new Franchise
## boosts: gem sources (start, crate, login, quest bonus, franchise, gem
## packs), +3 min per ad up to the cap, buying boost time with gems, the
## Boost menu and HUD gem counter, Hot Kitchens, Bulk Deals, VIP Lounge and
## Seed Money.
## Run: godot --headless --path . res://tests/gems_boost_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var failures := 0


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()
	print("GEMS BOOST TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _skip_first_launch() -> void:
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true


func _run() -> void:
	GameState.reset()
	_skip_first_launch()

	# --- Gems: start, spend, save ---
	check(GameState.gems == 20, "new players start with 20 Star Gems")
	check(not GameState.try_spend_gems(21) and GameState.gems == 20, "can't spend gems you don't have")
	check(GameState.try_spend_gems(5) and GameState.gems == 15, "spending gems")
	var d := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(d)
	check(GameState.gems == 15, "gems are saved")

	# --- Boost stacking ---
	GameState.boost_until = 0
	Economy.start_boost()
	check(Economy.boost_seconds_left() == 300, "an ad gives 5 minutes")
	Economy.start_boost()
	check(Economy.boost_seconds_left() == 600, "a second ad stacks another 5 minutes")
	check(Economy.buy_boost_with_gems(0) and GameState.gems == 5 and Economy.boost_seconds_left() == 600 + 1800,
		"10 gems add 30 minutes")
	check(not Economy.buy_boost_with_gems(1) and GameState.gems == 5, "can't buy an option you can't afford")
	GameState.add_gems(1000)
	for i in 5:
		Economy.buy_boost_with_gems(1)
	check(Economy.boost_seconds_left() == Economy.boost_max_seconds(), "boost time is capped at 4 hours")
	var gems_at_cap := GameState.gems
	check(not Economy.buy_boost_with_gems(0) and GameState.gems == gems_at_cap, "a full boost takes no more gems")
	Economy.start_boost()
	check(Economy.boost_seconds_left() == Economy.boost_max_seconds(), "ads don't push past the cap")
	GameState.boost_until = 0

	# --- Gem rewards ---
	GameState.reset()
	var before := GameState.gems
	Daily.grant({"type": "gems", "amount": 5})
	check(GameState.gems == before + 5, "a gems crate/login reward adds gems")
	check(Daily.reward_text({"type": "star_token", "amount": 1, "crate": 1, "gems": 20}).contains("20 Star Gems"),
		"Day 7 lists its bonus gems")
	before = GameState.gems
	Daily.grant({"type": "star_token", "amount": 1, "gems": 20})
	check(GameState.gems == before + 20 and GameState.star_tokens == 1, "bonus gems ride along with other rewards")

	# --- Gem packs (consumable IAP) ---
	var store := IAPManager.backend as MockStoreBackend
	store.auto_result = 1
	before = GameState.gems
	check(await IAPManager.buy("gems_small") and GameState.gems == before + 100, "buying a Pouch of Gems adds 100")
	check(await IAPManager.buy("gems_small") and GameState.gems == before + 200, "gem packs can be bought again")
	check(not IAPManager.owns("gems_small") and not store.owned.has("gems_small"), "gem packs aren't kept as owned")
	check(await IAPManager.restore() == 0, "Restore Purchases doesn't bring gems back")
	store.auto_result = -1

	# --- Franchise: new boosts ---
	GameState.reset()
	_skip_first_launch()
	GameState.star_tokens = 100
	var full_level := GameState.station_level_cost("combo", 20)
	check(GameState.discounted(1000) == 1000, "full price before Bulk Deals")
	GameState.buy_franchise_boost("bulk_deals")
	GameState.buy_franchise_boost("bulk_deals")
	check(GameState.discounted(1000) == 900 and GameState.station_level_cost("combo", 20) == roundi(full_level * 0.9),
		"Bulk Deals Lv 2: 10% off unlocks and station levels")
	GameState.buy_franchise_boost("hot_kitchens")
	check(is_equal_approx(GameState.station_time_multiplier("grill"), 1.0 / 1.1), "Hot Kitchens Lv 1: cooks 10% faster")
	GameState.buy_franchise_boost("vip_lounge")
	check(is_equal_approx(GameState.franchise_value("vip_chance"), 0.25), "VIP Lounge Lv 1: +25% VIPs")
	check(GameState.seed_money() == 0, "no Seed Money before buying it")
	GameState.buy_franchise_boost("seed_money")
	check(GameState.seed_money("moon") == 400 and GameState.seed_money("ice") == 1200,
		"Seed Money Lv 1: 2× each planet's first unlock (₡400 Moon, ₡1,200 Frostbite)")
	var credits_before := GameState.credits
	var lifetime_before := GameState.lifetime_credits
	GameState.switch_planet("ice")
	check(GameState.credits == credits_before + 1200 and GameState.lifetime_credits == lifetime_before,
		"a new planet starts with its Seed Money (not counted as lifetime earnings)")
	GameState.switch_planet("moon")
	check(GameState.credits == credits_before + 1200, "revisiting a planet pays no Seed Money")
	GameState.franchise_unlocked = true
	GameState.lifetime_credits = 50000 * 4  # 2 tokens
	var gems_before := GameState.gems
	var gained := GameState.franchise_reset()
	check(gained == 2 and GameState.gems == gems_before + 10, "franchising pays 5 gems per Star Token")
	check(GameState.credits == 400, "after a franchise the Moon starts with its Seed Money")

	# --- In the world: discounted unlocks, Boost menu, HUD gems ---
	_skip_first_launch()
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	await get_tree().create_timer(0.6).timeout
	var hud: HUD = moon.get_node("HUD")
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	var director: UnlockDirector = moon.get_node("UnlockDirector")
	var full := int(director.current_entry().get("cost", 0))
	check(director.current_entry().get("id", "") == "cashier_bot" and director.price_of(director.current_entry()) == roundi(full * 0.9),
		"the Cashier-bot is 10%% off on the buy card (₡%d → ₡%d)" % [full, director.price_of(director.current_entry())])
	var gems_label := hud.find_child("GemsLabel", true, false) as Label
	check(gems_label != null and gems_label.text == HUD.format_number(GameState.gems), "the HUD shows the gem count")
	GameState.add_gems(7)
	check(gems_label.text == HUD.format_number(GameState.gems), "the gem count updates")
	var boost: Button = hud.get_node("%BoostButton")
	check(boost.visible, "the boost button shows when gems can buy a boost")
	boost.pressed.emit()
	await _frames(2)
	check(hud.boost_menu.is_open() and get_tree().paused, "it opens the Boost menu")
	var gem_btn := hud.boost_menu.find_child("Gems0", true, false) as Button
	check(gem_btn != null and gem_btn.text == "10 Gems" and not gem_btn.disabled, "the menu offers +30 min for 10 gems")
	gems_before = GameState.gems
	gem_btn.pressed.emit()
	await _frames(2)
	check(GameState.gems == gems_before - 10 and Economy.boost_seconds_left() > 1790, "buying from the menu starts the boost")
	var left_label := hud.boost_menu.find_child("TimeLeft", true, false) as Label
	check(left_label != null and left_label.text.begins_with("Time left: 29:") or left_label.text.begins_with("Time left: 30:"),
		"the menu shows the time left (%s)" % (left_label.text if left_label else "?"))
	hud.boost_menu.close()
	await _frames(20)
	check(boost.text.contains(":") and not boost.disabled, "the boost button counts down and can still add time (%s)" % boost.text.replace("\n", " "))
	GameState.boost_until = int(Time.get_unix_time_from_system()) + 3725
	await _frames(20)
	check(boost.text.contains("1:02:0"), "over an hour shows h:mm:ss (%s)" % boost.text.replace("\n", " "))
	GameState.boost_until = 0

	# --- Offline boost: time a boost covered while away pays double ---
	var now := int(Time.get_unix_time_from_system())
	for id in GameState.planets.keys():
		if id != "moon":
			GameState.planets.erase(id)
	GameState.avg_income_per_min = 100.0
	check(Economy.offline_earnings(3600) == 1800, "1h away, no boost: 100/min × 30% × 60 = 1800")
	GameState.boost_until = now - 3600 + 1800  # boost ran out 30 min after leaving
	check(is_equal_approx(Economy.offline_boosted_seconds(3600), 1800.0), "the boost covered 30 of the 60 minutes")
	check(Economy.offline_earnings(3600) == 2700, "…so those 30 minutes pay double (2700)")
	GameState.boost_until = now + 600  # still running on return
	check(Economy.offline_earnings(3600) == 3600, "a boost that outlasted the absence doubles all of it")
	check(Economy.offline_earnings(4 * 3600) == 100 * 0.3 * 120 * 2, "the doubling stays inside the 2 h offline cap")
	GameState.boost_until = 0

	# --- Menus: fit their content, close with a short animation ---
	hud.open_menu(hud.pause_menu)
	await get_tree().create_timer(0.4).timeout
	var full_h := hud.pause_menu.size.y - MenuPanel.MARGIN_TOP - MenuPanel.MARGIN_BOTTOM
	check(hud.pause_menu.panel.size.y < full_h * 0.8, "the short Pause menu shrinks to fit (%d of %d px)" % [hud.pause_menu.panel.size.y, full_h])
	check(_labels(hud.pause_menu).contains("New daily quests in"), "Pause lists what's waiting (new quests timer)")
	hud.pause_menu.close()
	check(not hud.pause_menu.is_open() and not get_tree().paused, "closing takes effect at once (unpaused)")
	check(hud.pause_menu.visible, "…while the panel animates out")
	await get_tree().create_timer(0.3).timeout
	check(not hud.pause_menu.visible, "…then it hides")
	hud.open_menu(hud.shop_menu)
	await get_tree().create_timer(0.4).timeout
	check(hud.shop_menu.panel.size.y > full_h * 0.95, "a long menu (Shop) still uses the full height")
	hud.shop_menu.close()
	check(Daily.reward_short({"type": "star_token", "amount": 1, "crate": 1, "gems": 20}) == "★1 + crate + 20 gems",
		"login cells use short reward text")


func _labels(n: Node) -> String:
	var out := ""
	for l in n.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out
