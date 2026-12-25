extends Node
## Headless test for milestone 5: HUD badges, Codex, Upgrades (captain and
## robots), Settings, the back button and joystick blocking.
## Run: godot --headless --path . res://tests/menu_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []
var shots_dir := ""
var moon: Node3D
var hud: HUD


func _ready() -> void:
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	moon = MOON.instantiate()
	add_child(moon)
	hud = moon.get_node("HUD")
	await _frames(5)
	await _run()
	if failures.is_empty():
		print("MENU TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("MENU TEST FAILED")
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
	await _frames(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _find_button(menu: Control, text: String) -> Button:
	for b in menu.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


func _labels_text(menu: Control) -> String:
	var out := ""
	for l in menu.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _run() -> void:
	var codex_badge: Control = hud.get_node("%Help/Badge")
	var upgrades_badge: Control = hud.get_node("%UpgradesButton/Badge")

	# --- Codex ---
	check(not codex_badge.visible, "no codex badge before serving anyone")
	GameState.mark_served("blorp")
	await _frames(2)
	check(codex_badge.visible, "serving a new species shows the badge on the ? button")
	hud.open_menu(hud.codex_menu)
	await _frames(3)
	check(get_tree().paused, "opening a menu pauses the game")
	var codex_text := _labels_text(hud.codex_menu)
	check(codex_text.contains("Blorp") and codex_text.contains("jelly"), "served species shows name and lore")
	check(codex_text.contains("???") and not codex_text.contains("Zipper"), "unserved species are hidden")
	check(codex_text.contains("1 / 4"), "codex shows progress 1 / 4")
	check(hud.codex_menu.content.find_children("*", "TextureRect", true, false).filter(func(t: TextureRect) -> bool: return t is Portrait).size() == 4, "every card has a 3D portrait")
	await _shot("codex")
	hud.codex_menu.close()
	await _frames(2)
	check(not get_tree().paused, "closing the last menu unpauses")
	check(not codex_badge.visible and GameState.codex_new.is_empty(), "viewing the codex clears the badge")

	# --- Captain upgrades ---
	check(not upgrades_badge.visible, "no upgrade badge with 0 credits")
	GameState.add_credits(200)
	await _frames(2)
	check(upgrades_badge.visible, "affordable upgrade shows the badge")
	hud.open_menu(hud.upgrades_menu)
	await _frames(3)
	var captain: Captain = moon.get_node("Captain")
	var carry_btn := _find_button(hud.upgrades_menu, MenuPanel.money(150))
	var speed_btn := _find_button(hud.upgrades_menu, MenuPanel.money(200))
	check(carry_btn != null and not carry_btn.disabled, "carry upgrade button is enabled at 200 credits")
	check(_find_button(hud.upgrades_menu, MenuPanel.money(250)).disabled, "pickup upgrade (250) not affordable at 200")
	carry_btn.pressed.emit()
	await _frames(2)
	check(GameState.captain_level("carry_capacity") == 1 and captain.carry.capacity == 4, "buying carry raises tray capacity 3 -> 4")
	check(GameState.credits == 50, "upgrade cost was spent")
	speed_btn = _find_button(hud.upgrades_menu, MenuPanel.money(200))
	check(speed_btn != null and speed_btn.disabled, "unaffordable upgrade is disabled")

	# --- Robot upgrades ---
	GameState.unlock_entry({"id": "waiter_bot", "cost": 800})
	await _frames(5)
	GameState.add_credits(1200 - GameState.credits)
	hud.upgrades_menu.refresh()
	await _frames(2)
	check(_labels_text(hud.upgrades_menu).contains("Waiter-bot"), "hired robot listed in upgrades")
	var robot_btn := _find_button(hud.upgrades_menu, MenuPanel.money(1200))
	check(robot_btn != null and not robot_btn.disabled, "waiter upgrade costs 1.5 x 800 = 1,200")
	await _shot("upgrades")
	robot_btn.pressed.emit()
	await _frames(2)
	var waiter: Robot = (moon.get_node("ChargingBay") as ChargingBay).robots.get("waiter_bot")
	check(GameState.robot_level("waiter_bot") == 1 and is_equal_approx(waiter.speed, 3.6), "waiter level 1 = +20% speed (3.6 m/s)")
	hud.upgrades_menu.close()

	# --- Settings ---
	hud.open_menu(hud.settings_menu)
	await _frames(3)
	var music: HSlider = hud.settings_menu.find_child("music_volume", true, false)
	music.value = 0.5
	check(is_equal_approx(AudioManager.bus_volume_db("music_volume"), linear_to_db(0.5)), "music slider sets the Music bus volume")
	var saver: Button = hud.settings_menu.find_child("battery_saver", true, false)
	saver.button_pressed = true
	check(Engine.max_fps == 30 and saver.text == "On", "battery saver caps at 30 fps")
	await _shot("settings")
	saver.button_pressed = false
	check(Engine.max_fps == 60, "battery saver off restores 60 fps")
	check(is_equal_approx(float(GameState.to_dict()["settings"]["music_volume"]), 0.5), "settings are part of the save data")
	hud.settings_menu.close()
	await _frames(2)

	# --- Back button ---
	hud._back_pressed()
	await _frames(2)
	check(hud.pause_menu.is_open() and get_tree().paused, "back opens the pause menu")
	await _shot("pause")
	hud._back_pressed()
	await _frames(2)
	check(not hud.any_menu_open() and not get_tree().paused, "back again closes it")

	# --- Joystick ignores the bottom bar ---
	var bar: Control = hud.get_node("%BottomBar")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = bar.get_global_rect().get_center()
	hud.joystick._input(touch)
	check(hud.joystick._touch_index == -1, "touching a bottom-bar button doesn't start the joystick")
	touch.position = Vector2(540, 1300)
	hud.joystick._input(touch)
	check(hud.joystick._touch_index != -1, "touching empty floor area starts the joystick")
	hud.joystick.reset()
