extends Node
## Headless test for milestone 9: boot flow (splash, first-launch consent,
## loading), title screen, the 90-second tutorial and privacy settings.
## Run: godot --headless --path . res://tests/boot_test.tscn [-- --shots=<dir>]

const BOOT := preload("res://scenes/boot/boot.tscn")
const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []
var shots_dir := ""
var moon: Node3D
var hud: HUD
var captain: Captain


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	var boot_cfg: Dictionary = BalanceDB.global_config["boot"]
	boot_cfg["splash_seconds"] = 0.3 if shots_dir.is_empty() else 1.0
	boot_cfg["min_loading_seconds"] = 0.2 if shots_dir.is_empty() else 1.5
	await _run_boot()
	await _run_title_and_tutorial()
	await _run_privacy_settings()
	if failures.is_empty():
		print("BOOT TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("BOOT TEST FAILED")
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
	await _frames(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _wait_for(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	return cond.call()


func _walk_to(target: Vector3, timeout: float = 12.0) -> void:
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


# --- Boot ---------------------------------------------------------------------

func _run_boot() -> void:
	# First launch: splash → consent → loading.
	GameState.reset()
	var boot: Boot = BOOT.instantiate()
	boot.change_scene = false
	var result := [null]
	boot.finished.connect(func(p: PackedScene) -> void: result[0] = p)
	add_child(boot)
	await _frames(2)
	check(boot.phase == Boot.Phase.SPLASH and boot.find_child("Studio", true, false).text != "", "boot opens on the splash screen")
	await _shot("splash")
	check(await _wait_for(func() -> bool: return boot.phase == Boot.Phase.CONSENT, 3.0), "first launch shows the consent screen")
	await _shot("consent")
	(boot.find_child("AcceptAll", true, false) as Button).pressed.emit()
	check(not GameState.needs_consent() and GameState.consent["personalized_ads"] and GameState.consent["analytics"], "Accept all stores consent")
	check(boot.phase == Boot.Phase.LOADING, "consent leads to the loading screen")
	await _shot("loading")
	check(await _wait_for(func() -> bool: return result[0] != null, 10.0), "loading finishes with the planet scene")
	check(result[0] is PackedScene and (result[0] as PackedScene).resource_path.ends_with("moon.tscn"), "the loaded scene is the Moon")
	boot.queue_free()
	await _frames(2)

	# Returning player: no consent screen.
	result[0] = null
	boot = BOOT.instantiate()
	boot.change_scene = false
	boot.finished.connect(func(p: PackedScene) -> void: result[0] = p)
	add_child(boot)
	var saw_consent := [false]
	var watch := func() -> bool:
		if boot.phase == Boot.Phase.CONSENT:
			saw_consent[0] = true
		return result[0] != null
	check(await _wait_for(watch, 10.0) and not saw_consent[0], "returning players skip consent")
	boot.queue_free()
	await _frames(2)


# --- Title + tutorial ------------------------------------------------------------

func _run_title_and_tutorial() -> void:
	GameState.reset()
	GameState.set_consent(true, true)
	moon = MOON.instantiate()
	add_child(moon)
	hud = moon.get_node("HUD")
	captain = moon.get_node("Captain")
	var counter: Counter = moon.get_node("Counter")
	var director: UnlockDirector = moon.get_node("UnlockDirector")
	await _frames(5)
	check(hud.title_screen.visible and get_tree().paused, "first launch shows the title screen over the diner")
	await _shot("title")
	(hud.get_node("%StartButton") as Button).pressed.emit()
	await _frames(3)
	check(not hud.title_screen.visible and GameState.title_seen, "tapping starts the game")
	check(hud.recap_menu.is_open(), "then the planet intro card shows")
	hud.recap_menu.close()
	await _frames(3)
	check(not get_tree().paused, "intro closed: game running")
	var tut: Tutorial = moon.get_node_or_null("Tutorial")
	check(tut != null and tut.step == "move", "tutorial starts at step 1 (move)")
	check(hud.tutorial_panel.visible and hud.tutorial_hand.visible and hud.get_node("%TutorialLabel").text.contains("Drag"), "hand icon and 'drag to move' shown")
	check(not hud.get_node("%UpgradesButton/Badge").visible, "no Upgrades count while there is nothing to buy")
	await _shot("tutorial_move")

	await _walk_to(captain.global_position + Vector3(1, 0, 1.5))
	check(await _wait_for(func() -> bool: return tut.step == "grill", 2.0), "moving advances to step 2 (grill)")
	check(not hud.tutorial_hand.visible, "hand hides after the first move")
	await _walk_to((moon.get_node("Stations/Grill") as Station).zone.global_position)
	check(await _wait_for(func() -> bool: return tut.step == "counter", 10.0), "picking up a burger advances to step 3 (counter)")
	await _shot("tutorial_counter")
	await _wait_for(func() -> bool: return not captain.carry.can_accept(), 8.0)
	await _walk_to(counter.serve_zone.global_position)
	check(await _wait_for(func() -> bool: return tut.step == "cash", 40.0), "serving the first Blorp advances to step 4 (cash)")
	await _walk_to(counter.cash_pile.global_position)
	check(await _wait_for(func() -> bool: return tut.step == "buy", 5.0), "collecting the cash advances to step 5 (buy)")
	check(director.current_entry().get("id", "") == "cashier_bot", "the first thing to buy is the Cashier-bot")
	check(not hud.tutorial_panel.visible and hud.goal_label.text.contains("Cashier-bot"),
		"while saving up, the big box steps aside and the goal bar shows the Cashier-bot target")
	check(GameState.to_dict()["tutorial_step"] == "buy", "tutorial step is saved for resuming")
	GameState.add_credits(200)
	await _frames(2)
	check(hud.get_node("%TutorialLabel").text.contains("Tap Upgrades"), "once affordable: tap Upgrades")
	check(hud.get_node("%UpgradesButton/Badge").visible and hud.upgrades_count() >= 1, "the Upgrades button shows a count")
	check(hud.tutorial_hand.visible and (hud.tutorial_hand as TutorialHand).tap_target == hud.get_node("%UpgradesButton"), "the hand taps the Upgrades button")
	await _shot("tutorial_buy")
	hud.get_node("%UpgradesButton").pressed.emit()
	await _frames(3)
	var buy := hud.upgrades_menu.find_child("Buy_cashier_bot", true, false) as Button
	check(hud.upgrades_menu.is_open() and buy != null and not buy.disabled, "the Upgrades menu offers the Cashier-bot")
	await _shot("tutorial_buy_menu")
	if buy:
		buy.pressed.emit()
	await _frames(2)
	check(not hud.upgrades_menu.is_open() and not get_tree().paused, "buying something new closes the menu")
	check(await _wait_for(func() -> bool: return GameState.tutorial_done, 6.0), "hiring the Cashier-bot finishes the tutorial")
	await _frames(3)
	check(not hud.tutorial_panel.visible and moon.get_node_or_null("Tutorial") == null, "tutorial UI goes away; the goal hint takes over")
	check(Analytics.events_named("tutorial_step").filter(func(e: Dictionary) -> bool:
		return ["move", "grill", "counter", "cash", "buy"].has(e["params"].get("step", ""))).size() == 5, "each of the 5 tutorial steps is logged")
	check(Analytics.events_named("tutorial_complete").size() == 1, "tutorial_complete logged")


# --- Privacy settings --------------------------------------------------------------

func _run_privacy_settings() -> void:
	hud.open_menu(hud.settings_menu)
	await _frames(3)
	var ads_toggle: Button = hud.settings_menu.find_child("consent_personalized_ads", true, false)
	check(ads_toggle != null and ads_toggle.button_pressed, "settings show the consent choice")
	ads_toggle.button_pressed = false
	check(not GameState.consent["personalized_ads"] and GameState.consent["analytics"], "turning off personalised ads keeps the stats choice")
	hud.settings_menu.close()
	await _frames(2)
