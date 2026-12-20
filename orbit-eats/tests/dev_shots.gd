extends Node
## Developer screenshots for checking visuals (not part of the test suite):
##   godot --path . --rendering-method gl_compatibility res://tests/dev_shots.tscn -- --shots=<dir> [--only=a,b] [--scale3d=0.67] [--raw]
## Saves 540×960 PNGs of each planet mid-game, menus and the crate reveal
## (and, with --only=launch, the rocket launch countdown).
## The view uses the project's anti-aliasing; --scale3d draws the 3D at a
## lower resolution like phones and the web build do (see Perf), and --raw
## keeps the full 1080×1920 image so jagged edges aren't hidden by the
## downscale.

const PLANETS := {
	"moon": "res://scenes/planets/moon.tscn",
	"ice": "res://scenes/planets/ice.tscn",
	"gas": "res://scenes/planets/gas.tscn",
	"lava": "res://scenes/planets/lava.tscn",
}

var shots_dir := ""
var only: Array = []
var raw := false
var scale_3d := 1.0
var scene: Node3D
var vp: SubViewport


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg == "--raw":
			raw = true
		elif arg.begins_with("--scale3d="):
			scale_3d = float(arg.trim_prefix("--scale3d="))
	vp = SubViewport.new()
	vp.size = Vector2i(1080, 1920)
	var root := get_viewport()
	vp.msaa_3d = root.msaa_3d
	vp.screen_space_aa = root.screen_space_aa
	vp.use_taa = root.use_taa
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale_3d
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	if _want("moon"):
		await _planet("moon", "moon")
	if _want("closeup"):
		await _closeup("closeup")
	if _want("ice"):
		await _planet("ice", "ice")
	if _want("gas"):
		await _planet("gas", "gas")
	if _want("lava"):
		await _planet("lava", "lava")
	for p in PLANETS:
		if only.has("arrive_" + p):
			await _arrive(p)
	for o: String in only:
		if o.begins_with("manual_"):
			await _manual(o.trim_prefix("manual_"))
	for p: String in _extra_planets():
		if only.has(p):
			await _planet(p, p)
		if only.has(p + "_wide"):
			await _planet(p, p + "_wide", true)
	for o: String in only:
		if o.begins_with("stalls_"):
			await _stalls(o.trim_prefix("stalls_"))
	for m: Dictionary in WeekendEvent.maps():
		var ep := str(m["planet"])
		if only.has(ep):
			await _event(m, ep)
		if only.has(ep + "_wide"):
			await _event(m, ep + "_wide", true)
	if _want("menus"):
		await _menus()
	if _want("crate"):
		await _crate()
	if _want("boot"):
		await _boot()
	if only.has("launch"):  # only on request: it ends by leaving the planet
		await _launch()
	print("DEV SHOTS DONE")
	get_tree().quit(0)


