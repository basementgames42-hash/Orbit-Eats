extends Node
## Headless test for the captain waiting tables: with tables but no
## Waiter-bot, customers can still order at a table, the captain hands their
## food over by walking up to the seat, and the counter never clears table
## food off the captain's tray.
## Run: godot --headless --path . res://tests/table_service_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")
const CUSTOMER_SCENE := preload("res://scenes/actors/customer.tscn")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	GameState.reset()
	GameState.intros_seen["moon"] = true
	GameState.title_seen = true
	GameState.tutorial_done = true
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if e["id"] in ["grill", "soda", "cashier_bot", "tables_1"]:
			GameState.unlock_entry(e)
	await _run()
	print("TABLE SERVICE TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	var spawner: CustomerSpawner = moon.get_node("CustomerSpawner")
	spawner.set_process(false)  # only our customers
	var dining: Dining = moon.get_node("Dining")
	var captain: Captain = moon.get_node("Captain")
	await _until(func() -> bool: return (moon.get_node("Navigation") as NavBaker).is_baked, 10.0)
	await get_tree().create_timer(0.5).timeout
	check(not Dining.has_table_staff(get_tree()), "no Waiter-bot hired")
	check(not dining.find_free_seat().is_empty(), "the first tables are open")

	var c: Customer = Pools.acquire(CUSTOMER_SCENE, spawner)
	var order: Array[String] = ["space_burger", "cosmic_soda"]
	c.start("blorp", order, spawner.spawn_point.global_position, spawner.entry_point.global_position, spawner.spawn_point.global_position)
	c.despawned.connect(func(cust: Customer) -> void: Pools.release(cust))
	c.group = [c] as Array[Customer]
	check(dining.seat_table_customer(c), "a customer sits down to order at a table")
	await _until(func() -> bool: return c.is_waiting_at_table(), 20.0)
	check(c.is_waiting_at_table(), "they order from the seat")

	# Far away: nothing is handed over.
	captain.global_position = Vector3(-4.5, 0, 2.5)
	captain.carry.push(FoodItem.spawn("space_burger", moon))
	captain.carry.push(FoodItem.spawn("cosmic_soda", moon))
	await get_tree().create_timer(0.6).timeout
	check(captain.carry.items.size() == 2 and c.order.size() == 2, "the captain must walk up to the table")

	# The counter keeps table food on the tray (it only clears food nobody wants).
	check(dining.table_demand().has("space_burger"), "the dining room knows what the table wants")

	var served := [0]
	EventBus.customer_served.connect(func(_s: String, _a: int) -> void: served[0] += 1)
	var spot := c.table_serve_spot()
	captain.global_position = Vector3(spot.x, captain.global_position.y, spot.z)
	await _until(func() -> bool: return c.state == Customer.State.EATING, 5.0)
	check(c.state == Customer.State.EATING and served[0] == 1, "standing beside the seat, the captain serves the whole order")
	check(captain.carry.items.is_empty(), "both items left the tray")


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
