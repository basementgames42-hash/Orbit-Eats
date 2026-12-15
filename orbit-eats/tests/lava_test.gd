extends Node
## Headless test for Planet Four (Magma Market): heat-cycle magma lanes and
## their wave, the first-warning slow-mo, bouncing off hot tiles, Heat Shield
## Boots, Cooling Pipes, robots waiting for tiles to cool, the heat-proof
## Golem-bot, ice patches and Snow Mats, Rockjaws needing a seat, Flareflies,
## the Volcano Lord, the Eruption (faster tiles, meteors, faster music) and
## the Galactic HQ beacon.
## Run: godot --headless --path . res://tests/lava_test.tscn [-- --shots=<dir>]

const LAVA := preload("res://scenes/planets/lava.tscn")

var failures: Array[String] = []
var shots_dir := ""
var scene: Node3D
var hud: HUD
var captain: Captain
var heat: HeatFloor


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	await _run()
	Engine.time_scale = 1.0
	if failures.is_empty():
		print("LAVA TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("LAVA TEST FAILED")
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


func _wait(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


func _shot(name: String) -> void:
	if shots_dir.is_empty():
		return
	await _frames(15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _hold(dir: Vector2, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		EventBus.joystick_input.emit(dir)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	EventBus.joystick_input.emit(Vector2.ZERO)


func _place(pos: Vector3) -> void:
	captain.global_position = pos
	captain.velocity = Vector3.ZERO
	await get_tree().physics_frame


## Freeze the heat cycle at time t (seconds into lane_1's cycle).
func _freeze_heat(t: float) -> void:
	heat.set_process(false)
	heat._t = t


## Freeze the heat cycle so `cell` is `t` seconds into its own cycle.
func _freeze_cell(cell: Vector2i, t: float) -> void:
	var lane: Dictionary = heat.lanes[heat._cell_lane[cell]]
	_freeze_heat(t - float(lane["phase"]) + float(heat._cell_index[cell]) * float(heat._cfg.get("wave_step", 0.35)))


func _run() -> void:
	for p in ["ice", "gas", "lava"]:
		GameState.switch_planet(p)
	check(GameState.current_planet == "lava" and GameState.is_unlocked("lava_grill"), "switched to Magma Market (Lava Grill free)")
	check(TwistManager.is_new_twist("heat_tiles") and TwistManager.is_active("ice_floor") and not TwistManager.is_active("hot_food"), "heat tiles (new) + ice patches (returning)")

	scene = LAVA.instantiate()
	add_child(scene)
	hud = scene.get_node("HUD")
	captain = scene.get_node("Captain")
	heat = scene.get_node("Floor/Heat")
	await _frames(5)

	# --- Intro card ---
	check(hud.recap_menu.is_open(), "first visit shows the intro card")
	var intro := ""
	for l in hud.recap_menu.find_children("*", "Label", true, false):
		intro += (l as Label).text + "\n"
	check(intro.contains("Magma Market") and intro.contains("Heat Tiles") and intro.contains("Ice Patches") and intro.contains("RETURNING"), "intro shows Heat Tiles (new) and Ice Patches (returning)")
	await _shot("lava_intro")
	hud.recap_menu.close()
	await _frames(3)

	# --- Magma lanes ---
	var count := heat.magma_cell_count()
	check(count >= 20 and count <= 26, "about 30%% of the floor is magma (%d of 80 tiles)" % count)
	check(heat.lanes.size() == 4, "four magma lanes")
	var c0 := Vector2i(2, 0)
	_freeze_heat(1.0)
	check(heat.heat_of(c0) == HeatFloor.Heat.COOL, "tiles start cool")
	heat._t = 6.5
	check(heat.heat_of(c0) == HeatFloor.Heat.WARMING, "then warm up (pulsing warning)")
	heat._t = 9.0
	check(heat.heat_of(c0) == HeatFloor.Heat.HOT, "then turn hot")
	heat._t = 6.1
	check(heat.heat_of(Vector2i(2, 0)) == HeatFloor.Heat.WARMING and heat.heat_of(Vector2i(2, 3)) == HeatFloor.Heat.COOL, "the heat rolls along the lane in a wave")
	check(absf(heat.cycle_length() - 11.0) < 0.01, "a full cycle is 6 s cool + 2 s warming + 3 s hot")
	# First warning: slow-mo + hint.
	heat._t = 5.9
	heat.set_process(true)
	check(await _wait(func() -> bool: return GameState.hints_seen.has("heat_warning"), 2.0), "the first warming lane triggers the warning")
	check(Engine.time_scale < 1.0 and GameState.field_manual.has("heat_tiles"), "time slows briefly and the Heat Tiles card is earned")
	await _shot("lava_warning")
	await _seconds(1.0)
	check(is_equal_approx(Engine.time_scale, 1.0), "time goes back to normal speed")

	# --- Bouncing off hot tiles ---
	var nav: NavBaker = scene.get_node("Navigation")
	await _wait(func() -> bool: return nav.is_baked, 10.0)
	_freeze_cell(Vector2i(2, 5), 9.0)  # lane_1 hot around row 5
	var lane_cell := heat.cell_center(Vector2i(2, 5))
	check(heat.is_hot(lane_cell), "lane 1 is hot")
	for i in 2:
		captain.carry.push(FoodItem.spawn("ember_steak", scene))
	await _seconds(0.4)
	var bounced := [0]
	EventBus.captain_bounced.connect(func(_p: Vector3) -> void: bounced[0] += 1)
	await _place(lane_cell + Vector3(2.0, 0, 0))
	await _hold(Vector2(-1, 0), 0.7)
	await _wait(func() -> bool: return not captain.jumping, 1.0)
	check(bounced[0] >= 1, "stepping onto a hot tile bounces the captain back")
	check(not heat.is_hot(captain.global_position), "the captain lands off the hot tile")
	check(captain.carry.count() < 2, "a bounce drops an item")
	check(GameState.hints_seen.has("heat_bounce"), "the first bounce points to the Cooling Pipe pad")
	await _shot("lava_bounce")
	# Standing on a tile when it turns hot.
	_freeze_cell(Vector2i(2, 5), 1.0)
	await _place(lane_cell)
	await _frames(2)
	_freeze_cell(Vector2i(2, 5), 9.0)
	await _wait(func() -> bool: return not heat.is_hot(captain.global_position) and not captain.jumping, 1.5)
	check(not heat.is_hot(captain.global_position), "a tile heating up under the captain pushes them off")
	while not captain.carry.is_empty():
		captain.carry.take().release()

	# --- Heat Shield Boots ---
	GameState.unlock_entry({"id": "heat_shield_boots", "cost": 250000})
	_freeze_cell(Vector2i(2, 5), 8.5)
	bounced[0] = 0
	await _place(lane_cell + Vector3(1.6, 0, 0))
	var top_speed := 0.0
	var was_hot := false
	var t := 0.0
	while t < 2.2:
		EventBus.joystick_input.emit(Vector2(-1, 0))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var now_hot := heat.is_hot(captain.global_position)
		if now_hot and was_hot:
			top_speed = maxf(top_speed, Vector2(captain.velocity.x, captain.velocity.z).length())
		was_hot = now_hot
	EventBus.joystick_input.emit(Vector2.ZERO)
	check(bounced[0] == 0 and captain.global_position.x < lane_cell.x - 1.0, "with Heat Shield Boots the captain crosses a hot lane")
	check(top_speed > 0.1 and top_speed <= captain.move_speed * 0.5 + 0.05, "…at half speed on hot tiles (%.2f m/s)" % top_speed)
	GameState.unlocked.erase("heat_shield_boots")

	# --- Cooling Pipes ---
	GameState.unlock_entry({"id": "cooling_pipe_1", "cost": 120000})
	await _frames(2)
	check(not heat.is_hot(lane_cell) and heat.is_piped(0) and heat.get_node_or_null("CoolingPipe_lane_1") != null, "Cooling Pipe 1 cools lane 1 for good")
	_freeze_cell(Vector2i(7, 5), 9.0)
	check(heat.is_hot(heat.cell_center(Vector2i(7, 5))), "other lanes still heat up")

	# --- Robots wait for the heat; the Golem-bot doesn't ---
	var counter: Counter = scene.get_node("Counter")
	for c in counter.queue + counter.waiting:
		counter._remove(c)
		c.leave(true)
	GameState.unlock_entry({"id": "press", "cost": 10000})
	GameState.unlock_entry({"id": "waiter_bot", "cost": 51200})
	await _frames(3)
	var bay: ChargingBay = scene.get_node("ChargingBay")
	var waiter: WaiterBot = bay.robots.get("waiter_bot")
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	var cust: Customer = Pools.acquire(CustomerSpawner.CUSTOMER_SCENE, spawner)
	cust.start("emberkin", ["magma_juice"] as Array[String], Vector3(0, 0, 12), Vector3(0, 0, 8.2), Vector3(0, 0, 13))
	cust.patience_total = 999.0  # this check is about the robot, not patience
	cust.patience_left = 999.0
	counter.admit(cust)
	var juice_on_shelf := func() -> bool: return counter.stock.any(func(it: FoodItem) -> bool: return it.product_id == "magma_juice") or cust.order.is_empty()
	check(await _wait(func() -> bool: return waiter.waiting_for_heat, 25.0), "the Waiter-bot stops at a hot lane")
	await _seconds(2.0)
	check(not juice_on_shelf.call(), "…and waits while it stays hot")
	await _shot("lava_robot_wait")
	heat._t = 1.0
	heat.set_process(true)
	check(await _wait(juice_on_shelf, 30.0), "once it cools, the Waiter-bot delivers the Magma Juice")
	GameState.unlock_entry({"id": "golem_bot", "cost": 200000})
	await _frames(3)
	var golem: GolemBot = bay.robots.get("golem_bot")
	check(golem != null and golem.heat_immune and golem.carry.capacity >= 6 and is_equal_approx(golem.speed, 2.0), "Golem-bot: carries 6, moves 2 m/s, ignores heat")
	_freeze_cell(Vector2i(7, 5), 9.0)
	var hot_dir := heat.cell_center(Vector2i(7, 5)) - (heat.cell_center(Vector2i(7, 5)) + Vector3(1.2, 0, 0))
	check(heat.blocks(heat.cell_center(Vector2i(7, 5)) + Vector3(1.2, 0, 0), hot_dir), "robots see the hot lane ahead as blocked")
	heat.set_process(true)

	# --- Ice patches and Snow Mats ---
	var ice: IceFloor = scene.get_node("Floor/Tiles")
	check(ice.ice_cell_count() == 4, "four small ice patches")
	check(ice.is_icy(ice.cell_center(Vector2i(3, 4))), "the patch by the counter is icy")
	GameState.unlock_entry({"id": "snow_mats", "cost": 120000, "grants": ["snow_mat_1", "snow_mat_2"]})
	await _frames(2)
	check(not ice.is_icy(ice.cell_center(Vector2i(3, 4))) and not ice.is_icy(ice.cell_center(Vector2i(6, 4))) and ice.is_icy(ice.cell_center(Vector2i(1, 4))), "Snow Mats (2) cover two patches")

	# --- Customers ---
	GameState.unlock_entry({"id": "fire_oven", "cost": 0})
	var saw_rockjaw := false
	for i in 60:
		if spawner._pick_species_and_order().get("species", "") == "rockjaw":
			saw_rockjaw = true
	check(not saw_rockjaw, "Rockjaws don't come in while there's no free seat")
	GameState.unlock_entry({"id": "table_1", "cost": 0})
	await _frames(2)
	for i in 80:
		if spawner._pick_species_and_order().get("species", "") == "rockjaw":
			saw_rockjaw = true
	check(saw_rockjaw, "Rockjaws come in once a seat is free")
	var flare := BalanceDB.get_species("flarefly")
	Economy.streak = 0
	check(Economy.customer_payment(flare, [{"product": "ember_steak"}], 3.0) == 640, "a Flarefly served in under 6 s tips 100%")
	check(Economy.customer_payment(flare, [{"product": "ember_steak"}], 8.0) == 320, "a slower Flarefly doesn't tip")
	GameState.unlock_entry({"id": "combo", "cost": 0})
	var lord := spawner._build_order(BalanceDB.get_species("volcano_lord"))
	check(lord.size() == 3 and lord.has("eruption_feast"), "the Volcano Lord orders the Eruption Feast plus extras (%s)" % str(lord))

	# --- Eruption ---
	var rush: RushManager = scene.get_node("RushManager")
	rush._cfg["duration"] = 3.0
	var before_t := heat._t
	EventBus.debug_rush_requested.emit()
	await _frames(2)
	check(rush.active and rush.display_name() == "Eruption", "the Eruption starts")
	var t0 := heat._t
	await _seconds(1.0)
	var rate := (heat._t - t0) / 1.0
	check(rate > 1.15 and rate < 1.45, "tiles cycle about 30%% faster (×%.2f)" % rate)
	check(AudioManager._music.pitch_scale > 1.0, "the music speeds up a little")
	var meteors: MeteorShower = scene.get_node("MeteorShower")
	var credits_before := GameState.credits
	var spot := Vector3(-2.8, 0, 4.8)
	var mine := meteors.spawn_meteor(spot)
	await _seconds(1.0)
	await _place(spot)
	await _frames(3)
	check(GameState.credits >= credits_before + meteors.meteor_value() and (not is_instance_valid(mine) or not meteors.meteors.has(mine)), "grabbing a Credit meteor pays out")
	await _shot("lava_eruption")
	await _seconds(2.5)
	check(not Economy.rush_active, "the Eruption ends")

	# --- Galactic HQ beacon ---
	var beacon: HQBeacon = scene.get_node("Beacon")
	check(not beacon.lit, "the beacon starts dark")
	GameState.unlock_entry({"id": "hq_beacon", "cost": 1000000, "completes_planet": true})
	await _frames(3)
	check(beacon.lit and GameState.planet_complete, "the Galactic HQ beacon lights up and completes the planet")
	hud._update_travel_buttons()
	check(hud.get_node("%LaunchButton").visible and Rocket.next_planet() == "coral", "the lit beacon offers the trip on to Coral Cove")
	await _place(beacon.global_position + Vector3(2.5, 0, 3.0))
	await _seconds(1.5)
	await _shot("lava_beacon")

	# --- Codex rewards ---
	for sp in ["emberkin", "rockjaw", "flarefly", "volcano_lord"]:
		GameState.mark_served(sp)
	check(GameState.cosmetics.has("fire_chef") and GameState.cosmetics.has("molten_robot_skin"), "completing the Magma Market cards unlocks the Fire Chef outfit and molten robot skin")
