class_name Customer
extends Node3D
## Alien customer. State machine:
##   WALK_IN -> (OUTSIDE ->) QUEUE -> ORDERING -> (TO_SEAT -> EATING ->) LEAVING -> despawn
## Table customers skip the counter and order from their seat:
##   WALK_IN -> TO_SEAT -> TABLE_WAIT -> EATING -> LEAVING -> despawn
## The Counter owns the queue and tells customers where to stand; the Dining
## room owns table orders, which Waiter-bots bring straight to the seat.

signal order_completed(customer: Customer, payment: int)
signal gave_up(customer: Customer)
signal despawned(customer: Customer)

enum State { IDLE, WALK_IN, OUTSIDE, QUEUE, ORDERING, TO_SEAT, EATING, LEAVING, TABLE_WAIT }

const SCENE_PATH := "res://scenes/actors/customer.tscn"

@onready var visual_root: Node3D = $Visual
var _arrive_tween: Tween
@onready var bubble: Node3D = $Bubble
@onready var bubble_bg: MeshInstance3D = $Bubble/Background
@onready var bubble_item_root: Node3D = $Bubble/Item
@onready var count_label: Label3D = $Bubble/Count

var state: State = State.IDLE
var species_id: String = ""
var species: Dictionary = {}
var order: Array[String] = []          # still needed
var full_order: Array[String] = []     # everything ordered (for payment)
var served: Array[Dictionary] = []     # {"product": id, "warm": bool} per item received
var group: Array[Customer] = []        # customers who arrived together (Penguinoids)
var patience_total: float = 40.0
var patience_left: float = 40.0
var time_at_front: float = 0.0
var outside_left: float = 0.0

var entry_pos: Vector3
var exit_pos: Vector3
var walk_speed: float = 2.2

var _path: Array[Vector3] = []
var _on_arrive: Callable = Callable()
var _species_visuals: Dictionary = {}
var _item_visuals: Dictionary = {}
var _item_counts: Dictionary = {}  # product id -> Label3D count badge
var _bob_time: float = 0.0
var _step_up: float = 0.0   # standing on something raised (boardwalks)
const SEAT_REACH := 1.6     # how far a seat or the door may be from the floor map
var _bubble_mat: ShaderMaterial
var _table: Table
var _seat: int = -1
var _seat_payment: int = 0
## Complained that the wait is too long (pays less when finally served).
var complained: bool = false
var _eat_left: float = 0.0
var _route_out: Array[Vector3] = []
var _floats: bool = false  # Floatlings drift instead of walking
var _orders_at_table: bool = false
## The Waiter-bot bringing this table order (so two bots don't both go).
var claimed_by: Node = null


func _ready() -> void:
	_bubble_mat = (bubble_bg.material_override as ShaderMaterial).duplicate()
	bubble_bg.material_override = _bubble_mat
	bubble_bg.mesh = bubble_bg.mesh.duplicate()  # each bubble sizes its own quad
	count_label.visible = false  # each food gets its own badge now


func start(p_species_id: String, p_order: Array[String], spawn_pos: Vector3, p_entry: Vector3, p_exit: Vector3) -> void:
	species_id = p_species_id
	species = BalanceDB.get_species(species_id)
	order = p_order.duplicate()
	full_order = p_order.duplicate()
	served.clear()
	complained = false
	patience_total = float(species.get("patience", 40.0))
	patience_left = patience_total
	time_at_front = 0.0
	walk_speed = float(species.get("walk_speed", BalanceDB.get_global("customer_walk_speed", 2.2)))
	entry_pos = p_entry
	exit_pos = p_exit
	global_position = spawn_pos
	_show_species()
	_floats = bool(species.get("floats", false))
	visual_root.scale = Vector3.ONE
	bubble.visible = false
	_orders_at_table = false
	claimed_by = null
	state = State.WALK_IN
	_arrive_fx()


