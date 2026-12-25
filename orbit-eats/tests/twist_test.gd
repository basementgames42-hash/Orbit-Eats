extends Node
## Headless test for milestone 6: hot food twist and the TwistManager recap
## system (intro card, teaching hint, warmth, Toasty Bonus, Heat Lamp, hint
## limits, 7-day refresher, "?" guide and the Field Manual tab).
## Run: godot --headless --path . res://tests/twist_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []
var shots_dir := ""
var moon: Node3D
var hud: HUD
var captain: Captain
var counter: Counter
var hints: Array[String] = []
var payments: Array[int] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.title_seen = true  # this test starts at the planet intro card
	GameState.tutorial_done = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	EventBus.hint_requested.connect(func(t: String, _d: float) -> void: hints.append(t))
	EventBus.customer_served.connect(func(_s: String, a: int) -> void: payments.append(a))
	GameState.unlocked.erase("soda")  # burgers only: this test is about hot food
	moon = MOON.instantiate()
	add_child(moon)
	hud = moon.get_node("HUD")
	captain = moon.get_node("Captain")
	counter = moon.get_node("Counter")
	await _frames(5)
	GameState.unlocked.erase("soda")  # the Moon starts with soda: take it away again
	await _run()
	if failures.is_empty():
		print("TWIST TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("TWIST TEST FAILED")
		get_tree().quit(1)


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _shot(name: String) -> void:
	if shots_dir.is_empty():
		return
	await _frames(15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _labels(node: Node) -> String:
	var out := ""
	for l in node.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _walk_to(target: Vector3, timeout: float = 10.0) -> void:
	var t := 0.0
	while t < timeout:
		var to := target - captain.global_position
		to.y = 0
		if to.length() < 0.25:
			break
		var d := to.normalized()
		EventBus.joystick_input.emit(Vector2(d.x, d.z))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	EventBus.joystick_input.emit(Vector2.ZERO)


func _run() -> void:
	# --- Planet intro card on first visit ---
	check(hud.recap_menu.is_open() and hud.recap_menu.mode == RecapMenu.Mode.INTRO, "first visit opens the planet intro card")
	check(get_tree().paused, "intro card pauses the game")
	var intro := _labels(hud.recap_menu)
	check(intro.contains("Moon Base Diner") and intro.contains("Hot Food") and intro.contains("NEW TWIST"), "intro shows planet name and the new twist")
	await _shot("intro")
	hud.recap_menu.close()
	await _frames(2)
	check(not get_tree().paused and not TwistManager.needs_intro(), "closing the intro unpauses and marks it seen")
	check(not GameState.field_manual.has("hot_food"), "Field Manual card isn't earned just by reading the intro")

	# --- Teaching moment on the first hot pickup ---
	await _walk_to(moon.get_node("Stations/Grill/PickupZone").global_position)
	var t := 0.0
	while captain.carry.is_empty() and t < 8.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	check(not captain.carry.is_empty(), "captain picked up a burger")
	var burger: FoodItem = captain.carry.items[0]
	check(burger.hot and burger.warmth_started and burger.is_warm(), "picked-up burger is hot and its warmth timer started")
	check(hints.has("Serve it hot for a bonus!"), "first hot pickup shows the teaching hint")
	check(GameState.field_manual.has("hot_food") and GameState.field_manual_new.has("hot_food"), "first hot pickup earns the Field Manual card")
	check(hud.get_node("%Help/Badge").visible, "new Field Manual card shows the badge on the ? button")
	await _shot("teaching")
	var w0 := burger.warmth_left
	await _seconds(1.0)
	check(burger.warmth_left < w0 - 0.5, "warmth counts down while carried")

	# --- Payment: warm vs cold ---
	check(is_equal_approx(Economy.served_value([{"product": "space_burger", "warm": true}]), 6.25), "warm burger pays 5 + 25% = 6.25")
	check(is_equal_approx(Economy.served_value([{"product": "space_burger", "warm": false}]), 5.0), "cold burger pays full price on the Moon")
	check(is_equal_approx(Economy.served_value([{"product": "cosmic_soda", "warm": true}]), 3.0), "non-hot soda gets no bonus")

	# --- Serve warm burgers for real ---
	t = 0.0
	while captain.carry.can_accept() and t < 12.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	await _walk_to(counter.serve_zone.global_position)
	t = 0.0
	while payments.is_empty() and t < 30.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	check(not payments.is_empty() and payments[0] >= 6, "a warm burger is paid with the Toasty Bonus (%s)" % str(payments))
	check(TwistManager.session_successes("hot_food") >= 1, "serving warm counts as a twist success")

	# --- Heat Lamp ---
	check(not counter.heat_lamp.visible, "no heat lamp before buying it")
	GameState.unlock_entry({"id": "heat_lamp", "cost": 900})
	await _frames(2)
	check(counter.has_heat_lamp and counter.heat_lamp.visible, "buying the Heat Lamp switches it on at the counter")
	while not captain.carry.is_empty():
		captain.carry.take().release()
	var hot_one := FoodItem.spawn("space_burger", moon)
	hot_one.start_warmth()
	captain.carry.push(hot_one)
	counter.queue.clear()  # nobody takes it while we watch
	counter._on_carrier_tick(captain)
	check(counter.stock.has(hot_one) and hot_one.warmth_paused, "items on the counter pause under the Heat Lamp")
	var w1 := hot_one.warmth_left
	await _seconds(1.0)
	check(is_equal_approx(hot_one.warmth_left, w1), "paused item doesn't cool")
	await _shot("heat_lamp")

	# --- Contextual hint limits ---
	hints.clear()
	TwistManager.show_hint("hot_food", "again")
	check(hints.is_empty(), "hints have a cooldown")
	TwistManager._last_hint_time.clear()
	TwistManager._session_successes["hot_food"] = 3
	TwistManager.show_hint("hot_food", "again")
	check(hints.is_empty(), "no hints after 3 successes this session")
	TwistManager._session_successes["hot_food"] = 0
	TwistManager.show_hint("hot_food", "again")
	check(hints.size() == 1, "hint shows again when allowed")

	# --- 7-day refresher ---
	check(TwistManager.needs_refresher(8 * 86400) and not TwistManager.needs_refresher(6 * 86400), "refresher only after 7+ days away")
	SaveManager.last_away_seconds = 8 * 86400
	hud._show_recaps()
	await _frames(2)
	check(hud.recap_menu.is_open() and hud.recap_menu.title_label.text == "Quick refresher, Captain!", "long absence shows the refresher card")
	hud.recap_menu.close()
	await _frames(2)

	# --- "?" help menu: the Codex, Field Manual first ---
	GameState.codex_new.clear()
	(hud.get_node("%Help") as Button).pressed.emit()
	await _frames(3)
	check(hud.codex_menu.is_open() and hud.codex_menu.tab == CodexMenu.Tab.FIELD_MANUAL, "? opens the Codex on the Field Manual")
	var tabs: Array = hud.codex_menu.content.get_child(0).get_children().map(func(b: Node) -> String: return (b as Button).text)
	check(tabs == ["How to play", "Field Manual", "Aliens", "Wardrobe"], "tabs go How to play, Field Manual, Aliens, Wardrobe (%s)" % [tabs])
	var fm := _labels(hud.codex_menu)
	check(fm.contains("Hot Food") and fm.contains("1 / %d twists" % TwistManager.all_twist_ids().size()) and fm.contains("???"), "Field Manual shows hot food and hides unmet twists")
	await _shot("field_manual")
	hud.codex_menu.close()
	await _frames(2)
	check(GameState.field_manual_new.is_empty(), "viewing the Field Manual clears its badge")

	# --- Saved ---
	var d := GameState.to_dict()
	check(d["field_manual"].has("hot_food") and d["intros_seen"].has("moon"), "Field Manual and intro state are saved")
