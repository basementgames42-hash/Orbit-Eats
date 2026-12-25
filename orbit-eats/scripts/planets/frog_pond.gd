class_name FrogPond
extends Node3D
## Gloop Bayou's twist (planet_bayou.json "frogs"). Hungry frogs hop out of
## the swamp pond in the middle of the shack, grab the top item off a
## station's pile and hop back with it. Bump into a frog before it gets home
## and it drops the food (back on the pile) and splashes off. Frog nets keep
## stations safe: the "frogs_N" unlocks net more stations.
##
##   "frogs": {"pond": [x, z, r], "every": 11, "max": 2, "hop_time": 0.45, "hop_len": 1.6,
##             "catch_radius": 0.9, "nets": {"frogs_1": ["s1", "s2"], ...}}

enum State { OUT, GRAB, HOME }

## Murky green water: light and dark swirls, a pale shore and slow ripples.
const WATER_SHADER := """
shader_type spatial;
render_mode specular_disabled;
uniform float radius = 2.0;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() {
	float d = length(at);
	if (d > radius) { discard; }
	float t = mod(TIME, 628.3185);
	vec2 q = at + 0.18 * sin(at.yx * 2.3 + vec2(t * 0.5, -t * 0.4));
	float swirl = sin(q.x * 2.1 + sin(q.y * 1.7 + t * 0.3) * 1.4) * 0.5 + 0.5;
	vec3 col = mix(vec3(0.27, 0.42, 0.2), vec3(0.4, 0.58, 0.24), swirl);
	float ripple = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 c = radius * 0.45 * vec2(cos(float(i) * 2.4 + 0.6), sin(float(i) * 2.4 + 0.6));
		float grow = fract(t * 0.22 + float(i) * 0.37);
		float ring = abs(length(at - c) - grow * 0.85);
		ripple += (1.0 - smoothstep(0.0, 0.05, ring)) * (1.0 - grow) * smoothstep(0.0, 0.15, grow);
	}
	col += vec3(0.32, 0.38, 0.22) * ripple * 0.8;
	col = mix(col, vec3(0.58, 0.72, 0.36), smoothstep(radius - 0.55, radius - 0.1, d) * 0.65);
	ALBEDO = col;
	ROUGHNESS = 0.6;
}
"""

var cfg: Dictionary = {}
var _pond := Vector3(0, 0, -2.4)
var _pond_r: float = 2.0
var _frogs: Array[Dictionary] = []   # {node, state, station, target: Vector3, hop_t, hop_from, hop_to, food: String, food_node}
var _spawn_t: float = 0.0
var _captain: Node3D
var _nets: Dictionary = {}           # station_id -> Node3D
var _t: float = 0.0


func _ready() -> void:
	add_to_group("frog_pond")
	cfg = BalanceDB.get_planet_value("frogs", {})
	var p: Array = cfg.get("pond", [0, -2.4, 2.0])
	_pond = Vector3(float(p[0]), 0, float(p[1]))
	_pond_r = float(p[2])
	_captain = get_parent().get_node_or_null("Captain")
	_build_pond()
	_spawn_t = float(cfg.get("every", 11.0)) * 0.6
	_refresh_nets.call_deferred(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh_nets(true))


func is_netted(station_id: String) -> bool:
	return _nets.has(station_id)


func net_count() -> int:
	return _nets.size()


func frog_count() -> int:
	return _frogs.size()


func frog_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for f in _frogs:
		out.append(f["node"])
	return out


# --- Pond ------------------------------------------------------------------------

func _build_pond() -> void:
	var body := StaticBody3D.new()
	body.name = "Pond"
	body.add_to_group("navmesh_source")
	body.position = _pond
	add_child(body)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = _pond_r
	cs.height = 1.2
	shape.shape = cs
	shape.position.y = 0.6
	body.add_child(shape)
	var water := MeshInstance3D.new()
	water.name = "Water"
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * _pond_r * 2.0
	water.mesh = quad
	var wm := ShaderMaterial.new()
	wm.shader = Shader.new()
	wm.shader.code = WATER_SHADER
	wm.set_shader_parameter("radius", _pond_r)
	water.material_override = wm
	water.position.y = 0.075
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(water)
	PropKit.place(TwistProps.pond_edge(_pond_r), body, "Edge")


# --- Nets ------------------------------------------------------------------------

func _refresh_nets(animate: bool) -> void:
	var nets: Dictionary = cfg.get("nets", {})
	for u: String in nets:
		if not GameState.is_unlocked(u):
			continue
		for sid: String in nets[u]:
			if _nets.has(sid):
				continue
			var st := _station(sid)
			if st == null:
				continue
			var net := _make_net()
			st.add_child(net)
			_nets[sid] = net
			if animate:
				Juice.drop_in(net, 0.6)


func _station(sid: String) -> Station:
	for s in get_tree().get_nodes_in_group("stations"):
		if s is Station and (s as Station).station_id == sid:
			return s
	return null


## A little hoop net on a pole beside the station.
func _make_net() -> Node3D:
	var root := Node3D.new()
	root.name = "FrogNet"
	root.position = Vector3(1.0, 0, -0.35)
	PropKit.place(TwistProps.frog_net(), root, "Net").scale = Vector3.ONE * 0.66  # lower than the name board
	return root


# --- Frogs -----------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = float(cfg.get("every", 11.0))
		spawn_frog()
	for i in range(_frogs.size() - 1, -1, -1):
		_update_frog(_frogs[i], delta)


