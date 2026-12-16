extends Node
## Headless test for Weekly Events: the weekly rotation, events running on
## every planet (travel is one-way), modifiers (Double VIPs, faster
## customers, bigger orders, warmer food, fixed-timer rushes), goals adapted
## to the planet (scaled "earn" targets, a serve goal where meteors or hot
## food are missing), goal progress of each kind, the limited-time cosmetic
## handed out on completion, the weekly reset, saving, and the HUD pill.
## Run: godot --headless --path . res://tests/weekly_test.tscn [-- --shots=<dir>]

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
		print("WEEKLY TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("WEEKLY TEST FAILED")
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


## Point the debug offset at the week running event `id`.
func _go_to_event(id: String) -> void:
	for i in 16:
		if WeeklyEvents.current().get("id") == id:
			return
		WeeklyEvents.debug_week_offset += 1


func _labels(root: Node) -> String:
	var out := ""
	for l in root.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _run() -> void:
	check(WeeklyEvents.current().is_empty(), "weekly events are switched off in the game (no pill)")
	WeeklyEvents.force_enabled = true  # the rest tests the feature itself
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	for p in ["ice", "gas", "lava", "moon"]:
		GameState.switch_planet(p)

	# --- Rotation ---
	var seen := {}
	for i in 7:
		seen[WeeklyEvents.current().get("id")] = true
		WeeklyEvents.debug_week_offset += 1
	check(seen.size() == 7, "seven different events rotate week by week")
	var left := WeeklyEvents.seconds_left()
	check(left > 0 and left <= 604800, "each event runs until the next Monday (%s left)" % HUD.format_duration(left))

	# --- Double VIPs on the Moon ---
	_go_to_event("double_vips")
	check(WeeklyEvents.is_active_here() and is_equal_approx(float(WeeklyEvents.modifier("vip_weight", 1.0)), 2.0), "on the Moon, Double VIPs is active")
	GameState.switch_planet("ice")
	check(WeeklyEvents.is_active_here() and is_equal_approx(float(WeeklyEvents.modifier("vip_weight", 1.0)), 2.0), "…and on Frostbite too (planets are one-way)")
	EventBus.customer_served.emit("yeti_chef", 100)
	check(WeeklyEvents.progress() == 1, "Frostbite's VIP (the Yeti Chef) counts")
	GameState.switch_planet("moon")
	EventBus.customer_served.emit("vip", 100)
	EventBus.customer_served.emit("blorp", 10)
	check(WeeklyEvents.progress() == 2 and WeeklyEvents.target() == 15, "a VIP on the Moon counts (2/15); other aliens don't")
	var done := [false]
	WeeklyEvents.completed.connect(func(_ev: Dictionary) -> void: done[0] = true, CONNECT_ONE_SHOT)
	for i in 20:
		EventBus.customer_served.emit("vip", 100)
	check(done[0] and WeeklyEvents.is_complete() and WeeklyEvents.progress() == 15, "the goal completes (progress stops at 15)")
	check(WeeklyEvents.is_claimed() and not WeeklyEvents.can_claim() and GameState.cosmetics.has("golden_tray"), "finishing the goal gives the Golden Tray at once")
	check(not WeeklyEvents.claim(), "it can only be claimed once")
	var d := GameState.to_dict()
	GameState.from_dict(d)
	check(WeeklyEvents.is_claimed() and WeeklyEvents.progress() == 15, "weekly progress is saved")
	WeeklyEvents.debug_week_offset += 8  # same event, a later week
	check(WeeklyEvents.progress() == 0 and not WeeklyEvents.is_claimed() and GameState.cosmetics.has("golden_tray"), "a new week starts fresh (rewards are kept)")

	# --- Other modifiers ---
	_go_to_event("big_spenders")
	GameState.switch_planet("gas")
	Economy.streak = 0
	check(Economy.customer_payment({"tip": [0.0, 0.0]}, [{"product": "fizzy_fog"}], 0.0) == 63, "Big Spenders: +25% on every order (50 → 63)")
	EventBus.customer_served.emit("floatling", 5000)
	check(WeeklyEvents.progress() == 5000, "earn goals count Credits from orders")
	_go_to_event("toasty_week")
	Economy.streak = 0
	check(Economy.customer_payment({"tip": [0.0, 0.0]}, [{"product": "fizzy_fog"}], 0.0) == 50, "the bonus ends with its week")
	GameState.switch_planet("ice")
	check(is_equal_approx(TwistManager.hot_food().warmth_time(), 30.0), "Toasty Week: hot food stays warm 50% longer (20 → 30 s)")
	EventBus.twist_success.emit("hot_food")
	check(WeeklyEvents.progress() == 1, "Toasty orders count")
	_go_to_event("blizzard_week")
	var rush := RushManager.new()
	add_child(rush)
	check(is_equal_approx(rush._until_next, 180.0), "Blizzard Week: a rush every 3 minutes")
	rush.queue_free()
	_go_to_event("eruption_frenzy")
	GameState.switch_planet("lava")
	EventBus.meteor_collected.emit(1500)
	check(WeeklyEvents.progress() == 1 and WeeklyEvents.goal_text().contains("meteors"), "Eruption Frenzy counts Credit meteors")
	check(not (WeeklyEvents._cfg().get("events", []) as Array).any(func(e: Dictionary) -> bool: return e.get("id") == "rush_hour"), "no Rush Hour event any more")
	GameState.switch_planet("moon")

	# --- Goals adapt to the planet ---
	_go_to_event("big_spenders")
	check(WeeklyEvents.target() == 50000 and WeeklyEvents.goal_text().contains("50"), "Big Spenders on the Moon: the Gas Giant's 800K target scales down to 50K")
	GameState.switch_planet("lava")
	check(WeeklyEvents.target() == 3200000, "…and up to 3.2M on Magma Market")
	_go_to_event("eruption_frenzy")
	check(WeeklyEvents.goal().get("type") == "meteors", "Eruption Frenzy on Magma Market: grab meteors")
	GameState.switch_planet("moon")
	check(WeeklyEvents.goal().get("type") == "serve" and WeeklyEvents.target() == 250 and WeeklyEvents.goal_text().contains("Serve 250"), "on the Moon (no meteors) it's a serve goal instead")
	check(not WeeklyEvents.modifier_text().contains("rush"), "and the Moon has no rushes, so the rush timer isn't advertised")
	_go_to_event("toasty_week")
	GameState.switch_planet("lava")
	check(WeeklyEvents.goal().get("type") == "serve" and WeeklyEvents.target() == 150 and not WeeklyEvents.modifier_text().contains("warm"), "Toasty Week on Magma Market (no hot food): serve 150 instead")
	GameState.switch_planet("moon")

	# --- In the game ---
	_go_to_event("double_vips")
	var scene: Node3D = MOON.instantiate()
	add_child(scene)
	var hud: HUD = scene.get_node("HUD")
	await _frames(8)
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	check(is_equal_approx(spawner._weight(BalanceDB.get_species("vip")), 1.0) and is_equal_approx(spawner._weight(BalanceDB.get_species("blorp")), float(BalanceDB.get_species("blorp")["weight"])),
		"the spawner doubles VIP weight only")
	var pill := hud.get_node("WeeklyPill") as PanelContainer
	check(pill.visible and (pill.get_child(0) as Label).text.contains("Double VIPs") and (pill.get_child(0) as Label).text.contains("0 / 15"), "the HUD shows the event and its progress")
	await _shot("weekly_pill")
	check(hud.get_node_or_null("%GalaxyButton") == null and hud.get_node_or_null("%GalaxyMenu") == null, "there is no Galaxy button or Galaxy Map")
	for i in 15:
		EventBus.customer_served.emit("vip", 100)
	await _frames(2)
	check(WeeklyEvents.is_claimed() and not pill.visible, "finishing the event in play claims the reward and hides the pill")
