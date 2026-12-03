extends Node
## Headless test for milestone 10 (Planet Two): per-planet saves, the
## Moon → Frostbite Station switch, ice floors, snow mats, Plow-bot, drops,
## new customers, the Blizzard rush, Codex rewards, offline earnings across
## planets, and the Launch / Galaxy buttons.
## Run: godot --headless --path . res://tests/planet_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")
const ICE := preload("res://scenes/planets/ice.tscn")

var failures: Array[String] = []
var shots_dir := ""
var scene: Node3D
var hud: HUD
var captain: Captain


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	_skip_first_launch()
	await _run()
	if failures.is_empty():
		print("PLANET TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("PLANET TEST FAILED")
		get_tree().quit(1)


func _skip_first_launch() -> void:
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true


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


func _load(packed: PackedScene) -> void:
	if scene:
		scene.queue_free()
		await _frames(2)
	scene = packed.instantiate()
	add_child(scene)
	hud = scene.get_node("HUD")
	captain = scene.get_node("Captain")
	await _frames(5)


func _run() -> void:
	# --- Old single-planet saves migrate into the Moon slot ---
	GameState.from_dict({"planet_id": "moon", "credits": 777, "unlocked": ["grill", "counter", "soda"],
		"station_tiers": {"grill": 2}, "planet_complete": false, "avg_income_per_min": 12.0})
	check(GameState.current_planet == "moon" and GameState.is_unlocked("soda") and GameState.station_level("grill") == 10
		and GameState.credits == 777 and is_equal_approx(GameState.avg_income_per_min, 12.0), "version 1 save migrates into planets.moon")
	GameState.reset()
	_skip_first_launch()

	# --- Moon: rocket fueled → Launch button ---
	await _load(MOON)
	check(not hud.get_node("%LaunchButton").visible, "no Launch button before the rocket is fueled")
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(e)
	await _frames(3)
	var launch: Button = hud.get_node("%LaunchButton")
	check(launch.visible and launch.text.contains("Frostbite"), "fueled rocket shows 'Launch to Frostbite Station!'")
	check(not hud.get_node("%GalaxyButton").visible, "Galaxy button hidden with only one planet visited")
	await _shot("moon_launch")
	GameState.avg_income_per_min = 100.0
	GameState.add_credits(50000 - GameState.credits)

	# --- Switch planets: separate progress, shared wallet ---
	GameState.switch_planet("ice")
	check(GameState.current_planet == "ice" and BalanceDB.current_planet_id == "ice", "switched to Frostbite Station")
	check(GameState.is_unlocked("ramen") and not GameState.is_unlocked("soda") and not GameState.planet_complete, "ice starts fresh (own unlocks)")
	check(GameState.credits == 50000, "credits are shared between planets")
	check(bool(GameState.planets["moon"]["complete"]) and GameState.has_visited("moon"), "Moon progress is kept")
	check(TwistManager.is_active("ice_floor") and TwistManager.is_active("hot_food") and TwistManager.is_new_twist("ice_floor"), "ice floor (new) + hot food (returning) active")
	check(is_equal_approx(TwistManager.hot_food().warmth_time(), 20.0), "hot food cools faster here (20 s)")
	check(is_equal_approx(Economy.served_value([{"product": "snow_ramen", "warm": false, "hot": true}]), 10.0), "cold food pays 50% on Frostbite")
	var d := GameState.to_dict()
	check(d["planets"].has("moon") and d["planets"].has("ice") and d["current_planet"] == "ice", "save holds both planets")

	# --- Ice scene: intro card with new + returning twist, then practice ---
	await _load(ICE)
	check(hud.recap_menu.is_open(), "first visit shows the intro card")
	var intro := ""
	for l in hud.recap_menu.find_children("*", "Label", true, false):
		intro += (l as Label).text + "\n"
	check(intro.contains("Frostbite Station") and intro.contains("Ice Floors") and intro.contains("RETURNING"), "intro shows Ice Floors (new) and Hot Food (returning)")
	await _shot("ice_intro")
	hud.recap_menu.close()
	await _frames(3)
	check(hud.tutorial_panel.visible and hud.get_node("%TutorialLabel").text.contains("Ramen Pot"), "practice slide hint points to the Ramen Pot")
	await _shot("ice_practice")
	var ramen: Station = scene.get_node("Stations/RamenPot")
	captain.global_position = ramen.zone.global_position + Vector3(1, 0, 0)
	await _frames(5)
	check(await _wait(func() -> bool: return GameState.hints_seen.has("practice_ice"), 3.0), "reaching the Ramen Pot finishes the practice")

	# --- Ice movement ---
	var ice: IceFloor = scene.get_node("Floor/Tiles")
	check(ice.ice_cell_count() == 32, "40% of the floor is ice (32 of 80 tiles)")
	var icy_pos := ice.cell_center(Vector2i(6, 4))
	var snow_pos := ice.cell_center(Vector2i(6, 6))
	check(ice.is_icy(icy_pos) and not ice.is_icy(snow_pos), "ice and snow tiles are told apart")
	var slide := await _measure_slide(icy_pos + Vector3(-1.2, 0, 0))
	var stop := await _measure_slide(snow_pos + Vector3(-1.2, 0, 0))
	check(slide > 0.9 and slide < 2.4, "on ice the captain slides about 1.5 m after letting go (%.2f m)" % slide)
	check(stop < 0.6, "on snow the captain stops quickly (%.2f m)" % stop)
	check(GameState.field_manual.has("ice_floor"), "first steps on ice earn the Ice Floors Field Manual card")

	# --- Drops on ice ---
	var ice_cfg: Dictionary = TwistManager.modules["ice_floor"].cfg
	ice_cfg["drop_chance_per_second"] = 1000.0
	captain.carry.capacity = 10
	for i in 7:
		captain.carry.push(FoodItem.spawn("frost_pop", scene))
	captain.global_position = icy_pos
	await _seconds(0.3)
	check(captain.carry.count() < 7, "carrying more than 6 on ice drops the top item")
	check(get_tree().get_nodes_in_group("shards").size() > 0, "a dropped item shatters into shards")
	check(GameState.hints_seen.has("ice_drop"), "first drop shows the Snow Mat hint")
	ice_cfg["drop_chance_per_second"] = 0.05
	while not captain.carry.is_empty():
		captain.carry.take().release()

	# --- Snow mat and Plow-bot ---
	var counter_front := ice.cell_center(Vector2i(4, 4))
	check(ice.is_icy(counter_front), "the counter front starts icy")
	GameState.unlock_entry({"id": "snow_mat_1", "cost": 2000})
	await _frames(2)
	check(not ice.is_icy(counter_front), "Snow Mat 1 turns the counter front back to normal floor")
	var lane_cell := ice.cell_center(Vector2i(2, 3))
	check(ice.is_icy(lane_cell), "the main lane is icy before the Plow-bot")
	GameState.unlock_entry({"id": "plow_bot", "cost": 7500})
	await _frames(5)
	check(not ice.is_icy(lane_cell), "hiring the Plow-bot grits its lane")
	check(await _wait(func() -> bool: return get_tree().get_nodes_in_group("shards").is_empty(), 25.0), "the Plow-bot sweeps up shards")

	# --- Customers ---
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	var shiv := BalanceDB.get_species("shiverling")
	for i in 5:
		var o := spawner._build_order(shiv)
		check(o.size() == 1 and BalanceDB.get_product(o[0]).get("hot", false), "Shiverlings only order hot food (%s)" % str(o))
		if failures.size() > 0:
			break
	check(Economy.customer_payment(shiv, [{"product": "snow_ramen", "warm": true, "hot": true}], 0.0) == 38, "warm order: Shiverling tips 50% (20 × 1.25 × 1.5)")
	check(Economy.customer_payment(shiv, [{"product": "snow_ramen", "warm": false, "hot": true}], 0.0) == 10, "cold order: no tip, half price")
	GameState.unlock_entry({"id": "cocoa", "cost": 4500})
	GameState.unlock_entry({"id": "taco", "cost": 9000})
	var yeti_order := spawner._build_order(BalanceDB.get_species("yeti_chef"))
	check(yeti_order.size() == 3 and (yeti_order.has("snow_ramen") and yeti_order.has("lava_cocoa") or yeti_order.has("blizzard_bowl")), "Yeti Chef orders 3 items including a combo (%s)" % str(yeti_order))
	var counter: Counter = scene.get_node("Counter")
	for c in counter.queue + counter.waiting:
		counter._remove(c)
		c.leave(true)
	await _frames(2)
	var before := counter.queue.size() + counter.waiting.size()
	var pick := {"species": "penguinoid", "order": spawner._build_order(BalanceDB.get_species("penguinoid"))}
	var group: Array[Customer] = []
	for i in 3:
		var c: Customer = Pools.acquire(CustomerSpawner.CUSTOMER_SCENE, spawner)
		c.start("penguinoid", pick["order"], Vector3(0, 0, 12), Vector3(0, 0, 8.2), Vector3(0, 0, 13))
		group.append(c)
	for c in group:
		c.group = group
		counter.admit(c)
	check(counter.queue.size() + counter.waiting.size() == before + 3, "Penguinoids arrive as a group of 3")
	counter._on_gave_up(group[0])
	check(not counter.queue.has(group[1]) and not counter.queue.has(group[2]) and not counter.waiting.has(group[1]), "if one Penguinoid gives up, the whole group leaves")

	# --- Blizzard rush ---
	var rush: RushManager = scene.get_node("RushManager")
	var calm := spawner.current_interval()
	rush._cfg["duration"] = 1.5
	EventBus.debug_rush_requested.emit()
	await _frames(2)
	check(rush.active and Economy.rush_active and hud.get_node("%RushPill").visible, "Blizzard starts (banner and timer shown)")
	check(spawner.current_interval() < calm * 0.5, "customers arrive much faster during the Blizzard")
	check(Economy.customer_payment({"tip": [0.1, 0.1]}, [{"product": "frost_pop"}], 0.0) == 14, "tips are doubled during the Blizzard (12 × 1.2)")
	await _shot("blizzard")
	await _seconds(2.0)
	check(not rush.active and not Economy.rush_active, "Blizzard ends after its duration")

	# --- Codex rewards ---
	var unlocked_names: Array[String] = []
	EventBus.cosmetic_unlocked.connect(func(_id: String, n: String) -> void: unlocked_names.append(n))
	for sp in ["blorp", "shiverling", "penguinoid", "yeti_chef"]:
		GameState.mark_served(sp)
	check(GameState.cosmetics.has("parka_captain") and GameState.cosmetics.has("frosty_robot_skin") and unlocked_names.size() == 2,
		"completing the Frostbite cards unlocks the Parka Captain and frosty robot skin")

	# --- Offline earnings: current planet + previous planets at 50% ---
	GameState.avg_income_per_min = 200.0
	var expected := floori(200.0 * 0.3 * 180.0 + 100.0 * 0.3 * 120.0 * 0.5)
	check(Economy.offline_earnings(3 * 3600) == expected, "3h away: Frostbite in full (4h cap) + Moon at 50%% (2h cap) = %d (%d)" % [expected, Economy.offline_earnings(3 * 3600)])

	# --- Galaxy Map ---
	hud._update_travel_buttons()
	check(hud.get_node("%GalaxyButton").visible and not hud.get_node("%LaunchButton").visible, "Galaxy button appears with two planets visited")
	hud.open_menu(hud.galaxy_menu)
	await _frames(3)
	check(hud.galaxy_menu.find_child("Travel_moon", true, false) != null, "Galaxy Map offers a flight back to the Moon")
	var g := ""
	for l in hud.galaxy_menu.find_children("*", "Label", true, false):
		g += (l as Label).text + "\n"
	check(g.contains("You are here") and g.contains("Fuel the rocket to fly here"), "Galaxy Map marks the current planet and locks unvisited ones")
	await _shot("galaxy_map")
	hud.galaxy_menu.close()
	await _frames(2)


func _wait(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


## Run right at full speed for 0.8 s, let go, and measure how far the
## captain keeps moving.
func _measure_slide(start: Vector3) -> float:
	captain.global_position = start
	captain.velocity = Vector3.ZERO
	var t := 0.0
	while t < 0.8:
		EventBus.joystick_input.emit(Vector2(1, 0))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	EventBus.joystick_input.emit(Vector2.ZERO)
	await get_tree().physics_frame
	var released_at := captain.global_position
	t = 0.0
	while t < 2.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	var moved := captain.global_position - released_at
	moved.y = 0
	return moved.length()
