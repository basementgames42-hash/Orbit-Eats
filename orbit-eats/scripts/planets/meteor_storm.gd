class_name MeteorStorm
extends Node3D
## Nebula Night's twist (planet_nebula.json "meteors"; not the Magma Market rush meteors in MeteorShower). Every so often a
## meteor shower rains down on the observatory deck. Each meteor shows a red
## target circle first; get out of it! A hit stuns the captain for a moment
## and knocks the top item off the tray. Every meteor leaves a glowing lump
## of stardust worth credits for whoever walks over it. Shield domes from
## the "meteors_N" unlocks protect parts of the deck, and Radar gives longer
## warnings.
##
##   "meteors": {"every": 22, "count": 4, "warn": 1.4, "radius": 1.1, "stun": 0.9, "dust_value": 0.5,
##               "dust_life": 14, "zones": [{"rect": [x0, z0, x1, z1], "unlock": "meteors_1"}, ...],
##               "radar": "meteors_4", "radar_warn": 2.4, "area": [x0, z0, x1, z1]}

var cfg: Dictionary = {}
var _t_next: float = 0.0
var _captain: Captain
var _incoming: Array[Dictionary] = []  # {pos, t, warn, ring, rock}
var _dust: Array[Node3D] = []
var stunned_left: float = 0.0
var _domes: Dictionary = {}            # unlock -> Node3D


func _ready() -> void:
	add_to_group("meteor_storm")
	cfg = BalanceDB.get_planet_value("meteors", {})
	_captain = get_parent().get_node_or_null("Captain") as Captain
	_t_next = float(cfg.get("every", 22.0)) * 0.5
	_refresh(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh(true))


func warn_time() -> float:
	var r := str(cfg.get("radar", ""))
	if not r.is_empty() and GameState.is_unlocked(r):
		return float(cfg.get("radar_warn", 2.4))
	return float(cfg.get("warn", 1.4))


func shielded(pos: Vector3) -> bool:
	for z: Dictionary in cfg.get("zones", []):
		if not GameState.is_unlocked(str(z.get("unlock", ""))):
			continue
		var r: Array = z["rect"]
		if pos.x >= float(r[0]) and pos.x <= float(r[2]) and pos.z >= float(r[1]) and pos.z <= float(r[3]):
			return true
	return false


func dome_count() -> int:
	return _domes.size()


func dust_count() -> int:
	return _dust.size()


func dust_nodes() -> Array[Node3D]:
	return _dust.duplicate()


func incoming_count() -> int:
	return _incoming.size()


# --- Shield domes ----------------------------------------------------------------

func _refresh(animate: bool) -> void:
	for z: Dictionary in cfg.get("zones", []):
		var u := str(z.get("unlock", ""))
		if _domes.has(u) or not GameState.is_unlocked(u):
			continue
		var r: Array = z["rect"]
		var c := Vector3((float(r[0]) + float(r[2])) * 0.5, 0, (float(r[1]) + float(r[3])) * 0.5)
		var size := Vector2(absf(float(r[2]) - float(r[0])), absf(float(r[3]) - float(r[1])))
		var dome := _make_dome(size)
		add_child(dome)
		dome.global_position = c
		_domes[u] = dome
		if animate:
			Juice.drop_in(dome, 0.8)


## A see-through force-field dome (a squashed half sphere) with emitters.
func _make_dome(size: Vector2) -> Node3D:
	var root := Node3D.new()
	root.name = "ShieldDome"
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.is_hemisphere = true
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.75, 1.0, 0.1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color("#7EC8FF")
	m.emission_energy_multiplier = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.scale = Vector3(size.x * 0.55, 3.2, size.y * 0.55)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var e := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.06
			cm.bottom_radius = 0.14
			cm.height = 0.4
			e.mesh = cm
			e.material_override = Palette.mat(Color("#7EC8FF"), 2.0)
			e.position = Vector3(sx * size.x * 0.45, 0.2, sz * size.y * 0.45)
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(e)
	return root


# --- Showers ---------------------------------------------------------------------

func _process(delta: float) -> void:
	stunned_left = maxf(0.0, stunned_left - delta)
	_t_next -= delta
	if _t_next <= 0.0:
		_t_next = float(cfg.get("every", 22.0))
		start_shower()
	for i in range(_incoming.size() - 1, -1, -1):
		var m := _incoming[i]
		m["t"] = float(m["t"]) + delta
		var f := clampf(float(m["t"]) / float(m["warn"]), 0.0, 1.0)
		var ring: Node3D = m["ring"]
		ring.scale = Vector3.ONE * (0.4 + 0.6 * f)
		var rock: Node3D = m["rock"]
		var pos: Vector3 = m["pos"]
		rock.global_position = pos + Vector3(-4.0, 14.0, -3.0) * (1.0 - f) + Vector3(0, 0.3, 0)
		if f >= 1.0:
			_impact(m)
			_incoming.remove_at(i)
	# Stardust pickups.
	if _captain and is_instance_valid(_captain):
		for i in range(_dust.size() - 1, -1, -1):
			var d := _dust[i]
			d.rotation.y += delta * 1.5
			var age := float(d.get_meta("age", 0.0)) + delta
			d.set_meta("age", age)
			if age > float(cfg.get("dust_life", 14.0)):
				d.queue_free()
				_dust.remove_at(i)
				continue
			if Vector2(_captain.global_position.x - d.global_position.x, _captain.global_position.z - d.global_position.z).length() < 0.8:
				collect(d)