## Send a frog after the fullest un-netted station. Returns it (or null).
func spawn_frog() -> Node3D:
	if _frogs.size() >= int(cfg.get("max", 2)):
		return null
	var best: Station
	for s in get_tree().get_nodes_in_group("stations"):
		var st := s as Station
		if st == null or not st.is_active() or is_netted(st.station_id) or st.pile_count() == 0:
			continue
		var taken := false
		for f in _frogs:
			if f["station"] == st:
				taken = true
		if taken:
			continue
		if best == null or st.pile_count() > best.pile_count():
			best = st
	if best == null:
		return null
	var node := _make_frog()
	add_child(node)
	var dir := (best.global_position - _pond)
	dir.y = 0
	dir = dir.normalized()
	node.global_position = _pond + dir * (_pond_r + 0.1)
	var pickup := best.get_node_or_null("PickupZone") as Node3D
	var target := (pickup.global_position if pickup else best.global_position)
	target.y = 0
	var f := {"node": node, "state": State.OUT, "station": best, "target": target, "hop_t": 1.0,
		"hop_from": node.global_position, "hop_to": node.global_position, "food": "", "food_node": null}
	_frogs.append(f)
	EventBus.sfx_requested.emit("pop" if ResourceLoader.exists("res://assets/audio/sfx/pop.wav") else "pad_tick")
	return node


func _update_frog(f: Dictionary, delta: float) -> void:
	var node: Node3D = f["node"]
	var hop := float(cfg.get("hop_time", 0.45))
	f["hop_t"] = float(f["hop_t"]) + delta / hop
	var t := minf(float(f["hop_t"]), 1.0)
	var from: Vector3 = f["hop_from"]
	var to: Vector3 = f["hop_to"]
	t = maxf(t, 0.0)  # it waits a moment before a grab (a time under 0)
	node.global_position = from.lerp(to, t) + Vector3.UP * (4.0 * 0.45 * t * (1.0 - t))
	var body := node.get_node("Body") as Node3D
	body.scale = Vector3(1.0 - 0.1 * sin(t * PI), 1.0 + 0.25 * sin(t * PI), 1.0) if t > 0.0 and t < 1.0 else Vector3(1.08, 0.9, 1.08)
	# Caught by the captain?
	if _captain and is_instance_valid(_captain) and f["state"] != State.GRAB:
		var d := Vector2(_captain.global_position.x - node.global_position.x, _captain.global_position.z - node.global_position.z).length()
		if d <= float(cfg.get("catch_radius", 0.9)):
			_catch(f)
			return
	if float(f["hop_t"]) < 1.0:
		return
	var goal: Vector3 = f["target"] if f["state"] == State.OUT else _home_spot(node.global_position)
	match int(f["state"]):
		State.OUT:
			if node.global_position.distance_to(goal) < 0.25:
				f["state"] = State.GRAB
				f["hop_t"] = -0.8  # a moment to grab
				f["hop_from"] = node.global_position
				f["hop_to"] = node.global_position
				return
		State.GRAB:
			var st: Station = f["station"]
			var pid := ""
			if is_instance_valid(st) and not is_netted(st.station_id):
				pid = st.steal_item()
			if pid.is_empty():
				f["state"] = State.HOME
			else:
				f["food"] = pid
				var food := ModelFactory.food(pid)
				if food:
					food.scale = Vector3.ONE * 0.7
					food.position = Vector3(0, 0.55, 0.02)
					node.add_child(food)
					f["food_node"] = food
				f["state"] = State.HOME
				TwistFx.first_contact("frogs", cfg, node)
		State.HOME:
			if Vector2(node.global_position.x - _pond.x, node.global_position.z - _pond.z).length() <= _pond_r + 0.2:
				_splash(node.global_position)
				node.queue_free()
				_frogs.erase(f)
				return
	goal = f["target"] if f["state"] == State.OUT else _home_spot(node.global_position)
	var step := goal - node.global_position
	step.y = 0
	var stride := minf(step.length(), float(cfg.get("hop_len", 1.6)))
	f["hop_from"] = node.global_position
	f["hop_to"] = node.global_position + step.normalized() * stride
	f["hop_t"] = 0.0
	if step.length() > 0.01:
		node.rotation.y = atan2(step.x, step.z)


func _home_spot(from: Vector3) -> Vector3:
	var d := from - _pond
	d.y = 0
	return _pond + d.normalized() * (_pond_r + 0.1)


func _catch(f: Dictionary) -> void:
	var node: Node3D = f["node"]
	if not str(f["food"]).is_empty():
		var st: Station = f["station"]
		if is_instance_valid(st):
			st.give_back_item()
		FloatingText.spawn(get_parent(), node.global_position + Vector3.UP * 1.6, str(cfg.get("catch_text", "Got it back!")), Color("#C7F464"), 64)
		TwistManager.register_success("frogs")
	else:
		FloatingText.spawn(get_parent(), node.global_position + Vector3.UP * 1.6, "Shoo!", Color("#C7F464"), 64)
	EventBus.sfx_requested.emit("thud")
	_splash(node.global_position)
	node.queue_free()
	_frogs.erase(f)


func _splash(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 14
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0, -8, 0)
	p.mesh = PropKit.puff(0.13)
	p.scale_amount_min = 0.5
	p.scale_amount_curve = Juice.puff_curve()
	p.color = Color("#C9EE9A")
	add_child(p)
	p.global_position = pos + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## A round green frog with big eyes.
func _make_frog() -> Node3D:
	var root := Node3D.new()
	root.name = "Frog"
	PropKit.place(TwistProps.frog(), root, "Body")
	return root