func _want(n: String) -> bool:
	return only.is_empty() or only.has(n)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _setup_state(planet: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	for p in PLANETS:
		GameState.intros_seen[p] = true
		GameState.hints_seen["practice_" + p] = true
	GameState.hints_seen["heat_warning"] = true
	GameState.hints_seen["shop_opened"] = true
	for e: Dictionary in BalanceDB.get_global("planets", []):
		var p := str(e["id"])
		if p == "moon":
			continue
		GameState.intros_seen[p] = true
		GameState.hints_seen["practice_" + p] = true
		GameState.switch_planet(p)
		if p == planet:
			break
	if planet == "moon":
		GameState.switch_planet("moon")
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	for i in order.size() - 3:
		GameState.unlock_entry(order[i])
	GameState.credits = 48250
	for id in TwistManager.all_twist_ids():
		GameState.field_manual[id] = true
	for p in PLANETS:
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
	scene = (load(PLANETS.get(planet, "res://scenes/planets/%s.tscn" % planet)) as PackedScene).instantiate()
	vp.add_child(scene)
	await get_tree().process_frame
	var hud: HUD = scene.get_node("HUD")
	hud.debug_button.visible = false
	hud.debug_panel.visible = false


func _planet(planet: String, shot: String, wide: bool = false) -> void:
	_setup_state(planet)
	await _load(planet)
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	for i in 6:
		spawner.spawn_customer()
		await _seconds(0.4)
	await _seconds(7.0)
	if wide:
		var cam := vp.get_camera_3d()
		var rig := cam.get_parent()
		rig.set_process(false)
		rig.set_physics_process(false)
		cam.global_position = Vector3(0, 30, 20)
		cam.look_at(Vector3(0, 0, -1))
		await _seconds(0.3)
	await _capture(shot)


## Frames of customers arriving (--only=arrive_<planet>): arrive_<planet>_<n>.png.
func _arrive(planet: String) -> void:
	_setup_state(planet)
	await _load(planet)
	await _seconds(2.0)
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	spawner.set_process(false)
	spawner.spawn_customer()
	for n in 10:
		await _seconds(0.35)
		await _capture("arrive_%s_%d" % [planet, n])


## Close-ups of a planet's stations (--only=stalls_<planet>): stall_<planet>_<n>.png.
func _stalls(planet: String) -> void:
	_setup_state(planet)
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	for e: Dictionary in order:
		GameState.unlock_entry(e)
	await _load(planet)
	await _seconds(4.0)
	var cam := vp.get_camera_3d()
	var rig := cam.get_parent()
	rig.set_process(false)
	rig.set_physics_process(false)
	var n := 0
	for s in scene.get_tree().get_nodes_in_group("stations"):
		var st := s as Node3D
		if st == null or not scene.is_ancestor_of(st):
			continue
		var front := -st.global_transform.basis.z
		cam.global_position = st.global_position + front * 3.0 + Vector3(0, 2.3, 0) + st.global_transform.basis.x * 0.8
		cam.look_at(st.global_position + Vector3(0, 0.9, 0))
		await _seconds(0.4)
		await _capture("stall_%s_%d" % [planet, n])
		n += 1


## A weekend event diner (--only=carnival / drivein / nightmarket, or <id>_wide).
func _event(m: Dictionary, shot: String, wide: bool = false) -> void:
	_setup_state("moon")
	WeekendEvent.debug_open = true
	WeekendEvent.debug_map = str(m["id"])
	var planet := str(m["planet"])
	GameState.intros_seen[planet] = true
	GameState.enter_event(planet, WeekendEvent._state())
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	for i in order.size() - 2:
		GameState.unlock_entry(order[i])
	GameState.credits = 2400
	await _load(planet)
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	for i in 5:
		spawner.spawn_customer()
		await _seconds(0.4)
	await _seconds(7.0)
	if wide:
		var cam := vp.get_camera_3d()
		var rig := cam.get_parent()
		rig.set_process(false)
		rig.set_physics_process(false)
		cam.global_position = Vector3(0, 30, 20)
		cam.look_at(Vector3(0, 0, -1))
		await _seconds(0.3)
	await _capture(shot)
	GameState.leave_event()
	WeekendEvent.debug_map = ""


## Camera pulled in on the captain and the queue, to judge models.
func _closeup(shot: String) -> void:
	_setup_state("moon")
	await _load("moon")
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	for i in 6:
		spawner.spawn_customer()
		await _seconds(0.3)
	await _seconds(5.0)
	var cam := vp.get_camera_3d()
	var captain: Node3D = scene.get_node("Captain")
	var counter: Node3D = scene.get_node("Counter")
	var rig := cam.get_parent()
	rig.set_process(false)
	rig.set_physics_process(false)
	var focus := captain.global_position.lerp(counter.global_position, 0.5)
	cam.global_position = focus + Vector3(0, 3.2, 4.2)
	cam.look_at(focus + Vector3(0, 0.6, 0))
	await _seconds(0.5)
	await _capture(shot)
	# The rocket too.
	var rocket := scene.find_child("RocketPad", true, false) as Node3D
	if rocket:
		cam.global_position = rocket.global_position + Vector3(0, 3.5, 6.5)
		cam.look_at(rocket.global_position + Vector3(0, 1.5, 0))
		await _seconds(0.3)
		await _capture(shot + "_rocket")


## The Field Manual on a planet (--only=manual_<planet>): top and scrolled down.
func _manual(planet: String) -> void:
	_setup_state(planet)
	await _load(planet)
	var hud: HUD = scene.get_node("HUD")
	await _seconds(1.0)
	(hud.get_node("%Help") as Button).pressed.emit()
	await _seconds(1.2)
	await _capture("manual_%s_0" % planet)
	var scroll := hud.codex_menu.find_child("*Scroll*", true, false) as ScrollContainer
	if scroll == null:
		for n in hud.codex_menu.find_children("*", "ScrollContainer", true, false):
			scroll = n
	for k in 6:
		if scroll:
			scroll.scroll_vertical += 700
		await _seconds(0.6)
		await _capture("manual_%s_%d" % [planet, k + 1])


func _menus() -> void:
	_setup_state("moon")
	GameState.star_tokens = 23
	await _load("moon")
	var hud: HUD = scene.get_node("HUD")
	await _seconds(1.0)
	hud.open_menu(hud.upgrades_menu)
	await _seconds(1.0)
	await _capture("buy_card")
	hud.upgrades_menu.close()
	await _seconds(0.3)
	(hud.get_node("%Help") as Button).pressed.emit()
	await _seconds(1.0)
	await _capture("menu_help")
	hud.open_menu(hud.upgrades_menu)
	await _seconds(1.0)
	await _capture("menu_upgrades")
	hud.open_menu(hud.boost_menu)
	await _seconds(1.0)
	await _capture("menu_boost")
	hud.open_menu(hud.quests_menu)
	await _seconds(1.0)
	await _capture("menu_quests")
	hud.quests_menu.close()
	await _seconds(0.5)
	Economy.streak = 11
	EventBus.streak_changed.emit(11, false)
	await _seconds(0.5)
	await _capture("hud")


func _crate() -> void:
	_setup_state("moon")
	await _load("moon")
	var hud: HUD = scene.get_node("HUD")
	hud.open_menu(hud.quests_menu)
	await _seconds(0.5)
	CrateReveal.play(hud, "a Star Token", {"type": "star_token", "amount": 1})
	await _seconds(0.45)
	await _capture("crate_1_drop")
	await _seconds(0.75)
	await _capture("crate_2_shake")
	await _seconds(0.75)
	await _capture("crate_3_burst")
	await _seconds(1.4)
	await _capture("crate_4_reward")


## The rocket launch: boarding, the 3-2-1 countdown and lift-off, a frame
## every half second (launch_00 … launch_11).
func _launch() -> void:
	_setup_state("moon")
	await _load("moon")
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(e)
	await _seconds(1.0)
	EventBus.launch_requested.emit()
	for i in 12:
		await _seconds(0.5)
		await _capture("launch_%02d" % i)


func _boot() -> void:
	if scene:
		scene.queue_free()
		scene = null
	var boot: Node = (load("res://scenes/boot/boot.tscn") as PackedScene).instantiate()
	vp.add_child(boot)
	await _seconds(1.2)
	await _capture("boot_1")
	await _seconds(1.5)
	await _capture("boot_2")


func _capture(shot: String) -> void:
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if not raw:
		img.resize(540, 960, Image.INTERPOLATE_LANCZOS)
	img.save_png(shots_dir.path_join(shot + ".png"))
	print("captured ", shot)


## Planets 5+ (not in PLANETS): shot with --only=<id> or --only=<id>_wide.
func _extra_planets() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in BalanceDB.get_global("planets", []):
		if not PLANETS.has(str(e["id"])):
			out.append(str(e["id"]))
	return out
