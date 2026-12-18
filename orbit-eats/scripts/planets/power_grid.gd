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
var _alarm: OmniLight3D


func _ready() -> void:
	add_to_group("power_grid")
	cfg = BalanceDB.get_planet_value("power_outage", {})
	_captain = get_parent().get_node_or_null("Captain")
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
			_light_energy.append(l.light_energy)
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
			var t := Time.get_ticks_msec() * 0.001
			power = 0.35 + 0.65 * step_f(sin(t * 31.0) + sin(t * 17.0) * 0.6)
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
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 1.5, 0.35)
	body.mesh = bm
	body.material_override = Palette.mat(Color("#4A4E69"), 0.0, 0.4)
	body.position = Vector3(0, 0.95, -0.2)
	root.add_child(body)
	var face := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.82, 1.2, 0.04)
	face.mesh = fm
	face.material_override = Palette.mat(Color("#22223B"))
	face.position = Vector3(0, 0.95, -0.01)
	root.add_child(face)
	# Hazard stripes along the top.
	for k in 5:
		var s := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.16, 0.1, 0.05)
		s.mesh = sm
		s.material_override = Palette.mat(Color("#FFD60A") if k % 2 == 0 else Color("#111111"))
		s.position = Vector3(-0.32 + k * 0.16, 1.62, 0.0)
		root.add_child(s)
	var lever := Node3D.new()
	lever.position = Vector3(0, 0.9, 0.05)
	lever.rotation.x = 0.7
	root.add_child(lever)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.1, 0.5, 0.1)
	arm.mesh = am
	arm.material_override = Palette.mat(Color("#B8C4CC"), 0.0, 0.3)
	arm.position = Vector3(0, 0.25, 0)
	lever.add_child(arm)
	var knob := MeshInstance3D.new()
	var km := SphereMesh.new()
	km.radius = 0.11
	km.height = 0.22
	knob.mesh = km
	knob.material_override = Palette.mat(Color("#E63946"), 0.6)
	knob.position = Vector3(0, 0.52, 0)
	lever.add_child(knob)
	b["lever"] = lever
	var bulb := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.12
	bs.height = 0.24
	bulb.mesh = bs
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color("#FF2D55")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("#FF2D55")
	bulb.material_override = bulb_mat
	bulb.position = Vector3(0, 1.85, -0.15)
	root.add_child(bulb)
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
		_lights[i].light_energy = _light_energy[i] * lerpf(0.05, 1.0, power)
	var out := phase == Phase.OUT
	_alarm.light_energy = (0.9 + 0.6 * sin(Time.get_ticks_msec() * 0.008)) if out else 0.0
	for b in _breakers:
		if not b["built"]:
			continue
		(b["tag"] as Label3D).visible = out
		(b["bulb"] as StandardMaterial3D).emission_energy_multiplier = (2.5 + 2.0 * sin(Time.get_ticks_msec() * 0.012)) if out else 0.3
		if not out:
			(b["lever"] as Node3D).rotation.x = move_toward((b["lever"] as Node3D).rotation.x, 0.7, 0.05)
	power_changed.emit(power)
