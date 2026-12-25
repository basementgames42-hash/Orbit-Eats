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
var scene: Node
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
		if o.begins_with("ui_"):
			await _menu_page(o.trim_prefix("ui_"))
		elif o.begins_with("stalls_"):
			await _stalls(o.trim_prefix("stalls_"))
		elif o.begins_with("tour_"):
			await _tour(o.trim_prefix("tour_"))
		elif o.begins_with("props_"):
			await _props(o.trim_prefix("props_"))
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
	for o: String in only:
		if o.begins_with("pad_"):
			await _pad(o.trim_prefix("pad_"))
			continue
		if o.begins_with("fuel_"):
			await _fuel(o.trim_prefix("fuel_"))
		elif o.begins_with("intro_"):
			# As if the rocket just landed there for the first time.
			var planet := o.trim_prefix("intro_")
			_setup_state(planet)
			GameState.intros_seen.erase(planet)
			Travel.arriving = true
			await _load(planet)
			while not (scene.get_node("HUD") as HUD).recap_menu.is_open():
				await _seconds(0.1)
			await _seconds(0.8)
			await _capture(o)
			get_tree().paused = false
		elif o.begins_with("travel_"):
			await _travel(o.trim_prefix("travel_"))
	for o: String in only:  # only on request: it ends by leaving the planet
		if o == "launch" or o.begins_with("launch_"):
			await _launch(o.trim_prefix("launch").trim_prefix("_"))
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
		cam.global_position = st.global_position + front * 3.6 + Vector3(0, 2.6, 0) + st.global_transform.basis.x * 0.8
		cam.look_at(st.global_position + Vector3(0, 1.4, 0))
		await _seconds(0.4)
		await _capture("stall_%s_%d" % [planet, n])
		n += 1


## Loads a planet or a weekend diner with everything unlocked.
func _load_full(planet: String) -> void:
	var event := {}
	for m: Dictionary in WeekendEvent.maps():
		if str(m["planet"]) == planet:
			event = m
	if event.is_empty():
		_setup_state(planet)
	else:
		_setup_state("moon")
		WeekendEvent.debug_open = true
		WeekendEvent.debug_map = str(event["id"])
		GameState.intros_seen[planet] = true
		GameState.enter_event(planet, WeekendEvent._state())
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not str(e["id"]).begins_with("fuel"):
			GameState.unlock_entry(e)
	await _load(planet)


## What the player sees walking round the room (--only=tour_<planet>): the
## real game camera with the captain in 6 spots, tour_<planet>_<n>.png.
func _tour(planet: String) -> void:
	await _load_full(planet)
	(scene.get_node("HUD") as CanvasLayer).visible = false
	var spawner: CustomerSpawner = scene.get_node("CustomerSpawner")
	for i in 5:
		spawner.spawn_customer()
		await _seconds(0.3)
	await _seconds(5.0)
	var captain: Node3D = scene.get_node("Captain")
	var n := 0
	for z in [-5.0, 5.5]:
		for x in [-6.0, 0.0, 6.0]:
			captain.global_position = Vector3(x, 0.1, z)
			await _seconds(1.4)
			await _capture("tour_%s_%d" % [planet, n])
			n += 1
	GameState.leave_event()


## A close-up of every prop on a planet (--only=props_<planet>): each named
## group of meshes under the scenery nodes, framed from the game's angle.
func _props(planet: String) -> void:
	await _load_full(planet)
	(scene.get_node("HUD") as CanvasLayer).visible = false
	await _seconds(3.0)
	var cam := vp.get_camera_3d()
	var rig := cam.get_parent()
	rig.set_process(false)
	rig.set_physics_process(false)
	var groups: Array[Node3D] = []
	for c in scene.get_children():
		if not (c is Node3D) or c is Light3D or c is CameraRig:
			continue
		if str(c.name) in ["Floor", "Outside", "SpaceBackdrop", "SkyBackdrop", "Stations", "Dining", "UnlockPads", "Navigation", "Captain", "CustomerSpawner"]:
			continue
		var kids := 0
		for g in c.get_children():
			if g is Node3D and not (g is MeshInstance3D) and not g.find_children("*", "MeshInstance3D", true, false).is_empty():
				groups.append(g)
				kids += 1
		if kids == 0 and not c.find_children("*", "MeshInstance3D", true, false).is_empty():
			groups.append(c)
	var n := 0
	for g in groups:
		var box := AABB()
		var first := true
		for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			if not m.is_visible_in_tree() or m.mesh == null:
				continue
			var b := m.global_transform * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if first or box.size.length() > 26.0 or box.size.length() < 0.2:
			continue
		var c := box.get_center()
		var d := maxf(box.size.length() * 1.15, 1.6)
		cam.global_position = c + Vector3(0.25, 0.62, 0.8).normalized() * d
		cam.look_at(c)
		await _seconds(0.12)
		await _capture("prop_%s_%02d_%s" % [planet, n, str(g.name).validate_filename().replace("@", "").left(18)])
		n += 1
	GameState.leave_event()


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


