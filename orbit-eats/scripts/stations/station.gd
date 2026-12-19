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
## Production speed set by a planet twist (sandstorm burial, power cuts, truffle boosts).
var twist_rate: float = 1.0
var _dress: StallDress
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
	_dress = StallDress.new()
	add_child(_dress)
	_dress.setup(self)
	var lt := locked_tile as MeshInstance3D
	if lt and lt.mesh is PlaneMesh:
		lt.material_override = FloorSkin.locked_material((lt.mesh as PlaneMesh).size)
	zone.carrier_tick.connect(_on_carrier_tick)
	input_zone.carrier_tick.connect(_on_input_tick)
	# Station levels are bought in the Upgrades menu; the old floor pad goes.
	upgrade_pad.queue_free()
	upgrade_pad = null
	EventBus.unlock_purchased.connect(_on_unlock_purchased)
	EventBus.station_upgraded.connect(_on_station_upgraded)
	Gear.changed.connect(_apply_level)  # cooking-speed gear
	_build_progress_bar()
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
	if _trim:
		_trim.visible = active and not _trim_tier(GameState.station_level(station_id)).is_empty()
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
		var rate := twist_rate
		if _cook and pile.size() < ceili(capacity * _cook_low_fraction):
			rate = twist_rate * _cook_boost
		_progress += delta * rate
		if _progress >= production_time:
			_progress = 0.0
			_produce()
	else:
		_progress = 0.0
	var t := _progress / production_time if can_make else (1.0 if pile.size() >= capacity else 0.0)
	_bar_mat.set_shader_parameter("fill", t)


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
	if _dress:
		_dress.bounce(visual_root)
	if not inputs.is_empty():
		GameState.discover_recipe(product_id)


## Gloop Bayou: a frog grabs the top item off the pile. Returns its product id ("" if none).
func steal_item() -> String:
	if pile.is_empty():
		return ""
	var item: FoodItem = pile.pop_back()
	var pid := item.product_id
	item.release()
	return pid


## The frog was caught: the item goes back on the pile (if there is room).
func give_back_item() -> void:
	if pile.size() >= int(_cfg.get("capacity", 6)):
		return
	var item := FoodItem.spawn(product_id, pile_root)
	pile.append(item)
	item.pop_in(_pile_slot(pile.size() - 1))


## Food sits in a neat 3 x 2 grid on the station top, then a second layer,
## instead of two tall wobbly towers.
func _pile_slot(index: int) -> Vector3:
	var layer := index / 6
	var i := index % 6
	var col := i % 3
	var row := i / 3
	return Vector3((col - 1) * 0.3, layer * ModelFactory.ITEM_HEIGHT, (row - 0.5) * 0.26)


var _bar_mat: ShaderMaterial


## The cooking bar: a rounded pill that faces the camera (was a thin box).
func _build_progress_bar() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.16)
	progress_bar.mesh = q
	_bar_mat = ShaderMaterial.new()
	_bar_mat.shader = preload("res://assets/shaders/station_bar.gdshader")
	_bar_mat.set_shader_parameter("size", q.size)
	progress_bar.set_surface_override_material(0, null)
	progress_bar.material_override = _bar_mat
	progress_bar.scale = Vector3.ONE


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


## Where a Cook-bot stands: beside the pickup zone.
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
	_update_trim(GameState.station_level(station_id))


## A small "Lv N" tag floating above the progress bar.
func _build_level_badge() -> void:
	_level_badge = Label3D.new()
	_level_badge.name = "LevelBadge"
	_level_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_level_badge.no_depth_test = true
	# Draw after the food piles, progress bar and other see-through bits so
	# it is never cut off by them.
	_level_badge.render_priority = 10
	_level_badge.outline_render_priority = 9
	_level_badge.double_sided = true
	_level_badge.pixel_size = 0.0052
	_level_badge.font_size = 72
	_level_badge.outline_size = 26
	_level_badge.outline_modulate = Palette.DARK
	_level_badge.modulate = Palette.CREAM
	_level_badge.position = progress_bar.position + Vector3.UP * 0.42
	add_child(_level_badge)


## Once a station can level up, point the player at the Upgrades menu (once).
func _refresh_upgrade_pad() -> void:
	var gate: String = BalanceDB.get_planet_value("station_upgrades_after", "")
	var gated := not gate.is_empty() and not GameState.is_unlocked(gate)
	if _active and not gated and GameState.station_level(station_id) < GameState.station_max_level():
		EventBus.onboarding_hint.emit("station_levels",
			"Level up your stations in Upgrades: every level makes their food worth more!")


## Fires for every level bought.
func _on_station_upgraded(id: String, level: int) -> void:
	if id != station_id:
		return
	_apply_level()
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
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 2.6, "Lv %d! %s" % [level, m.get("label", "")], Palette.COIN_GOLD, 84)
	EventBus.camera_shake.emit(0.12)
	_sparkle_burst()
	var tier := _trim_tier(level)
	if not tier.is_empty() and int(tier["level"]) == level:
		EventBus.toast_requested.emit("%s earned its %s trim!" % [_cfg.get("name", station_id), tier.get("name", "new")])
	visual_root.scale = Vector3(1.25, 0.7, 1.25)
	visual_root.create_tween().tween_property(visual_root, "scale", Vector3.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Mastery trims -----------------------------------------------------------------

var _trim: MeshInstance3D


## The highest trim tier reached at `level` (global station_levels "trims"), or {}.
func _trim_tier(level: int) -> Dictionary:
	var best := {}
	for t: Dictionary in BalanceDB.get_global("station_levels", {}).get("trims", []):
		if level >= int(t["level"]):
			best = t
	return best


## A ring around the station's base: silver at Lv 25, gold at Lv 50, glowing at Lv 100.
func _update_trim(level: int) -> void:
	var tier := _trim_tier(level)
	if tier.is_empty():
		if _trim:
			_trim.visible = false
		return
	if _trim == null:
		_trim = MeshInstance3D.new()
		_trim.name = "Trim"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.95
		torus.outer_radius = 1.12
		torus.rings = 32
		torus.ring_segments = 6
		_trim.mesh = torus
		_trim.scale = Vector3(1.0, 0.35, 1.0)
		_trim.position = Vector3(0, 0.04, 0)
		_trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_trim)
	_trim.visible = _active
	_trim.material_override = Palette.mat(Color(str(tier["color"])), float(tier.get("glow", 0.0)), 0.3)


## Gold sparkles bursting up from the station (milestones).
func _sparkle_burst() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 28
	p.lifetime = 1.0
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -7, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = Palette.mat(Palette.COIN_GOLD, 2.0)
	p.mesh = mesh
	p.position = Vector3.UP * 1.0
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
