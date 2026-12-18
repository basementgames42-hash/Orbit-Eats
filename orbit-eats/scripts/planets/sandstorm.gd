class_name Sandstorm
extends Node3D
## Dune Diner's weather (planet_dune.json "sandstorm"). Calm → Warning (dust
## on the horizon) → Storm: sand streams across the diner, the wind shoves
## the captain along `wind`, and every station without an awning slowly
## fills with sand. A fully buried station stops cooking until the captain
## stands at it to dig it out (or the sand settles by itself after
## `auto_clear` seconds). The "sandstorm_N" unlocks put striped awnings over
## their stations for good; the last one also raises a windbreak that halves
## the wind.
##
##   "sandstorm": {"calm_time": 30, "warn_time": 4, "storm_time": 10, "push": 2.2, "wind": [-1, 0],
##                 "bury_time": 7, "dig_time": 1.0, "dig_radius": 1.7, "auto_clear": 25,
##                 "awnings": [{"unlock": "sandstorm_1", "stations": ["..."], "windbreak": false}, ...]}

enum Phase { CALM, WARNING, STORM }

var cfg: Dictionary = {}
var phase: Phase = Phase.CALM
var strength: float = 0.0    # 0 calm .. 1 full storm (eases in and out)
var _phase_t: float = 0.0
var _sand: Dictionary = {}      # station_id -> 0..1
var _buried_t: Dictionary = {}  # station_id -> seconds fully buried
var _dig: Dictionary = {}       # station_id -> dig progress seconds
var _mounds: Dictionary = {}    # station_id -> Node3D
var _awned: Dictionary = {}     # station_id -> true
var _windbreak: bool = false
var _captain: Node3D
var _streaks: CPUParticles3D
var _haze: ColorRect
var _sun: DirectionalLight3D
var _sun_energy: float = 1.0


func _ready() -> void:
	add_to_group("sandstorm")
	cfg = BalanceDB.get_planet_value("sandstorm", {})
	_captain = get_parent().get_node_or_null("Captain")
	_sun = get_parent().get_node_or_null("Sun") as DirectionalLight3D
	if _sun:
		_sun_energy = _sun.light_energy
	_build_fx()
	_refresh_awnings.call_deferred(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh_awnings(true))


func wind_dir() -> Vector3:
	var w: Array = cfg.get("wind", [-1, 0])
	return Vector3(float(w[0]), 0, float(w[1])).normalized()


## The shove on the captain right now (m/s).
func push_velocity() -> Vector3:
	var p := float(cfg.get("push", 2.2)) * (0.5 if _windbreak else 1.0)
	return wind_dir() * p * strength


func is_storming() -> bool:
	return phase == Phase.STORM and strength > 0.3


func sand_level(station_id: String) -> float:
	return float(_sand.get(station_id, 0.0))


func is_buried(station_id: String) -> bool:
	return sand_level(station_id) >= 1.0


func is_sheltered(station_id: String) -> bool:
	return _awned.has(station_id)


# --- Cycle -------------------------------------------------------------------

func _time(key: String, def: float) -> float:
	return maxf(0.1, float(cfg.get(key, def)))


func _process(delta: float) -> void:
	_phase_t += delta
	match phase:
		Phase.CALM:
			strength = move_toward(strength, 0.0, delta * 0.5)
			if _phase_t >= _time("calm_time", 30.0):
				_set_phase(Phase.WARNING)
		Phase.WARNING:
			strength = move_toward(strength, 0.15, delta * 0.2)
			if _phase_t >= _time("warn_time", 4.0):
				_set_phase(Phase.STORM)
		Phase.STORM:
			strength = move_toward(strength, 1.0, delta * 0.8)
			if _phase_t >= _time("storm_time", 10.0):
				_set_phase(Phase.CALM)
	_update_stations(delta)
	_update_fx()


