extends Node
## Headless test for milestone 8: mock rewarded/interstitial ads, the four
## rewarded placements (boost, offline ×3, VIP tip, staff boost), the ad
## rules, and analytics events.
## Run: godot --headless --path . res://tests/ads_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []
var shots_dir := ""
var moon: Node3D
var hud: HUD
var mock: MockAdBackend


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	mock = AdsManager.backend as MockAdBackend
	mock.ad_seconds = 0.3 if shots_dir.is_empty() else 1.5
	mock.load_seconds = 0.2
	moon = MOON.instantiate()
	add_child(moon)
	hud = moon.get_node("HUD")
	await _seconds(0.5)
	await _run()
	if failures.is_empty():
		print("ADS TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("ADS TEST FAILED")
		get_tree().quit(1)


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures.append(what)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if shots_dir.is_empty():
		return
	await _frames(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _wait_ready() -> void:
	var t := 0.0
	while not AdsManager.is_rewarded_ready() and t < 3.0:
		await _seconds(0.05)
		t += 0.05


func _run() -> void:
	var boost: Button = hud.get_node("%BoostButton")

	# --- Analytics on launch ---
	check(not Analytics.events_named("session_start").is_empty(), "session_start logged")
	check(not Analytics.events_named("planet_reached").is_empty(), "planet_reached logged on first visit")

	# --- Boost (×2 earnings, +5 minutes per ad) ---
	await _wait_ready()
	check(AdsManager.is_rewarded_ready() and boost.visible, "boost button shows once an ad is loaded")
	var base := Economy.customer_payment({"tip": [0, 0]}, [{"product": "cosmic_soda"}], 0.0)
	boost.pressed.emit()
	await _frames(2)
	check(hud.boost_menu.is_open(), "the boost button opens the Boost menu")
	(hud.boost_menu.find_child("WatchAd", true, false) as Button).pressed.emit()
	await _frames(2)
	check(mock.is_showing() and get_tree().paused, "watching an ad covers the screen and pauses")
	await _shot("mock_ad")
	await _seconds(mock.ad_seconds + 0.3)
	hud.boost_menu.close()
	await _frames(2)
	check(not mock.is_showing() and not get_tree().paused, "ad closes and the game resumes")
	check(is_equal_approx(Economy.income_multiplier(), 2.0), "boost doubles earnings")
	check(Economy.boost_seconds_left() > 290 and Economy.boost_seconds_left() <= 300, "one ad gives 5 minutes")
	check(Economy.customer_payment({"tip": [0, 0]}, [{"product": "cosmic_soda"}], 0.0) == base * 2, "payments are doubled while boosted")
	check(boost.text.contains(":"), "boost button shows a countdown (%s)" % boost.text.replace("\n", " "))
	check(GameState.to_dict()["boost_until"] > 0, "boost end time is saved")
	var ad_events := Analytics.events_named("ad_watched")
	check(not ad_events.is_empty() and ad_events.back()["params"]["placement"] == "boost", "ad_watched logged with its placement")
	await _shot("boost_active")
	GameState.boost_until = 0
	await _seconds(1.2)
	check(is_equal_approx(Economy.income_multiplier(), 1.0), "boost expires")

	# --- Skipping gives no reward ---
	await _wait_ready()
	var before := GameState.staff_boost_until
	var result := [null]
	(func() -> void: result[0] = await AdsManager.show_rewarded("staff_boost")).call()
	await _frames(2)
	mock.skip()
	await _frames(3)
	check(result[0] == false and GameState.staff_boost_until == before, "skipping an ad gives no reward")

	# --- No fill hides ad buttons ---
	mock.fill = false
	await _frames(2)
	check(boost.visible, "no ad loaded but gems to spend: boost button stays")
	var gems_kept := GameState.gems
	GameState.gems = 0
	EventBus.gems_changed.emit(0, -gems_kept)
	await _frames(2)
	check(not boost.visible, "no ad loaded and no gems: boost button hidden")
	GameState.gems = gems_kept
	EventBus.gems_changed.emit(gems_kept, gems_kept)
	SaveManager.pending_offline = 100
	hud._show_welcome(100, 3600)
	await _frames(2)
	check(not hud.get_node("%WatchAd").visible, "no ad loaded: offline ×3 button hidden")
	hud._collect_offline(1)
	mock.fill = true
	await _wait_ready()

	# --- Offline ×3 ---
	SaveManager.pending_offline = 100
	hud._show_welcome(100, 3600)
	await _frames(2)
	var watch: Button = hud.get_node("%WatchAd")
	check(watch.visible and watch.text.contains("×3"), "offline popup offers Watch ad: ×3")
	await _shot("offline_x3")
	var credits := GameState.credits
	watch.pressed.emit()
	await _seconds(mock.ad_seconds + 0.4)
	check(GameState.credits == credits + 300, "watching the ad triples offline earnings (%d)" % (GameState.credits - credits))

	# --- VIP tip ×3 ---
	await _wait_ready()
	hud.vip_prize_override = (BalanceDB.get_global("ads", {})["vip_prizes"] as Array)[0]
	EventBus.customer_served.emit("vip", 20)
	await _frames(2)
	var vip: Button = hud.get_node("%VipOffer")
	check(vip.visible and vip.text.contains("+"), "serving a VIP offers the ×3 tip ad")
	await _shot("vip_offer")
	credits = GameState.credits
	vip.pressed.emit()
	await _seconds(mock.ad_seconds + 0.4)
	var floor_bonus := Daily.credits_for(float(BalanceDB.get_global("ads", {}).get("vip_offer_minutes", 3.0)))
	check(GameState.credits == credits + maxi(40, floor_bonus), "VIP ad pays the bigger of 2 × the payment or a few minutes of income")
	# Other VIP prizes: gems and a Gear Crate.
	hud.vip_prize_override = {"type": "gems", "amount": 10, "title": "VIP gift"}
	await _wait_ready()
	EventBus.customer_served.emit("vip", 20)
	await _frames(2)
	check(vip.visible and vip.text.contains("10 Gems"), "a VIP can offer gems (%s)" % vip.text.replace("\n", " "))
	var gems_before := GameState.gems
	vip.pressed.emit()
	await _seconds(mock.ad_seconds + 0.4)
	check(GameState.gems == gems_before + 10, "the gem prize pays 10 Star Gems")
	hud.vip_prize_override = {"type": "gear", "crate": "gear_crate", "title": "VIP gift"}
	await _wait_ready()
	EventBus.customer_served.emit("vip", 20)
	await _frames(2)
	check(vip.visible and vip.text.contains("Gear Crate"), "a VIP can offer a Gear Crate")
	var gear_before := GameState.gear.size()
	var copies_before := 0
	for g in GameState.gear:
		copies_before += int(GameState.gear[g]["copies"])
	vip.pressed.emit()
	await _seconds(mock.ad_seconds + 0.4)
	var copies_after := 0
	for g in GameState.gear:
		copies_after += int(GameState.gear[g]["copies"])
	check(GameState.gear.size() + copies_after == gear_before + copies_before + 1, "the Gear Crate prize gives a gear item")
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	hud.vip_prize_override = (BalanceDB.get_global("ads", {})["vip_prizes"] as Array)[0]
	EventBus.customer_served.emit("blorp", 5)
	await _frames(2)
	check(not vip.visible, "ordinary customers don't get the VIP offer")

	# --- Star Token pop-up ---
	mock.fill = false
	await _frames(2)
	check(not hud.maybe_offer_star(), "no video loaded: no Star Token pop-up")
	mock.fill = true
	mock.load_rewarded()
	await _wait_ready()
	hud.hint_bubble.visible = false
	check(hud.maybe_offer_star() and get_tree().paused, "the Star Token pop-up shows and pauses")
	check(not hud.maybe_offer_star(), "only one at a time")
	var tokens := GameState.star_tokens
	(hud.star_offer.find_child("No", true, false) as Button).pressed.emit()
	await _frames(2)
	check(hud.star_offer == null and not get_tree().paused and GameState.star_tokens == tokens, "No thanks closes it and gives nothing")
	check(hud.maybe_offer_star(), "it can come back later")
	(hud.star_offer.find_child("Watch", true, false) as Button).pressed.emit()
	await _seconds(mock.ad_seconds + 0.4)
	check(GameState.star_tokens == tokens + 1 and not get_tree().paused, "watching the video gives 1 Star Token")
	await _wait_ready()
	var level_was := GameState.ad_boost_level
	GameState.ad_boost_level = GameState.ad_boost_max_level()
	check(not hud.maybe_offer_star(), "no pop-up once the Boost is fully upgraded")
	GameState.ad_boost_level = level_was
	var saving := SaveManager.enabled
	SaveManager.enabled = true
	hud._star_wait = 0.01
	hud._tick_star_offer(0.1)
	SaveManager.enabled = saving
	check(hud.star_offer != null, "it comes up by itself when its time is up")
	hud._close_star_offer()

	# --- Staff boost ---
	GameState.unlock_entry({"id": "waiter_bot", "cost": 800})
	await _frames(5)
	await _wait_ready()
	var waiter: Robot = (moon.get_node("ChargingBay") as ChargingBay).robots["waiter_bot"]
	var speed := waiter.speed
	hud.open_menu(hud.upgrades_menu)
	await _frames(3)
	var staff_btn: Button = hud.upgrades_menu.find_child("StaffBoost", true, false)
	check(staff_btn != null and staff_btn.text == "Watch ad", "upgrades menu offers the staff speed boost")
	staff_btn.pressed.emit()
	await _seconds(mock.ad_seconds + 0.4)
	check(is_equal_approx(waiter.speed, speed * 1.5), "staff boost speeds robots up ×1.5")
	check(get_tree().paused, "menu stays paused after an ad watched from it")
	hud.upgrades_menu.close()
	await _frames(2)

	# --- Interstitial rules ---
	var now := int(Time.get_unix_time_from_system())
	GameState.install_time = now - 60
	GameState.last_interstitial_at = 0
	check(not AdsManager.can_show_interstitial(), "no interstitial in the first 5 minutes after install")
	GameState.install_time = now - 3600
	check(AdsManager.can_show_interstitial(), "interstitial allowed after 5 minutes")
	var shown := await AdsManager.show_interstitial("planet_transition")
	check(shown, "interstitial shows when allowed")
	mock.load_interstitial()
	check(not AdsManager.can_show_interstitial(), "at most one interstitial every 3 minutes")
	GameState.last_interstitial_at = now - 600
	GameState.remove_ads = true
	check(not AdsManager.can_show_interstitial(), "Remove Ads blocks interstitials")
	await _wait_ready()
	check(AdsManager.is_rewarded_ready(), "rewarded ads stay available with Remove Ads")
	GameState.remove_ads = false

	# --- Analytics: unlocks and retention ---
	var unlocks := Analytics.events_named("unlock")
	check(not unlocks.is_empty() and unlocks.back()["params"].has("seconds_since_install") and unlocks.back()["params"]["id"] == "waiter_bot",
		"unlock logged with time since install")
	GameState.install_time = now - 86400 - 60
	Analytics.check_retention()
	Analytics.check_retention()
	check(Analytics.events_named("return_day").size() == 1 and Analytics.events_named("return_day")[0]["params"]["day"] == 1, "day-1 return logged once")
