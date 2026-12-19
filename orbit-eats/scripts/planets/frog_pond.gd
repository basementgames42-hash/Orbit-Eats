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
	var cm := CylinderMesh.new()
	cm.top_radius = _pond_r - 0.15
	cm.bottom_radius = _pond_r - 0.15
	cm.height = 0.04
	cm.radial_segments = 40
	water.mesh = cm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("#4F772D")
	wm.roughness = 0.05
	wm.metallic_specular = 0.9
	water.material_override = wm
	water.position.y = 0.05
	body.add_child(water)
	# Mossy stone rim, reeds and lily pads.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var n := int(TAU * _pond_r / 0.5)
	for i in n:
		var a := TAU * i / n
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.2, 0.3)
		sm.height = sm.radius * 1.2
		s.mesh = sm
		s.material_override = Palette.mat(Color("#6C757D").lerp(Color("#55A630"), rng.randf() * 0.5))
		s.position = Vector3(cos(a) * _pond_r, 0.1, sin(a) * _pond_r)
		body.add_child(s)
	for i in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.4, _pond_r - 0.6)
		var lily := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.28
		lm.bottom_radius = 0.28
		lm.height = 0.02
		lily.mesh = lm
		lily.material_override = Palette.mat(Color("#80B918"))
		lily.position = Vector3(cos(a) * r, 0.08, sin(a) * r)
		body.add_child(lily)
		if i % 2 == 0:
			var fl := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.08
			fm.height = 0.12
			fl.mesh = fm
			fl.material_override = Palette.mat(Color("#FFAFCC"), 0.4)
			fl.position = lily.position + Vector3(0.05, 0.06, 0)
			body.add_child(fl)
	for i in 10:
		var a := rng.randf() * TAU
		var reed := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.015
		rm.bottom_radius = 0.03
		rm.height = rng.randf_range(0.8, 1.3)
		reed.mesh = rm
		reed.material_override = Palette.mat(Color("#606C38"))
		reed.position = Vector3(cos(a) * (_pond_r - 0.2), rm.height * 0.5, sin(a) * (_pond_r - 0.2))
		reed.rotation.z = rng.randf_range(-0.15, 0.15)
		body.add_child(reed)
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.05
		tm.bottom_radius = 0.05
		tm.height = 0.22
		tip.mesh = tm
		tip.material_override = Palette.mat(Color("#7F4F24"))
		tip.position = reed.position + Vector3(0, rm.height * 0.5, 0)
		body.add_child(tip)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	root.position = Vector3(0.95, 0, -0.2)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.035
	cm.height = 1.9
	pole.mesh = cm
	pole.material_override = Palette.mat(Color("#7F5539"))
	pole.position.y = 0.95
	root.add_child(pole)
	var hoop := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.3
	tm.outer_radius = 0.34
	hoop.mesh = tm
	hoop.material_override = Palette.mat(Color("#7F5539"))
	hoop.position = Vector3(0, 2.0, 0)
	hoop.rotation.x = PI * 0.5
	root.add_child(hoop)
	var mesh := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.is_hemisphere = true
	mesh.mesh = sm
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.95, 0.95, 0.85, 0.45)
	nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	nm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = nm
	mesh.position = Vector3(0, 2.0, 0)
	mesh.rotation.x = PI * 0.5
	root.add_child(mesh)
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
	node.global_position = from.lerp(to, t) + Vector3.UP * (4.0 * 0.45 * t * (1.0 - t))
	var body := node.get_node("Body") as Node3D
	body.scale = Vector3(1.0, 1.0 + 0.3 * sin(t * PI), 1.0) if t < 1.0 else Vector3(1.15, 0.85, 1.15)
	# Caught by the captain?
	if _captain and is_instance_valid(_captain) and f["state"] != State.GRAB:
		var d := Vector2(_captain.global_position.x - node.global_position.x, _captain.global_position.z - node.global_position.z).length()
		if d <= float(cfg.get("catch_radius", 0.9)):
			_catch(f)
			return
	if t < 1.0:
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
					food.position = Vector3(0, 0.45, 0.15)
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
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 14
	p.lifetime = 0.6
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.8
	p.gravity = Vector3(0, -8, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.material = Palette.mat(Color("#B5E48C"), 0.4)
	p.mesh = sm
	add_child(p)
	p.global_position = pos + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## A round green frog with big eyes.
func _make_frog() -> Node3D:
	var root := Node3D.new()
	root.name = "Frog"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var b := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.28
	bm.height = 0.42
	b.mesh = bm
	b.material_override = Palette.mat(Color("#70E000"), 0.1, 0.4)
	b.position.y = 0.21
	body.add_child(b)
	var belly := MeshInstance3D.new()
	var blm := SphereMesh.new()
	blm.radius = 0.2
	blm.height = 0.3
	belly.mesh = blm
	belly.material_override = Palette.mat(Color("#D9ED92"))
	belly.position = Vector3(0, 0.17, 0.1)
	body.add_child(belly)
	for x in [-0.12, 0.12]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.09
		em.height = 0.18
		eye.mesh = em
		eye.material_override = Palette.mat(Color("#FFFFFF"))
		eye.position = Vector3(x, 0.4, 0.08)
		body.add_child(eye)
		var pupil := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = 0.045
		pm.height = 0.09
		pupil.mesh = pm
		pupil.material_override = Palette.mat(Color("#111111"))
		pupil.position = Vector3(x, 0.41, 0.15)
		body.add_child(pupil)
		var leg := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.1
		lm.height = 0.12
		leg.mesh = lm
		leg.material_override = b.material_override
		leg.position = Vector3(x * 2.0, 0.05, -0.08)
		body.add_child(leg)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