func _set_phase(p: Phase) -> void:
	phase = p
	_phase_t = 0.0
	match p:
		Phase.WARNING:
			EventBus.sfx_requested.emit("pad_tick")
			TwistManager.show_hint("sandstorm", str(cfg.get("warning_hint", "Sandstorm coming! Keep your stations dug out.")))
		Phase.STORM:
			EventBus.camera_shake.emit(0.1)


## Skip to a phase at full strength (tests and the debug panel).
func force_phase(p: Phase) -> void:
	_set_phase(p)
	strength = 1.0 if p == Phase.STORM else 0.0


# --- Stations ----------------------------------------------------------------

func _stations() -> Array[Station]:
	var out: Array[Station] = []
	for s in get_tree().get_nodes_in_group("stations"):
		if s is Station and (s as Station)._active:
			out.append(s)
	return out


func _update_stations(delta: float) -> void:
	var bury := _time("bury_time", 7.0)
	for st in _stations():
		var id := st.station_id
		var lv := float(_sand.get(id, 0.0))
		if is_storming() and not _awned.has(id):
			lv = minf(1.0, lv + delta / bury * strength)
		if lv >= 1.0:
			_buried_t[id] = float(_buried_t.get(id, 0.0)) + delta
			if float(_buried_t[id]) >= _time("auto_clear", 25.0) and not is_storming():
				lv = 0.0
		else:
			_buried_t.erase(id)
		# Digging out: the captain stands at a station with sand in it.
		if lv > 0.0 and not is_storming() and _captain_near(st):
			_dig[id] = float(_dig.get(id, 0.0)) + delta
			if int(_dig[id] * 6.0) != int((_dig[id] - delta) * 6.0):
				Juice.dust_puff(get_parent(), st.global_position + Vector3(0, 0.6, 0), 0.6, 4)
			if float(_dig[id]) >= _time("dig_time", 1.0) * maxf(lv, 0.35):
				if lv >= 1.0:
					FloatingText.spawn(get_parent(), st.global_position + Vector3.UP * 2.4, str(cfg.get("dig_text", "Dug out!")), Color("#FFD166"), 70)
					EventBus.sfx_requested.emit("pickup")
					TwistManager.register_success("sandstorm")
				lv = 0.0
				_dig.erase(id)
		else:
			_dig.erase(id)
		if lv >= 1.0 and float(_sand.get(id, 0.0)) < 1.0:
			_on_buried(st)
		_sand[id] = lv
		st.twist_rate = 0.0 if lv >= 1.0 else 1.0
		_show_mound(st, lv)


func _captain_near(st: Station) -> bool:
	if _captain == null or not is_instance_valid(_captain):
		return false
	var pickup := st.get_node_or_null("PickupZone") as Node3D
	var spot := pickup.global_position if pickup else st.global_position
	var d := Vector2(_captain.global_position.x - spot.x, _captain.global_position.z - spot.z).length()
	return d <= float(cfg.get("dig_radius", 1.7))


func _on_buried(st: Station) -> void:
	EventBus.sfx_requested.emit("thud")
	if _captain:
		TwistFx.first_contact("sandstorm", cfg, _captain)


## Clear every station (tests).
func clear_all() -> void:
	for id in _sand.keys():
		_sand[id] = 0.0
	_buried_t.clear()


func _show_mound(st: Station, lv: float) -> void:
	var id := st.station_id
	var m: Node3D = _mounds.get(id)
	if lv <= 0.01:
		if m:
			m.visible = false
		return
	if m == null:
		m = Node3D.new()
		m.name = "SandMound"
		st.add_child(m)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.is_hemisphere = true
		mi.mesh = sm
		mi.material_override = Palette.mat(Color("#E9C46A"))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(mi)
		var tag := Label3D.new()
		tag.name = "Dig"
		tag.text = str(cfg.get("dig_label", "DIG!"))
		tag.font_size = 90
		tag.pixel_size = 0.005
		tag.outline_size = 24
		tag.modulate = Color("#FFF3D6")
		tag.outline_modulate = Color("#8D4F1F")
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.position = Vector3(0, 2.6, 0)
		m.add_child(tag)
		_mounds[id] = m
	m.visible = true
	var s := lerpf(0.2, 1.0, lv)
	(m.get_child(0) as Node3D).scale = Vector3(0.95 * s + 0.1, 1.15 * s, 0.85 * s + 0.1)
	var tag := m.get_node("Dig") as Label3D
	tag.visible = lv >= 1.0
	if tag.visible:
		tag.position.y = 2.6 + absf(sin(Time.get_ticks_msec() * 0.006)) * 0.25


