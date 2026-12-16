extends Node
## Headless test for milestone 3: hire every robot, leave the captain idle,
## and check the diner runs itself (waiter stocks, cashier serves, cook
## boosts the grill, busser collects table cash).
## Run: godot --headless --path . res://tests/robot_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")

var moon: Node3D
var captain: Captain
var counter: Counter
var steps: Array[Dictionary] = []
var step := 0
var elapsed := 0.0
var served := 0
var table_cash := 0
var shots_dir := ""


func _ready() -> void:
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	Engine.time_scale = 2.0 if shots_dir else 4.0
	moon = MOON.instantiate()
	add_child(moon)
	captain = moon.get_node("Captain")
	counter = moon.get_node("Counter")
	var grill: Station = moon.get_node("Stations/Grill")
	var bay: ChargingBay = moon.get_node("ChargingBay")
	var director: UnlockDirector = moon.get_node("UnlockDirector")
	var cook_offered := func() -> bool: return director.offers().any(func(e: Dictionary) -> bool: return e["id"] == "cook_bot")

	EventBus.customer_served.connect(func(_s: String, _a: int) -> void: served += 1)
	EventBus.cash_collected.connect(func(amount: int, pos: Vector3) -> void:
		for t: Table in get_tree().get_nodes_in_group("tables"):
			if t.cash_pile.global_position.distance_to(pos) < 0.1:
				table_cash += amount)

	steps = [
		{"name": "navmesh baked", "until": func() -> bool: return (moon.get_node("Navigation") as NavBaker).is_baked},
		{"name": "cook-bot not offered before the waiter", "until": func() -> bool: return not cook_offered.call()},
		{"name": "debug-buy up to the waiter (cashier comes first now)", "do": func() -> void: _debug_buy_until("waiter_bot")},
		{"name": "cook-bot offered after the waiter", "until": func() -> bool: return cook_offered.call()},
		{"name": "buy cook-bot from the buy card", "do": func() -> void:
			GameState.add_credits(500)
			director.buy("cook_bot")},
		{"name": "cook-bot hired", "until": func() -> bool: return GameState.is_unlocked("cook_bot")},
		{"name": "captain steps aside", "do": func() -> void: captain.global_position = Vector3(-4.5, 0, 2.5)},
		{"name": "waiter/cashier/cook spawned", "until": func() -> bool:
			return bay.robots.has("waiter_bot") and bay.robots.has("cashier_bot") and bay.robots.has("cook_bot")},
		{"name": "cashier reaches the counter", "until": func() -> bool:
			return counter.serve_zone.carriers.has(bay.robots["cashier_bot"])},
		{"name": "cook works the grill", "until": func() -> bool: return grill.has_cook()},
		{"name": "robots serve 3 customers alone", "until": func() -> bool: return served >= 3},
		{"name": "hire a busser (the Moon has no busser pack now; later planets do)", "do": func() -> void: GameState.unlock_entry({"id": "busser_bot", "cost": 0})},
		{"name": "busser spawned", "until": func() -> bool: return bay.robots.has("busser_bot")},
		{"name": "busser collects table cash", "until": func() -> bool: return table_cash > 0},
	]


func _debug_buy_until(stop_after: String) -> void:
	while true:
		var next := GameState.next_unlock_entry()
		if next.is_empty():
			return
		EventBus.debug_unlock_next_requested.emit()
		await get_tree().create_timer(0.6).timeout
		if next["id"] == stop_after:
			return


func _physics_process(delta: float) -> void:
	elapsed += delta
	if step >= steps.size():
		print("ROBOT TEST PASSED: served=", served, " table_cash=", table_cash, " credits=", GameState.credits)
		get_tree().quit(0)
		return
	if elapsed > 120.0:
		var waiter: WaiterBot = (moon.get_node("ChargingBay") as ChargingBay).robots.get("waiter_bot")
		print("ROBOT TEST FAILED at step: ", steps[step]["name"], " served=", served, " stock=", counter.stock.size(),
			" queue=", counter.queue.size(), " waiter_job=", waiter.job if waiter else -1)
		get_tree().quit(1)
		return
	var s: Dictionary = steps[step]
	if s.has("do"):
		(s["do"] as Callable).call()
		_next()
	elif (s["until"] as Callable).call():
		_next()


func _next() -> void:
	print("ok: ", steps[step]["name"], " (t=%.1fs)" % elapsed)
	step += 1
	elapsed = 0.0
	if shots_dir:
		var shot := shots_dir.path_join("r_%02d.png" % (step - 1))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
