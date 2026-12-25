extends Node
## Headless test for Sugar Moon's jelly pads: they fire at any walking speed
## and from anywhere on the pad, take you straight back when you push the
## other way, never fire when you just walk past, and land you on the pad.
## Run: godot --headless --path . res://tests/jelly_test.tscn

var failures := 0
var scene: Node3D
var cap: Captain
var river: JellyRiver
var jumps := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _push(dir: Vector2) -> void:
	EventBus.joystick_input.emit(dir)


## Puts the captain down at rest.
func _stand(at: Vector3) -> void:
	_push(Vector2.ZERO)
	while cap.jumping:
		await get_tree().physics_frame
	cap.global_position = at
	cap.halt()
	river.set("_armed", true)
	river.set("_still", 0.0)
	await _frames(1)


func _ready() -> void:
	SaveManager.enabled = false
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.switch_planet("candy")
	GameState.intros_seen["candy"] = true
	GameState.hints_seen["practice_candy"] = true
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not str(e["id"]).begins_with("fuel"):
			GameState.unlock_entry(e)
	scene = (load("res://scenes/planets/candy.tscn") as PackedScene).instantiate()
	add_child(scene)
	for n in ["CustomerSpawner", "ChargingBay"]:
		if scene.has_node(n):
			(scene.get_node(n) as Node).set_process(false)
	await _frames(20)
	cap = scene.get_node("Captain")
	river = scene.get_node("JellyRiver")
	EventBus.captain_jumped.connect(func(_a: Vector3, _b: Vector3) -> void: jumps += 1)
	check(river.built_pairs() == 5, "all five pairs of pads are out")
	var pads := river.pad_positions()

	# --- Every pad, from both sides, at slow and at full Jet-Boots speed ---
	for speed: float in [2.5, 4.0, 9.0]:
		cap.move_speed = speed
		var missed: Array[String] = []
		for i in pads.size():
			var over := 1.0 if i % 2 == 0 else -1.0
			var goal: Vector3 = pads[i + 1 if i % 2 == 0 else i - 1]
			for off: float in [-0.6, 0.0, 0.6]:
				await _stand(pads[i] + Vector3(off, 0, -over * 1.0))
				jumps = 0
				_push(Vector2(0, over))
				for k in 60:
					await get_tree().physics_frame
					if cap.jumping:
						break
				_push(Vector2.ZERO)
				for k in 60:
					await get_tree().physics_frame
					if not cap.jumping:
						break
				if jumps != 1 or cap.global_position.distance_to(goal) > 0.5:
					missed.append("%d at %.1f" % [i, off])
		check(missed.is_empty(), "every pad fires when you walk over it at %.1f m/s, off-centre too %s" % [speed, missed])

	# --- Straight back, without stepping off first ---
	cap.move_speed = 4.0
	await _stand(pads[0] + Vector3(0, 0, -1.0))
	jumps = 0
	_push(Vector2(0, 1))
	while jumps == 0 or cap.jumping:
		await get_tree().physics_frame
	_push(Vector2(0, -1))
	await _frames(3)
	check(jumps == 2 and cap.jumping, "pushing back on landing hops straight back")
	while cap.jumping:
		await get_tree().physics_frame
	_push(Vector2.ZERO)
	await _frames(50)
	check(jumps == 2 and cap.global_position.distance_to(pads[0]) < 0.6, "letting go on landing doesn't fling you again")

	# --- Walking past ---
	for z: float in [pads[0].z, pads[1].z]:
		await _stand(Vector3(-8.0, 0, z))
		jumps = 0
		cap.move_speed = 4.0
		_push(Vector2(1, 0.0))
		await _frames(230)
		check(jumps == 0 and cap.global_position.x > 2.0, "walking along the river (z %.1f) never sets a pad off (reached x %.1f)" % [z, cap.global_position.x])

	# --- Standing still in the middle ---
	await _stand(pads[2])
	jumps = 0
	await _frames(40)
	check(jumps == 1, "standing still on a pad works too")
	while cap.jumping:
		await get_tree().physics_frame
	await _frames(20)
	check(absf(cap.model.position.y - river.floor_height(cap.global_position)) < 0.08 and cap.model.position.y > 0.05, "you stand on top of the jelly (%.2f)" % cap.model.position.y)
	check(cap.model.scale.is_equal_approx(Vector3.ONE) or cap.model.scale.distance_to(Vector3.ONE) < 0.2, "and get your shape back")
	print("JELLY TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)
