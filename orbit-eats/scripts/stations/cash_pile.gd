class_name CashPile
extends Node3D
## A growing pile of cash left by paying customers. Carriers with
## `collects_cash` scoop it all up by walking onto it.

## Lift the bills (e.g. onto a tabletop) without moving the floor zone.
@export var pile_offset: Vector3 = Vector3.ZERO
## Override the pickup zone size (zero keeps the scene's shape).
@export var zone_size: Vector3 = Vector3.ZERO

@onready var bills_root: Node3D = $Bills
@onready var zone: CarrierZone = $Zone

var total: int = 0
var bill_value: int = 5
var max_visible: int = 40
var _bills: Array[Node3D] = []
var _save_id: String = ""
var _spare: Array[Node3D] = []


func _ready() -> void:
	var cfg: Dictionary = BalanceDB.get_global("cash", {})
	bill_value = maxi(1, int(cfg.get("bill_value", bill_value)))
	max_visible = int(cfg.get("max_visible_bills", max_visible))
	bills_root.position = pile_offset
	if zone_size != Vector3.ZERO:
		var shape_node: CollisionShape3D = zone.get_node("CollisionShape3D")
		var box := BoxShape3D.new()
		box.size = zone_size
		shape_node.shape = box
		zone.rebuild_marker()
	zone.carrier_entered.connect(_try_collect)
	zone.carrier_tick.connect(_try_collect)
	# Uncollected cash survives closing the game.
	var scene := get_tree().current_scene
	_save_id = str(scene.get_path_to(self)) if scene and scene.is_ancestor_of(self) else str(get_path())
	var saved := int(GameState.cash_piles.get(_save_id, 0))
	if saved > 0:
		total = 0
		add(saved)


func add(amount: int) -> void:
	total += amount
	_remember()
	var wanted := mini(max_visible, ceili(float(total) / float(bill_value)))
	while _bills.size() < wanted:
		var bill := _get_bill()
		var target := _slot(_bills.size())
		_bills.append(bill)
		bill.position = target + Vector3.UP * 0.8
		bill.rotation.y = randf_range(-0.2, 0.2)
		bill.create_tween().tween_property(bill, "position", target, 0.25) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _slot(i: int) -> Vector3:
	var layer := i / 4
	var col := i % 2
	var row := (i / 2) % 2
	return Vector3((col - 0.5) * 0.4, 0.04 + layer * 0.07, (row - 0.5) * 0.24)


func _try_collect(carrier: Node3D) -> void:
	if total <= 0 or not carrier.get("collects_cash"):
		return
	var amount := total
	total = 0
	_remember()
	var interval := float(BalanceDB.get_global("cash", {}).get("collect_interval", 0.03))
	for i in range(_bills.size() - 1, -1, -1):
		var bill := _bills[i]
		var delay := (_bills.size() - 1 - i) * interval
		var tw := bill.create_tween()
		tw.tween_interval(delay)
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(carrier):
				var target := bills_root.to_local(carrier.global_position + Vector3.UP * 0.9)
				bill.position = bill.position.lerp(target, t), 0.0, 1.0, 0.25)
		tw.tween_callback(_recycle.bind(bill))
	_bills.clear()
	GameState.add_credits(amount)
	EventBus.cash_collected.emit(amount, global_position)
	FloatingText.spawn(get_parent(), carrier.global_position + Vector3.UP * 1.8, "+%s%s" % [BalanceDB.get_global("currency_symbol", ""), str(amount)])


func _get_bill() -> Node3D:
	var bill: Node3D = _spare.pop_back() if not _spare.is_empty() else ModelFactory.cash_bill()
	if bill.get_parent() == null:
		bills_root.add_child(bill)
	bill.visible = true
	return bill


func _recycle(bill: Node3D) -> void:
	bill.visible = false
	_spare.append(bill)


func _remember() -> void:
	if _save_id.is_empty():
		return
	if total > 0:
		GameState.cash_piles[_save_id] = total
	else:
		GameState.cash_piles.erase(_save_id)
