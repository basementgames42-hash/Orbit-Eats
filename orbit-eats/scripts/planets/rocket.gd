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
## Launch countdown: seconds each of 3, 2, 1 stays up, in rumble ticks.
const COUNT_SECONDS := 1.0
const COUNT_TICKS := 7


func _ready() -> void:
	_build_hull()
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
	# 3. Countdown: about a second per number, the rumble building.
	for n in ["3", "2", "1"]:
		EventBus.cinematic_caption.emit(n)
		EventBus.sfx_requested.emit("pad_tick")
		var strength := 0.08 + 0.06 * (3 - int(n))
		# Timed by the clock, so a slow frame rate can't stretch the count.
		var until := Time.get_ticks_msec() + roundi(COUNT_SECONDS * 1000.0)
		var k := 0
		while Time.get_ticks_msec() < until:
			EventBus.camera_shake.emit(strength)
			if k % 2 == 0:
				Juice.dust_puff(get_parent(), global_position + Vector3(0, 0.1, 0), 1.2, 6)
			k += 1
			var left := float(until - Time.get_ticks_msec()) / 1000.0
			await get_tree().create_timer(clampf(left, 0.0, COUNT_SECONDS / COUNT_TICKS)).timeout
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
	_blink_lights()
	if _flame and _flame.visible:
		var f := 1.0 + sin(_time * 38.0) * 0.12 + sin(_time * 23.0) * 0.08
		_flame.scale = Vector3(1.0 / f, f, 1.0 / f)
	if not _ready_to_launch or _launching:
		return
	# Fueled and waiting: a gentle idle rumble.
	body_root.position = Vector3(sin(_time * 40.0) * 0.03, absf(sin(_time * 3.0)) * 0.05, cos(_time * 37.0) * 0.03)


# --- Hull ----------------------------------------------------------------------

## Hull profile (height 0..1, radius 0..1) lathed into a smooth body.
const HULL_PROFILE := [
	Vector2(0.0, 0.78), Vector2(0.05, 0.92), Vector2(0.14, 0.99), Vector2(0.3, 1.0), Vector2(0.48, 0.98),
	Vector2(0.6, 0.92), Vector2(0.7, 0.8), Vector2(0.79, 0.63), Vector2(0.87, 0.44), Vector2(0.93, 0.26),
	Vector2(0.97, 0.12), Vector2(1.0, 0.0)]
const NOSE_FROM := 0.66
const HULL_WHITE := Color("#F4EFE6")
const HULL_RED := Color("#E63946")
const HULL_DARK := Color("#3A3F55")
const CHROME := Color("#B8C2D6")

var _nav_lights: Array[MeshInstance3D] = []
var _beacon: MeshInstance3D


## Swaps the plain Blender rocket for a smoother procedural one of the same
## size: a lathed hull with a red nose, fins, portholes, stripes, an engine
## bell and blinking nav lights. Cheap: a handful of meshes, no textures.
func _build_hull() -> void:
	var model := body_root.get_node_or_null("Model") as Node3D
	var height := 3.6
	var radius := 0.6
	var base_y := 0.12
	if model:
		var box := AABB()
		var first := true
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var b := mi.get_aabb()
			b = body_root.global_transform.affine_inverse() * mi.global_transform * b
			box = b if first else box.merge(b)
			first = false
		if not first:
			height = box.size.y
			radius = minf(box.size.x, box.size.z) * 0.5
			base_y = box.position.y
		model.visible = false
	var hull := Node3D.new()
	hull.name = "Hull"
	hull.position.y = base_y + height * 0.06
	body_root.add_child(hull)
	var h := height * 0.94
	var r := radius * 1.02
	hull.add_child(_lathe(HULL_PROFILE, 0.0, NOSE_FROM, h, r, HULL_WHITE, 0.35))
	hull.add_child(_lathe(HULL_PROFILE, NOSE_FROM, 1.0, h, r, HULL_RED, 0.3))
	# Stripes.
	for y: float in [0.2, 0.56]:
		var band := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var br := _profile_r(y) * r * 1.015
		cm.top_radius = br
		cm.bottom_radius = br
		cm.height = h * 0.035
		cm.radial_segments = 32
		cm.rings = 1
		band.mesh = cm
		band.material_override = Palette.mat(HULL_RED, 0.0, 0.35)
		band.position.y = y * h
		hull.add_child(band)
	# Engine bell.
	var bell := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = r * 0.42
	bm.bottom_radius = r * 0.62
	bm.height = height * 0.08
	bm.radial_segments = 20
	bm.rings = 1
	bell.mesh = bm
	bell.material_override = Palette.mat(HULL_DARK, 0.0, 0.3)
	bell.position.y = -height * 0.03
	hull.add_child(bell)
	# Fins between the fuel tanks (tanks sit around +Z).
	for a: float in [1.12, 2.02, -0.55, -2.6]:
		var fin := _fin(h, r)
		fin.rotation.y = -a
		hull.add_child(fin)
	# Portholes facing the camera (+Z).
	for p: Vector2 in [Vector2(0.44, 0.26), Vector2(0.3, 0.17)]:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = r * p.y * 0.78
		tm.outer_radius = r * p.y
		tm.rings = 20
		tm.ring_segments = 8
		ring.mesh = tm
		ring.material_override = Palette.mat(CHROME, 0.0, 0.25)
		ring.rotation.x = PI * 0.5
		var z := _profile_r(p.x) * r
		ring.position = Vector3(0, p.x * h, z)
		hull.add_child(ring)
		var glass := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r * p.y * 0.8
		sm.height = sm.radius * 0.7
		sm.radial_segments = 16
		sm.rings = 6
		glass.mesh = sm
		glass.material_override = Palette.mat(Color("#57B8E6"), 0.9, 0.1)
		glass.rotation.x = PI * 0.5
		glass.position = Vector3(0, p.x * h, z - r * 0.02)
		hull.add_child(glass)
	# Nav lights on the side fins and a beacon on the nose.
	for i in 2:
		var a: float = [1.12, 2.02][i]
		var lamp := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = r * 0.09
		lm.height = r * 0.18
		lm.radial_segments = 8
		lm.rings = 4
		lamp.mesh = lm
		lamp.material_override = Palette.mat(Color("#FF5A5F") if i == 0 else Color("#5CF28C"), 3.0).duplicate()
		lamp.position = Vector3(cos(a), 0, sin(a)) * r * 1.52 + Vector3.UP * h * 0.02
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hull.add_child(lamp)
		_nav_lights.append(lamp)
	_beacon = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = r * 0.11
	bs.height = r * 0.22
	bs.radial_segments = 8
	bs.rings = 4
	_beacon.mesh = bs
	_beacon.material_override = Palette.mat(Color("#FFD166"), 3.0).duplicate()
	_beacon.position.y = h + r * 0.06
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.add_child(_beacon)


