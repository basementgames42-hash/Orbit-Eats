class_name Rocket
extends Node3D
## The rocket on its launch pad. It runs on soda: the glass tanks round it
## fill up while the captain pays on the fuel circle. Fully fuelled, the pad
## lights chase and it steams quietly, ready to go. The HUD's Launch button
## (EventBus.launch_requested) plays the cutscene: the crew climbs aboard,
## 3-2-1, and it lifts off on a column of smoke; the travel screen takes over.

@export var tank_ids: Array[String] = ["fuel_1", "fuel_2", "fuel_3"]
@export var tank_radius: float = 0.93

## Launch countdown: seconds each of 3, 2, 1 stays up, in rumble ticks.
const COUNT_SECONDS := 1.0
const COUNT_TICKS := 7
const CLIMB_SECONDS := 2.8
const CLIMB_HEIGHT := 34.0

@onready var body_root: Node3D = $Body


## One soda tank.
class Tank:
	var id: String
	var node: Node3D
	var soda: MeshInstance3D
	var mat: ShaderMaterial
	var lamp: MeshInstance3D
	var color: Color
	var level: float = 0.0   # what it shows, 0-1
	var full: bool = false   # bought
	var done: bool = false   # filled to the brim and celebrated

var _tanks: Array[Tank] = []
var _ready_to_launch: bool = false
var _launching: bool = false
var _time: float = 0.0
var _hatch: Node3D
var _beacon: MeshInstance3D
var _lamps: ShaderMaterial
var _lamp_speed: float = 0.7
var _lamp_clock: float = 0.0
var _steam: CPUParticles3D
var _rumble: float = 0.0
var _drops: Array[MeshInstance3D] = []
var _drop_wait: float = 0.0


func _ready() -> void:
	_build()
	EventBus.unlock_purchased.connect(_on_unlock)
	EventBus.planet_completed.connect(func(_id: String) -> void: _on_fuelled())
	EventBus.launch_requested.connect(launch)
	if GameState.planet_complete:
		_set_ready()


## Destination of this planet's rocket ("" if the next planet isn't out yet).
static func next_planet() -> String:
	var next := str(BalanceDB.get_planet_value("next_planet", ""))
	return next if bool(BalanceDB.planet_info(next).get("available", false)) else ""


# --- Building --------------------------------------------------------------------------

func _build() -> void:
	PropKit.place(RocketBuilder.pad(), self, "Pad")
	var lamps := PropKit.place(RocketBuilder.lamps(), self, "Lamps", false)
	_lamps = RocketBuilder.shader_material(RocketBuilder.LAMP_SHADER)
	lamps.material_override = _lamps
	body_root.position = Vector3(0, 0.1, 0)
	PropKit.place(RocketBuilder.hull(), body_root, "Hull")
	_hatch = PropKit.place(RocketBuilder.hatch(), body_root, "Hatch")
	_hatch.position = RocketBuilder.HATCH - Vector3(RocketBuilder.HATCH_R, 0, 0)
	_beacon = PropKit.place(RocketBuilder.beacon(), body_root, "Beacon", false)
	_beacon.position.y = 3.53
	for i in tank_ids.size():
		_tanks.append(_build_tank(i))
	_steam = RocketBuilder.smoke(14, 0.3, 1.5)
	_steam.name = "Steam"
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_steam.emission_ring_axis = Vector3.UP
	_steam.emission_ring_radius = 0.8
	_steam.emission_ring_inner_radius = 0.45
	_steam.emission_ring_height = 0.1
	_steam.direction = Vector3.UP
	_steam.spread = 40.0
	_steam.initial_velocity_min = 0.2
	_steam.initial_velocity_max = 0.6
	_steam.radial_accel_min = 0.5
	_steam.radial_accel_max = 1.2
	_steam.position.y = 0.2
	add_child(_steam)


func _build_tank(i: int) -> Tank:
	var t := Tank.new()
	t.id = tank_ids[i]
	t.color = RocketBuilder.FLAVOURS[i % RocketBuilder.FLAVOURS.size()]
	var a := PI * 0.5 - (float(i) - (tank_ids.size() - 1) * 0.5) * 0.9
	t.node = Node3D.new()
	t.node.name = "Tank%d" % (i + 1)
	t.node.position = Vector3(cos(a), 0.0, sin(a)) * tank_radius + Vector3.UP * 0.02
	t.node.rotation.y = PI * 0.5 - a
	body_root.add_child(t.node)
	t.soda = PropKit.place(RocketBuilder.soda(), t.node, "Soda", false)
	t.soda.position.y = RocketBuilder.SODA_FROM
	t.mat = RocketBuilder.shader_material(RocketBuilder.SODA_SHADER)
	t.mat.set_shader_parameter("tint", t.color)
	t.soda.material_override = t.mat
	PropKit.place(RocketBuilder.tank(), t.node, "Glass")
	t.lamp = PropKit.place(RocketBuilder.beacon(), t.node, "Lamp", false)
	t.lamp.position = Vector3(0, 1.175, 0.16)
	t.full = GameState.is_unlocked(t.id)
	t.done = t.full
	t.level = 1.0 if t.full else 0.0
	_show_level(t)
	return t