## Rain `count` meteors on random unshielded spots. Returns how many fell.
func start_shower() -> int:
	var area: Array = cfg.get("area", [-9, -7, 9, 7])
	var n := 0
	var tries := 0
	while n < int(cfg.get("count", 4)) and tries < 40:
		tries += 1
		var p := Vector3(randf_range(float(area[0]), float(area[2])), 0, randf_range(float(area[1]), float(area[3])))
		if shielded(p):
			continue
		# Aim one at the captain now and then (if they're not under a dome).
		if n == 0 and _captain and randf() < 0.6 and not shielded(_captain.global_position):
			p = Vector3(_captain.global_position.x, 0, _captain.global_position.z)
		drop_meteor(p)
		n += 1
	if n > 0:
		EventBus.sfx_requested.emit("warning" if ResourceLoader.exists("res://assets/audio/sfx/warning.wav") else "pad_tick")
	return n


func drop_meteor(p: Vector3) -> void:
	var ring := _make_ring()
	add_child(ring)
	ring.global_position = p + Vector3(0, 0.05, 0)
	var rock := _make_rock()
	add_child(rock)
	rock.global_position = p + Vector3(-4, 14, -3)
	_incoming.append({"pos": p, "t": 0.0, "warn": warn_time(), "ring": ring, "rock": rock})


func _impact(m: Dictionary) -> void:
	var pos: Vector3 = m["pos"]
	(m["ring"] as Node3D).queue_free()
	(m["rock"] as Node3D).queue_free()
	EventBus.camera_shake.emit(0.15)
	EventBus.sfx_requested.emit("thud")
	_burst(pos)
	var r := float(cfg.get("radius", 1.1))
	if _captain and is_instance_valid(_captain) and not _captain.jumping \
			and Vector2(_captain.global_position.x - pos.x, _captain.global_position.z - pos.z).length() <= r:
		hit_captain()
	var dust := _make_dust()
	add_child(dust)
	dust.global_position = pos + Vector3(0, 0.25, 0)
	_dust.append(dust)


## Stun and knock the top item off the tray.
func hit_captain() -> void:
	stunned_left = float(cfg.get("stun", 0.9))
	TwistFx.first_contact("meteors", cfg, _captain)
	if not _captain.carry.is_empty():
		var it := _captain.carry.take()
		if it:
			it.release()
		FloatingText.spawn(get_parent(), _captain.global_position + Vector3.UP * 2.2, "Dropped!", Color("#FF6B6B"), 64)


func collect(d: Node3D) -> void:
	_dust.erase(d)
	var products: Array = BalanceDB.get_planet_value("products", [])
	var price := float((products[0] as Dictionary).get("price", 10)) if not products.is_empty() else 10.0
	var value := maxi(1, roundi(price * float(cfg.get("dust_value", 0.5)) * GameState.product_price_multiplier(str((products[0] as Dictionary).get("id", ""))) if not products.is_empty() else price))
	GameState.add_credits(value)
	FloatingText.spawn(get_parent(), d.global_position + Vector3.UP * 1.2, "+₡%d" % value, Color("#FF8FC0"), 64)
	EventBus.sfx_requested.emit("coin")
	TwistManager.register_success("meteors")
	d.queue_free()


func _make_ring() -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	var r := float(cfg.get("radius", 1.1))
	tm.inner_radius = r - 0.08
	tm.outer_radius = r
	mi.mesh = tm
	mi.material_override = Palette.mat(Color("#FF3B3B"), 2.5)
	mi.scale = Vector3(1, 0.15, 1)
	root.add_child(mi)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.01
	disc.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.2, 0.2, 0.25)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = m
	root.add_child(disc)
	for c in root.get_children():
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _make_rock() -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.6
	sm.radial_segments = 7
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = Palette.mat(Color("#FF7B00"), 3.0)
	root.add_child(mi)
	var trail := CPUParticles3D.new()
	trail.amount = 20
	trail.lifetime = 0.5
	trail.local_coords = false
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.2
	var tm := SphereMesh.new()
	tm.radius = 0.15
	tm.height = 0.3
	tm.material = Palette.mat(Color("#FFD166"), 2.5)
	trail.mesh = tm
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	trail.scale_amount_curve = curve
	root.add_child(trail)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _make_dust() -> Node3D:
	var root := Node3D.new()
	root.name = "Stardust"
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.32
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = Palette.mat(Color("#FF8FC0"), 2.2, 0.2)
	root.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color("#FF8FC0")
	l.light_energy = 0.6
	l.omni_range = 1.8
	root.add_child(l)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _burst(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 24
	p.lifetime = 0.7
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.material = Palette.mat(Color("#FFB703"), 2.5)
	p.mesh = sm
	add_child(p)
	p.global_position = pos + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)
