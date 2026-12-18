class_name ForageGrove
extends Node3D
## Fungi Grove's twist (planet_fungi.json "foraging"). Golden truffles
## sprout from the spore beds around the grove. Walk over one to pick it up
## (it floats over the captain's head), then take it to any station: that
## station gets a Truffle Boost and cooks `boost` × faster for `boost_time`
## seconds. Unpicked truffles wilt after `wilt_time`. The "foraging_N"
## unlocks plant more spore beds, so truffles come more often and more can
## grow at once.
##
##   "foraging": {"sprout_every": 14, "max": 1, "wilt_time": 25, "boost": 2.5, "boost_time": 20,
##                "pick_radius": 0.9, "feed_radius": 1.7, "per_unlock_max": 1, "per_unlock_speed": 0.85,
##                "beds": [{"pos": [x, z], "unlock": ""}, ...]}

var cfg: Dictionary = {}
var _beds: Array[Dictionary] = []      # {pos: Vector3, unlock, built, truffle: Node3D}
var _sprout_t: float = 0.0
var _carried: Node3D
var _captain: Node3D
var _boosts: Dictionary = {}           # station_id -> seconds left
var _boost_fx: Dictionary = {}         # station_id -> Node3D
var _t: float = 0.0


func _ready() -> void:
	add_to_group("forage_grove")
	cfg = BalanceDB.get_planet_value("foraging", {})
	_captain = get_parent().get_node_or_null("Captain")
	for b: Dictionary in cfg.get("beds", []):
		var p: Array = b["pos"]
		_beds.append({"pos": Vector3(float(p[0]), 0, float(p[1])), "unlock": str(b.get("unlock", "")), "built": false, "truffle": null})
	_refresh_beds(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh_beds(true))
	_sprout_t = sprout_interval() * 0.5


func _unlocks_owned() -> int:
	var seen := {}
	for b in _beds:
		var u := str(b["unlock"])
		if not u.is_empty() and GameState.is_unlocked(u):
			seen[u] = true
	return seen.size()


func max_truffles() -> int:
	return int(cfg.get("max", 1)) + _unlocks_owned() * int(cfg.get("per_unlock_max", 1))


func sprout_interval() -> float:
	return float(cfg.get("sprout_every", 14.0)) * pow(float(cfg.get("per_unlock_speed", 0.85)), _unlocks_owned())


func truffles_growing() -> int:
	var n := 0
	for b in _beds:
		if b["truffle"] != null and is_instance_valid(b["truffle"]):
			n += 1
	return n


func is_carrying() -> bool:
	return _carried != null and is_instance_valid(_carried)


func is_boosted(station_id: String) -> bool:
	return float(_boosts.get(station_id, 0.0)) > 0.0


func built_beds() -> int:
	var n := 0
	for b in _beds:
		if b["built"]:
			n += 1
	return n


# --- Loop --------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_sprout_t -= delta
	if _sprout_t <= 0.0:
		_sprout_t = sprout_interval()
		sprout()
	_update_truffles(delta)
	_update_carry()
	_update_boosts(delta)


## Grow a truffle on a free bed (if there's room). Returns it, or null.
func sprout() -> Node3D:
	if truffles_growing() + (1 if is_carrying() else 0) >= max_truffles():
		return null
	var free: Array[Dictionary] = []
	for b in _beds:
		if b["built"] and (b["truffle"] == null or not is_instance_valid(b["truffle"])):
			free.append(b)
	if free.is_empty():
		return null
	var bed: Dictionary = free[randi() % free.size()]
	var t := _make_truffle()
	add_child(t)
	t.global_position = bed["pos"]
	t.set_meta("age", 0.0)
	bed["truffle"] = t
	EventBus.sfx_requested.emit("pop" if ResourceLoader.exists("res://assets/audio/sfx/pop.wav") else "pad_tick")
	return t


func _update_truffles(delta: float) -> void:
	for b in _beds:
		var t: Node3D = b["truffle"]
		if t == null or not is_instance_valid(t):
			continue
		var age := float(t.get_meta("age", 0.0)) + delta
		t.set_meta("age", age)
		var wilt := float(cfg.get("wilt_time", 25.0))
		var grow := clampf(age / 0.6, 0.0, 1.0)
		var fade := clampf((wilt - age) / 3.0, 0.0, 1.0)
		t.scale = Vector3.ONE * maxf(0.01, grow * fade) * (1.0 + sin(_t * 4.0) * 0.04)
		t.rotation.y += delta * 0.8
		if age >= wilt:
			t.queue_free()
			b["truffle"] = null
			continue
		if not is_carrying() and _captain and is_instance_valid(_captain) and grow >= 1.0 \
				and _flat_dist(t.global_position, _captain.global_position) <= float(cfg.get("pick_radius", 0.9)):
			_pick(b)


func _pick(bed: Dictionary) -> void:
	var t: Node3D = bed["truffle"]
	bed["truffle"] = null
	_carried = t
	t.scale = Vector3.ONE * 0.8
	EventBus.sfx_requested.emit("pickup")
	TwistFx.first_contact("foraging", cfg, _captain)


func _update_carry() -> void:
	if not is_carrying() or _captain == null or not is_instance_valid(_captain):
		return
	_carried.global_position = _captain.global_position + Vector3(0, 2.55 + sin(_t * 3.0) * 0.08, 0)
	_carried.rotation.y += 0.04
	for s in get_tree().get_nodes_in_group("stations"):
		var st := s as Station
		if st == null or not st._active or is_boosted(st.station_id):
			continue
		var pickup := st.get_node_or_null("PickupZone") as Node3D
		var spot := pickup.global_position if pickup else st.global_position
		if _flat_dist(spot, _captain.global_position) <= float(cfg.get("feed_radius", 1.7)):
			feed(st)
			return


