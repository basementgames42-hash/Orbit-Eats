class_name Dining
extends Node3D
## Dining area: owns the tables, the walking route customers use to get from
## the counter queue to the tables (around the counter) and back, and table
## service: customers who skip the counter, sit down and order from their
## seat. Waiter-bots bring those orders straight to the table, and so can
## the captain: walk up to a seated customer with their food on the tray.

@export var route_path: NodePath

var tables: Array[Table] = []
## Seated customers waiting for (or eating) a table order.
var table_orders: Array[Customer] = []
var _route: Array[Vector3] = []
## How close the captain must be to a seated customer to hand food over.
const CAPTAIN_SERVE_RANGE := 1.9
var _captain_serve_cd: float = 0.0


func _ready() -> void:
	add_to_group("dining")
	for c in get_children():
		if c is Table:
			tables.append(c)
	var route_root := get_node_or_null(route_path)
	if route_root:
		for m: Node3D in route_root.get_children():
			_route.append(m.global_position)
	_lay_rug()


const RUG_SHADER := """
shader_type spatial;
render_mode depth_draw_opaque, cull_back;
uniform vec2 size = vec2(8.0, 5.0);
uniform vec4 color_a : source_color = vec4(0.91, 0.28, 0.33, 1.0);
uniform vec4 color_b : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform vec4 border : source_color = vec4(0.17, 0.18, 0.26, 1.0);
uniform float check = 0.9;
float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = rounded_box(p, size * 0.5, 0.45);
	if (d > 0.0) { discard; }
	vec2 c = floor(p / check);
	vec3 col = mod(c.x + c.y, 2.0) < 0.5 ? color_a.rgb : color_b.rgb;
	// A dark band and a thin cream pinstripe around the edge.
	col = mix(col, border.rgb, step(-0.22, d));
	col = mix(col, color_b.rgb, step(-0.16, d) * (1.0 - step(-0.12, d)));
	ALBEDO = col;
	ROUGHNESS = 0.9;
}
"""


## A checkered diner rug under all the tables (locked ones too), on planets
## whose config asks for one ("rug": {"a", "b", "border"}). Planets with
## floor hazards in the dining area leave it off so the hazards stay visible.
func _lay_rug() -> void:
	var cfg: Variant = BalanceDB.get_planet_value("rug", null)
	if not (cfg is Dictionary) or tables.is_empty():
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for t in tables:
		var p := Vector2(t.global_position.x, t.global_position.z)
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	var pad := 1.35
	var size := hi - lo + Vector2.ONE * pad * 2.0
	var mi := MeshInstance3D.new()
	mi.name = "Rug"
	var plane := PlaneMesh.new()
	plane.size = size
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RUG_SHADER
	mat.shader = sh
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("color_a", Color(str(cfg.get("a", "#E84855"))))
	mat.set_shader_parameter("color_b", Color(str(cfg.get("b", "#FFF4E0"))))
	mat.set_shader_parameter("border", Color(str(cfg.get("border", "#2B2D42"))))
	mi.material_override = mat
	add_child(mi)
	var mid := (lo + hi) * 0.5
	mi.global_position = Vector3(mid.x, 0.006, mid.y)


## Returns {"table": Table, "seat": int} for a free seat, or {}.
func find_free_seat() -> Dictionary:
	var free: Array[Dictionary] = []
	for t in tables:
		var i := t.free_seat_index()
		if i >= 0:
			free.append({"table": t, "seat": i})
	return free.pick_random() if not free.is_empty() else {}


func route_in() -> Array[Vector3]:
	return _route.duplicate()


func route_out() -> Array[Vector3]:
	var r := _route.duplicate()
	r.reverse()
	return r


# --- Table service -------------------------------------------------------------

## True when a Waiter-bot (or Drone/Golem) is on staff to run table orders.
static func has_table_staff(tree: SceneTree) -> bool:
	for r in tree.get_nodes_in_group("robots"):
		if r is WaiterBot:
			return true
	return false


## Seats a customer who will order at the table. Returns false if no seat.
func seat_table_customer(customer: Customer) -> bool:
	var seat := find_free_seat()
	if seat.is_empty():
		return false
	var table: Table = seat["table"]
	table.reserve_seat(seat["seat"], customer)
	table_orders.append(customer)
	customer.order_completed.connect(_on_table_order_completed)
	customer.gave_up.connect(_on_table_gave_up)
	customer.order_at_table(table, seat["seat"], route_in(), route_out())
	return true


## Captain table service: standing next to a seated customer who is waiting,
## the captain hands over matching food from the tray, one item per pickup tick.
func _physics_process(delta: float) -> void:
	_captain_serve_cd = maxf(0.0, _captain_serve_cd - delta)
	if _captain_serve_cd > 0.0 or table_orders.is_empty():
		return
	var captain := get_tree().get_first_node_in_group("captain") as Captain
	if captain == null or captain.carry.items.is_empty():
		return
	for c in waiting_customers():
		var d := Vector2(c.global_position.x - captain.global_position.x, c.global_position.z - captain.global_position.z).length()
		if d > CAPTAIN_SERVE_RANGE:
			continue
		var item: FoodItem = captain.carry.take(c.order.duplicate())
		if item == null:
			continue
		c.receive(item)
		EventBus.sfx_requested.emit("pickup")
		_captain_serve_cd = captain.pickup_time
		return


## Products the seated customers are still waiting for (so the counter
## never clears table food off the captain's tray).
func table_demand() -> Array:
	var out: Array = []
	for c in waiting_customers():
		out.append_array(c.order)
	return out


## Customers seated and still waiting for food.
func waiting_customers() -> Array[Customer]:
	# Drop customers who have left (pooled customers are reused, so check state).
	table_orders.assign(table_orders.filter(func(c: Customer) -> bool:
		return c.state in [Customer.State.TO_SEAT, Customer.State.TABLE_WAIT, Customer.State.EATING]))
	var out: Array[Customer] = []
	for c in table_orders:
		if c.is_waiting_at_table():
			out.append(c)
	return out


func _on_table_order_completed(customer: Customer, payment: int) -> void:
	GameState.mark_served(customer.species_id)
	if customer.got_toasty():
		FloatingText.spawn(get_parent(), customer.global_position + Vector3.UP * 2.2, "Toasty!", Palette.DINER_RED, 80)
		TwistManager.register_success("hot_food")
	customer.claimed_by = null
	var seated_pay := Economy.seated_payment(payment)
	EventBus.customer_served.emit(customer.species_id, seated_pay)
	customer.eat_at_table(seated_pay)


func _on_table_gave_up(customer: Customer) -> void:
	if customer.state != Customer.State.TABLE_WAIT:
		return
	table_orders.erase(customer)
	customer.claimed_by = null
	EventBus.customer_left_unhappy.emit(customer.species_id)
	customer.leave_table()
