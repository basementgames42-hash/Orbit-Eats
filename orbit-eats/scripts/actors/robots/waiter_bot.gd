class_name WaiterBot
extends Robot
## Carries finished food from station piles to customers.
##  - Table orders come first: customers seated at a table order from there,
##    and the bot brings their food straight to the seat.
##  - Otherwise it stocks the counter, picking the station whose product the
##    queue needs most, and serves the front of the queue itself while it's
##    standing at the counter (it counts as a server there).
##  - With no demand it pre-stocks the counter up to a fraction of its shelf.

enum Job { IDLE, TO_STATION, LOADING, TO_COUNTER, UNLOADING, TO_TABLE, SERVING }

var job: Job = Job.IDLE
var _station: Station
var _counter: Counter  # the counter this trip is for
var _customer: Customer  # the table customer this trip is for
var _job_time: float = 0.0
var _at_home: bool = true


func _ready() -> void:
	super()
	# Hands food straight to the front customer while at the counter.
	is_server = true


## Drone-bots stick to the side counters; the others run table orders too.
func serves_tables() -> bool:
	return true


func _job(delta: float) -> void:
	_job_time += delta
	var counter := _counter
	match job:
		Job.IDLE:
			if not _should_think():
				return
			if _try_table_job():
				return
			if counter == null or not counter.is_open():
				counter = _target_counter()
				_counter = counter
			if carry.count() > 0 and counter:
				_set_job(Job.TO_COUNTER)
				go_to(counter.serve_zone.global_position)
				return
			counter = _target_counter()
			_counter = counter
			_station = _pick_station(counter)
			if _station:
				_set_job(Job.TO_STATION)
				go_to(_station.zone.global_position)
				_at_home = false
			elif not _at_home and not is_moving():
				go_to(home)
				_at_home = true
		Job.TO_STATION:
			if _customer and not _customer_still_mine():
				_drop_customer()
			if not is_moving():
				_set_job(Job.LOADING)
		Job.LOADING:
			# The station's zone hands us items while we stand in it.
			var full := not carry.can_accept()
			var empty_pile := _station.pile_count() == 0 and _job_time > 0.6
			var enough := _customer != null and _carrying_for(_customer) >= _customer.order.size()
			if full or enough or empty_pile or _job_time > float(robot_cfg.get("load_timeout", 4.0)):
				if _customer and _customer_still_mine() and _carrying_for(_customer) > 0:
					_go_to_table()
				elif carry.count() > 0 and counter:
					_drop_customer()
					_set_job(Job.TO_COUNTER)
					go_to(counter.serve_zone.global_position)
				else:
					_drop_customer()
					_set_job(Job.IDLE)
		Job.TO_COUNTER:
			if not is_moving():
				_set_job(Job.UNLOADING)
		Job.UNLOADING:
			if carry.is_empty() or _job_time > float(robot_cfg.get("unload_timeout", 4.0)):
				_set_job(Job.IDLE)
		Job.TO_TABLE:
			if not _customer_still_mine():
				_drop_customer()
				_set_job(Job.IDLE)
			elif not is_moving():
				_set_job(Job.SERVING)
		Job.SERVING:
			if not _customer_still_mine():
				_drop_customer()
				_set_job(Job.IDLE)
				return
			# Hand over one item per pickup tick.
			if _job_time >= pickup_time:
				_job_time = 0.0
				var item: FoodItem = carry.take(_customer.order.duplicate())
				if item == null or not _customer.needs(item.product_id):
					if item:
						carry.push(item)
					_drop_customer()
					_set_job(Job.IDLE)  # leftovers go to the counter next
					return
				_customer.receive(item)
				EventBus.sfx_requested.emit("pickup")
				if _customer == null or _customer.order.is_empty():
					_drop_customer()
					_set_job(Job.IDLE)


## The counter to stock next. Waiter-bots look after the main counter.
func _target_counter() -> Counter:
	return Counter.main_counter(get_tree())


func _set_job(j: Job) -> void:
	job = j
	_job_time = 0.0


func _pick_station(counter: Counter) -> Station:
	if counter == null or counter.stock.size() >= counter.stock_capacity:
		return null
	var needed := counter.needed_products()
	var best: Station = null
	var best_score := 0.0
	var prestock_limit := counter.stock_capacity * float(robot_cfg.get("prestock_fraction", 0.5))
	for s: Station in get_tree().get_nodes_in_group("stations"):
		if not s.is_active() or s.pile_count() == 0:
			continue
		var need := int(needed.get(s.product_id, 0))
		var score := 0.0
		if need > 0:
			score = 100.0 + need * 10.0 + s.pile_count()
		elif counter.stock.size() < prestock_limit and s.pile_count() >= carry.capacity:
			score = float(s.pile_count())
		if score > best_score:
			best_score = score
			best = s
	return best


# --- Table service -------------------------------------------------------------

## Claims the longest-waiting table customer whose food is ready (or already
## carried) and heads for the station or straight to the table.
func _try_table_job() -> bool:
	if not serves_tables():
		return false
	var dining := get_tree().get_first_node_in_group("dining") as Dining
	if dining == null:
		return false
	var best: Customer = null
	var best_station: Station = null
	var best_wait := -1.0
	for c in dining.waiting_customers():
		if c.claimed_by != null and is_instance_valid(c.claimed_by) and c.claimed_by != self:
			continue
		var station: Station = null
		if _carrying_for(c) == 0:
			station = _station_for(c.order)
			if station == null:
				continue
		if c.time_at_front > best_wait:
			best_wait = c.time_at_front
			best = c
			best_station = station
	if best == null:
		return false
	_customer = best
	best.claimed_by = self
	_at_home = false
	if best_station == null:
		_go_to_table()
	else:
		_station = best_station
		_set_job(Job.TO_STATION)
		go_to(_station.zone.global_position)
	return true


## A station with food on its pile for one of these products.
func _station_for(products: Array[String]) -> Station:
	for s: Station in get_tree().get_nodes_in_group("stations"):
		if s.is_active() and s.pile_count() > 0 and products.has(s.product_id):
			return s
	return null


## How many carried items the customer still needs.
func _carrying_for(c: Customer) -> int:
	var want := c.order.duplicate()
	var n := 0
	for it: FoodItem in carry.items:
		if want.has(it.product_id):
			want.erase(it.product_id)
			n += 1
	return n


func _go_to_table() -> void:
	_set_job(Job.TO_TABLE)
	go_to(_customer.table_serve_spot())


func _customer_still_mine() -> bool:
	return _customer != null and _customer.claimed_by == self and _customer.state == Customer.State.TABLE_WAIT


func _drop_customer() -> void:
	if _customer and _customer.claimed_by == self:
		_customer.claimed_by = null
	_customer = null