## A tidy entrance: a soft poof and a springy pop-in instead of just
## appearing. On sky planets (cloud docks) they drift down out of the sky.
func _arrive_fx() -> void:
	if _arrive_tween:
		_arrive_tween.kill()
	scale = Vector3.ONE * 0.05
	_arrive_tween = create_tween().set_parallel(true)
	_arrive_tween.tween_property(self, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if BalanceDB.get_planet_value("sky_deck", {}).has("docks"):
		var land := global_position
		global_position = land + Vector3(0, 2.6, 0)
		_arrive_tween.tween_property(self, "global_position:y", land.y, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_poof(global_position)


## Shrink away with a poof when leaving (instead of vanishing).
func _depart_fx(done: Callable) -> void:
	if _arrive_tween:
		_arrive_tween.kill()
	_poof(global_position)
	_arrive_tween = create_tween()
	_arrive_tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_arrive_tween.tween_callback(func() -> void:
		scale = Vector3.ONE
		done.call())


func _poof(at: Vector3) -> void:
	var host := get_parent()
	if host == null or not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 10
	p.lifetime = 0.55
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3.ZERO
	p.damping_min = 2.0
	p.damping_max = 3.0
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 12
	sm.rings = 6
	sm.material = Palette.mat(Color(0.98, 0.96, 1.0), 0.15, 1.0)
	p.mesh = sm
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(p)
	p.global_position = at + Vector3(0, 0.4, 0)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _show_species() -> void:
	for v: Node3D in _species_visuals.values():
		v.visible = false
	if not _species_visuals.has(species_id):
		var v := ModelFactory.species(species_id)
		ModelFactory.make_character(v)
		visual_root.add_child(v)
		_species_visuals[species_id] = v
	_species_visuals[species_id].visible = true


# --- Commands from the Counter --------------------------------------------

func join_queue(spot: Vector3, is_front: bool) -> void:
	state = State.QUEUE
	_walk(spot, func() -> void:
		_face(Vector3.FORWARD)
		if is_front:
			_begin_ordering())


func wait_outside(spot: Vector3) -> void:
	state = State.OUTSIDE
	outside_left = float(BalanceDB.get_global("counter", {}).get("outside_wait_time", 20.0))
	_walk(spot, func() -> void: _face(Vector3.FORWARD))


func is_ready_to_order() -> bool:
	return state == State.ORDERING and _path.is_empty()


func needs(product_id: String) -> bool:
	return order.has(product_id)


func receive(item: FoodItem) -> void:
	order.erase(item.product_id)
	var state_snapshot := item.serve_state()
	state_snapshot["product"] = item.product_id
	state_snapshot["hot"] = item.hot
	served.append(state_snapshot)
	item.fly_to(self, Vector3(0, 1.0, 0), item.release)
	_refresh_bubble()
	if order.is_empty():
		var payment := Economy.customer_payment(species, served, time_at_front)
		if complained:
			var mult := float(_complaint_cfg().get("late_pay_multiplier", 0.75))
			payment = maxi(1, roundi(payment * mult))
			FloatingText.spawn(get_parent(), global_position + Vector3(0, 2.4, 0), "Late! -%d%%" % roundi((1.0 - mult) * 100.0), Palette.DINER_RED, 56)
		order_completed.emit(self, payment)


## True if at least one hot item in the order was served warm.
func got_toasty() -> bool:
	for s in served:
		if s.get("hot", false) and s.get("warm", false):
			return true
	return false


func leave(happy: bool, via: Array[Vector3] = []) -> void:
	state = State.LEAVING
	if species.has("inflate"):
		create_tween().tween_property(visual_root, "scale", Vector3.ONE, 0.3)
	bubble.visible = false
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 1.4,
		"♥" if happy else "☹", Palette.DINER_RED if happy else Palette.CHROME, 140)
	_walk(exit_pos, func() -> void:
		state = State.IDLE
		_depart_fx(func() -> void: despawned.emit(self)), via)


## Take the order to a table (seat already reserved), eat, then pay there.
func sit_at(table: Table, seat: int, route_in: Array[Vector3], route_out: Array[Vector3], payment: int) -> void:
	state = State.TO_SEAT
	bubble.visible = false
	_table = table
	_seat = seat
	_seat_payment = payment
	_route_out = route_out
	_walk(table.seat_position(seat), _on_seated, route_in)


## Table service: walk to the reserved seat and order from there.
func order_at_table(table: Table, seat: int, route_in: Array[Vector3], route_out: Array[Vector3]) -> void:
	state = State.TO_SEAT
	_orders_at_table = true
	_table = table
	_seat = seat
	_route_out = route_out
	_walk(table.seat_position(seat), _on_table_seated, route_in)


func _on_table_seated() -> void:
	state = State.TABLE_WAIT
	_face(_table.global_position - global_position)
	# Robots need longer than the counter, so table patience is longer.
	patience_total *= float(BalanceDB.get_planet_value("seating", {}).get("table_patience_multiplier", 2.0))
	patience_left = patience_total
	_begin_ordering(State.TABLE_WAIT)


## True while seated at a table waiting for food.
func is_waiting_at_table() -> bool:
	return state == State.TABLE_WAIT and _path.is_empty() and not order.is_empty()


## The table order is complete: eat, then leave the payment on the table.
func eat_at_table(payment: int) -> void:
	bubble.visible = false
	_seat_payment = payment
	_on_seated()


## A table customer who gave up: free the seat and walk out.
func leave_table() -> void:
	if _table:
		_table.release_seat(_seat)
	_table = null
	_seat = -1
	leave(false, _route_out)


## Where a Waiter-bot stands to hand food over (beside the seat).
func table_serve_spot() -> Vector3:
	if _table == null:
		return global_position
	return _table.serve_spot(_seat)


func _on_seated() -> void:
	state = State.EATING
	_face(_table.global_position - global_position)
	_eat_left = float(BalanceDB.get_planet_value("seating", {}).get("eat_time", 6.0))
	_table.place_food(_seat, full_order)


# --- Internals -------------------------------------------------------------

func _begin_ordering(new_state: State = State.ORDERING) -> void:
	state = new_state
	time_at_front = 0.0
	bubble.visible = true
	bubble.scale = Vector3.ONE * 0.1
	create_tween().tween_property(bubble, "scale", Vector3.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_bubble()


## Bubble layout: one slot per different food, side by side. Each food sits
## on its own little plate, sized to fit the slot and turned to face the camera.
const BUBBLE_SLOT := 0.46
const BUBBLE_PAD := 0.2
const BUBBLE_H := 0.8
const BUBBLE_BODY := 0.58
const ITEM_FIT := 0.34      # longest side of a food in the bubble, in metres
const ITEM_Y := 0.16        # food centre above the bubble's pivot (middle of the box)
const ITEM_TILT := 0.42     # tip the top towards the camera so you see into bowls


## Shows every different food still owed, each with a count badge when more
## than one is wanted; the bubble widens to fit them.
func _refresh_bubble() -> void:
	for v: Node3D in _item_visuals.values():
		v.visible = false
	for l: Label3D in _item_counts.values():
		l.visible = false
	if order.is_empty():
		return
	var kinds: Array[String] = []
	var counts := {}
	for pid: String in order:
		if not counts.has(pid):
			kinds.append(pid)
			counts[pid] = 0
		counts[pid] += 1
	var n := kinds.size()
	var width := BUBBLE_PAD + BUBBLE_SLOT * n
	(bubble_bg.mesh as QuadMesh).size = Vector2(width, BUBBLE_H)
	_bubble_mat.set_shader_parameter("size", Vector2(width, BUBBLE_H))
	_bubble_mat.set_shader_parameter("body_h", BUBBLE_BODY)
	_bubble_mat.set_shader_parameter("slots", n)
	_bubble_mat.set_shader_parameter("slot_w", BUBBLE_SLOT)
	for i in n:
		var pid := kinds[i]
		if not _item_visuals.has(pid):
			_item_visuals[pid] = _make_bubble_item(pid)
		var x := (float(i) - float(n - 1) * 0.5) * BUBBLE_SLOT
		var holder: Node3D = _item_visuals[pid]
		holder.visible = true
		holder.position = Vector3(x, 0.0, 0.0)
		if int(counts[pid]) > 1:
			if not _item_counts.has(pid):
				_item_counts[pid] = _make_count_badge()
			var badge: Label3D = _item_counts[pid]
			badge.text = "×%d" % counts[pid]
			badge.position = Vector3(x + 0.15, -0.12, 0.2)
			badge.visible = true
	_face_bubble_items()


## A food model wrapped so it is centred, sized to fit a slot and tilted
## towards the camera, whatever size the model was built at.
func _make_bubble_item(pid: String) -> Node3D:
	var holder := Node3D.new()
	var tilt := Node3D.new()
	tilt.rotation.x = ITEM_TILT
	holder.add_child(tilt)
	var v := ModelFactory.food(pid)
	tilt.add_child(v)
	bubble_item_root.add_child(holder)
	var box := _food_bounds(v)
	var longest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	var k := ITEM_FIT / longest if longest > 0.001 else 1.0
	v.scale = Vector3.ONE * k
	v.position = -box.get_center() * k
	for mi in v.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return holder


func _food_bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf: Transform3D = (inv * m.global_transform) if root.is_inside_tree() else Transform3D.IDENTITY
		var b: AABB = xf * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## The bubble's background is a billboard; keep the foods lined up with it.
func _face_bubble_items() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or not bubble.visible:
		return
	var cb := cam.global_basis.orthonormalized()
	var s := bubble.global_basis.get_scale().x
	var t := Transform3D(cb.scaled(Vector3.ONE * s), bubble.global_position)
	var spin := Basis(Vector3.FORWARD, bubble.rotation.z)
	t.basis = t.basis * spin
	bubble_item_root.global_transform = t * Transform3D(Basis.IDENTITY, Vector3(0, ITEM_Y, 0.12))


## A white number on a red blob (a thick outline), like an app badge.
func _make_count_badge() -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 2
	l.outline_render_priority = 1
	l.pixel_size = 0.0036
	l.font_size = 52
	l.outline_size = 30
	l.modulate = Color.WHITE
	l.outline_modulate = Palette.DINER_RED
	bubble_item_root.add_child(l)
	return l


## Heads for `target`: in or out through the entrance (airlock or cloud dock),
## and round the counter, tables, stalls and ponds inside. Customers have no
## collision, so the way itself has to keep clear of things. `lanes` is a rough
## way round the counter, only used while the floor map isn't ready yet.
func _walk(target: Vector3, on_arrive: Callable, lanes: Array[Vector3] = []) -> void:
	_on_arrive = on_arrive
	_path = []
	var out := exit_pos - entry_pos
	out.y = 0.0
	out = out.normalized()
	var from := global_position
	var outside := (from - entry_pos).dot(out) > 0.2
	var goes_out := (target - entry_pos).dot(out) > 0.0
	if outside and not goes_out:
		_path.append(entry_pos)
		from = entry_pos
	if goes_out:
		if not outside:
			_path.append_array(_way_inside(from, entry_pos, lanes))
	else:
		_path.append_array(_way_inside(from, target, lanes))
		return
	_path.append(target)


## The points to walk through indoors to get to `to`, ending on it.
func _way_inside(from: Vector3, to: Vector3, lanes: Array[Vector3]) -> Array[Vector3]:
	var way := _floor_path(from, to)
	if way.is_empty():
		# A seat boxed in between its table and a wall: find the way to it
		# instead, and walk that backwards.
		way = _floor_path(to, from)
		way.reverse()
	if way.is_empty():
		way = lanes.duplicate()
	way.append(to)
	return way


## The floor map's way from `from` to `to`, or nothing if it can't get there.
## Seats and the door lie just off the map's edge, so it may start and end a
## little beside them.
func _floor_path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var way: Array[Vector3] = []
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		way.append_array(NavigationServer3D.map_get_path(map, from, to, true))
	if way.is_empty() or _flat_distance(way.back(), to) > SEAT_REACH or _flat_distance(way[0], from) > SEAT_REACH:
		return [] as Array[Vector3]
	return way


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _face(dir: Vector3) -> void:
	visual_root.rotation.y = atan2(-dir.x, -dir.z)


func _process(delta: float) -> void:
	if state == State.IDLE:
		return
	_update_movement(delta)
	if bubble.visible:
		_face_bubble_items()
	match state:
		State.ORDERING, State.TABLE_WAIT:
			if _path.is_empty() and not order.is_empty():
				time_at_front += delta
				patience_left -= delta
				var f := clampf(patience_left / patience_total, 0.0, 1.0)
				if species.has("inflate"):
					# Puffers swell up the longer they wait.
					visual_root.scale = Vector3.ONE * (1.0 + float(species["inflate"]) * (1.0 - f))
				_bubble_mat.set_shader_parameter("fill", f)
				_bubble_mat.set_shader_parameter("ring_color",
					Palette.CASH_GREEN.lerp(Palette.DINER_RED, 1.0 - f))
				if not complained and f <= float(_complaint_cfg().get("complain_fraction", 0.35)):
					_complain()
				if patience_left <= 0.0:
					_charge_walkout()
					gave_up.emit(self)
		State.OUTSIDE:
			if _path.is_empty():
				outside_left -= delta
				if outside_left <= 0.0:
					gave_up.emit(self)
		State.EATING:
			_eat_left -= delta
			if _eat_left <= 0.0:
				_table.finish_seat(_seat, _seat_payment)
				_table = null
				_seat = -1
				leave(true, _route_out)


func _update_movement(delta: float) -> void:
	_step_up = move_toward(_step_up, TwistManager.floor_height(global_position), delta * 1.2)
	if _floats:
		_bob_time += delta * 3.0
	if _path.is_empty():
		var rest := (0.35 + sin(_bob_time) * 0.12 if _floats else 0.0) + _step_up
		visual_root.position.y = lerpf(visual_root.position.y, rest, clampf(delta * 10.0, 0.0, 1.0))
		# Idle breathing.
		_bob_time += delta * 2.2 if not _floats else 0.0
		var b := sin(_bob_time) * 0.025
		visual_root.scale = visual_root.scale.lerp(Vector3(1.0 - b * 0.5, 1.0 + b, 1.0 - b * 0.5), clampf(delta * 8.0, 0.0, 1.0))
		return
	var target: Vector3 = _path[0]
	var to := target - global_position
	to.y = 0.0
	var step := walk_speed * delta
	if to.length() <= step:
		global_position = Vector3(target.x, global_position.y, target.z)
		_path.pop_front()
		if _path.is_empty() and _on_arrive.is_valid():
			var cb := _on_arrive
			_on_arrive = Callable()
			cb.call()
		return
	global_position += to.normalized() * step
	_face(to)
	if _floats:
		visual_root.position.y = 0.35 + sin(_bob_time) * 0.12 + _step_up
	else:
		_bob_time += delta * 10.0
		visual_root.position.y = absf(sin(_bob_time)) * 0.1 + _step_up
		# Squash on each footfall, stretch at the top of the hop.
		var h := absf(sin(_bob_time))
		visual_root.scale = Vector3(1.06 - h * 0.08, 0.92 + h * 0.13, 1.06 - h * 0.08)


func _on_pool_acquire() -> void:
	state = State.IDLE
	visible = true


func _on_pool_release() -> void:
	state = State.IDLE
	claimed_by = null
	_orders_at_table = false
	visual_root.scale = Vector3.ONE
	if _arrive_tween:
		_arrive_tween.kill()
	scale = Vector3.ONE
	group = []
	_table = null
	_seat = -1
	_path.clear()
	_on_arrive = Callable()
	for c in order_completed.get_connections():
		order_completed.disconnect(c["callable"])
	for c in gave_up.get_connections():
		gave_up.disconnect(c["callable"])
	for c in despawned.get_connections():
		despawned.disconnect(c["callable"])


# --- Complaints ------------------------------------------------------------------

static func _complaint_cfg() -> Dictionary:
	return BalanceDB.get_global("complaints", {})


## Waiting too long: a "Hurry up!" pop-up and a shaking bubble. From now on
## the customer pays less when served (late_pay_multiplier).
func _complain() -> void:
	if not GameState.penalties_active():
		return
	complained = true
	var lines: Array = _complaint_cfg().get("lines", ["Hurry up!"])
	FloatingText.spawn(get_parent(), global_position + Vector3(0, 2.4, 0), str(lines.pick_random()), Palette.DINER_RED, 60)
	EventBus.sfx_requested.emit("sad")
	EventBus.customer_complained.emit(species_id)
	var tw := bubble.create_tween()
	for i in 3:
		tw.tween_property(bubble, "rotation:z", 0.25, 0.05)
		tw.tween_property(bubble, "rotation:z", -0.25, 0.08)
	tw.tween_property(bubble, "rotation:z", 0.0, 0.05)
	EventBus.onboarding_hint.emit("complaints", "Customers complain when they wait too long, pay less, and cost you money if they walk out!")


## Walking out on an order costs the diner a share of its value.
func _charge_walkout() -> void:
	if not GameState.penalties_active() or order.is_empty():
		return
	var penalty := roundi(Economy.order_value(full_order) * float(BalanceDB.get_planet_value("penalties", {}).get("walkout_penalty", _complaint_cfg().get("walkout_penalty", 0.25))))
	penalty = mini(penalty, GameState.credits)
	if penalty <= 0:
		return
	GameState.try_spend(penalty)
	FloatingText.spawn(get_parent(), global_position + Vector3(0, 2.4, 0), "-%s" % MenuPanel.money(penalty), Palette.DINER_RED, 64)