func _show_level(t: Tank) -> void:
	t.soda.visible = t.level > 0.004
	t.soda.scale.y = maxf(0.004, t.level) * RocketBuilder.SODA_HEIGHT
	t.mat.set_shader_parameter("level", t.level)
	t.lamp.material_override = Palette.mat(Color("#5CF28C") if t.done else Color("#FF6B6B"), 1.4 if t.done else 0.5)


# --- Fuelling ------------------------------------------------------------------------------

## The share of this tank's price already paid on its circle.
func _paid_share(t: Tank) -> float:
	var paid := float(GameState.pad_paid.get(t.id, 0))
	if paid <= 0.0:
		return 0.0
	var pad := _pad_of(t)
	# Not quite to the brim until it's paid off, so a full tank means full.
	return clampf(paid / maxf(1.0, pad.cost), 0.0, 0.9) if pad else 0.0


func _pad_of(t: Tank) -> UnlockPad:
	return get_parent().get_node_or_null("UnlockPads/Pad_" + t.id) as UnlockPad


## The soda rises towards what's been paid for (a whole tank takes a second).
func _fill(delta: float) -> void:
	for t in _tanks:
		if t.done:
			continue
		var want := 1.0 if t.full else _paid_share(t)
		if want > t.level:
			t.level = minf(want, t.level + delta * 0.95)
			_show_level(t)
			_drip(t, delta)
			t.node.scale = Vector3(1.0 + sin(_time * 26.0) * 0.012, 1.0 - sin(_time * 26.0) * 0.012, 1.0 + sin(_time * 26.0) * 0.012)
		if t.level >= 1.0 and t.full:
			_tank_full(t)


## Blobs of soda leap from the fuel circle into the top of the tank.
func _drip(t: Tank, delta: float) -> void:
	_drop_wait -= delta
	if _drop_wait > 0.0:
		return
	_drop_wait = 0.075
	var pad := _pad_of(t)
	var from := (pad.global_position if pad else global_position + Vector3(0, 0, 2.0)) + Vector3(randf_range(-0.25, 0.25), 0.25, randf_range(-0.25, 0.25))
	var to := t.node.global_position + Vector3(0, 1.3, 0)
	var drop: MeshInstance3D = _drops.pop_back() if not _drops.is_empty() else PropKit.place(PropKit.cached("soda_drop", func(k: PropKit) -> void:
		k.ball(0.1, Vector3.ZERO, Color.WHITE), false), self, "Drop", false)
	drop.material_override = Palette.mat(t.color, 0.35)
	drop.visible = true
	var tw := drop.create_tween()
	tw.tween_method(func(f: float) -> void:
		drop.global_position = from.lerp(to, f) + Vector3.UP * sin(f * PI) * 1.1
		drop.scale = Vector3.ONE * (0.7 + 0.5 * sin(f * PI)), 0.0, 1.0, 0.34)
	tw.tween_callback(func() -> void:
		drop.visible = false
		_drops.append(drop))


func _on_unlock(id: String) -> void:
	for t in _tanks:
		if t.id == id:
			t.full = true


func _tank_full(t: Tank) -> void:
	t.done = true
	_show_level(t)
	t.mat.set_shader_parameter("fizz", 1.1)
	EventBus.sfx_requested.emit("pickup")
	Juice.star_burst(get_parent(), t.node.global_position + Vector3(0, 1.35, 0), [t.color, Color.WHITE, RocketBuilder.GOLD], 14)
	var tw := t.node.create_tween()
	tw.tween_property(t.node, "scale", Vector3(1.22, 0.8, 1.22), 0.1)
	tw.tween_property(t.node, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: t.mat.set_shader_parameter("fizz", v), 1.1, 0.4, 0.9)
	_hop(0.12)