## Menu pages, scrolled top to bottom (--only=ui_shop, ui_help, ui_twists,
## ui_aliens, ui_wardrobe, ui_gear, ui_boost, ui_quests, ui_upgrades, ui_hud;
## ui_<page>_late for a player far into the game).
func _menu_page(id: String) -> void:
	var late := id.ends_with("_late")
	var page := id.trim_suffix("_late")
	_setup_state("moon")
	GameState.gems = 140
	GameState.star_tokens = 23
	if late:
		for p: Dictionary in BalanceDB.get_global("planets", []):
			if not GameState.planets_reached.has(p["id"]):
				GameState.planets_reached.append(p["id"])
		for t in TwistManager.all_twist_ids():
			GameState.field_manual[t] = true
		for c: String in ["parka_captain", "golden_tray", "cloud_halo", "frosty_robot_skin"]:
			GameState.cosmetics[c] = true
		for sp: Dictionary in BalanceDB.get_planet_value("customers", []):
			GameState.codex_seen[sp["id"]] = true
	if scene == null or not is_instance_valid(scene):
		await _load("moon")
	var hud: HUD = scene.get_node("HUD")
	await _seconds(0.6)
	if page == "star":
		hud.title_screen.visible = false
		hud.hint_bubble.visible = false
		GameState.tutorial_done = true
		while not AdsManager.is_rewarded_ready():
			await _seconds(0.2)
		hud.maybe_offer_star()
		await _seconds(0.6)
		await _capture(id)
		hud._close_star_offer()
		hud._maybe_ask_notifications(true)
		await _seconds(0.4)
		await _capture("ask")
		hud.notif_ask.queue_free()
		hud.notif_ask = null
		return
	if page == "hud":
		await _seconds(1.5)
		await _capture(id)
		return
	var tabs := {"help": CodexMenu.Tab.BASICS, "twists": CodexMenu.Tab.FIELD_MANUAL, "aliens": CodexMenu.Tab.ALIENS, "wardrobe": CodexMenu.Tab.WARDROBE}
	var menu: MenuPanel = hud.codex_menu if tabs.has(page) else hud.get(page + "_menu")
	hud.open_menu(menu)
	if tabs.has(page):
		hud.codex_menu.show_tab(tabs[page])
	await _seconds(0.8)
	var scroll := menu.content.get_parent() as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	for i in 5:
		await _capture("ui_%s_%d" % [id, i])
		if scroll.scroll_vertical >= int(bar.max_value - bar.page) - 2:
			break
		scroll.scroll_vertical += int(bar.page * 0.92)
		await _seconds(0.5)
	menu.close()
	await _seconds(0.3)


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


## The rocket launch (or Magma Market's beam): boarding, the countdown and
## lift-off, a frame every half second (launch_moon_00 …).
func _launch(planet: String) -> void:
	if planet.is_empty():
		planet = "moon"
	_setup_state(planet)
	await _load(planet)
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(e)
	await _seconds(2.5)
	EventBus.launch_requested.emit()
	await _seconds(0.7)
	await _capture("launch_%s_00" % planet)
	await _seconds(4.2 if planet != "lava" else 0.1)
	for i in range(1, 25):  # until it leaves
		await _seconds(0.12)
		if get_tree().current_scene != self or not is_instance_valid(scene):
			break
		await _capture("launch_%s_%02d" % [planet, i])


## The price circle that finishes a map, with its card (--only=pad_<planet>).
func _pad(planet: String) -> void:
	await _load_full(planet)
	(scene.get_node("HUD") as HUD).title_screen.visible = false
	for p in scene.get_node("UnlockPads").get_children():
		if str(p.unlock_id) in ["fuel_1", "grand_prize", "hq_beacon"]:
			(get_tree().get_first_node_in_group("captain") as Node3D).global_position = p.global_position + Vector3(0.2, 0, 1.9 if planet == "gas" else 0.0)
			p.setup(1250000, "Rocket Fuel 1/3" if str(p.unlock_id) == "fuel_1" else "Grand Prize")
			p.show_pad()
	await _seconds(2.0)
	await _capture("pad_" + planet)


## Filling the rocket's tanks one after the other, then the celebration.
func _fuel(planet: String) -> void:
	_setup_state(planet)
	await _load(planet)
	var fuel: Array[Dictionary] = []
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if str(e["id"]).begins_with("fuel_"):
			fuel.append(e)
		else:
			GameState.unlock_entry(e)
	var pad := scene.find_child("Pad_fuel_1", true, false) as UnlockPad
	(get_tree().get_first_node_in_group("captain") as Node3D).global_position = pad.global_position
	await _seconds(1.2)
	await _capture("fuel_%s_0" % planet)
	for i in fuel.size():
		var tank := scene.find_child("Pad_" + str(fuel[i]["id"]), true, false) as UnlockPad
		tank.setup(1000, "Rocket Fuel")
		GameState.pad_paid[fuel[i]["id"]] = 700
		await _seconds(0.4)
		await _capture("fuel_%s_%da" % [planet, i + 1])
		await _seconds(0.5)
		GameState.pad_paid.erase(fuel[i]["id"])
		GameState.unlock_entry(fuel[i])
		await _seconds(0.45)
		await _capture("fuel_%s_%db" % [planet, i + 1])
	for i in 4:
		await _seconds(0.3)
		await _capture("fuel_%s_9%d" % [planet, i])


## The travel screen on the way to `planet`, a frame every 0.45 s.
func _travel(planet: String) -> void:
	_setup_state(planet)
	if scene:
		scene.queue_free()
		scene = null
	var ids := BalanceDB.planet_ids()
	Travel.from_planet = ids[maxi(0, ids.find(planet) - 1)]
	Travel.to_planet = planet
	var trip: Node = (load(Travel.SCENE) as PackedScene).instantiate()
	trip.set("_done", true)   # stay on this screen
	vp.add_child(trip)
	scene = trip
	for i in 10:
		await _seconds(0.9 if i == 0 else 0.42)
		await _capture("travel_%s_%d" % [planet, i])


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
