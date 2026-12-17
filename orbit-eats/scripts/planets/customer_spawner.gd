class_name CustomerSpawner
extends Node3D
## Spawns customers at the airlock on a timer driven by the planet config.
## The interval eases from spawn_interval.start to .end as the planet's
## unlock order is completed.

const CUSTOMER_SCENE := preload("res://scenes/actors/customer.tscn")

@export var counter_path: NodePath
@export var spawn_point_path: NodePath
@export var entry_point_path: NodePath

@onready var counter: Counter = get_node(counter_path)
@onready var spawn_point: Node3D = get_node(spawn_point_path)
@onready var entry_point: Node3D = get_node(entry_point_path)

var _timer: float = 0.0


func _ready() -> void:
	EventBus.debug_spawn_customer_requested.connect(spawn_customer)
	# Smooth this planet's customer models now, during the scene change, so
	# the first of each species doesn't hitch when it walks in.
	var ids: Array[String] = []
	for c: Dictionary in BalanceDB.get_planet_value("customers", []):
		ids.append(str(c["id"]))
	ModelFactory.prewarm_characters(ids)
	_timer = current_interval() * 0.5  # first customer arrives quickly


func current_interval() -> float:
	var cfg: Dictionary = BalanceDB.get_planet_value("spawn_interval", {"start": 6.0, "end": 6.0})
	var interval := lerpf(float(cfg["start"]), float(cfg["end"]), GameState.planet_progress())
	if Economy.rush_active:
		interval *= float(BalanceDB.get_planet_value("rush", {}).get("spawn_multiplier", 1.0))
	return interval * float(WeeklyEvents.modifier("spawn_multiplier", 1.0))


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = current_interval()
		spawn_customer()


func spawn_customer() -> void:
	var counters := Counter.open_counters(get_tree())
	if counters.is_empty():
		counters = [counter]
	var pick := _pick_species_and_order()
	if pick.is_empty():
		return
	var sp := BalanceDB.get_species(pick["species"])
	var group_size := int(sp.get("group_size", 1))
	if group_size == 1 and _try_table_customer(pick):
		return
	if not counters.any(func(c: Counter) -> bool: return c.can_admit()):
		return
	var target := _choose_counter(counters, sp, group_size)
	if target == null:
		return  # groups only come in when the whole group fits
	var dock := target.dock()
	var spawn_at: Vector3 = dock[0] if not dock.is_empty() else spawn_point.global_position
	var entry_at: Vector3 = dock[1] if not dock.is_empty() else entry_point.global_position
	var group: Array[Customer] = []
	for i in group_size:
		var order: Array[String] = pick["order"] if i == 0 else _build_order(sp)
		var c: Customer = Pools.acquire(CUSTOMER_SCENE, self)
		var spawn_pos := spawn_at + Vector3(randf_range(-0.6, 0.6) + i * 0.7, 0, i * 0.4)
		c.start(pick["species"], order, spawn_pos, entry_at, spawn_at)
		c.despawned.connect(func(cust: Customer) -> void: Pools.release(cust))
		group.append(c)
	for c in group:
		c.group = group
		target.admit(c)


## Table service: once a Waiter-bot is on staff, some solo customers skip
## the counter, sit at a free table and order from there.
func _try_table_customer(pick: Dictionary) -> bool:
	var dining := counter.get_node_or_null(counter.dining_path) as Dining
	# The captain can wait tables too, so no Waiter-bot is needed (not during
	# the tutorial, to keep the first minutes simple).
	if dining == null or dining.tables.is_empty() or not GameState.tutorial_done:
		return false
	var chance := float(BalanceDB.get_planet_value("seating", {}).get("table_order_chance", 0.35))
	if randf() >= chance or dining.find_free_seat().is_empty():
		return false
	var dock := counter.dock()
	var spawn_at: Vector3 = dock[0] if not dock.is_empty() else spawn_point.global_position
	var entry_at: Vector3 = dock[1] if not dock.is_empty() else entry_point.global_position
	var c: Customer = Pools.acquire(CUSTOMER_SCENE, self)
	c.start(pick["species"], pick["order"], spawn_at + Vector3(randf_range(-0.6, 0.6), 0, 0), entry_at, spawn_at)
	c.despawned.connect(func(cust: Customer) -> void: Pools.release(cust))
	c.group = [c] as Array[Customer]
	if not dining.seat_table_customer(c):
		c.despawned.emit(c)
		return false
	return true