## The whole rocket gives a happy little jump.
func _hop(height: float) -> void:
	if _launching:
		return
	var tw := body_root.create_tween()
	tw.tween_property(body_root, "scale", Vector3(1.05, 0.93, 1.05), 0.09)
	tw.tween_property(body_root, "scale", Vector3(0.97, 1.05, 0.97), 0.12)
	tw.parallel().tween_property(body_root, "position:y", 0.1 + height, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(body_root, "position:y", 0.1, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(body_root, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The last tank was bought: wait for it to fill, then celebrate.
func _on_fuelled() -> void:
	while _tanks.any(func(t: Tank) -> bool: return not t.done):
		await get_tree().process_frame
		if not is_inside_tree() or _launching:
			return
	await get_tree().create_timer(0.35).timeout
	if _launching:
		return
	_set_ready()
	_hop(0.35)
	EventBus.camera_shake.emit(0.12)
	Juice.ring_wave(get_parent(), global_position + Vector3(0, 0.16, 0), 3.4, RocketBuilder.GOLD)
	Juice.dust_puff(get_parent(), global_position, 1.8, 16)
	Juice.star_burst(get_parent(), global_position + Vector3(0, 3.4, 0), [RocketBuilder.FLAVOURS[0], RocketBuilder.FLAVOURS[1], RocketBuilder.FLAVOURS[2], Color.WHITE], 34, 1.5)


func _set_ready() -> void:
	_ready_to_launch = true
	_lamps.set_shader_parameter("ready", 1.0)
	_steam.emitting = true


func _process(delta: float) -> void:
	_time += delta
	_fill(delta)
	_lamp_clock = fmod(_lamp_clock + delta * _lamp_speed, 1.0)
	_lamps.set_shader_parameter("clock", _lamp_clock)
	_beacon.scale = Vector3.ONE * (1.0 + 0.35 * maxf(0.0, sin(_time * (6.0 if _launching else 2.6))))
	if _rumble > 0.0:
		body_root.position.x = sin(_time * 47.0) * _rumble
		body_root.position.z = cos(_time * 41.0) * _rumble
	elif _ready_to_launch and not _launching:
		# Fuelled and waiting: it breathes, and sways a little.
		body_root.rotation.z = sin(_time * 1.7) * 0.012


# --- The launch ------------------------------------------------------------------------------

## The cutscene:
##  1. the HUD fades out, the camera glides in and the hatch swings open;
##  2. the captain and the robots hop aboard one after another;
##  3. a 3-2-1 countdown: steam pours out, the lamps race, it starts to shake;
##  4. ignition: the engine lights, LIFT-OFF!, and it climbs on a column of
##     smoke with the camera following;
##  5. fade out, then the travel screen.
func launch() -> void:
	var dest := next_planet()
	if _launching or dest.is_empty() or not GameState.planet_complete:
		return
	_launching = true
	_ready_to_launch = false
	body_root.rotation = Vector3.ZERO
	Analytics.log_event("planet_launch", {"from": BalanceDB.current_planet_id, "to": dest})
	EventBus.cinematic_changed.emit(true)
	var rig := _camera_rig()
	if rig:
		rig.cinematic(self, 12.0)
	_hatch.create_tween().tween_property(_hatch, "rotation:y", -2.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 1-2. Everyone hops aboard.
	var crew: Array[Node3D] = []
	var captain := get_tree().get_first_node_in_group("captain") as Node3D
	if captain:
		crew.append(captain)
	for r: Node3D in get_tree().get_nodes_in_group("robots"):
		crew.append(r)
	for n in crew:
		n.set_physics_process(false)
	await get_tree().create_timer(0.45).timeout
	for i in crew.size():
		_hop_aboard(crew[i], i, crew.size())
	await get_tree().create_timer(0.8 + crew.size() * 0.18).timeout
	var shut := _hatch.create_tween()
	shut.tween_property(_hatch, "rotation:y", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	shut.tween_callback(func() -> void: EventBus.sfx_requested.emit("thud"))
	# 3. Countdown: about a second per number, everything building up.
	var flame := RocketBuilder.flame()
	flame.position.y = RocketBuilder.NOZZLE_Y
	body_root.add_child(flame)
	_steam.emitting = true
	for n in 3:
		EventBus.cinematic_caption.emit(str(3 - n))
		EventBus.sfx_requested.emit("pad_tick")
		_lamp_speed = 1.2 + n * 0.9
		_rumble = 0.006 + 0.01 * n
		_venting(n)
		if n == 2:
			create_tween().tween_method(func(p: float) -> void: RocketBuilder.set_flame(flame, p), 0.0, 0.3, 0.5).set_delay(0.4)
		# Timed by the clock, so a slow frame rate can't stretch the count.
		var until := Time.get_ticks_msec() + roundi(COUNT_SECONDS * 1000.0)
		while Time.get_ticks_msec() < until:
			EventBus.camera_shake.emit(0.03 + 0.035 * n)
			var left := float(until - Time.get_ticks_msec()) / 1000.0
			await get_tree().create_timer(clampf(left, 0.0, COUNT_SECONDS / COUNT_TICKS)).timeout
	# 4. Ignition and lift-off.
	EventBus.cinematic_caption.emit("LIFT-OFF!")
	EventBus.sfx_requested.emit("unlock")
	EventBus.camera_shake.emit(0.35)
	create_tween().tween_method(func(p: float) -> void: RocketBuilder.set_flame(flame, p), 0.3, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFA254")
	glow.light_energy = 5.0
	glow.omni_range = 7.0
	glow.position.y = -0.4
	flame.add_child(glow)
	_steam.emitting = false
	_blast()
	var trail := RocketBuilder.smoke(130, 0.95, 1.4, true)
	trail.direction = Vector3.DOWN
	trail.spread = 14.0
	trail.initial_velocity_min = 2.0
	trail.initial_velocity_max = 4.5
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.18
	trail.position.y = -1.3
	body_root.add_child(trail)
	trail.emitting = true
	if rig:
		rig.cinematic(body_root, 15.0)
	# It leans on its flame for a moment, then goes.
	var up := create_tween()
	up.tween_method(func(f: float) -> void:
		body_root.position.y = 0.1 + CLIMB_HEIGHT * pow(f, 2.7)
		body_root.rotation.y = f * 0.9
		_rumble = 0.026 * (1.0 - f), 0.0, 1.0, CLIMB_SECONDS)
	await get_tree().create_timer(CLIMB_SECONDS - 0.75).timeout
	# 5. Off to the next planet.
	EventBus.fade_out_requested.emit()
	await up.finished
	Travel.begin(get_tree(), dest)


## Steam pours out from under the rocket, more with each number (0-2).
func _venting(n: int) -> void:
	var s := RocketBuilder.smoke(18 + n * 10, 0.42 + n * 0.14, 1.0)
	s.name = "Vent"
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	s.emission_ring_axis = Vector3.UP
	s.emission_ring_radius = 0.75
	s.emission_ring_inner_radius = 0.5
	s.emission_ring_height = 0.05
	s.direction = Vector3.UP
	s.spread = 30.0
	s.initial_velocity_min = 0.3
	s.initial_velocity_max = 0.8 + n * 0.3
	s.radial_accel_min = 3.0 + n * 2.0
	s.radial_accel_max = 6.0 + n * 3.0
	add_child(s)
	s.position.y = 0.25
	s.emitting = true
	await get_tree().create_timer(COUNT_SECONDS).timeout
	if is_instance_valid(s):
		s.emitting = false


## Smoke rolls out over the floor as the engine lights.
func _blast() -> void:
	Juice.ring_wave(get_parent(), global_position + Vector3(0, 0.18, 0), 5.0, Color("#FFE9C2"))
	var roll := RocketBuilder.smoke(46, 1.05, 1.7, true)
	roll.one_shot = true
	roll.explosiveness = 0.55
	roll.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	roll.emission_ring_axis = Vector3.UP
	roll.emission_ring_radius = 0.7
	roll.emission_ring_inner_radius = 0.3
	roll.emission_ring_height = 0.05
	roll.direction = Vector3.UP
	roll.spread = 25.0
	roll.initial_velocity_min = 0.2
	roll.initial_velocity_max = 0.6
	roll.radial_accel_min = 9.0
	roll.radial_accel_max = 16.0
	roll.damping_min = 4.0
	roll.damping_max = 6.0
	roll.gravity = Vector3(0, 0.35, 0)
	add_child(roll)
	roll.position.y = 0.3
	roll.emitting = true


## A crew member hops up to the hatch and pops inside. Anyone far away turns
## up beside the rocket first, instead of flying across the whole diner.
func _hop_aboard(n: Node3D, index: int, count: int) -> void:
	var door := body_root.to_global(RocketBuilder.HATCH + Vector3(0, -0.25, 0.1))
	if n.global_position.distance_to(global_position) > 4.5:
		var a := PI * 0.5 + (float(index) - (count - 1) * 0.5) * 0.42
		Juice.dust_puff(get_parent(), n.global_position, 0.5, 6)
		n.global_position = global_position + Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
		Juice.dust_puff(get_parent(), n.global_position, 0.5, 6)
	n.rotation.y = atan2(-(door.x - n.global_position.x), -(door.z - n.global_position.z))
	await get_tree().create_timer(0.1 + index * 0.18).timeout
	var from := n.global_position
	var size := n.scale
	var tw := n.create_tween()
	tw.tween_method(func(t: float) -> void:
		n.global_position = from.lerp(door, t) + Vector3.UP * sin(t * PI) * 0.9
		n.scale = size * lerpf(1.0, 0.42, smoothstep(0.35, 1.0, t)), 0.0, 1.0, 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.1)
	tw.tween_callback(func() -> void:
		n.visible = false
		EventBus.sfx_requested.emit("pickup")
		Juice.dust_puff(get_parent(), door + Vector3(0, 0.1, 0.1), 0.25, 5, Color("#FFE9B0")))


func _camera_rig() -> CameraRig:
	var cam := get_viewport().get_camera_3d()
	return cam.get_parent() as CameraRig if cam else null
