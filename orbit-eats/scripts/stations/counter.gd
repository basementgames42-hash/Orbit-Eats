class_name Counter
extends Node3D
## Order counter: a shelf of stock items, a customer queue and a serve zone.
## Carriers standing in the serve zone drop their items onto the shelf; while
## a server (captain or Cashier-bot) is present, the front customer is served
## from the shelf.

@export var wait_spots_path: NodePath
@export var dining_path: NodePath
## Planets with several counters (Nimbus Station): side counters stay closed
## until `unlock_id` is bought; the main counter is the one Waiter-bots stock.
@export var unlock_id: String = ""
@export var is_main: bool = true
## Optional customer dock for this counter (else the CustomerSpawner's own).
@export var spawn_point_path: NodePath
@export var entry_point_path: NodePath

@onready var stock_root: Node3D = $Stock
@onready var serve_zone: CarrierZone = $ServeZone
@onready var queue_spots_root: Node3D = $QueueSpots
@onready var cash_pile: CashPile = $CashPile
@onready var cashier_marker: Node3D = $CashierSpot
@onready var heat_lamp: Node3D = $HeatLamp

var stock: Array[FoodItem] = []
var stock_capacity: int = 12
var serve_interval: float = 0.25

var queue: Array[Customer] = []
var waiting: Array[Customer] = []
var _queue_spots: Array[Vector3] = []
var _wait_spots: Array[Vector3] = []
var _serve_timer: float = 0.0
var _dining: Dining
## Heat Lamp (hot food twist): items waiting on the shelf stop cooling.
var has_heat_lamp: bool = false


func _ready() -> void:
	add_to_group("counter")
	var art := ModelFactory.glb("counter")
	if art:
		for c in $Visual.get_children():
			c.visible = false
		$Visual.add_child(art)
	var cfg: Dictionary = BalanceDB.get_global("counter", {})
	stock_capacity = int(cfg.get("stock_capacity", stock_capacity))
	serve_interval = float(cfg.get("serve_interval", serve_interval))
	var max_queue := int(cfg.get("queue_spots", 3))
	for m: Node3D in queue_spots_root.get_children():
		if _queue_spots.size() < max_queue:
			_queue_spots.append(m.global_position)
	var wait_root := get_node_or_null(wait_spots_path)
	if wait_root:
		var max_wait := int(cfg.get("outside_wait_spots", 4))
		for m: Node3D in wait_root.get_children():
			if _wait_spots.size() < max_wait:
				_wait_spots.append(m.global_position)
	serve_zone.carrier_tick.connect(_on_carrier_tick)
	_dining = get_node_or_null(dining_path)
	_set_heat_lamp(GameState.is_unlocked("heat_lamp"), false)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == "heat_lamp":
			_set_heat_lamp(true, true)
		elif id == unlock_id and not unlock_id.is_empty():
			_set_open(true)
			Juice.drop_in($Visual, 1.2))
	_set_open(is_open())


## True when customers can use this counter.
func is_open() -> bool:
	return unlock_id.is_empty() or GameState.is_unlocked(unlock_id)


func _set_open(open: bool) -> void:
	visible = open
	serve_zone.monitoring = open
	cash_pile.visible = open
	$Body.process_mode = Node.PROCESS_MODE_INHERIT if open else Node.PROCESS_MODE_DISABLED
	set_physics_process(open)


## Customer dock: [spawn, entry] positions, or [] to use the spawner's.
func dock() -> Array[Vector3]:
	var sp := get_node_or_null(spawn_point_path) as Node3D
	var en := get_node_or_null(entry_point_path) as Node3D
	if sp == null or en == null:
		return []
	return [sp.global_position, en.global_position]


## The counter Waiter-bots and the tutorial use (the first main one).
static func main_counter(tree: SceneTree) -> Counter:
	for c in tree.get_nodes_in_group("counter"):
		if (c as Counter).is_main:
			return c
	return tree.get_first_node_in_group("counter") as Counter


## Open counters, main first.
static func open_counters(tree: SceneTree) -> Array[Counter]:
	var out: Array[Counter] = []
	for c in tree.get_nodes_in_group("counter"):
		var counter := c as Counter
		if counter.is_open():
			if counter.is_main:
				out.push_front(counter)
			else:
				out.append(counter)
	return out


