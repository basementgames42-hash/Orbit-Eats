extends Node
## Headless test for Daily Quests: quest generation that fits the planet,
## progress of each kind, claiming rewards and the all-three bonus, the
## 7-day login track (no reset on missed days), the daily Mystery Crate
## (free, bonus and ad rolls), day rollover, saving, and the Quests menu,
## the once-a-day login popup and the five-button bottom bar.
## Run: godot --headless --path . res://tests/daily_test.tscn [-- --shots=<dir>]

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
		print("DAILY TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("DAILY TEST FAILED")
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


func _labels(root: Node) -> String:
	var out := ""
	for l in root.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _run() -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	GameState.unlock_entry({"id": "soda", "cost": 0})

	# --- Quest generation ---
	var qs := Daily.quests()
	var types := {}
	for q: Dictionary in qs:
		types[q["type"]] = true
	check(qs.size() == 3 and types.size() == 3, "three different daily quests (%s)" % str(types.keys()))
	check(qs.all(func(q: Dictionary) -> bool: return int(q["target"]) > 0 and not str(q["text"]).is_empty()), "each has a goal and text")
	var bad := false
	for i in 25:
		Daily.debug_day_offset += 1
		for q: Dictionary in Daily.quests():
			if q["type"] in ["rush", "vip"]:
				bad = true
	check(not bad, "quests fit the planet (no rush quests on the Moon, no VIP quests before VIPs arrive)")

	# --- Progress and rewards ---
	Daily.state()["quests"] = [
		{"type": "serve", "target": 3, "progress": 0, "claimed": false, "text": "Serve 3 customers", "reward": {"type": "credits", "minutes": 4.0}},
		{"type": "serve_species", "species": "zipper", "target": 2, "progress": 0, "claimed": false, "text": "Serve 2 Zippers", "reward": {"type": "credits", "minutes": 5.0}},
		{"type": "earn", "target": 100, "progress": 0, "claimed": false, "text": "Earn ₡100", "reward": {"type": "credits", "minutes": 4.0}},
	]
	EventBus.customer_served.emit("zipper", 60)
	EventBus.customer_served.emit("blorp", 10)
	qs = Daily.quests()
	check(qs[0]["progress"] == 2 and qs[1]["progress"] == 1 and qs[2]["progress"] == 70, "serving counts towards serve, species and earn quests")
	EventBus.customer_served.emit("zipper", 60)
	check(qs.all(func(q: Dictionary) -> bool: return Daily.quest_done(q)), "all three complete (progress stops at the goal)")
	var before := GameState.credits
	var expected := Daily.credits_for(4.0)
	check(not Daily.claim_quest(0).is_empty() and GameState.credits == before + expected, "claiming pays Credits scaled to income (%s)" % MenuPanel.money(expected))
	check(Daily.claim_quest(0).is_empty(), "a quest can only be claimed once")
	check(not Daily.claim_bonus(), "no bonus until all three are claimed")
	Daily.claim_quest(1)
	Daily.claim_quest(2)
	var rolls := Daily.bonus_rolls()
	check(Daily.claim_bonus() and Daily.bonus_rolls() == rolls, "finishing all three opens a Mystery Crate right away")
	Daily.state()["quests"] = [{"type": "upgrade", "target": 1, "progress": 0, "claimed": false, "text": "x", "reward": {"type": "credits", "minutes": 1.0}},
		{"type": "rush", "target": 1, "progress": 0, "claimed": false, "text": "y", "reward": {"type": "credits", "minutes": 1.0}},
		{"type": "toasty", "target": 1, "progress": 0, "claimed": false, "text": "z", "reward": {"type": "credits", "minutes": 1.0}}]
	EventBus.captain_upgraded.emit("move_speed", 1)
	EventBus.rush_changed.emit(false)
	EventBus.twist_success.emit("hot_food")
	check(Daily.quests().all(func(q: Dictionary) -> bool: return Daily.quest_done(q)), "upgrades, finished rushes and Toasty orders count too")

	# --- Login track ---
	check(Daily.login_available() and Daily.login_index() == 0, "today's login reward is waiting (Day 1)")
	before = GameState.credits
	check(not Daily.claim_login().is_empty() and GameState.credits > before and not Daily.login_available(), "claiming Day 1 pays out, once a day")
	Daily.debug_day_offset += 1
	check(Daily.login_available() and Daily.login_index() == 1, "the next day brings Day 2")
	Daily.claim_login()
	Daily.debug_day_offset += 1
	Daily.claim_login()
	check(Economy.boost_seconds_left() > 0, "Day 3 starts a ×2 earnings boost")
	Daily.debug_day_offset += 4  # skipped three days
	check(Daily.login_available() and Daily.login_index() == 3, "missing days doesn't reset the track")
	for i in 3:
		Daily.claim_login()
		Daily.debug_day_offset += 1
	var tokens := GameState.star_tokens
	var bonus := Daily.bonus_rolls()
	check(Daily.login_index() == 6 and not Daily.claim_login().is_empty(), "Day 7 can be claimed")
	check(GameState.star_tokens == tokens + 1 and Daily.bonus_rolls() == bonus + 1, "Day 7 gives a Star Token and a Mystery Crate roll")
	Daily.debug_day_offset += 1
	check(Daily.login_index() == 0, "then the cycle starts again")

	# --- Mystery Crate ---
	check(Daily.free_roll_available() and Daily.can_roll(), "one free crate roll a day")
	check(not Daily.roll_crate().is_empty() and not Daily.free_roll_available(), "opening uses the free roll")
	var b := Daily.bonus_rolls()
	if b > 0:
		check(not Daily.roll_crate().is_empty() and Daily.bonus_rolls() == b - 1, "bonus rolls open extra crates")
	while Daily.bonus_rolls() > 0:
		Daily.roll_crate()
	check(not Daily.can_roll() and Daily.roll_crate().is_empty(), "no more rolls today")
	var t := 0.0
	while not AdsManager.is_rewarded_ready() and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	check(not (await Daily.roll_crate_with_ad()).is_empty() and not Daily.ad_roll_available(), "a rewarded ad gives one more roll")
	check((await Daily.roll_crate_with_ad()).is_empty(), "only one ad roll a day")
	var old_quests := Daily.quests()
	Daily.debug_day_offset += 1
	check(Daily.free_roll_available() and Daily.ad_roll_available() and Daily.quests() != old_quests, "a new day brings new quests and rolls")
	var d := GameState.to_dict()
	GameState.from_dict(d)
	check(Daily.login_index() == 0 and Daily.quests().size() == 3 and int(Daily.state()["day"]) == Daily.day_index(), "daily progress is saved")

	# --- UI ---
	var scene: Node3D = MOON.instantiate()
	add_child(scene)
	var hud: HUD = scene.get_node("HUD")
	await _frames(8)
	check(not hud.quests_menu.is_open(), "no login popup when saving is off (tests)")
	var qbtn: Button = hud.get_node("%QuestsButton")
	hud._update_badges()
	check(qbtn.visible and qbtn.get_node("Badge").visible, "a Quests button on the bottom bar, badged when something can be claimed")
	GameState.visited.append("ice")
	hud._update_travel_buttons()
	await _frames(2)
	var bar: Control = hud.get_node("%BottomBar")
	var screen_w := hud.get_viewport().get_visible_rect().size.x
	var fits := true
	for child in bar.get_children():
		if child is Control and (child as Control).visible:
			var r := (child as Control).get_global_rect()
			fits = fits and r.position.x >= 0.0 and r.end.x <= screen_w
	check(fits and bar.size.x <= screen_w, "all five bottom-bar buttons fit the screen (%d of %d px)" % [roundi(bar.size.x), roundi(screen_w)])
	qbtn.pressed.emit()
	await _frames(3)
	var qm := hud.quests_menu
	var text := _labels(qm)
	check(qm.is_open() and text.contains("New quests in") and text.contains("Day 1") and text.contains("Day 7") and text.contains("Mystery Crate"),
		"the Quests screen shows quests, the reset timer, the 7-day track and the crate")
	check(qm.find_child("LoginTrack", true, false) != null and qm.find_child("ClaimQuest0", true, false) != null and qm.find_child("OpenCrate", true, false) != null, "with claim buttons")
	await _shot("quests_menu")
	qm.close()
	await _frames(2)
	hud._login_shown = false
	hud._maybe_show_login(true)
	await _frames(3)
	check(qm.is_open() and qm.title_label.text == "Daily reward" and qm.find_child("ClaimQuest0", true, false) == null, "the once-a-day popup shows just the login reward")
	await _shot("daily_popup")
	var claim := qm.find_child("ClaimLogin", true, false) as Button
	claim.pressed.emit()
	await _frames(3)
	check(not qm.is_open() and not Daily.login_available() and qm.title_label.text == "Quests", "claiming closes the popup")
	hud._login_shown = false
	hud._maybe_show_login(true)
	await _frames(2)
	check(not qm.is_open(), "it doesn't come back the same day")
