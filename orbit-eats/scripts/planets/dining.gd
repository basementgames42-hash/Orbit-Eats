class_name Dining
extends Node3D
## Dining area: owns the tables, the walking route customers use to get from
## the counter queue to the tables (around the counter) and back, and table
## service: customers who skip the counter, sit down and order from their
## seat. Waiter-bots bring those orders straight to the table.

@export var route_path: NodePath

var tables: Array[Table] = []
## Seated customers waiting for (or eating) a table order.
var table_orders: Array[Customer] = []
var _route: Array[Vector3] = []


func _ready() -> void:
	add_to_group("dining")
	for c in get_children():
		if c is Table:
			tables.append(c)
	var route_root := get_node_or_null(route_path)
	if route_root:
		for m: Node3D in route_root.get_children():
			_route.append(m.global_position)


## Returns {"table": Table, "seat": int} for a free seat, or {}.
func find_free_seat() -> Dictionary:
	var free: Array[Dictionary] = []
	for t in tables:
		var i := t.free_seat_index()
		if i >= 0:
			free.append({"table": t, "seat": i})
	return free.pick_random() if not free.is_empty() else {}


func route_in() -> Array[Vector3]:
	return _route.duplicate()


func route_out() -> Array[Vector3]:
	var r := _route.duplicate()
	r.reverse()
	return r


# --- Table service -------------------------------------------------------------

## True when a Waiter-bot (or Drone/Golem) is on staff to run table orders.
static func has_table_staff(tree: SceneTree) -> bool:
	for r in tree.get_nodes_in_group("robots"):
		if r is WaiterBot:
			return true
	return false


## Seats a customer who will order at the table. Returns false if no seat.
func seat_table_customer(customer: Customer) -> bool:
	var seat := find_free_seat()
	if seat.is_empty():
		return false
	var table: Table = seat["table"]
	table.reserve_seat(seat["seat"], customer)
	table_orders.append(customer)
	customer.order_completed.connect(_on_table_order_completed)
	customer.gave_up.connect(_on_table_gave_up)
	customer.order_at_table(table, seat["seat"], route_in(), route_out())
	return true


## Customers seated and still waiting for food.
func waiting_customers() -> Array[Customer]:
	# Drop customers who have left (pooled customers are reused, so check state).
	table_orders.assign(table_orders.filter(func(c: Customer) -> bool:
		return c.state in [Customer.State.TO_SEAT, Customer.State.TABLE_WAIT, Customer.State.EATING]))
	var out: Array[Customer] = []
	for c in table_orders:
		if c.is_waiting_at_table():
			out.append(c)
	return out


func _on_table_order_completed(customer: Customer, payment: int) -> void:
	GameState.mark_served(customer.species_id)
	if customer.got_toasty():
		FloatingText.spawn(get_parent(), customer.global_position + Vector3.UP * 2.2, "Toasty!", Palette.DINER_RED, 80)
		TwistManager.register_success("hot_food")
	customer.claimed_by = null
	var seated_pay := Economy.seated_payment(payment)
	EventBus.customer_served.emit(customer.species_id, seated_pay)
	customer.eat_at_table(seated_pay)


func _on_table_gave_up(customer: Customer) -> void:
	if customer.state != Customer.State.TABLE_WAIT:
		return
	table_orders.erase(customer)
	customer.claimed_by = null
	EventBus.customer_left_unhappy.emit(customer.species_id)
	customer.leave_table()
