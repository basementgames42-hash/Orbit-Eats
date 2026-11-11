class_name CarryStack
extends Node3D
## A visible stack of FoodItems on a tray. Used by the captain and, later,
## by Waiter-bots. `sway` (0..1) drives the wobble while moving.

signal changed

@export var capacity: int = 3
@export var wobble_amount: float = 0.035

var items: Array[FoodItem] = []
var sway: float = 0.0
## Low gravity (0..1): items drift apart upwards and bob while floating.
var float_amount: float = 0.0
var _time: float = 0.0


func count() -> int:
	return items.size()


func is_empty() -> bool:
	return items.is_empty()


func can_accept() -> bool:
	return items.size() < capacity


func has_product(product_id: String) -> bool:
	for it in items:
		if it.product_id == product_id:
			return true
	return false


func push(item: FoodItem) -> void:
	items.append(item)
	item.fly_to(self, _slot_position(items.size() - 1))
	changed.emit()


## Removes and returns the top-most item matching any of product_ids
## (or simply the top item when product_ids is empty).
func take(product_ids: Array = []) -> FoodItem:
	for i in range(items.size() - 1, -1, -1):
		if product_ids.is_empty() or product_ids.has(items[i].product_id):
			var it: FoodItem = items[i]
			items.remove_at(i)
			_relayout()
			changed.emit()
			return it
	return null


func _slot_position(index: int) -> Vector3:
	return Vector3(0, index * ModelFactory.ITEM_HEIGHT, 0)


func _relayout() -> void:
	for i in items.size():
		if not items[i].is_flying():
			items[i].position = _slot_position(i)


func _process(delta: float) -> void:
	_time += delta
	for i in items.size():
		var it := items[i]
		if it.is_flying():
			continue
		var lean := sway * wobble_amount * float(i)
		var lift := float_amount * (float(i) * 0.09 + 0.05 + sin(_time * 5.0 + i * 1.3) * 0.04)
		lean += float_amount * 0.04 * float(i)
		it.position = _slot_position(i) + Vector3(sin(_time * 9.0 + i * 0.7) * lean, lift, cos(_time * 7.0 + i) * lean * 0.5)
