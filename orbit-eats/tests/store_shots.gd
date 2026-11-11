extends Node
## Captures portrait store screenshots (not part of the test suite):
##   godot --path . --resolution 1080x1920 res://tests/store_shots.tscn -- --shots=<dir>
## Each planet is set up mid-game (most unlocks bought, robots working,
## customers queuing) and captured with the debug button hidden.

const PLANETS := {
	"moon": "res://scenes/planets/moon.tscn",
	"ice": "res://scenes/planets/ice.tscn",
	"gas": "res://scenes/planets/gas.tscn",
	"lava": "res://scenes/planets/lava.tscn",
}
const SHOW_ITEMS := {"moon": "space_burger", "ice": "snow_ramen", "gas": "puff_pizza", "lava": "ember_steak"}

var shots_dir := ""
var scene: Node3D
var vp: SubViewport


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	if shots_dir.is_empty():
		print("pass -- --shots=<dir>")
		get_tree().quit(1)
		return
	# Render offscreen at the game's full portrait size (the window is
	# clamped to the monitor).
	vp = SubViewport.new()
	vp.size = Vector2i(1080, 1920)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	await _planet("moon", "01_moon", Callable())
	await _planet("ice", "02_frostbite_blizzard", func() -> void: EventBus.debug_rush_requested.emit())
	await _planet("gas", "03_nimbus_jump", _jump)
	await _planet("lava", "04_magma_eruption", func() -> void: EventBus.debug_rush_requested.emit())
	await _wardrobe("05_wardrobe")
	print("STORE SHOTS DONE")
	get_tree().quit(0)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _setup_state(planet: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	for p in ["moon", "ice", "gas", "lava"]:
		GameState.intros_seen[p] = true
		GameState.hints_seen["practice_" + p] = true
	GameState.hints_seen["heat_warning"] = true
	GameState.hints_seen["shop_opened"] = true
	for p in ["ice", "gas", "lava"]:
		GameState.switch_planet(p)
		if p == planet:
			break
	if planet == "moon":
		GameState.switch_planet("moon")
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	for i in order.size() - 3:  # leave the last few for the goal bar
		GameState.unlock_entry(order[i])
	for stat in GameState.captain_levels:
		GameState.captain_levels[stat] = 3
	GameState.credits = 48250
	# No "new card" toasts, badges or weekly pill in the shots.
	for id in TwistManager.all_twist_ids():
		GameState.field_manual[id] = true
	for p in ["moon", "ice", "gas", "lava"]:
		for sp: Dictionary in BalanceDB.planet_config(p).get("customers", []):
			GameState.codex_seen[sp["id"]] = true
	GameState.codex_new = {}
	GameState.field_manual_new = {}
	GameState.weekly = {"week": WeeklyEvents.week_index(), "progress": 0, "claimed": true}


func _load(planet: String) -> void:
	if scene:
		scene.queue_free()
		await get_tree().process_frame
	get_tree().paused = false
	scene = (load(PLANETS[planet]) as PackedScene).instantiate()
	vp.add_child(scene)
	await get_tree().process_frame
	var hud: HUD = scene.get_node("HUD")
	hud.debug_button.visible = false
	hud.debug_panel.visible = false


func _planet(planet: String, shot: String, extra: Callable) -> void:
	_setup_state(planet)
	await _load(planet)
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	for i in 5:
		spawner.spawn_customer()
		await _seconds(0.4)
	await _seconds(6.0)
	var captain: Captain = scene.get_node("Captain")
	for i in 4:
		captain.carry.push(FoodItem.spawn(SHOW_ITEMS[planet], scene))
	if extra.is_valid():
		await extra.call()
	await _seconds(0.3 if planet == "gas" else 2.5)  # Nimbus: mid-jump
	await _capture(shot)


func _jump() -> void:
	var captain: Captain = scene.get_node("Captain")
	var pad: JumpPad = scene.get_node("JumpPads/LaneX_A")  # no bridge on this lane
	captain.global_position = pad.global_position + Vector3(-1.2, 0, 0)
	await get_tree().physics_frame
	pad.launch(captain)


func _wardrobe(shot: String) -> void:
	_setup_state("moon")
	for c: Dictionary in Cosmetics.defs():
		GameState.cosmetics[str(c["id"])] = true
	Cosmetics.equip("outfit", "fire_chef")
	Cosmetics.equip("hat", "volcano_crown")
	Cosmetics.equip("robot_skin", "galaxy_robot_skin")
	await _load("moon")
	var hud: HUD = scene.get_node("HUD")
	hud.open_menu(hud.codex_menu)
	hud.codex_menu.show_tab(CodexMenu.Tab.WARDROBE)
	await _seconds(1.5)
	await _capture(shot)


func _capture(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(shots_dir.path_join(shot + ".png"))
	print("captured %s (%dx%d)" % [shot, img.get_width(), img.get_height()])
