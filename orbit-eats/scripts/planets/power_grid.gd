class_name PowerGrid
extends Node3D
## Volt Vista's power (planet_volt.json "power_outage"). Power on → Flicker
## (lights stutter, the reactor sparks) → Outage: the diner goes dark, the
## floor's circuits die and every station stops cooking until the captain
## runs to a breaker and holds it for a moment (or it comes back by itself
## after `auto_restore` seconds). The "power_outage_N" unlocks help:
##   power_outage_1: a second breaker on the other side
##   power_outage_2: surge protector (outages come less often)
##   power_outage_3: backup battery (stations keep cooking at half speed)
##   power_outage_4: auto-reset (power comes back after a few seconds)
##
##   "power_outage": {"on_time": 34, "flicker_time": 3, "auto_restore": 15, "flip_time": 0.7,
##                    "breaker_radius": 1.5, "breakers": [{"pos": [x, z], "unlock": ""}, ...],
##                    "surge_unlock": "...", "surge_factor": 1.6, "backup_unlock": "...", "backup_rate": 0.5,
##                    "reset_unlock": "...", "reset_time": 4}

enum Phase { ON, FLICKER, OUT }

signal power_changed(level: float)

var cfg: Dictionary = {}
var phase: Phase = Phase.ON
var power: float = 1.0        # 1 lights on .. 0 blackout (what the visuals follow)
var _phase_t: float = 0.0
var _flip_t: float = 0.0
var _breakers: Array[Dictionary] = []  # {node, unlock, built, lever, light, tag}
var _captain: Node3D
var _env: Environment
var _env_ambient: float = 0.4
var _env_bg: float = 1.0
var _lights: Array[Light3D] = []
var _light_energy: Array[float] = []
var _calm: bool = false      # Reduce Motion: dim instead of flashing
var _alarm: OmniLight3D


func _ready() -> void:
	add_to_group("power_grid")
	cfg = BalanceDB.get_planet_value("power_outage", {})
	_captain = get_parent().get_node_or_null("Captain")
	_calm = bool(GameState.get_setting("reduce_motion", false))
	var we := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		we.environment = we.environment.duplicate()  # the scene's copy is shared and cached
		_env = we.environment
		_env_ambient = _env.ambient_light_energy
		_env_bg = _env.background_energy_multiplier
	for n in ["Sun", "KitchenLight"]:
		var l := get_parent().get_node_or_null(n) as Light3D
		if l:
			_lights.append(l)
			_light_energy.append(Perf.sun_strength(l as DirectionalLight3D) if l is DirectionalLight3D else l.light_energy)
	_alarm = OmniLight3D.new()
	_alarm.light_color = Color("#FF2D55")
	_alarm.omni_range = 16.0
	_alarm.light_energy = 0.0
	_alarm.position = Vector3(0, 5, -2)
	add_child(_alarm)
	for b: Dictionary in cfg.get("breakers", []):
		var pos: Array = b["pos"]
		_breakers.append({"pos": Vector3(float(pos[0]), 0, float(pos[1])), "unlock": str(b.get("unlock", "")), "built": false})
	_refresh_breakers(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh_breakers(true))


func is_out() -> bool:
	return phase == Phase.OUT


func _has(key: String) -> bool:
	var id := str(cfg.get(key, ""))
	return not id.is_empty() and GameState.is_unlocked(id)


func on_time() -> float:
	return float(cfg.get("on_time", 34.0)) * (float(cfg.get("surge_factor", 1.6)) if _has("surge_unlock") else 1.0)


func restore_time() -> float:
	return float(cfg.get("reset_time", 4.0)) if _has("reset_unlock") else float(cfg.get("auto_restore", 15.0))


func outage_rate() -> float:
	return float(cfg.get("backup_rate", 0.5)) if _has("backup_unlock") else 0.0


# --- Cycle -------------------------------------------------------------------

func _process(delta: float) -> void:
	_phase_t += delta
	match phase:
		Phase.ON:
			power = move_toward(power, 1.0, delta * 3.0)
			if _phase_t >= on_time():
				_set_phase(Phase.FLICKER)
		Phase.FLICKER:
			# Three slow dips, not a strobe: a dip every second at most.
			var dip := 0.25 if _calm else 0.6
			power = move_toward(power, 1.0 - dip * step_f(sin(_phase_t * TAU) - 0.2), delta * 6.0)
			if _phase_t >= float(cfg.get("flicker_time", 3.0)):
				_set_phase(Phase.OUT)
		Phase.OUT:
			power = move_toward(power, 0.0, delta * 4.0)
			_check_breakers(delta)
			if phase == Phase.OUT and _phase_t >= restore_time():
				restore(false)
	var rate := outage_rate() if phase == Phase.OUT else 1.0
	for s in get_tree().get_nodes_in_group("stations"):
		if s is Station:
			(s as Station).twist_rate = rate
	_apply_visuals()


static func step_f(x: float) -> float:
	return 1.0 if x > 0.2 else 0.0


