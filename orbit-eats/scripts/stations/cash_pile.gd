class_name CashPile
extends Node3D
## A growing pile of cash left by paying customers. Carriers with
## `collects_cash` scoop it all up by walking onto it.
## Cash left lying around too long gets swiped: a countdown shows over the
## pile for the last few seconds, then part of it vanishes (global "cash":
## steal_seconds, steal_warning_seconds, steal_fraction). Off in the tutorial.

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
var _steal_left: float = -1.0
var _timer_label: Label3D
var _vacuum_t: float = 0.0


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
	if total <= 0:
		_steal_left = _steal_seconds(BalanceDB.get_global("cash", {}))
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
	_steal_left = -1.0
	_show_timer(-1.0)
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


# --- Theft -------------------------------------------------------------------

func _process(delta: float) -> void:
	if total <= 0:
		return
	var cfg: Dictionary = BalanceDB.get_global("cash", {})
	if GameState.is_unlocked("cash_vacuum"):
		_show_timer(-1.0)
		_vacuum_t += delta
		if _vacuum_t >= float(cfg.get("vacuum_seconds", 6.0)):
			_vacuum_t = 0.0
			_vacuum_collect()
		return
	if _steal_left < 0.0 or not GameState.penalties_active():
		return
	_steal_left -= delta
	var warn := float(cfg.get("steal_warning_seconds", 15.0))
	_show_timer(_steal_left if _steal_left <= warn else -1.0)
	if _steal_left <= warn:
		# Shown once ever, before the first theft can happen.
		EventBus.onboarding_hint.emit("cash_theft_warn", "Quick! Cash left lying around gets swiped when its red timer hits zero. Walk over it to grab it!")
	if _steal_left <= 0.0:
		_steal(cfg)


## Seconds until this pile gets swiped (-1 when empty or off).
func seconds_until_stolen() -> float:
	return _steal_left if total > 0 else -1.0


func _show_timer(seconds: float) -> void:
	if seconds < 0.0:
		if _timer_label:
			_timer_label.visible = false
		return
	if _timer_label == null:
		_timer_label = Label3D.new()
		_timer_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_timer_label.no_depth_test = true
		_timer_label.fixed_size = false
		_timer_label.pixel_size = 0.006
		_timer_label.font_size = 96
		_timer_label.outline_size = 24
		_timer_label.modulate = Color("#FF5A5F")
		_timer_label.outline_modulate = Color(0.1, 0.05, 0.15)
		_timer_label.position = pile_offset + Vector3(0, 1.0, 0)
		add_child(_timer_label)
	_timer_label.visible = true
	_timer_label.text = "%ds" % ceili(seconds)
	var pulse := 1.0 + 0.12 * absf(sin(seconds * PI))
	_timer_label.scale = Vector3.ONE * pulse


## A sneaky alien grabs part of the pile.
func _steal(cfg: Dictionary) -> void:
	var amount := clampi(roundi(total * float(cfg.get("steal_fraction", 0.5))), 1, total)
	total -= amount
	_remember()
	var keep := mini(max_visible, ceili(float(total) / float(bill_value))) if total > 0 else 0
	while _bills.size() > keep:
		var bill: Node3D = _bills.pop_back()
		var tw := bill.create_tween().set_parallel()
		tw.tween_property(bill, "position", bill.position + Vector3(randf_range(-1.5, 1.5), 3.5, randf_range(-1.5, 1.5)), 0.6) \
			.set_ease(Tween.EASE_IN)
		tw.tween_property(bill, "rotation:y", bill.rotation.y + 6.0, 0.6)
		tw.chain().tween_callback(_recycle.bind(bill))
	FloatingText.spawn(get_parent(), global_position + pile_offset + Vector3.UP * 1.6, "Swiped! -%s" % MenuPanel.money(amount), Color("#FF5A5F"), 60)
	EventBus.sfx_requested.emit("sad")
	EventBus.cash_stolen.emit(amount, global_position)
	EventBus.onboarding_hint.emit("cash_theft", "Some cash got swiped! Collect it sooner, or buy the Cash Vacuum to collect it for you.")
	_show_timer(-1.0)
	_steal_left = _steal_seconds(cfg) if total > 0 else -1.0


## The Cash Vacuum unlock: the pile whooshes up into the credits by itself.
func _vacuum_collect() -> void:
	var amount := total
	total = 0
	_steal_left = -1.0
	_remember()
	for bill in _bills:
		var tw := bill.create_tween().set_parallel()
		tw.tween_property(bill, "position", bill.position + Vector3(0, 2.5, 0), 0.35).set_ease(Tween.EASE_IN)
		tw.tween_property(bill, "scale", Vector3.ONE * 0.2, 0.35)
		tw.chain().tween_callback(func() -> void:
			bill.scale = Vector3.ONE
			_recycle(bill))
	_bills.clear()
	GameState.add_credits(amount)
	EventBus.cash_collected.emit(amount, global_position)
	EventBus.sfx_requested.emit("coin")
	FloatingText.spawn(get_parent(), global_position + pile_offset + Vector3.UP * 1.4, "+%s" % MenuPanel.money(amount))


## Seconds before uncollected cash is swiped (planets can be gentler).
static func _steal_seconds(cfg: Dictionary) -> float:
	var planet: Dictionary = BalanceDB.get_planet_value("penalties", {})
	return float(planet.get("steal_seconds", cfg.get("steal_seconds", 45.0)))
