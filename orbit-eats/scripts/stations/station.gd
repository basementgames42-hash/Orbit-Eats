class_name Station
extends Node3D
## One script for every food station; the variant comes from `station_id`
## in the planet config (product, production time, pile capacity, inputs...).
## Combo stations take input items in their InputZone and assemble them.

@export var station_id: String = "grill"
## Which side of the pickup zone the upgrade pad sits on (-1 left, +1 right).
@export_enum("Left:-1", "Right:1") var upgrade_pad_side: int = -1

@onready var visual_root: Node3D = $Visual
@onready var pile_root: Node3D = $Pile
@onready var zone: CarrierZone = $PickupZone
@onready var input_zone: CarrierZone = $InputZone
@onready var input_root: Node3D = $InputPile
@onready var body: StaticBody3D = $Body
@onready var progress_bar: MeshInstance3D = $ProgressBar
@onready var locked_tile: Node3D = $LockedTile
@onready var upgrade_pad: UnlockPad = $UpgradePad

var product_id: String = ""
var base_time: float = 3.0
var production_time: float = 3.0
var capacity: int = 6
var inputs: Array = []          # product ids required per assembly
var input_capacity: int = 6

var pile: Array[FoodItem] = []
var input_items: Dictionary = {}  # product_id -> Array[FoodItem]
var _progress: float = 0.0
var _active: bool = false
var _cfg: Dictionary
var _cook: Node3D = null
var _cook_boost: float = 1.0
var _cook_low_fraction: float = 0.5
var _level_badge: Label3D


func _ready() -> void:
	_cfg = BalanceDB.get_station(station_id)
	if _cfg.is_empty():
		push_error("Station: no config for '%s'" % station_id)
		return
	add_to_group("stations")
	product_id = _cfg["product"]
	base_time = float(_cfg["time"])
	inputs = _cfg.get("inputs", [])
	input_capacity = int(_cfg.get("input_capacity", 6))
	for pid: String in inputs:
		input_items[pid] = [] as Array[FoodItem]
	visual_root.add_child(ModelFactory.station(station_id))
	var lt := locked_tile as MeshInstance3D
	if lt and lt.mesh is PlaneMesh:
		lt.material_override = FloorSkin.locked_material((lt.mesh as PlaneMesh).size)
	zone.carrier_tick.connect(_on_carrier_tick)
	input_zone.carrier_tick.connect(_on_input_tick)
	upgrade_pad.pad_id = GameState.station_pad_id(station_id)
	upgrade_pad.position.x = absf(upgrade_pad.position.x) * upgrade_pad_side
	upgrade_pad.drain_time = float(BalanceDB.get_global("unlock_pad", {}).get("upgrade_drain_time", -1.0))
	upgrade_pad.purchased.connect(_on_upgrade_purchased)
	EventBus.unlock_purchased.connect(_on_unlock_purchased)
	EventBus.station_upgraded.connect(_on_station_upgraded)
	EventBus.franchise_changed.connect(func() -> void:  # Hot Kitchens / Bulk Deals
		_apply_level()
		_refresh_upgrade_pad())
	Gear.changed.connect(_apply_level)  # cooking-speed gear
	_build_level_badge()
	_apply_level()
	_set_active(GameState.is_unlocked(station_id))


func _on_unlock_purchased(unlock_id: String) -> void:
	if unlock_id == station_id:
		_set_active(true)
		Juice.drop_in(visual_root, 1.2)
	if unlock_id == BalanceDB.get_planet_value("station_upgrades_after", "") or unlock_id == station_id:
		_refresh_upgrade_pad()


func _set_active(active: bool) -> void:
	_active = active
	for n: Node3D in [visual_root, pile_root, progress_bar, input_root, _level_badge]:
		n.visible = active
	locked_tile.visible = not active
	zone.visible = active
	zone.monitoring = active
	var has_inputs := active and not inputs.is_empty()
	input_zone.visible = has_inputs
	input_zone.monitoring = has_inputs
	body.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	set_physics_process(active)
	_refresh_upgrade_pad()


# --- Production ------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var can_make := pile.size() < capacity and _has_inputs()
	if can_make:
		var rate := 1.0
		if _cook and pile.size() < ceili(capacity * _cook_low_fraction):
			rate = _cook_boost
		_progress += delta * rate
		if _progress >= production_time:
			_progress = 0.0
			_produce()
	else:
		_progress = 0.0
	var t := _progress / production_time if can_make else (1.0 if pile.size() >= capacity else 0.0)
	progress_bar.scale.x = maxf(0.001, t)


func _has_inputs() -> bool:
	for pid: String in inputs:
		if (input_items[pid] as Array).is_empty():
			return false
	return true


func _produce() -> void:
	for pid: String in inputs:
		var used: FoodItem = (input_items[pid] as Array).pop_back()
		used.release()
	var item := FoodItem.spawn(product_id, pile_root)
	pile.append(item)
	item.pop_in(_pile_slot(pile.size() - 1))
	if not inputs.is_empty():
		GameState.discover_recipe(product_id)


