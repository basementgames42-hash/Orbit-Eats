extends Node
## Headless test for Weekly Events: the weekly rotation, modifiers that only
## apply on the event planet (Double VIPs, faster customers, bigger orders,
## warmer food, fixed-timer rushes), goal progress of each kind, completing
## and claiming the limited-time cosmetic, the weekly reset, saving, and the
## HUD pill / Galaxy Map card.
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
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	for p in ["ice", "gas", "lava", "moon"]:
		GameState.switch_planet(p)

	# --- Rotation ---
	var seen := {}
	for i in 8:
		seen[WeeklyEvents.current().get("id")] = true
		WeeklyEvents.debug_week_offset += 1
	check(seen.size() == 8, "eight different events rotate week by week")
	var left := WeeklyEvents.seconds_left()
	check(left > 0 and left <= 604800, "each event runs until the next Monday (%s left)" % HUD.format_duration(left))

	# --- Double VIPs on the Moon ---
	_go_to_event("double_vips")
	check(WeeklyEvents.is_active_here() and is_equal_approx(float(WeeklyEvents.modifier("vip_weight", 1.0)), 2.0), "on the Moon, Double VIPs is active")
	GameState.switch_planet("ice")
	check(not WeeklyEvents.is_active_here() and is_equal_approx(float(WeeklyEvents.modifier("vip_weight", 1.0)), 1.0), "…and has no effect on other planets")
	EventBus.customer_served.emit("vip", 100)
	check(WeeklyEvents.progress() == 0, "serving elsewhere doesn't count")
	GameState.switch_planet("moon")
	EventBus.customer_served.emit("vip", 100)
	EventBus.customer_served.emit("blorp", 10)
	check(WeeklyEvents.progress() == 1 and WeeklyEvents.target() == 15, "serving a VIP on the Moon counts (1/15); other aliens don't")
	var done := [false]
	WeeklyEvents.completed.connect(func(_ev: Dictionary) -> void: done[0] = true, CONNECT_ONE_SHOT)
	for i in 20:
		EventBus.customer_served.emit("vip", 100)
	check(done[0] and WeeklyEvents.is_complete() and WeeklyEvents.progress() == 15, "the goal completes (progress stops at 15)")
	check(WeeklyEvents.can_claim() and WeeklyEvents.claim() and GameState.cosmetics.has("golden_tray"), "claiming gives the Golden Tray")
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
	_go_to_event("rush_hour")
	GameState.switch_planet("moon")
	check(is_equal_approx(float(WeeklyEvents.modifier("spawn_multiplier", 1.0)), 0.7) and WeeklyEvents.modifier_text().contains("faster"), "Rush Hour: customers arrive faster")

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
	hud.open_menu(hud.galaxy_menu)
	await _frames(3)
	var card := hud.galaxy_menu.find_child("WeeklyCard", true, false)
	check(card != null and _labels(card).contains("Serve 15 VIPs") and _labels(card).contains("Golden Tray"), "the Galaxy Map shows the weekly event card")
	await _shot("weekly_card")
	hud.galaxy_menu.close()
	for i in 15:
		EventBus.customer_served.emit("vip", 100)
	await _frames(2)
	check(hud.get_node("%GalaxyButton").get_node("Badge").visible, "a claimable reward badges the Galaxy button")
	hud.open_menu(hud.galaxy_menu)
	await _frames(3)
	var claim := hud.galaxy_menu.find_child("ClaimWeekly", true, false) as Button
	check(claim != null, "the card offers Claim")
	if claim:
		claim.pressed.emit()
	await _frames(2)
	check(WeeklyEvents.is_claimed() and not hud.get_node("%GalaxyButton").get_node("Badge").visible and not pill.visible, "claiming from the card works")
	hud.galaxy_menu.close()