# --- Awnings -----------------------------------------------------------------

func _refresh_awnings(animate: bool) -> void:
	for a: Dictionary in cfg.get("awnings", []):
		if not GameState.is_unlocked(str(a.get("unlock", ""))):
			continue
		if bool(a.get("windbreak", false)):
			_windbreak = true
		for id in a.get("stations", []):
			if _awned.has(str(id)):
				continue
			_awned[str(id)] = true
			_sand[str(id)] = 0.0
			for st in get_tree().get_nodes_in_group("stations"):
				if st is Station and (st as Station).station_id == str(id):
					_build_awning(st, animate)


func awned_count() -> int:
	return _awned.size()


func has_windbreak() -> bool:
	return _windbreak


## A striped cloth canopy on four poles over the station.
func _build_awning(st: Station, animate: bool) -> void:
	var root := Node3D.new()
	root.name = "Awning"
	st.add_child(root)
	var cols := [Color(str(cfg.get("awning_a", "#E63946"))), Color(str(cfg.get("awning_b", "#FFF3D6")))]
	var pole := Palette.mat(Color("#8D6E63"))
	for x in [-1.0, 1.0]:
		for z in [-0.25, 1.0]:
			var p := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = 0.06
			cm.height = 2.75
			p.mesh = cm
			p.material_override = pole
			p.position = Vector3(x, 1.375, z)
			root.add_child(p)
	for k in 6:
		var stripe := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.38, 0.05, 1.45)
		stripe.mesh = bm
		stripe.material_override = Palette.mat(cols[k % 2])
		stripe.position = Vector3(-0.95 + k * 0.38, 2.86, 0.45)
		stripe.rotation.x = 0.22
		root.add_child(stripe)
	# Scalloped valance along the front.
	for k in 6:
		var flap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		sm.is_hemisphere = true
		flap.mesh = sm
		flap.material_override = Palette.mat(cols[k % 2])
		flap.position = Vector3(-0.95 + k * 0.38, 2.98, -0.24)
		flap.rotation.x = PI
		flap.scale = Vector3(0.95, 0.7, 0.3)
		root.add_child(flap)
	if animate:
		Juice.drop_in(root, 1.0)


# --- Effects -----------------------------------------------------------------

func _build_fx() -> void:
	_streaks = CPUParticles3D.new()
	_streaks.name = "SandStreaks"
	_streaks.amount = 260
	_streaks.lifetime = 1.6
	_streaks.emitting = false
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_streaks.emission_box_extents = Vector3(3, 2.0, 11)
	var w := wind_dir()
	_streaks.position = -w * 14.0 + Vector3(0, 1.6, 0)
	_streaks.direction = w
	_streaks.spread = 6.0
	_streaks.initial_velocity_min = 14.0
	_streaks.initial_velocity_max = 20.0
	_streaks.gravity = Vector3.ZERO
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.95, 0.8, 0.55, 0.55)
	qm.material = m
	_streaks.mesh = qm
	add_child(_streaks)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_haze = ColorRect.new()
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haze.color = Color(0.85, 0.6, 0.32, 0.0)
	layer.add_child(_haze)


func _update_fx() -> void:
	var calm := bool(GameState.get_setting("reduce_motion", false))
	_streaks.emitting = strength > 0.25 and not calm
	_haze.color.a = strength * (0.22 if not calm else 0.12)
	if _sun:
		_sun.light_energy = _sun_energy * (1.0 - strength * 0.45)