## Which open counter a new customer heads for. Most go to the main counter
## and spill over to the others when it's full; species with "any_counter"
## (Floatlings) drift to any counter with room.
func _choose_counter(counters: Array[Counter], sp: Dictionary, group_size: int) -> Counter:
	var fits := counters.filter(func(c: Counter) -> bool:
		return c.free_slots() >= group_size if group_size > 1 else c.can_admit())
	if fits.is_empty():
		return null
	if sp.get("any_counter", false):
		return fits.pick_random()
	return fits[0]


## Returns {"species": id, "order": Array[String]} or {} if nobody can order.
func _pick_species_and_order() -> Dictionary:
	var candidates: Array[Dictionary] = []
	for sp: Dictionary in BalanceDB.get_all_species():
		var gate: Variant = sp.get("unlock_after")
		if gate != null and not GameState.is_unlocked(str(gate)):
			continue
		if sp.get("needs_seat", false) and not _seat_free():
			continue
		if not _build_order(sp).is_empty():
			candidates.append(sp)
	if candidates.is_empty():
		return {}
	var sp := _weighted_pick(candidates)
	return {"species": sp["id"], "order": _build_order(sp)}


## True if the main counter's dining room has a free seat right now.
func _seat_free() -> bool:
	var dining := counter.get_node_or_null(counter.dining_path) as Dining
	return dining != null and not dining.find_free_seat().is_empty()


## Spawn weight, including the weekly event's and VIP Lounge's VIP boosts.
func _weight(sp: Dictionary) -> float:
	var w := float(sp.get("weight", 1.0))
	if sp.has("ad_tip_multiplier"):
		w *= float(WeeklyEvents.modifier("vip_weight", 1.0)) * (1.0 + Gear.bonus("vip_chance"))
	return w


func _weighted_pick(options: Array[Dictionary]) -> Dictionary:
	var total := 0.0
	for o in options:
		total += _weight(o)
	var roll := randf() * total
	for o in options:
		roll -= _weight(o)
		if roll <= 0.0:
			return o
	return options.back()


## Builds an order for a species from what the diner can make right now.
##  "single": one item.  "any": items[min..max] random single items.
##  "combo": a combo product if its station is open, otherwise its parts;
##           on a planet with no combo, a two-item meal.
func _build_order(sp: Dictionary) -> Array[String]:
	var products := GameState.available_products()
	var singles: Array[String] = []
	for pid in products:
		if not BalanceDB.get_product(pid).has("combo"):
			singles.append(pid)
	if not GameState.tutorial_done and not singles.is_empty():
		return [singles[0]] as Array[String]  # the tutorial teaches one burger at a time
	var order: Array[String] = []
	var hot_singles: Array[String] = []
	for pid in singles:
		if BalanceDB.get_product(pid).get("hot", false):
			hot_singles.append(pid)
	match sp.get("orders", "single"):
		"hot":
			if hot_singles.is_empty():
				return order
			var r: Array = sp.get("items", [1, 1])
			order.append_array(_mixed(hot_singles, randi_range(int(r[0]), int(r[1]))))
		"combo_plus":
			# One combo (or its parts before discovery), topped up with singles.
			var combo_order := _build_order({"orders": "combo"})
			if combo_order.is_empty() or singles.is_empty():
				return order
			order.append_array(combo_order)
			var r: Array = sp.get("items", [3, 3])
			while order.size() < int(r[1]):
				order.append(singles.pick_random())
		"combo":
			var options: Array = []
			for product: Dictionary in BalanceDB.get_planet_value("products", []):
				if not product.has("combo"):
					continue
				if products.has(product["id"]):
					options.append([product["id"]])
				elif (product["combo"] as Array).all(func(p: String) -> bool: return singles.has(p)):
					options.append(product["combo"])
			if not options.is_empty():
				for pid: String in options.pick_random():
					order.append(pid)
			elif singles.size() >= 2:
				# No combo on this planet's menu: a two-item meal instead.
				order.append_array(_mixed(singles, 2))
		_:
			if singles.is_empty():
				return order
			var range_items: Array = sp.get("items", [1, 1])
			var n := randi_range(int(range_items[0]), int(range_items[1]))
			order.append_array(_mixed(singles, n))
	return order


## `n` items from `pool`, different ones first (a burger and a soda rather
## than two burgers), repeating only once every kind is used.
static func _mixed(pool: Array[String], n: int) -> Array[String]:
	var out: Array[String] = []
	var bag := pool.duplicate()
	bag.shuffle()
	for i in n:
		out.append(bag[i % bag.size()])
	return out