static func _profile_r(y: float) -> float:
	for i in HULL_PROFILE.size() - 1:
		var a: Vector2 = HULL_PROFILE[i]
		var b: Vector2 = HULL_PROFILE[i + 1]
		if y <= b.x:
			return lerpf(a.y, b.y, (y - a.x) / maxf(b.x - a.x, 0.0001))
	return 0.0


## A smooth surface of revolution over the profile between heights y0..y1.
func _lathe(profile: Array, y0: float, y1: float, h: float, r: float, color: Color, rough: float) -> MeshInstance3D:
	var pts: Array[Vector2] = []
	pts.append(Vector2(y0, _profile_r(y0)))
	for p: Vector2 in profile:
		if p.x > y0 and p.x < y1:
			pts.append(p)
	pts.append(Vector2(y1, _profile_r(y1)))
	var seg := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in pts.size() - 1:
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var p0: Vector2 = pts[i]
			var p1: Vector2 = pts[i + 1]
			var v00 := Vector3(cos(a0) * p0.y * r, p0.x * h, sin(a0) * p0.y * r)
			var v01 := Vector3(cos(a1) * p0.y * r, p0.x * h, sin(a1) * p0.y * r)
			var v10 := Vector3(cos(a0) * p1.y * r, p1.x * h, sin(a0) * p1.y * r)
			var v11 := Vector3(cos(a1) * p1.y * r, p1.x * h, sin(a1) * p1.y * r)
			st.add_vertex(v00)
			st.add_vertex(v01)
			st.add_vertex(v11)
			st.add_vertex(v00)
			st.add_vertex(v11)
			st.add_vertex(v10)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Palette.mat(color, 0.0, rough)
	return mi


## One swept fin pointing out along +X, its root on the hull.
func _fin(h: float, r: float) -> MeshInstance3D:
	var outline := [Vector2(r * 0.8, h * 0.3), Vector2(r * 0.8, -h * 0.02), Vector2(r * 1.6, -h * 0.06),
		Vector2(r * 1.55, h * 0.05)]
	var t := r * 0.07
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front: Array[Vector3] = []
	var back: Array[Vector3] = []
	for p: Vector2 in outline:
		front.append(Vector3(p.x, p.y, t))
		back.append(Vector3(p.x, p.y, -t))
	for tri: Array in [[0, 1, 2], [0, 2, 3]]:
		st.add_vertex(front[tri[0]])
		st.add_vertex(front[tri[2]])
		st.add_vertex(front[tri[1]])
		st.add_vertex(back[tri[0]])
		st.add_vertex(back[tri[1]])
		st.add_vertex(back[tri[2]])
	for i in outline.size():
		var j := (i + 1) % outline.size()
		st.add_vertex(front[i])
		st.add_vertex(back[j])
		st.add_vertex(front[j])
		st.add_vertex(front[i])
		st.add_vertex(back[i])
		st.add_vertex(back[j])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Palette.mat(HULL_RED, 0.0, 0.35)
	return mi


func _blink_lights() -> void:
	var on := fmod(_time, 1.4) < 0.16
	for l in _nav_lights:
		(l.material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if on else 0.6
	if _beacon:
		(_beacon.material_override as StandardMaterial3D).emission_energy_multiplier = 1.5 + 2.5 * absf(sin(_time * 2.2))