## Give the carried truffle to a station: Truffle Boost.
func feed(st: Station) -> void:
	if not is_carrying():
		return
	var t := _carried
	_carried = null
	var tw := t.create_tween().set_parallel()
	tw.tween_property(t, "global_position", st.global_position + Vector3(0, 1.2, 0), 0.25)
	tw.tween_property(t, "scale", Vector3.ONE * 0.01, 0.25)
	tw.chain().tween_callback(t.queue_free)
	_boosts[st.station_id] = float(cfg.get("boost_time", 20.0))
	FloatingText.spawn(get_parent(), st.global_position + Vector3.UP * 2.4, str(cfg.get("boost_text", "Truffle boost!")), Color("#FFD166"), 72)
	EventBus.sfx_requested.emit("toasty")
	TwistManager.register_success("foraging")


func _update_boosts(delta: float) -> void:
	for s in get_tree().get_nodes_in_group("stations"):
		var st := s as Station
		if st == null:
			continue
		var left := maxf(0.0, float(_boosts.get(st.station_id, 0.0)) - delta)
		_boosts[st.station_id] = left
		st.twist_rate = float(cfg.get("boost", 2.5)) if left > 0.0 else 1.0
		_show_boost(st, left > 0.0)


func _show_boost(st: Station, on: bool) -> void:
	var fx: Node3D = _boost_fx.get(st.station_id)
	if not on:
		if fx:
			fx.visible = false
		return
	if fx == null:
		fx = Node3D.new()
		fx.name = "TruffleBoost"
		st.add_child(fx)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 1.0
		tm.outer_radius = 1.15
		ring.mesh = tm
		ring.material_override = Palette.mat(Color("#FFD166"), 2.5)
		ring.scale = Vector3(1, 0.3, 1)
		ring.position.y = 0.05
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.add_child(ring)
		var p := CPUParticles3D.new()
		p.amount = 16
		p.lifetime = 1.2
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.8
		p.position.y = 1.0
		p.direction = Vector3.UP
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.0
		p.gravity = Vector3.ZERO
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.material = Palette.mat(Color("#FFE38A"), 3.0)
		p.mesh = sm
		fx.add_child(p)
		_boost_fx[st.station_id] = fx
	fx.visible = true
	fx.rotation.y = _t


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Beds and truffles ---------------------------------------------------------

func _refresh_beds(animate: bool) -> void:
	for b in _beds:
		if b["built"]:
			continue
		var u := str(b["unlock"])
		if u.is_empty() or GameState.is_unlocked(u):
			_build_bed(b, animate)


## A mossy mound ringed with little mushrooms.
func _build_bed(b: Dictionary, animate: bool) -> void:
	b["built"] = true
	var root := Node3D.new()
	root.name = "SporeBed"
	add_child(root)
	root.global_position = b["pos"]
	var mound := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.75
	sm.height = 1.5
	sm.is_hemisphere = true
	mound.mesh = sm
	mound.scale = Vector3(1, 0.18, 1)
	mound.material_override = Palette.mat(Color("#4F7942"))
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mound)
	var cols := [Color("#E36397"), Color("#FFE5EC"), Color("#B5E48C")]
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var shroom := _mini_shroom(cols[k % 3], 0.12 + 0.04 * float(k % 2))
		shroom.position = Vector3(cos(a) * 0.68, 0, sin(a) * 0.68)
		root.add_child(shroom)
	if animate:
		Juice.drop_in(root, 0.8)


func _mini_shroom(cap: Color, s: float) -> Node3D:
	var n := Node3D.new()
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = s * 0.35
	cm.bottom_radius = s * 0.45
	cm.height = s * 1.6
	stem.mesh = cm
	stem.material_override = Palette.mat(Color("#FFF4E0"))
	stem.position.y = s * 0.8
	n.add_child(stem)
	var c := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = s
	hm.height = s * 2.0
	hm.is_hemisphere = true
	c.mesh = hm
	c.material_override = Palette.mat(cap, 0.4)
	c.position.y = s * 1.5
	c.scale = Vector3(1, 0.7, 1)
	n.add_child(c)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## A glowing golden truffle mushroom.
func _make_truffle() -> Node3D:
	var root := Node3D.new()
	root.name = "Truffle"
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 0.14
	cm.height = 0.35
	stem.mesh = cm
	stem.material_override = Palette.mat(Color("#FFF4E0"), 0.3)
	stem.position.y = 0.18
	root.add_child(stem)
	var cap := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.3
	hm.height = 0.6
	hm.is_hemisphere = true
	cap.mesh = hm
	cap.material_override = Palette.mat(Color("#FFC93C"), 1.8, 0.3)
	cap.position.y = 0.33
	cap.scale = Vector3(1, 0.75, 1)
	root.add_child(cap)
	for k in 5:
		var dot := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 0.05
		dm.height = 0.1
		dot.mesh = dm
		dot.material_override = Palette.mat(Color("#FFFDF5"), 1.0)
		var a := TAU * k / 5.0
		dot.position = Vector3(cos(a) * 0.17, 0.5, sin(a) * 0.17)
		root.add_child(dot)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFC93C")
	glow.light_energy = 0.8
	glow.omni_range = 2.0
	glow.position.y = 0.5
	root.add_child(glow)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Positions of truffles growing now (tests).
func truffle_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for b in _beds:
		if b["truffle"] != null and is_instance_valid(b["truffle"]):
			out.append(b["truffle"])
	return out
