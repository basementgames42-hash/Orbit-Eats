class_name Rocket
extends Node3D
## Launch pad rocket with fuel tank slots that fill as the fuel unlocks are
## bought. When the planet is complete it rumbles, ready for launch. The HUD's
## Launch button (EventBus.launch_requested) plays the cutscene: the captain
## and robots board, the rocket lifts off in a cloud of smoke, then the
## travel screen takes over.

@export var tank_ids: Array[String] = ["fuel_1", "fuel_2", "fuel_3"]
@export var tank_radius: float = 0.85

@onready var body_root: Node3D = $Body

var _tanks: Dictionary = {}  # unlock id -> Node3D
var _ready_to_launch: bool = false
var _launching: bool = false
var _time: float = 0.0
var _flame: Node3D


func _ready() -> void:
	_build_flame()
	for i in tank_ids.size():
		var angle := PI * 0.5 + (float(i) - (tank_ids.size() - 1) * 0.5) * 0.9
		var pos := Vector3(cos(angle), 0.0, sin(angle)) * tank_radius + Vector3.UP * 0.2
		_set_tank(tank_ids[i], pos, GameState.is_unlocked(tank_ids[i]))
	EventBus.unlock_purchased.connect(_on_unlock)
	EventBus.planet_completed.connect(func(_id: String) -> void: _ready_to_launch = true)
	_ready_to_launch = GameState.planet_complete
	EventBus.launch_requested.connect(launch)


## Destination of this planet's rocket ("" if the next planet isn't out yet).
static func next_planet() -> String:
	var next := str(BalanceDB.get_planet_value("next_planet", ""))
	return next if bool(BalanceDB.planet_info(next).get("available", false)) else ""


## The launch cutscene:
##  1. the HUD fades out and the camera glides in on the rocket;
##  2. the captain and robots hop aboard one after another;
##  3. a 3-2-1 countdown with building rumble and steam;
##  4. ignition: the engine flame lights, LIFT-OFF!, and the rocket climbs
##     with the camera following;
##  5. fade out, then the travel screen.
func launch() -> void:
	var dest := next_planet()
	if _launching or dest.is_empty() or not GameState.planet_complete:
		return
	_launching = true
	_ready_to_launch = false
	body_root.position = Vector3.ZERO
	Analytics.log_event("planet_launch", {"from": BalanceDB.current_planet_id, "to": dest})
	EventBus.cinematic_changed.emit(true)
	var rig := _camera_rig()
	if rig:
		rig.cinematic(self, 12.0)
	# 1–2. Everyone hops aboard.
	var door := global_position + Vector3(0, 0.3, 0.9)
	var boarding: Array[Node3D] = []
	var captain := get_tree().get_first_node_in_group("captain") as Node3D
	if captain:
		captain.set_physics_process(false)
		boarding.append(captain)
	for r: Node3D in get_tree().get_nodes_in_group("robots"):
		r.set_physics_process(false)
		boarding.append(r)
	await get_tree().create_timer(0.4).timeout
	for i in boarding.size():
		_hop_aboard(boarding[i], door, i * 0.18)
	await get_tree().create_timer(0.75 + boarding.size() * 0.18).timeout
	# 3. Countdown.
	for n in ["3", "2", "1"]:
		EventBus.cinematic_caption.emit(n)
		EventBus.sfx_requested.emit("pad_tick")
		var strength := 0.08 + 0.06 * (3 - int(n))
		for k in 4:
			EventBus.camera_shake.emit(strength)
			Juice.dust_puff(get_parent(), global_position + Vector3(0, 0.1, 0), 1.2, 6)
			await get_tree().create_timer(0.14).timeout
	# 4. Ignition and lift-off.
	EventBus.cinematic_caption.emit("LIFT-OFF!")
	EventBus.sfx_requested.emit("unlock")
	_flame.visible = true
	Juice.dust_puff(get_parent(), global_position, 2.4, 18)
	EventBus.camera_shake.emit(0.35)
	if rig:
		rig.cinematic(body_root, 14.0)
	var up := create_tween()
	up.tween_property(body_root, "position:y", 32.0, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for i in 14:
		Juice.dust_puff(get_parent(), body_root.global_position + Vector3(0, -0.4, 0), 0.7, 5)
		await get_tree().create_timer(0.13).timeout
	# 5. Off to the next planet.
	EventBus.fade_out_requested.emit()
	await up.finished
	Travel.begin(get_tree(), dest)


## A boarder hops to the rocket door in a little arc, then pops inside.
func _hop_aboard(n: Node3D, door: Vector3, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	var from := n.global_position
	var tw := n.create_tween()
	tw.tween_method(func(t: float) -> void:
		n.global_position = from.lerp(door, t) + Vector3.UP * sin(t * PI) * 1.2, 0.0, 1.0, 0.55) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		n.visible = false
		EventBus.sfx_requested.emit("pickup")
		Juice.dust_puff(get_parent(), door, 0.4, 5))


func _camera_rig() -> CameraRig:
	var cam := get_viewport().get_camera_3d()
	return cam.get_parent() as CameraRig if cam else null


## Engine flame under the rocket: a glowing cone that flickers.
func _build_flame() -> void:
	_flame = Node3D.new()
	_flame.name = "Flame"
	var outer := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.42
	cone.bottom_radius = 0.04
	cone.height = 1.6
	cone.radial_segments = 12
	cone.rings = 1
	outer.mesh = cone
	outer.material_override = Palette.mat(Color("#FF8C42"), 3.0)
	outer.position.y = -0.7
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.add_child(outer)
	var inner := MeshInstance3D.new()
	var core := CylinderMesh.new()
	core.top_radius = 0.24
	core.bottom_radius = 0.02
	core.height = 1.0
	core.radial_segments = 10
	core.rings = 1
	inner.mesh = core
	inner.material_override = Palette.mat(Color("#FFE8A3"), 4.0)
	inner.position.y = -0.45
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.add_child(inner)
	var light := OmniLight3D.new()
	light.light_color = Color("#FF9A4D")
	light.light_energy = 2.5
	light.omni_range = 6.0
	light.position.y = -0.6
	_flame.add_child(light)
	_flame.visible = false
	body_root.add_child(_flame)


func _set_tank(id: String, pos: Vector3, full: bool) -> void:
	if _tanks.has(id):
		_tanks[id].queue_free()
	var tank := ModelFactory.fuel_tank(full)
	tank.position = pos
	body_root.add_child(tank)
	_tanks[id] = tank


func _on_unlock(id: String) -> void:
	if not _tanks.has(id):
		return
	var pos: Vector3 = _tanks[id].position
	_set_tank(id, pos, true)
	var tank: Node3D = _tanks[id]
	tank.scale = Vector3(1.4, 0.4, 1.4)
	create_tween().tween_property(tank, "scale", Vector3.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_time += delta
	if _flame and _flame.visible:
		var f := 1.0 + sin(_time * 38.0) * 0.12 + sin(_time * 23.0) * 0.08
		_flame.scale = Vector3(1.0 / f, f, 1.0 / f)
	if not _ready_to_launch or _launching:
		return
	# Fueled and waiting: a gentle idle rumble.
	body_root.position = Vector3(sin(_time * 40.0) * 0.03, absf(sin(_time * 3.0)) * 0.05, cos(_time * 37.0) * 0.03)
