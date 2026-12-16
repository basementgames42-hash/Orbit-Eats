class_name Counter
extends Node3D
## Order counter: a shelf of stock items, a customer queue and a serve zone.
## Carriers standing in the serve zone drop their items onto the shelf; while
## a server (captain or Cashier-bot) is present, the front customer is served
## from the shelf.

@export var wait_spots_path: NodePath
@export var dining_path: NodePath
## Planets with several counters (Nimbus Station): side counters stay closed
## until `unlock_id` is bought; the main counter is the one Waiter-bots stock.
@export var unlock_id: String = ""
@export var is_main: bool = true
## Optional customer dock for this counter (else the CustomerSpawner's own).
@export var spawn_point_path: NodePath
@export var entry_point_path: NodePath
## Where the trash bin sits, relative to the counter (kitchen side).
@export var trash_offset: Vector3 = Vector3(3.6, 0, -0.9)
## Small side counters (Nimbus Station) can share the main counter's bin.
@export var has_trash_bin: bool = false  # removed: the counter clears unwanted food itself

@onready var stock_root: Node3D = $Stock
@onready var serve_zone: CarrierZone = $ServeZone
@onready var queue_spots_root: Node3D = $QueueSpots
@onready var cash_pile: CashPile = $CashPile
@onready var cashier_marker: Node3D = $CashierSpot
@onready var heat_lamp: Node3D = $HeatLamp

var stock: Array[FoodItem] = []
var stock_capacity: int = 12
var serve_interval: float = 0.25

var queue: Array[Customer] = []
var waiting: Array[Customer] = []
var _queue_spots: Array[Vector3] = []
var _wait_spots: Array[Vector3] = []
var _serve_timer: float = 0.0
var _dining: Dining
## Heat Lamp (hot food twist): items waiting on the shelf stop cooling.
var has_heat_lamp: bool = false


func _ready() -> void:
	add_to_group("counter")
	var art := ModelFactory.glb("counter")
	if art:
		for c in $Visual.get_children():
			c.visible = false
		$Visual.add_child(art)
	_dress_counter()
	var cfg: Dictionary = BalanceDB.get_global("counter", {})
	stock_capacity = int(cfg.get("stock_capacity", stock_capacity))
	serve_interval = float(cfg.get("serve_interval", serve_interval))
	var max_queue := int(cfg.get("queue_spots", 3))
	for m: Node3D in queue_spots_root.get_children():
		if _queue_spots.size() < max_queue:
			_queue_spots.append(m.global_position)
	var wait_root := get_node_or_null(wait_spots_path)
	if wait_root:
		var max_wait := int(cfg.get("outside_wait_spots", 4))
		for m: Node3D in wait_root.get_children():
			if _wait_spots.size() < max_wait:
				_wait_spots.append(m.global_position)
	serve_zone.carrier_tick.connect(_on_carrier_tick)
	if has_trash_bin:
		_build_trash_bin()
	_dining = get_node_or_null(dining_path)
	_set_heat_lamp(GameState.is_unlocked("heat_lamp"), false)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == "heat_lamp":
			_set_heat_lamp(true, true)
		elif id == unlock_id and not unlock_id.is_empty():
			_set_open(true)
			Juice.drop_in($Visual, 1.2))
	_set_open(is_open())


## True when customers can use this counter.
func is_open() -> bool:
	return unlock_id.is_empty() or GameState.is_unlocked(unlock_id)


func _set_open(open: bool) -> void:
	visible = open
	serve_zone.monitoring = open
	if trash_zone:
		trash_zone.monitoring = open
	cash_pile.visible = open
	$Body.process_mode = Node.PROCESS_MODE_INHERIT if open else Node.PROCESS_MODE_DISABLED
	set_physics_process(open)


# --- Diner dressing ------------------------------------------------------------
# Retro details on the counter (3.2 m body, top at 1.03 m; customers face +Z):
# a checkered kick band with chrome trim, a neon strip on the top's edge, a
# round EATS badge, and a cash register, service bell and sauce bottles on the
# ends of the top, clear of the stock in the middle.

const BODY_W := 3.2
const FRONT_Z := 0.452
const TOP_Y := 1.03