func _set_phase(p: Phase) -> void:
	phase = p
	_phase_t = 0.0
	_flip_t = 0.0
	match p:
		Phase.FLICKER:
			EventBus.sfx_requested.emit("pad_tick")
			TwistManager.show_hint("power_outage", str(cfg.get("warning_hint", "The power's flickering! Get ready to hit the breaker.")))
		Phase.OUT:
			EventBus.sfx_requested.emit("thud")
			EventBus.camera_shake.emit(0.15)
			if _captain:
				TwistFx.first_contact("power_outage", cfg, _captain)


## Power back on (from a breaker, or by itself).
func restore(by_captain: bool) -> void:
	if phase != Phase.OUT:
		return
	_set_phase(Phase.ON)
	EventBus.sfx_requested.emit("unlock" if by_captain else "popup")
	if by_captain:
		TwistManager.register_success("power_outage")
		if _captain:
			FloatingText.spawn(get_parent(), _captain.global_position + Vector3.UP * 2.2, str(cfg.get("restore_text", "Power on!")), Color("#FFF35C"), 80)
	EventBus.camera_shake.emit(0.08)


## Skip to a phase (tests and the debug panel).
func force_phase(p: Phase) -> void:
	_set_phase(p)
	power = 0.0 if p == Phase.OUT else 1.0


# --- Breakers ----------------------------------------------------------------

func _refresh_breakers(animate: bool) -> void:
	for b in _breakers:
		if b["built"]:
			continue
		var u := str(b["unlock"])
		if u.is_empty() or GameState.is_unlocked(u):
			_build_breaker(b, animate)


func breaker_count() -> int:
	var n := 0
	for b in _breakers:
		if b["built"]:
			n += 1
	return n


func breaker_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b in _breakers:
		if b["built"]:
			out.append(b["pos"])
	return out


func _check_breakers(delta: float) -> void:
	var near: Dictionary = {}
	if _captain and is_instance_valid(_captain):
		for b in _breakers:
			if b["built"] and Vector2(_captain.global_position.x - b["pos"].x, _captain.global_position.z - b["pos"].z).length() <= float(cfg.get("breaker_radius", 1.5)):
				near = b
	if near.is_empty():
		_flip_t = 0.0
	else:
		_flip_t += delta
		var lever: Node3D = near["lever"]
		lever.rotation.x = lerpf(-0.7, 0.7, clampf(_flip_t / float(cfg.get("flip_time", 0.7)), 0.0, 1.0))
		if _flip_t >= float(cfg.get("flip_time", 0.7)):
			restore(true)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	for b in _breakers:
		if b["built"]:
			(b["tag"] as Label3D).position.y = 2.7 + pulse * 0.2


func _build_breaker(b: Dictionary, animate: bool) -> void:
	b["built"] = true
	var root := Node3D.new()
	root.name = "Breaker"
	root.position = b["pos"]
	add_child(root)
	PropKit.place(TwistProps.breaker(), root, "Box")
	var lever := PropKit.place(TwistProps.breaker_lever(), root, "Lever")
	lever.position = Vector3(0, 0.78, 0.06)
	lever.rotation.x = 0.7
	b["lever"] = lever
	var bulb := PropKit.place(TwistProps.lamp_dome(0.13), root, "Bulb", false)
	bulb.position = Vector3(0, 1.79, -0.2)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color("#FF2D55")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("#FF2D55")
	bulb.material_override = bulb_mat
	b["bulb"] = bulb_mat
	var tag := Label3D.new()
	tag.text = str(cfg.get("breaker_label", "FLIP!"))
	tag.font_size = 90
	tag.pixel_size = 0.005
	tag.outline_size = 24
	tag.modulate = Color("#FFF35C")
	tag.outline_modulate = Color("#7B2CBF")
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 2.7, 0)
	tag.visible = false
	root.add_child(tag)
	b["tag"] = tag
	if animate:
		Juice.drop_in(root, 1.0)


# --- Visuals -----------------------------------------------------------------

func _apply_visuals() -> void:
	if _env:
		_env.ambient_light_energy = lerpf(0.06, _env_ambient, power)
		_env.background_energy_multiplier = lerpf(0.35, _env_bg, power)
	for i in _lights.size():
		var full := Perf.sun_strength(_lights[i] as DirectionalLight3D) if _lights[i] is DirectionalLight3D else _light_energy[i]
		_lights[i].light_energy = full * lerpf(0.05, 1.0, power)
	var out := phase == Phase.OUT
	_alarm.light_energy = (0.9 + 0.6 * sin(Time.get_ticks_msec() * 0.008)) if out else 0.0
	for b in _breakers:
		if not b["built"]:
			continue
		(b["tag"] as Label3D).visible = out
		(b["bulb"] as StandardMaterial3D).emission_energy_multiplier = (2.5 + 2.0 * sin(Time.get_ticks_msec() * 0.012)) if out else 0.3
		if not out:
			(b["lever"] as Node3D).rotation.x = move_toward((b["lever"] as Node3D).rotation.x, 0.7, get_process_delta_time() * 3.0)
	power_changed.emit(power)
