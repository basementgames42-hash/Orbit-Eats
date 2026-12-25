extends Node
## Headless test: the debug "Restart this planet" button starts a planet over
## without touching credits or the other planets.

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok: " if ok else "FAIL: ") + what)
	if not ok:
		fails += 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _stalls() -> Array:
	return get_tree().get_nodes_in_group("stations").filter(func(s: Node) -> bool: return s.get("_active"))


func _ready() -> void:
	SaveManager.enabled = false
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()  # live on the root, so changing scenes keeps us
	get_parent().remove_child(self)
	tree.root.add_child(self)
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.switch_planet("fungi")
	GameState.intros_seen["fungi"] = true
	GameState.credits = 12345
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		GameState.unlock_entry(entry)
	tree.change_scene_to_file("res://scenes/planets/fungi.tscn")
	await _wait(1.0)
	check(_stalls().size() == 5, "a finished planet shows all 5 stalls")
	var button := tree.current_scene.find_child("RestartPlanet", true, false) as Button
	button.pressed.emit()
	await _wait(0.3)
	check(_stalls().size() == 5, "one tap only asks")
	button.pressed.emit()
	await _wait(1.5)
	check(_stalls().size() == 1 and not GameState.planet_complete, "the second tap leaves just the first stall")
	check(GameState.credits == 12345 and GameState.planets.has("moon"), "credits and other planets stay")
	check((tree.current_scene.get_node("HUD") as HUD).recap_menu.is_open(), "the twist pop-up shows again")
	print("RESTART TEST PASSED" if fails == 0 else "RESTART TEST FAILED")
	tree.quit(1 if fails else 0)
