class_name DroneBot
extends WaiterBot
## Nimbus Station's flying waiter: carries food from any station to the side
## counters (Platforms 2 and 3), flying straight over gaps, stations and
## tables, so no jump is ever needed. The Waiter-bot keeps the main counter.

var _propeller: Node3D


func _init() -> void:
	fly_direct = true


## Drone-bots keep the side counters stocked; table orders are for the others.
func serves_tables() -> bool:
	return false


func _ready() -> void:
	super()
	_propeller = model.find_child("propeller", true, false) as Node3D


## The open side counter with the most unmet orders (else the emptiest shelf).
func _target_counter() -> Counter:
	var best: Counter = null
	var best_score := -1.0
	for c in Counter.open_counters(get_tree()):
		if c.is_main:
			continue
		var need := 0
		for n: int in c.needed_products().values():
			need += n
		var score := need * 100.0 + (c.stock_capacity - c.stock.size())
		if score > best_score:
			best_score = score
			best = c
	return best


func _physics_process(delta: float) -> void:
	super(delta)
	if _propeller:
		_propeller.rotation.y += delta * 25.0