func _dress_counter() -> void:
	var v: Node3D = $Visual
	var chrome := _mat(Palette.CHROME, 0.25, 0.6)
	# Checkered kick band.
	var kick := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(BODY_W - 0.02, 0.14)
	kick.mesh = quad
	var checker := StandardMaterial3D.new()
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Palette.DARK)
	img.set_pixel(1, 1, Palette.DARK)
	img.set_pixel(1, 0, Palette.CREAM)
	img.set_pixel(0, 1, Palette.CREAM)
	checker.albedo_texture = ImageTexture.create_from_image(img)
	checker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	checker.uv1_scale = Vector3(22, 1, 1)
	checker.roughness = 0.7
	kick.material_override = checker
	kick.position = Vector3(0, 0.08, FRONT_Z + 0.004)
	v.add_child(kick)
	_add_box(v, Vector3(BODY_W + 0.02, 0.03, 0.03), Vector3(0, 0.165, FRONT_Z), chrome)
	_add_box(v, Vector3(BODY_W + 0.02, 0.02, 0.03), Vector3(0, 0.01, FRONT_Z), chrome)
	# Neon strip glowing along the front edge of the top.
	var neon := StandardMaterial3D.new()
	neon.albedo_color = Color("#7FE7FF")
	neon.emission_enabled = true
	neon.emission = Color("#5AD8FF")
	neon.emission_energy_multiplier = 2.2
	_add_box(v, Vector3(3.34, 0.022, 0.016), Vector3(0, 0.995, 0.532), neon).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Round badge on the front.
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.17
	rm.bottom_radius = 0.17
	rm.height = 0.03
	rm.radial_segments = 28
	rim.mesh = rm
	rim.material_override = chrome
	rim.rotation.x = PI / 2.0
	rim.position = Vector3(0, 0.36, FRONT_Z + 0.015)
	v.add_child(rim)
	var face := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.14
	fm.bottom_radius = 0.14
	fm.height = 0.03
	fm.radial_segments = 28
	face.mesh = fm
	face.material_override = _mat(Palette.CREAM)
	face.rotation.x = PI / 2.0
	face.position = rim.position + Vector3(0, 0, 0.008)
	v.add_child(face)
	var word := Label3D.new()
	word.text = "EATS"
	word.font_size = 64
	word.pixel_size = 0.0019
	word.outline_size = 0
	word.modulate = Palette.DINER_RED
	word.double_sided = false
	word.position = face.position + Vector3(0, 0, 0.018)
	v.add_child(word)
	# Cash register on the left end.
	var reg := Node3D.new()
	reg.position = Vector3(-1.32, TOP_Y, -0.02)
	v.add_child(reg)
	var slate := _mat(Color("#3A3F55"), 0.6)
	_add_box(reg, Vector3(0.42, 0.16, 0.36), Vector3(0, 0.08, 0), slate)
	_add_box(reg, Vector3(0.40, 0.03, 0.02), Vector3(0, 0.06, 0.18), _mat(Palette.COIN_GOLD, 0.4, 0.3))
	var keys := _add_box(reg, Vector3(0.34, 0.03, 0.18), Vector3(0, 0.17, 0.06), _mat(Palette.CREAM))
	keys.rotation.x = 0.25
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color("#8CF5B0")
	screen_mat.emission_enabled = true
	screen_mat.emission = Color("#5CE59A")
	screen_mat.emission_energy_multiplier = 1.4
	var head := _add_box(reg, Vector3(0.26, 0.14, 0.05), Vector3(0, 0.27, -0.1), slate)
	head.rotation.x = -0.35
	var screen := _add_box(head, Vector3(0.2, 0.08, 0.01), Vector3(0, 0.0, 0.03), screen_mat)
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(reg, Vector3(0.05, 0.12, 0.05), Vector3(0, 0.2, -0.1), slate)
	# Service bell and sauce bottles on the right end.
	var bell := Node3D.new()
	bell.position = Vector3(1.2, TOP_Y, 0.24)
	v.add_child(bell)
	var plate := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.1
	pm.bottom_radius = 0.11
	pm.height = 0.025
	plate.mesh = pm
	plate.material_override = _mat(Palette.DARK, 0.5)
	plate.position.y = 0.012
	bell.add_child(plate)
	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.085
	dm.height = 0.17
	dm.is_hemisphere = true
	dome.mesh = dm
	dome.material_override = _mat(Palette.COIN_GOLD, 0.2, 0.7)
	dome.position.y = 0.025
	bell.add_child(dome)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.022
	km.height = 0.044
	knob.mesh = km
	knob.material_override = _mat(Palette.COIN_GOLD, 0.2, 0.7)
	knob.position.y = 0.115
	bell.add_child(knob)
	for i in 2:
		var bottle := Node3D.new()
		bottle.position = Vector3(1.36 + i * 0.13, TOP_Y, -0.18)
		v.add_child(bottle)
		var col := Palette.DINER_RED if i == 0 else Color("#F2C230")
		var body := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.045
		bm.bottom_radius = 0.05
		bm.height = 0.2
		bm.radial_segments = 12
		body.mesh = bm
		body.material_override = _mat(col, 0.5)
		body.position.y = 0.1
		bottle.add_child(body)
		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.008
		cm.bottom_radius = 0.035
		cm.height = 0.07
		cm.radial_segments = 10
		cap.mesh = cm
		cap.material_override = _mat(Palette.CREAM)
		cap.position.y = 0.235
		bottle.add_child(cap)


