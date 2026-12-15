extends Node
## Headless test for the airlock doorway: on every walled planet the captain
## walking south into the doorway stays inside the diner (customers still use
## the door), and a captain who somehow falls off the floor is put back.
## Run: godot --headless --path . res://tests/door_test.tscn

const PLANETS := {
	"moon": "res://scenes/planets/moon.tscn",
	"ice": "res://scenes/planets/ice.tscn",
	"lava": "res://scenes/planets/lava.tscn",
}

var failures := 0


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in PLANETS:
		await _planet(id, PLANETS[id])
	print("DOOR TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _planet(id: String, path: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	if id != "moon":
		GameState.switch_planet(id)
	for p in ["moon", "ice", "gas", "lava"]:
		GameState.intros_seen[p] = true
		GameState.hints_seen["practice_" + p] = true
	var scene: Node3D = load(path).instantiate()
	add_child(scene)
	await _seconds(0.5)
	var hud: HUD = scene.get_node("HUD")
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	var captain: Captain = scene.get_node("Captain")
	# Walk straight south through the doorway for 3 seconds.
	captain.global_position = Vector3(0, 0.05, 5.5)
	captain.velocity = Vector3.ZERO
	await get_tree().physics_frame
	EventBus.joystick_input.emit(Vector2(0, 1))
	await _seconds(3.0)
	EventBus.joystick_input.emit(Vector2.ZERO)
	var pos := captain.global_position
	check(pos.z < 8.2 and pos.y > -0.5, "%s: the captain can't walk out of the airlock door (z %.1f, y %.1f)" % [id, pos.z, pos.y])
	# Safety net: off the floor → back inside.
	captain.global_position = Vector3(0, -2.5, 20)
	await _seconds(0.5)
	pos = captain.global_position
	check(pos.y > -1.0 and pos.z < 8.2, "%s: a captain who falls off the floor is put back inside (%.1f, %.1f, %.1f)" % [id, pos.x, pos.y, pos.z])
	var backdrop := scene.get_node_or_null("SpaceBackdrop") as SpaceBackdrop
	check(backdrop != null, "%s: has the space backdrop" % id)
	if backdrop:
		var expected_prev := {"moon": "earth", "ice": "moon", "lava": "gas"}
		var expected_next := {"moon": "ice", "ice": "gas", "lava": "coral"}
		check(backdrop.previous_planet == expected_prev[id] and backdrop.next_planet == expected_next[id],
			"%s: shows %s behind and %s ahead" % [id, backdrop.previous_planet, backdrop.next_planet if backdrop.next_planet != "" else "nothing"])
		var prev_node := backdrop.get_node_or_null("PreviousPlanet") as Node3D
		var next_node := backdrop.get_node_or_null("NextPlanet") as Node3D
		if next_node:
			check(next_node.position.x < prev_node.position.x and backdrop.next_radius < backdrop.previous_radius,
				"%s: the next planet is on the left and a little smaller" % id)
	scene.queue_free()
	await _seconds(0.2)
