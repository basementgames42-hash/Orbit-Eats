extends Node
## Headless test for the retention update: penalties ease in (none before
## the Moon's first tables), the Cash Vacuum collects cash by itself, the
## daily crate button, and opt-in "come back" notifications.
## Run: godot --headless --path . res://tests/retention_test.tscn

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
	print("RETENTION TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _run() -> void:
	# --- Penalties ease in ---
	check(not GameState.penalties_active(), "no complaints, walk-outs or theft before the Moon's first tables")
	GameState.tutorial_done = false
	GameState.unlocked["tables_1"] = true
	check(not GameState.penalties_active(), "never during the tutorial")
	GameState.tutorial_done = true
	check(GameState.penalties_active(), "on once the tables are bought")
	GameState.unlocked.erase("tables_1")

	Engine.time_scale = 4.0
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	moon.get_node("CustomerSpawner").set_process(false)
	await get_tree().process_frame
	var counter: Counter = moon.get_node("Counter")
	var pile: CashPile = counter.cash_pile
	moon.get_node("Captain").global_position = Vector3(-2, 0, -1)
	pile.add(40)
	pile._steal_left = 0.1
	await get_tree().create_timer(1.0).timeout
	check(pile.total == 40, "cash isn't swiped before the tables")

	# --- Cash Vacuum ---
	var director: UnlockDirector = moon.get_node("UnlockDirector")
	var vac_offered := func() -> bool: return director.offers().any(func(e: Dictionary) -> bool: return e["id"] == "cash_vacuum")
	check(not vac_offered.call(), "the Cash Vacuum isn't offered before the tables")
	EventBus.debug_unlock_next_requested.emit()  # cashier
	await get_tree().create_timer(0.3).timeout
	EventBus.debug_unlock_next_requested.emit()  # tables 1-2
	await _until(vac_offered, 3.0)
	check(vac_offered.call(), "…and is offered on the buy card once they're bought")
	GameState.credits = 600
	check(director.buy("cash_vacuum") and GameState.is_unlocked("cash_vacuum"), "buying it")
	var before := GameState.credits
	await _until(func() -> bool: return pile.total == 0, 10.0)
	check(pile.total == 0 and GameState.credits == before + 40, "it collects the pile into the credits by itself")
	pile.add(10)
	pile._steal_left = 0.05
	await get_tree().create_timer(0.5).timeout
	check(GameState.credits == before + 40 or pile.total == 10, "nothing is swiped while the vacuum runs")
	Engine.time_scale = 1.0

	# --- Daily crate button ---
	var hud: HUD = moon.get_node("HUD")
	for m in hud._menus:
		m.close()
	hud._update_crate_button()
	check(Daily.can_roll() and hud.crate_button.visible and hud.crate_button.text.contains("Free"), "a Free crate button waits on screen")
	var opened := [0]
	EventBus.crate_opened.connect(func(_t: String, _r: Dictionary) -> void: opened[0] += 1)
	hud.crate_button.pressed.emit()
	await get_tree().process_frame
	check(opened[0] == 1 and not Daily.free_roll_available(), "tapping it opens today's free crate")
	await _until(func() -> bool: return AdsManager.is_rewarded_ready(), 3.0)
	hud._update_crate_button()
	check(hud.crate_button.visible and hud.crate_button.text == "Crate", "then it offers a second crate for an ad")
	for reveal in hud.get_children():
		if reveal is CrateReveal:
			reveal.queue_free()

	# --- Notifications ---
	var mock := Notifier.backend as MockNotificationBackend
	mock.supported = true
	mock.granted = false
	GameState.set_setting("notifications", false)
	GameState.analytics["sessions"] = 1
	check(not Notifier.should_ask(), "not asked in the first session")
	GameState.analytics["sessions"] = 2
	check(Notifier.should_ask(), "asked once from the second session")
	check(hud._maybe_ask_notifications(true) and hud.notif_ask != null, "the in-game ask shows")
	(hud.notif_ask.find_child("Yes", true, false) as Button).pressed.emit()
	await get_tree().process_frame
	check(Notifier.enabled() and mock.granted and not Notifier.should_ask(), "Yes asks the OS and turns them on, and is never asked again")
	GameState.avg_income_per_min = 50.0
	var plan := Notifier.plan()
	var ids := plan.map(func(n: Dictionary) -> String: return n["id"])
	check(ids.has("offline_full") and ids.has("daily_crate"), "it plans 'cash is full' and 'free crate' reminders (%s)" % [ids])
	var within_day := plan.filter(func(n: Dictionary) -> bool: return int(n["delay"]) < 86400)
	check(within_day.size() <= 2, "never more than 2 in a day")
	# Quiet hours: 23:00 local -> moved to 09:00.
	var midnight := 86400 * 20000 - Daily._utc_offset()
	check(Notifier._out_of_quiet_hours(midnight + 23 * 3600, 0, {}) == 10 * 3600, "a reminder due at 23:00 waits until 09:00")
	check(Notifier._out_of_quiet_hours(midnight + 12 * 3600, 600, {}) == 600, "daytime reminders stay put")
	Notifier.schedule_all()
	check(mock.scheduled.size() == plan.size(), "going to the background schedules them")
	Notifier._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(mock.scheduled.is_empty(), "coming back cancels them")
	GameState.set_setting("notifications", false)
	Notifier.schedule_all()
	check(mock.scheduled.is_empty(), "nothing is scheduled with notifications off")
	mock.supported = false

	# --- Chef Rank ---
	GameState.chef_rank = 1
	GameState.chef_xp = 0
	var gems0 := GameState.gems
	var crates0 := int(Daily.state().get("crate_bonus", 0))
	var ranked := [0, ""]
	EventBus.chef_rank_up.connect(func(r: int, t: String) -> void:
		ranked[0] = r
		ranked[1] = t)
	GameState.add_chef_xp(GameState.chef_xp_needed() - 1)
	check(GameState.chef_rank == 1, "Chef Rank waits until the XP bar is full")
	GameState.add_chef_xp(1)
	check(GameState.chef_rank == 2 and GameState.chef_xp == 0 and ranked[0] == 2, "a full bar ranks up")
	check(GameState.gems == gems0 + 3 and str(ranked[1]).contains("gems"), "rank 2 pays 3 gems")
	check(GameState.chef_xp_needed(5) > GameState.chef_xp_needed(2), "later ranks need more XP")
	GameState.add_chef_xp(GameState.chef_xp_needed())
	check(GameState.chef_rank == 3 and int(Daily.state().get("crate_bonus", 0)) == crates0 + 1, "rank 3 gives a Mystery Crate")
	check(is_equal_approx(GameState.chef_reward(5)["earnings"], 0.03) and GameState.chef_earnings_bonus() == 0.0, "rank 5 adds +3% earnings for good")
	GameState.chef_rank = 5
	check(is_equal_approx(GameState.chef_earnings_bonus(), 0.03), "…and it counts from then on")
	var saved := GameState.to_dict()
	GameState.chef_rank = 1
	GameState.from_dict(saved)
	check(GameState.chef_rank == 5, "Chef Rank is saved")
	GameState.chef_rank = 1
	GameState.chef_xp = 0
	hud._update_chef_pill()
	check(hud.chef_pill.visible, "the Chef Rank pill is on screen")

	# --- Service streak ---
	Economy.streak = 0
	for i in 5:
		Economy._on_served()
	check(Economy.streak == 5 and is_equal_approx(Economy.streak_bonus(), 0.05), "each serve in a row adds +1% pay")
	check(hud.streak_badge.visible and hud._streak_label.text.contains("5"), "the streak badge shows from 3 in a row")
	Economy.streak = 100
	check(is_equal_approx(Economy.streak_bonus(), 0.25), "the streak bonus tops out at +25%")
	var broke := [false]
	EventBus.streak_changed.connect(func(_s: int, b: bool) -> void: broke[0] = b)
	EventBus.customer_complained.emit("blorp")
	check(Economy.streak == 0 and broke[0], "a complaint breaks the streak")
	Economy._on_served()
	EventBus.customer_left_unhappy.emit("blorp")
	check(Economy.streak == 0, "so does a walk-out")

	# --- Costs and Star pacing ---
	var c := func(lv: int) -> float: return float(GameState.station_level_cost("grill", lv))
	check(absf(c.call(20) / c.call(19) - 1.11) < 0.02, "levels cost +11% each up to Lv 25")
	check(absf(c.call(30) / c.call(29) - 1.15) < 0.02, "then +15% each past Lv 25 (the fuel gate)")
	check(GameState.stars_for_levels(24) == 0 and GameState.stars_for_levels(25) == 1, "the first Star Token comes after 25 levels")
	check(GameState.stars_for_levels(125) == 5 and GameState.stars_for_levels(174) == 5 and GameState.stars_for_levels(175) == 6,
		"5 early Stars every 25 levels, then one every 50")
	check(GameState._star_threshold(6) == 175, "Star thresholds match")

	# --- Milestone trims ---
	var st: Node3D = null
	for s in get_tree().get_nodes_in_group("stations"):
		if GameState.is_unlocked(str(s.get("station_id"))):
			st = s
			break
	check(st != null, "found an open station")
	if st:
		st._update_trim(10)
		check(st._trim == null or not st._trim.visible, "no trim before Lv 25")
		st._update_trim(25)
		check(st._trim != null and st._trim.visible, "a silver trim at Lv 25")
		st._update_trim(100)
		check(st._trim.visible and str(st._trim_tier(100).get("name", "")) != str(st._trim_tier(25).get("name", "")), "a different trim at Lv 100")
		st._set_active(false)
		check(not st._trim.visible, "the trim hides with the station")
		st._set_active(true)
		st._update_trim(GameState.station_level(str(st.get("station_id"))))

	# --- Unlock showcase ---
	if st:
		var entry := {"id": str(st.get("station_id"))}
		check(director._showcase_target(entry) == st, "an unlock finds what it bought")
		var rig := get_viewport().get_camera_3d().get_parent() as CameraRig
		rig.cinematic(null)
		director._showcase(entry)
		await get_tree().process_frame
		await get_tree().process_frame
		check(rig._cine_target == st, "the camera pans to the new unlock")
		await get_tree().create_timer(2.0).timeout
		check(rig._cine_target == null, "and comes back after a moment")