func _set_heat_lamp(on: bool, animate: bool) -> void:
	has_heat_lamp = on
	heat_lamp.visible = on
	for item in stock:
		item.warmth_paused = on
	if on and animate:
		heat_lamp.scale = Vector3(1, 0.1, 1)
		create_tween().tween_property(heat_lamp, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Staff helpers ---------------------------------------------------------

func cashier_spot() -> Vector3:
	return cashier_marker.global_position


## product_id -> how many more the queue (and the line outside) still needs
## beyond what's already on the shelf.
func needed_products() -> Dictionary:
	var need: Dictionary = {}
	for c in queue + waiting:
		for pid: String in c.order:
			need[pid] = int(need.get(pid, 0)) + 1
	for item in stock:
		if need.has(item.product_id):
			need[item.product_id] -= 1
	for pid in need.keys():
		if need[pid] <= 0:
			need.erase(pid)
	return need


# --- Queue -----------------------------------------------------------------

func free_slots() -> int:
	return (_queue_spots.size() - queue.size()) + (_wait_spots.size() - waiting.size())


func can_admit() -> bool:
	return queue.size() < _queue_spots.size() or waiting.size() < _wait_spots.size()


func admit(customer: Customer) -> bool:
	if queue.size() < _queue_spots.size():
		_add_to_queue(customer)
	elif waiting.size() < _wait_spots.size():
		waiting.append(customer)
		customer.wait_outside(_wait_spots[waiting.size() - 1])
	else:
		return false
	customer.order_completed.connect(_on_order_completed)
	customer.gave_up.connect(_on_gave_up)
	return true


func _add_to_queue(customer: Customer) -> void:
	queue.append(customer)
	var idx := queue.size() - 1
	customer.join_queue(_queue_spots[idx], idx == 0)


func _remove(customer: Customer) -> void:
	queue.erase(customer)
	waiting.erase(customer)
	# Shuffle the queue forward.
	for i in queue.size():
		var c := queue[i]
		if c.state != Customer.State.ORDERING:
			c.join_queue(_queue_spots[i], i == 0)
	# Pull outside waiters in.
	while queue.size() < _queue_spots.size() and not waiting.is_empty():
		_add_to_queue(waiting.pop_front())
	for i in waiting.size():
		waiting[i].wait_outside(_wait_spots[i])


func _on_order_completed(customer: Customer, payment: int) -> void:
	GameState.mark_served(customer.species_id)
	if customer.got_toasty():
		FloatingText.spawn(get_parent(), customer.global_position + Vector3.UP * 2.2, "Toasty!", Palette.DINER_RED, 80)
		TwistManager.register_success("hot_food")
	_remove(customer)
	var seat: Dictionary = _dining.find_free_seat() if _dining else {}
	if seat.is_empty():
		cash_pile.add(payment)
		EventBus.customer_served.emit(customer.species_id, payment)
		customer.leave(true)
		return
	# Seated customers pay more, and leave the cash on their table.
	var table: Table = seat["table"]
	var seated_pay := Economy.seated_payment(payment)
	table.reserve_seat(seat["seat"], customer)
	customer.sit_at(table, seat["seat"], _dining.route_in(), _dining.route_out(), seated_pay)
	EventBus.customer_served.emit(customer.species_id, seated_pay)


func _on_gave_up(customer: Customer) -> void:
	# Groups (Penguinoids) leave together: if one gives up, the rest waiting go too.
	var leaving: Array[Customer] = [customer]
	for other in customer.group:
		if other != customer and is_instance_valid(other) and (queue.has(other) or waiting.has(other)):
			leaving.append(other)
	for c in leaving:
		EventBus.customer_left_unhappy.emit(c.species_id)
		_remove(c)
		c.leave(false)


# --- Stock & serving -------------------------------------------------------

func _on_carrier_tick(carrier: Node3D) -> void:
	var stack: CarryStack = carrier.get("carry")
	if stack == null or stack.is_empty() or stock.size() >= stock_capacity:
		return
	var item := stack.take()
	if not carrier.get("is_robot"):
		EventBus.sfx_requested.emit("drop")
	item.warmth_paused = has_heat_lamp
	stock.append(item)
	item.fly_to(stock_root, _stock_slot(stock.size() - 1))


func _physics_process(delta: float) -> void:
	_serve_timer += delta
	if _serve_timer < serve_interval:
		return
	_serve_timer = 0.0
	if queue.is_empty() or not serve_zone.has_server():
		return
	var front := queue[0]
	if not front.is_ready_to_order():
		return
	for i in stock.size():
		if front.needs(stock[i].product_id):
			var item := stock[i]
			stock.remove_at(i)
			_relayout_stock()
			front.receive(item)
			return


func _stock_slot(i: int) -> Vector3:
	var col := i % 4
	var layer := i / 4
	return Vector3((col - 1.5) * 0.36, layer * ModelFactory.ITEM_HEIGHT, 0)


func _relayout_stock() -> void:
	for i in stock.size():
		stock[i].fly_to(stock_root, _stock_slot(i))
