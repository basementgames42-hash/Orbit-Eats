class_name Table
extends Node3D
## Dining table with two seats. Seated customers eat here and leave their
## (bonus) payment as a cash pile on the tabletop.

@export var table_id: String = "table_1"

@onready var visual_root: Node3D = $Visual
@onready var locked_tile: Node3D = $LockedTile
@onready var body: StaticBody3D = $Body
@onready var seats_root: Node3D = $Seats
@onready var food_root: Node3D = $Food
@onready var cash_pile: CashPile = $CashPile

var active: bool = false
var _occupants: Array = []      # Customer or null, per seat
var _food: Array = []           # Array[FoodItem] per seat


func _ready() -> void:
	add_to_group("tables")
	visual_root.add_child(ModelFactory.table())
	var lt := locked_tile as MeshInstance3D
	if lt and lt.mesh is PlaneMesh:
		lt.material_override = FloorSkin.locked_material((lt.mesh as PlaneMesh).size)
	for i in seats_root.get_child_count():
		_occupants.append(null)
		_food.append([])
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == table_id:
			_set_active(true, true))
	_set_active(GameState.is_unlocked(table_id), false)


func _set_active(value: bool, animate: bool) -> void:
	active = value
	visual_root.visible = value
	locked_tile.visible = not value
	cash_pile.visible = value
	cash_pile.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	body.process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	if value and animate:
		Juice.drop_in(visual_root, 0.9)


func free_seat_index() -> int:
	if not active:
		return -1
	for i in _occupants.size():
		if _occupants[i] == null:
			return i
	return -1


func reserve_seat(index: int, customer: Node3D) -> void:
	_occupants[index] = customer


## Where a Busser-bot stands to scoop the cash: the free side facing `from`.
func busser_spot(from: Vector3) -> Vector3:
	var side := 1.0 if from.z >= global_position.z else -1.0
	return global_position + Vector3(0, 0, 1.1 * side)


func seat_position(index: int) -> Vector3:
	return (seats_root.get_child(index) as Node3D).global_position


## Frees a reserved seat without paying (a table customer who gave up).
func release_seat(index: int) -> void:
	if index >= 0 and index < _occupants.size():
		_occupants[index] = null


## Where a Waiter-bot stands to hand food to the customer in a seat: just
## beside the seat, along the table edge.
func serve_spot(index: int) -> Vector3:
	var seat := seat_position(index)
	var out := seat - global_position
	out.y = 0.0
	if out.length() < 0.01:
		out = Vector3.BACK
	var side := out.normalized().cross(Vector3.UP)
	return seat + side * 0.85 + out.normalized() * 0.2


func place_food(index: int, product_ids: Array) -> void:
	var seat := seats_root.get_child(index) as Node3D
	var toward := (global_position - seat.global_position)
	toward.y = 0.0
	toward = toward.normalized()
	var items: Array = _food[index]
	for i in product_ids.size():
		var item := FoodItem.spawn(product_ids[i], food_root)
		var spot := food_root.to_local(seat.global_position + toward * 0.55)
		item.pop_in(Vector3(spot.x, i * ModelFactory.ITEM_HEIGHT, spot.z + (i % 2) * 0.05))
		items.append(item)


## Customer finished eating: clear their food, leave the cash, free the seat.
func finish_seat(index: int, payment: int) -> void:
	for item: FoodItem in _food[index]:
		item.release()
	(_food[index] as Array).clear()
	_occupants[index] = null
	cash_pile.add(payment)