func _pile_slot(index: int) -> Vector3:
	var col := index % 2
	var row := index / 2
	return Vector3((col - 0.5) * 0.32, row * ModelFactory.ITEM_HEIGHT, 0)


func _on_carrier_tick(carrier: Node3D) -> void:
	var stack: CarryStack = carrier.get("carry")
	if stack == null or pile.is_empty() or not stack.can_accept():
		return
	var item: FoodItem = pile.pop_back()
	stack.push(item)
	EventBus.item_picked_up.emit(item, carrier)


func _on_input_tick(carrier: Node3D) -> void:
	# Only the captain feeds combo inputs; passing robots keep their items.
	if carrier.get("is_robot"):
		return
	var stack: CarryStack = carrier.get("carry")
	if stack == null or stack.is_empty():
		return
	var wanted: Array = []
	for pid: String in inputs:
		if (input_items[pid] as Array).size() < input_capacity:
			wanted.append(pid)
	if wanted.is_empty():
		return
	var item: FoodItem = stack.take(wanted)
	if item == null:
		return
	var list: Array = input_items[item.product_id]
	list.append(item)
	var col := inputs.find(item.product_id)
	item.fly_to(input_root, Vector3((col - 0.5) * 0.34, (list.size() - 1) * ModelFactory.ITEM_HEIGHT, 0))


func pile_count() -> int:
	return pile.size()


func is_active() -> bool:
	return _active


## Where a Cook-bot stands: beside the pickup zone, opposite the upgrade pad.
func cook_spot() -> Vector3:
	return to_global(Vector3(-1.15 * upgrade_pad_side, 0, -0.5))


## A Cook-bot standing here speeds up cooking while the pile is low.
func set_cook(cook: Node3D, boost: float, low_fraction: float) -> void:
	_cook = cook
	_cook_boost = boost
	_cook_low_fraction = low_fraction


func has_cook() -> bool:
	return _cook != null


# --- Levels ----------------------------------------------------------------

func _apply_level() -> void:
	production_time = base_time * GameState.station_time_multiplier(station_id)
	capacity = GameState.station_capacity(station_id, int(_cfg["capacity"]))
	_level_badge.text = "Lv %d" % GameState.station_level(station_id)


## A small "Lv N" tag floating above the progress bar.
func _build_level_badge() -> void:
	_level_badge = Label3D.new()
	_level_badge.name = "LevelBadge"
	_level_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_level_badge.no_depth_test = true
	_level_badge.pixel_size = 0.0052
	_level_badge.font_size = 72
	_level_badge.outline_size = 26
	_level_badge.outline_modulate = Palette.DARK
	_level_badge.modulate = Palette.CREAM
	_level_badge.position = progress_bar.position + Vector3.UP * 0.3
	add_child(_level_badge)


## Pad title: the level it buys, plus the milestone bonus if that level has one.
func _pad_title(next_level: int) -> String:
	var m := GameState.station_milestone_at(next_level)
	if m.is_empty():
		return "Lv %d" % next_level
	return "Lv %d: %s" % [next_level, m.get("label", "")]


func _refresh_upgrade_pad() -> void:
	var level := GameState.station_level(station_id)
	var gate: String = BalanceDB.get_planet_value("station_upgrades_after", "")
	var gated := not gate.is_empty() and not GameState.is_unlocked(gate)
	if not _active or gated or level >= GameState.station_max_level():
		upgrade_pad.hide_pad()
		return
	upgrade_pad.setup(GameState.station_level_cost(station_id, level), _pad_title(level + 1))
	if not upgrade_pad.visible:
		upgrade_pad.show_pad()
		EventBus.onboarding_hint.emit("station_levels",
			"Stand on the blue pad by a station to level it up. Keep standing to buy more levels!")


## The pad is fully paid: add a level. A captain still standing on it keeps
## paying into the next level straight away.
func _on_upgrade_purchased(_pad: UnlockPad) -> void:
	GameState.upgrade_station(station_id)


## Fires for pad and menu purchases alike.
func _on_station_upgraded(id: String, level: int) -> void:
	if id != station_id:
		return
	_apply_level()
	_refresh_upgrade_pad()
	var badge_tw := _level_badge.create_tween()
	_level_badge.scale = Vector3.ONE * 1.6
	badge_tw.tween_property(_level_badge, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var m := GameState.station_milestone_at(level)
	if m.is_empty():
		return
	# Milestone: a bigger celebration.
	EventBus.toast_requested.emit("%s Lv %d: %s!" % [_cfg.get("name", station_id), level, m.get("label", "")])
	EventBus.sfx_requested.emit("unlock")
	Juice.dust_puff(get_parent(), global_position, 1.0)
	visual_root.scale = Vector3(1.25, 0.7, 1.25)
	visual_root.create_tween().tween_property(visual_root, "scale", Vector3.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
