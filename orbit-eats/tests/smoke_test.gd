extends Node
## Headless smoke test for the milestone 1 loop. Drives the captain through
## grill -> soda machine -> counter -> cash pile and checks credits were earned.
## Run: godot --headless --path . res://tests/smoke_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var captain: Captain
var counter: Counter
var steps: Array[Dictionary] = []
var step := 0
var elapsed := 0.0
var served := 0
var shots_dir := ""


func _ready() -> void:
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	Engine.time_scale = 1.0 if shots_dir else 4.0
	var moon := MOON.instantiate()
	add_child(moon)
	captain = moon.get_node("Captain")
	counter = moon.get_node("Counter")
	var grill_zone: Vector3 = moon.get_node("Stations/Grill/PickupZone").global_position
	var soda_zone: Vector3 = moon.get_node("Stations/Soda/PickupZone").global_position
	var serve_zone: Vector3 = counter.serve_zone.global_position
	var cash: Vector3 = counter.cash_pile.global_position
	EventBus.customer_served.connect(func(_s: String, amount: int) -> void:
		served += 1
		print("served customer, paid ", amount))
	steps = [
		{"name": "walk to grill", "goto": grill_zone},
		{"name": "pick up burgers", "until": func() -> bool: return captain.carry.count() >= captain.carry.capacity / 2},
		# Customers order burgers and sodas (both stations are open from the start).
		{"name": "walk to soda machine", "goto": soda_zone},
		{"name": "pick up sodas", "until": func() -> bool: return captain.carry.count() == captain.carry.capacity},
		{"name": "walk to counter", "goto": serve_zone},
		{"name": "serve a customer", "until": func() -> bool: return served >= 1},
		{"name": "walk to cash pile", "goto": cash},
		{"name": "collect cash", "until": func() -> bool: return GameState.credits > 0},
	]


func _physics_process(delta: float) -> void:
	elapsed += delta
	if step >= steps.size():
		print("SMOKE TEST PASSED: credits=", GameState.credits, " served=", served)
		get_tree().quit(0)
		return
	if elapsed > 60.0:
		print("SMOKE TEST FAILED at step: ", steps[step]["name"], " carry=", captain.carry.count(), " stock=", counter.stock.size(), " queue=", counter.queue.size())
		get_tree().quit(1)
		return
	var s: Dictionary = steps[step]
	if s.has("goto"):
		var to: Vector3 = s["goto"] - captain.global_position
		to.y = 0
		if to.length() < 0.25:
			EventBus.joystick_input.emit(Vector2.ZERO)
			_next()
		else:
			var d := to.normalized()
			EventBus.joystick_input.emit(Vector2(d.x, d.z))
	elif (s["until"] as Callable).call():
		_next()


func _next() -> void:
	print("done: ", steps[step]["name"], " (t=%.1fs)" % elapsed)
	step += 1
	elapsed = 0.0
	if shots_dir:
		var shot := shots_dir.path_join("step_%d.png" % (step - 1))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
