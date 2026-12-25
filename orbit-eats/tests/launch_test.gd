extends Node
## Headless test: the Launch button always comes up once the rocket is full,
## and VIPs are worth serving.

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok: " if ok else "FAIL: ") + what)
	if not ok:
		fails += 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


## Loads the Moon with everything bought except the last `keep` fuel levels.
func _moon(keep: int, visited: bool = false) -> Node:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	GameState.hints_seen["practice_moon"] = true
	if visited:
		GameState.visited.append("ice")
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	for i in order.size() - keep:
		GameState.unlock_entry(order[i])
	return (load("res://scenes/planets/moon.tscn") as PackedScene).instantiate()


func _ready() -> void:
	SaveManager.enabled = false
	# The next planet was visited before (test jumps, old saves).
	var moon := _moon(1, true)
	add_child(moon)
	await _wait(0.5)
	get_tree().paused = false
	var hud: HUD = moon.get_node("HUD")
	var launch: Button = hud.get_node("%LaunchButton")
	check(not launch.visible, "no Launch button before the last tank")
	# The last tank was already paid for in full: standing there finishes it.
	(moon.get_node("UnlockDirector") as UnlockDirector).debug_max_out()
	await get_tree().process_frame
	var pad: UnlockPad = moon.get_node("UnlockPads/Pad_fuel_3")
	check(pad.visible, "the last circle is showing")
	GameState.pad_paid["fuel_3"] = pad.cost + 500
	(get_tree().get_first_node_in_group("captain") as Node3D).global_position = pad.global_position
	for i in 100:  # up to 10 s: a busy computer runs few physics frames a second
		if GameState.planet_complete:
			break
		await _wait(0.1)
	await _wait(0.2)
	check(GameState.planet_complete, "an overpaid circle still completes the planet")
	check(launch.visible, "Launch comes up even if the next planet was visited before")
	hud.show_hint("Hello", 5.0)
	await _wait(0.5)
	check(not hud.hint_bubble.get_global_rect().intersects(launch.get_global_rect()), "hints don't cover the Launch button")
	# A cutscene hides it and it comes back afterwards.
	hud._set_cinematic(true)
	check(not launch.visible, "hidden during a cutscene")
	hud._set_cinematic(false)
	check(launch.visible, "and back after it")
	moon.queue_free()
	await get_tree().process_frame
	# An old save that owns all the fuel but was never marked complete.
	moon = _moon(0)
	GameState.planet_complete = false
	add_child(moon)
	await _wait(0.5)
	check(GameState.planet_complete and (moon.get_node("HUD/%LaunchButton") as Button).visible, "an old save with full tanks gets its Launch button")
	# VIPs.
	var served := [{"product": BalanceDB.get_planet_value("products", [])[0]["id"]}]
	var plain := {"tip": [0.0, 0.0]}
	check(absi(Economy.customer_payment(BalanceDB.get_species("vip"), served, 0.0) - 2 * Economy.customer_payment(plain, served, 0.0)) <= 1, "VIPs pay double")
	print("LAUNCH TEST PASSED" if fails == 0 else "LAUNCH TEST FAILED")
	get_tree().quit(1 if fails else 0)
