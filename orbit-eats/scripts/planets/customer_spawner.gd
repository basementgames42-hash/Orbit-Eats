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
	_timer = current_interval() * 0.5  # first customer arrives quickly


func current_interval() -> float:
	var cfg: Dictionary = BalanceDB.get_planet_value("spawn_interval", {"start": 6.0, "end": 6.0})
	return lerpf(float(cfg["start"]), float(cfg["end"]), GameState.planet_progress())


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = current_interval()
		spawn_customer()


func spawn_customer() -> void:
	if not counter.can_admit():
		return
	var pick := _pick_species_and_order()
	if pick.is_empty():
		return
	var c: Customer = Pools.acquire(CUSTOMER_SCENE, self)
	var spawn_pos := spawn_point.global_position + Vector3(randf_range(-0.6, 0.6), 0, 0)
	c.start(pick["species"], pick["order"], spawn_pos, entry_point.global_position, spawn_point.global_position)
	c.despawned.connect(func(cust: Customer) -> void: Pools.release(cust))
	counter.admit(c)


## Returns {"species": id, "order": Array[String]} or {} if nobody can order.
func _pick_species_and_order() -> Dictionary:
	var candidates: Array[Dictionary] = []
	for sp: Dictionary in BalanceDB.get_all_species():
		var gate: Variant = sp.get("unlock_after")
		if gate != null and not GameState.is_unlocked(str(gate)):
			continue
		if not _build_order(sp).is_empty():
			candidates.append(sp)
	if candidates.is_empty():
		return {}
	var sp := _weighted_pick(candidates)
	return {"species": sp["id"], "order": _build_order(sp)}


func _weighted_pick(options: Array[Dictionary]) -> Dictionary:
	var total := 0.0
	for o in options:
		total += float(o.get("weight", 1.0))
	var roll := randf() * total
	for o in options:
		roll -= float(o.get("weight", 1.0))
		if roll <= 0.0:
			return o
	return options.back()


## Builds an order for a species from what the diner can make right now.
##  "single": one item.  "any": items[min..max] random single items.
##  "combo": a combo product if its station is open, otherwise its parts
##           (e.g. burger + fries before the Moon Meal is discovered).
func _build_order(sp: Dictionary) -> Array[String]:
	var products := GameState.available_products()
	var singles: Array[String] = []
	for pid in products:
		if not BalanceDB.get_product(pid).has("combo"):
			singles.append(pid)
	var order: Array[String] = []
	match sp.get("orders", "single"):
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
		_:
			if singles.is_empty():
				return order
			var range_items: Array = sp.get("items", [1, 1])
			var n := randi_range(int(range_items[0]), int(range_items[1]))
			for i in n:
				order.append(singles.pick_random())
	return order