func _mat(color: Color, roughness: float = 0.75, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _add_box(parent: Node3D, box_size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


## Customer dock: [spawn, entry] positions, or [] to use the spawner's.
func dock() -> Array[Vector3]:
	var sp := get_node_or_null(spawn_point_path) as Node3D
	var en := get_node_or_null(entry_point_path) as Node3D
	if sp == null or en == null:
		return []
	return [sp.global_position, en.global_position]


## The counter Waiter-bots and the tutorial use (the first main one).
static func main_counter(tree: SceneTree) -> Counter:
	for c in tree.get_nodes_in_group("counter"):
		if (c as Counter).is_main:
			return c
	return tree.get_first_node_in_group("counter") as Counter


## Open counters, main first.
static func open_counters(tree: SceneTree) -> Array[Counter]:
	var out: Array[Counter] = []
	for c in tree.get_nodes_in_group("counter"):
		var counter := c as Counter
		if counter.is_open():
			if counter.is_main:
				out.push_front(counter)
			else:
				out.append(counter)
	return out


func _set_heat_lamp(on: bool, animate: bool) -> void:
	has_heat_lamp = on
	heat_lamp.visible = on
	for item in stock:
		item.warmth_paused = on
	if on and animate:
		heat_lamp.scale = Vector3(1, 0.1, 1)
		create_tween().tween_property(heat_lamp, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Staff helpers ---------------------------------------------------------

func cashier_spot() -> Vector3:
	return cashier_marker.global_position


## product_id -> how many more the queue (and the line outside) still needs
## beyond what's already on the shelf.
func needed_products() -> Dictionary:
	var need: Dictionary = {}
	for c in queue + waiting:
		for pid: String in c.order:
			need[pid] = int(need.get(pid, 0)) + 1
	for item in stock:
		if need.has(item.product_id):
			need[item.product_id] -= 1
	for pid in need.keys():
		if need[pid] <= 0:
			need.erase(pid)
	return need


# --- Queue -----------------------------------------------------------------

func free_slots() -> int:
	return (_queue_spots.size() - queue.size()) + (_wait_spots.size() - waiting.size())


func can_admit() -> bool:
	return queue.size() < _queue_spots.size() or waiting.size() < _wait_spots.size()


func admit(customer: Customer) -> bool:
	if queue.size() < _queue_spots.size():
		_add_to_queue(customer)
	elif waiting.size() < _wait_spots.size():
		waiting.append(customer)
		customer.wait_outside(_wait_spots[waiting.size() - 1])
	else:
		return false
	customer.order_completed.connect(_on_order_completed)
	customer.gave_up.connect(_on_gave_up)
	return true


func _add_to_queue(customer: Customer) -> void:
	queue.append(customer)
	var idx := queue.size() - 1
	customer.join_queue(_queue_spots[idx], idx == 0)


func _remove(customer: Customer) -> void:
	queue.erase(customer)
	waiting.erase(customer)
	# Shuffle the queue forward.
	for i in queue.size():
		var c := queue[i]
		if c.state != Customer.State.ORDERING:
			c.join_queue(_queue_spots[i], i == 0)
	# Pull outside waiters in.
	while queue.size() < _queue_spots.size() and not waiting.is_empty():
		_add_to_queue(waiting.pop_front())
	for i in waiting.size():
		waiting[i].wait_outside(_wait_spots[i])


func _on_order_completed(customer: Customer, payment: int) -> void:
	GameState.mark_served(customer.species_id)
	if customer.got_toasty():
		FloatingText.spawn(get_parent(), customer.global_position + Vector3.UP * 2.2, "Toasty!", Palette.DINER_RED, 80)
		TwistManager.register_success("hot_food")
	_remove(customer)
	var seat: Dictionary = _dining.find_free_seat() if _dining else {}
	if seat.is_empty():
		cash_pile.add(payment)
		EventBus.customer_served.emit(customer.species_id, payment)
		customer.leave(true)
		return
	# Seated customers pay more, and leave the cash on their table.
	var table: Table = seat["table"]
	var seated_pay := Economy.seated_payment(payment)
	table.reserve_seat(seat["seat"], customer)
	customer.sit_at(table, seat["seat"], _dining.route_in(), _dining.route_out(), seated_pay)
	EventBus.customer_served.emit(customer.species_id, seated_pay)


func _on_gave_up(customer: Customer) -> void:
	# Groups (Penguinoids) leave together: if one gives up, the rest waiting go too.
	var leaving: Array[Customer] = [customer]
	for other in customer.group:
		if other != customer and is_instance_valid(other) and (queue.has(other) or waiting.has(other)):
			leaving.append(other)
	for c in leaving:
		EventBus.customer_left_unhappy.emit(c.species_id)
		_remove(c)
		c.leave(false)


# --- Stock & serving -------------------------------------------------------

## A carrier standing at the counter puts items on the shelf, one per tick:
##  - items customers are waiting for go first;
##  - when the shelf is full and the carrier holds something a customer
##    needs, it swaps it for a shelf item nobody wants (so a full shelf of
##    the wrong food can never block service);
##  - a full tray + full shelf with nothing wanted: the counter clears the
##    unwanted tray items (there is no trash bin any more).
func _on_carrier_tick(carrier: Node3D) -> void:
	var stack: CarryStack = carrier.get("carry")
	if stack == null or stack.is_empty():
		return
	var needed := needed_products().keys()
	if stock.size() >= stock_capacity:
		_try_swap(carrier, stack, needed)
		return
	var item := stack.take(needed)
	if item == null:
		item = stack.take()
	_put_on_shelf(item, carrier)


func _put_on_shelf(item: FoodItem, carrier: Node3D) -> void:
	if not carrier.get("is_robot"):
		EventBus.sfx_requested.emit("drop")
	item.warmth_paused = has_heat_lamp
	stock.append(item)
	item.fly_to(stock_root, _stock_slot(stock.size() - 1))


func _try_swap(carrier: Node3D, stack: CarryStack, needed: Array) -> void:
	var holds_wanted := stack.items.any(func(it: FoodItem) -> bool: return needed.has(it.product_id))
	var spare := _unwanted_shelf_index() if holds_wanted else -1
	if spare < 0:
		# Full shelf and nothing on the tray anyone wants: clear unwanted
		# items off the tray, one per tick, so the captain is never stuck.
		if not holds_wanted and not carrier.get("is_robot"):
			var junk := stack.take()
			if junk:
				junk.fly_to(self, Vector3(0, 0.4, 0), func() -> void: junk.release())
				EventBus.sfx_requested.emit("drop")
				Analytics.log_event("item_trashed", {"product": junk.product_id})
		return
	var wanted := stack.take(needed)
	var old := stock[spare]
	stock.remove_at(spare)
	_relayout_stock()
	old.warmth_paused = false
	stack.push(old)
	_put_on_shelf(wanted, carrier)


## Index of a shelf item nobody in the queue or outside is asking for, or -1.
func _unwanted_shelf_index() -> int:
	var demand := {}
	for c in queue + waiting:
		for pid: String in c.order:
			demand[pid] = int(demand.get(pid, 0)) + 1
	var spare := -1
	for i in stock.size():
		var pid := stock[i].product_id
		if int(demand.get(pid, 0)) > 0:
			demand[pid] -= 1
		else:
			spare = i  # keep the last one found (top of the shelf)
	return spare


# --- Trash bin -------------------------------------------------------------------

var trash_zone: CarrierZone
var _trash_model: Node3D


## A bin beside the counter: the captain standing on it throws away carried
## items one at a time (unwanted ones first).
func _build_trash_bin() -> void:
	var root := Node3D.new()
	root.name = "TrashBin"
	root.position = trash_offset
	add_child(root)
	_trash_model = ModelFactory.glb("trash_bin")
	if _trash_model == null:
		_trash_model = Node3D.new()
		var can := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.34
		cm.bottom_radius = 0.28
		cm.height = 0.75
		cm.radial_segments = 16
		cm.rings = 1
		can.mesh = cm
		can.material_override = Palette.mat(Palette.CHROME)
		can.position.y = 0.375
		_trash_model.add_child(can)
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.33
		bm.bottom_radius = 0.33
		bm.height = 0.1
		bm.radial_segments = 16
		bm.rings = 1
		band.mesh = bm
		band.material_override = Palette.mat(Palette.DINER_RED)
		band.position.y = 0.5
		_trash_model.add_child(band)
		var lid := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.3
		lm.bottom_radius = 0.37
		lm.height = 0.08
		lm.radial_segments = 16
		lm.rings = 1
		lid.mesh = lm
		lid.material_override = Palette.mat(Palette.DARK)
		lid.position.y = 0.79
		lid.name = "Lid"
		_trash_model.add_child(lid)
	root.add_child(_trash_model)
	var label := Label3D.new()
	label.text = "TRASH"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.005
	label.font_size = 56
	label.outline_size = 22
	label.outline_modulate = Palette.DARK
	label.modulate = Palette.CREAM
	label.position.y = 1.15
	root.add_child(label)
	trash_zone = CarrierZone.new()
	trash_zone.name = "TrashZone"
	trash_zone.collision_layer = 0
	trash_zone.collision_mask = 2  # the captain only
	trash_zone.monitorable = false
	trash_zone.marker_color = Color(0.91, 0.28, 0.33, 0.35)
	trash_zone.active_color = Color(0.91, 0.28, 0.33, 0.7)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.0, 1.2)
	shape.shape = box
	shape.position.y = 0.5
	trash_zone.add_child(shape)
	root.add_child(trash_zone)
	trash_zone.carrier_tick.connect(_on_trash_tick)


func _on_trash_tick(carrier: Node3D) -> void:
	var stack: CarryStack = carrier.get("carry")
	if stack == null or stack.is_empty():
		return
	# Keep what customers want; throw the rest away first.
	var unwanted: Array = []
	var needed := needed_products()
	for it in stack.items:
		if not needed.has(it.product_id):
			unwanted.append(it.product_id)
	var item := stack.take(unwanted) if not unwanted.is_empty() else stack.take()
	item.fly_to(trash_zone.get_parent(), Vector3(0, 0.6, 0), func() -> void: item.release())
	EventBus.sfx_requested.emit("drop")
	var tw := _trash_model.create_tween()
	_trash_model.scale = Vector3(1.15, 0.85, 1.15)
	tw.tween_property(_trash_model, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Analytics.log_event("item_trashed", {"product": item.product_id})


func _physics_process(delta: float) -> void:
	_serve_timer += delta
	if _serve_timer < serve_interval:
		return
	_serve_timer = 0.0
	if queue.is_empty() or not serve_zone.has_server():
		return
	var front := queue[0]
	if not front.is_ready_to_order():
		return
	for i in stock.size():
		if front.needs(stock[i].product_id):
			var item := stock[i]
			stock.remove_at(i)
			_relayout_stock()
			front.receive(item)
			return


func _stock_slot(i: int) -> Vector3:
	var col := i % 4
	var layer := i / 4
	return Vector3((col - 1.5) * 0.36, layer * ModelFactory.ITEM_HEIGHT, 0)


func _relayout_stock() -> void:
	for i in stock.size():
		stock[i].fly_to(stock_root, _stock_slot(i))
