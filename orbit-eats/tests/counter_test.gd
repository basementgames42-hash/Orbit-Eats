extends Node
## Headless test for the "stuck at the counter" fix: with a full tray and a
## full shelf of food nobody wants, the captain can still serve. Items the
## queue needs go on the shelf first; a full shelf swaps an unwanted item for
## a wanted one; the trash bin throws carried items away (unwanted first).
## Run: godot --headless --path . res://tests/counter_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var failures := 0
var moon: Node3D
var counter: Counter
var captain: Captain


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _run()
	print("COUNTER TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _fill_tray(products: Array) -> void:
	for it in captain.carry.items.duplicate():
		captain.carry.take([it.product_id]).release()
	for pid in products:
		captain.carry.push(FoodItem.spawn(pid, moon))


func _fill_shelf(pid: String) -> void:
	for it in counter.stock:
		it.release()
	counter.stock.clear()
	for i in counter.stock_capacity:
		var it := FoodItem.spawn(pid, counter.stock_root)
		counter.stock.append(it)
		it.position = counter._stock_slot(i)


## A customer at the front of the queue who wants `order`.
func _customer(order: Array[String]) -> Customer:
	var spawner := moon.get_node("CustomerSpawner")
	var c: Customer = Pools.acquire(CustomerSpawner.CUSTOMER_SCENE, spawner)
	c.start("blorp", order, Vector3(0, 0, 12), Vector3(0, 0, 8.2), Vector3(0, 0, 13))
	c.patience_total = 999.0
	c.patience_left = 999.0
	counter.admit(c)
	return c


func _run() -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true
	GameState.unlock_entry({"id": "soda", "cost": 150})
	moon = MOON.instantiate()
	add_child(moon)
	await _seconds(0.5)
	var hud: HUD = moon.get_node("HUD")
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	moon.get_node("CustomerSpawner").set_process(false)  # only our customers
	counter = moon.get_node("Counter")
	captain = moon.get_node("Captain")
	var bin := counter.get_node_or_null("TrashBin") as Node3D
	check(bin != null and counter.trash_zone != null, "every counter has a trash bin")

	# --- The stuck case: full shelf of soda, full tray of soda, a customer
	# who wants a burger. The trash bin frees the tray.
	var cap := captain.carry.capacity
	var soda_tray: Array = []
	for i in cap:
		soda_tray.append("cosmic_soda")
	_fill_tray(soda_tray)
	_fill_shelf("cosmic_soda")
	var cust := _customer(["space_burger"] as Array[String])
	await _seconds(1.0)
	captain.global_position = counter.serve_zone.global_position
	await _seconds(1.0)
	check(counter.stock.size() == counter.stock_capacity and captain.carry.count() == cap,
		"full shelf + full tray of unwanted soda: nothing moves at the counter")
	captain.global_position = counter.trash_zone.global_position
	await _seconds(0.3 * cap + 1.0)
	check(captain.carry.is_empty(), "standing on the trash bin empties the tray (%d left)" % captain.carry.count())

	# --- Swap: holding the wanted burger with a full shelf of soda.
	_fill_tray(["space_burger"])
	captain.global_position = counter.serve_zone.global_position
	await _seconds(1.5)
	check(cust.order.is_empty() or cust.state != Customer.State.ORDERING or not counter.queue.has(cust),
		"a full shelf swaps a soda for the wanted burger, and the customer is served")
	check(captain.carry.is_empty() and counter.stock.size() == counter.stock_capacity,
		"the swapped-out soda came back to the tray, then onto the freed shelf slot")

	# --- Wanted items go on the shelf first.
	captain.global_position = Vector3(-3, 0.05, -2)
	await _seconds(0.5)
	for it in counter.stock:
		it.release()
	counter.stock.clear()
	_fill_tray(["space_burger", "cosmic_soda"])  # burger at the bottom, soda on top
	var c2 := _customer(["space_burger"] as Array[String])
	await _seconds(1.0)
	counter.serve_zone.carrier_tick.emit(captain)
	check(counter.stock.size() == 1 and counter.stock[0].product_id == "space_burger" or c2.order.is_empty(),
		"the item a customer needs goes on the shelf before the one on top")

	# --- The trash bin keeps wanted food: unwanted goes first.
	var c3 := _customer(["cosmic_soda"] as Array[String])
	_fill_tray(["cosmic_soda", "space_burger"])
	for it in counter.stock:
		it.release()
	counter.stock.clear()
	counter._on_trash_tick(captain)
	await _seconds(0.1)
	check(captain.carry.count() == 1 and captain.carry.has_product("cosmic_soda") or c3.order.is_empty(),
		"the bin throws away food nobody wants before food a customer is waiting for")
