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
	_update_carry(delta)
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


func _update_carry(delta: float) -> void:
	if not is_carrying() or _captain == null or not is_instance_valid(_captain):
		return
	_carried.global_position = _captain.global_position + Vector3(0, 2.55 + sin(_t * 3.0) * 0.08, 0)
	_carried.rotation.y += delta * 2.4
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
		# A golden band round the stall's foot, and stars rising off it.
		PropKit.place(PropKit.cached("truffle_band", func(k: PropKit) -> void:
			k.tube(PropKit.loop(Vector2(1.98, 1.5), 0.3, 0.09), 0.055, Color("#FFC93C"), 0.7), false), fx, "Ring", false)
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = 12
		p.lifetime = 1.3
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.95, 0.1, 0.72)
		p.position.y = 0.2
		p.direction = Vector3.UP
		p.spread = 6.0
		p.initial_velocity_min = 0.7
		p.initial_velocity_max = 1.4
		p.gravity = Vector3.ZERO
		p.angular_velocity_min = -120.0
		p.angular_velocity_max = 120.0
		p.scale_amount_min = 0.6
		p.scale_amount_curve = Juice.puff_curve()
		p.color = Color("#FFD84F")
		p.mesh = Juice.star_mesh()
		p.emitting = true
		fx.add_child(p)
		_boost_fx[st.station_id] = fx
	fx.visible = true
	(fx.get_node("Ring") as Node3D).scale = Vector3.ONE * (1.0 + 0.025 * sin(_t * 5.0))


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
	PropKit.place(TwistProps.spore_bed(), root, "Bed", false)
	if animate:
		Juice.drop_in(root, 0.8)


## A glowing golden truffle mushroom.
func _make_truffle() -> Node3D:
	var root := Node3D.new()
	root.name = "Truffle"
	var halo := PropKit.halo(1.7, Color(1.0, 0.76, 0.2, 0.55))
	halo.position.y = 0.35
	root.add_child(halo)
	var body := PropKit.place(TwistProps.truffle(), root, "Body")
	body.position.y = 0.12
	body.scale = Vector3.ONE * 1.15
	return root


## Positions of truffles growing now (tests).
func truffle_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for b in _beds:
		if b["truffle"] != null and is_instance_valid(b["truffle"]):
			out.append(b["truffle"])
	return out
