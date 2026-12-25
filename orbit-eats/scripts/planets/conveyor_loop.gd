class_name ConveyorLoop
extends Node3D
## Gearworks' twist (planet_gear.json "conveyors"). A conveyor belt runs in
## a loop round the Big Engine in the middle of the factory and carries the
## captain along: riding with it is quick, walking against it is slow. Now
## and then the belt jams and runs the other way (klaxon and amber lights
## first). Upgrades: conveyors_1 a Reverse Lever (stand on it to flip the
## belt yourself), conveyors_2 Turbo Belt (faster), conveyors_3 opens the
## Shortcut Hatch through the engine, conveyors_4 Jam Guard (no more jams).
##
##   "conveyors": {"centre": [x, z], "half": [hx, hz], "corner": 1.2, "width": 1.3,
##                 "push": 2.4, "turbo": 1.35, "jam_every": 28, "jam_warn": 3,
##                 "lever": [x, z], "lever_time": 0.6, "hatch": [x, z, w, d]}

const BELT_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform float offset = 0.0;
uniform vec4 belt : source_color = vec4(0.18, 0.19, 0.22, 1.0);
uniform vec4 arrow : source_color = vec4(1.0, 0.72, 0.0, 1.0);
uniform float warn = 0.0;
uniform float way = 1.0;    // which way the arrows point
void fragment() {
	float x = UV.x - offset;
	float ribs = smoothstep(0.42, 0.5, abs(fract(x * 3.0) - 0.5));
	vec3 col = belt.rgb * (0.85 + 0.25 * ribs);
	// Chevrons pointing along the run.
	float cy = abs(UV.y - 0.5);
	float ch = fract(x * 0.5 + cy * 0.6 * way);
	float chev = smoothstep(0.0, 0.03, ch) * smoothstep(0.2, 0.17, ch) * step(cy, 0.32);
	vec3 ac = mix(arrow.rgb, vec3(1.0, 0.25, 0.1), warn * step(0.5, fract(mod(TIME, 628.0) * 2.0)));
	col = mix(col, ac, chev * 0.85);
	// Edge rails.
	float rail = smoothstep(0.43, 0.47, cy);
	col = mix(col, vec3(0.75, 0.77, 0.8), rail);
	ALBEDO = col;
	EMISSION = ac * chev * 0.35;
	METALLIC = 0.5 * rail;
	ROUGHNESS = mix(0.8, 0.3, rail);
}
"""

enum Phase { RUN, WARN }

var cfg: Dictionary = {}
var dir: float = 1.0
var phase: int = Phase.RUN
var _t_phase: float = 0.0
var _offset: float = 0.0
var _mat: ShaderMaterial
var _captain: Node3D
var _lever: Node3D
var _lever_hold: float = 0.0
var _lever_cool: float = 0.0
var _hatch_body: Node3D
var _lights: Array[StandardMaterial3D] = []  # two sets of rail lamps that take turns
var _gears: Array[Node3D] = []
var _spins: Array[float] = []
var _shut_mesh: Node3D
var _centre := Vector2.ZERO
var _half := Vector2(3.3, 2.5)
var _corner: float = 1.2
var _width: float = 1.3
var _t: float = 0.0


func _ready() -> void:
	add_to_group("conveyor_loop")
	cfg = BalanceDB.get_planet_value("conveyors", {})
	var c: Array = cfg.get("centre", [0, -1.8])
	_centre = Vector2(float(c[0]), float(c[1]))
	var h: Array = cfg.get("half", [3.3, 2.5])
	_half = Vector2(float(h[0]), float(h[1]))
	_corner = float(cfg.get("corner", 1.2))
	_width = float(cfg.get("width", 1.3))
	_captain = get_parent().get_node_or_null("Captain")
	_build_belt()
	_build_engine()
	_refresh(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh(true))


func _owns(n: int) -> bool:
	return GameState.is_unlocked("conveyors_%d" % n)


func has_lever() -> bool:
	return _owns(1)


func speed() -> float:
	return float(cfg.get("push", 2.4)) * (float(cfg.get("turbo", 1.35)) if _owns(2) else 1.0)


func hatch_open() -> bool:
	return _owns(3)


func jams() -> bool:
	return not _owns(4)


# --- Belt geometry ---------------------------------------------------------------

## Signed distance from the belt's centre line (a rounded rectangle) and the
## outward normal there.
func _sdf(p: Vector2) -> Array:
	var q := (p - _centre).abs() - (_half - Vector2(_corner, _corner))
	var outside := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0))
	var d := outside.length() + minf(maxf(q.x, q.y), 0.0) - _corner
	var s := (p - _centre).sign()
	var n: Vector2
	if q.x > 0.0 and q.y > 0.0:
		n = outside.normalized() * s
	elif q.x > q.y:
		n = Vector2(s.x, 0)
	else:
		n = Vector2(0, s.y)
	return [d, n]


func on_belt(pos: Vector3) -> bool:
	var r: Array = _sdf(Vector2(pos.x, pos.z))
	return absf(float(r[0])) <= _width * 0.5


## The belt's velocity at a spot (zero off the belt).
func belt_velocity(pos: Vector3) -> Vector3:
	var r: Array = _sdf(Vector2(pos.x, pos.z))
	if absf(float(r[0])) > _width * 0.5:
		return Vector3.ZERO
	var n: Vector2 = r[1]
	var tangent := Vector2(-n.y, n.x) * dir  # dir 1 = clockwise seen from above
	return Vector3(tangent.x, 0, tangent.y) * speed()


func _path_points(steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var hx := _half.x - _corner
	var hz := _half.y - _corner
	var corners := [Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz), Vector2(-hx, -hz)]
	var starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for k in 4:
		for i in steps + 1:
			var a: float = starts[k] + PI * 0.5 * float(i) / steps
			pts.append(_centre + corners[k] + Vector2(cos(a), sin(a)) * _corner)
	pts.append(pts[0])
	return pts


func _build_belt() -> void:
	# Cut finely across as well as along, so the arrows bend smoothly round
	# the corners.
	var pts := _path_points(14)
	var lanes := 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.0
	for i in pts.size():
		var p := pts[i]
		var nxt := pts[i + 1] if i < pts.size() - 1 else pts[1]
		var prv := pts[i - 1] if i > 0 else pts[pts.size() - 2]
		var tan := (nxt - prv).normalized()
		var nrm := Vector2(tan.y, -tan.x)
		if i > 0:
			length += p.distance_to(pts[i - 1])
		for j in lanes + 1:
			var f := float(j) / lanes
			var at := p + nrm * _width * (f - 0.5)
			st.set_uv(Vector2(length, f))
			st.add_vertex(Vector3(at.x, 0.03, at.y))
	for i in pts.size() - 1:
		for j in lanes:
			var q := i * (lanes + 1) + j
			for corner: int in [q, q + 1, q + lanes + 2, q, q + lanes + 2, q + lanes + 1]:
				st.add_index(corner)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Belt"
	mi.mesh = st.commit()
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BELT_SHADER
	_mat.shader = sh
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Steel rails along both edges, with lamps that blink before a jam.
	var edge := _width * 0.5 + 0.06
	var rails := PropKit.new()
	rails.rough = 0.35
	for side in [-1.0, 1.0]:
		var size: Vector2 = (_half + Vector2.ONE * edge * side) * 2.0
		rails.tube(PropKit.loop(size, _corner + edge * side, 0.05), 0.055, TwistProps.STEEL)
	rails.commit(self, "Rails", false).position = Vector3(_centre.x, 0, _centre.y)
	var spots := PropKit.loop((_half + Vector2.ONE * edge) * 2.0, _corner + edge, 0.09)
	for set_no in 2:
		var lamps := PropKit.new()
		for i in range(set_no, spots.size() - 1, 2):
			lamps.ball(0.085, spots[i], Color.WHITE)
		for i in 3:  # along the long straights
			for side in [-1.0, 1.0]:
				if (i + (0 if side > 0.0 else 1)) % 2 == set_no:
					lamps.ball(0.085, Vector3((i - 1) * 1.25, 0.09, side * (_half.y + edge)), Color.WHITE)
		var node := lamps.commit(self, "Lamps%d" % set_no, false)
		node.position = Vector3(_centre.x, 0, _centre.y)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#FFB703")
		m.emission_enabled = true
		m.emission = Color("#FF8A00")
		m.emission_energy_multiplier = 0.35
		node.material_override = m
		_lights.append(m)


## The Big Engine in the middle: a collider with turning gears, pistons and
## stacks. The Shortcut Hatch (conveyors_3) is a tunnel through its middle.
func _build_engine() -> void:
	var hx := _half.x - _width * 0.5 - 0.25
	var hz := _half.y - _width * 0.5 - 0.25
	var root := Node3D.new()
	root.name = "BigEngine"
	root.position = Vector3(_centre.x, 0, _centre.y)
	add_child(root)
	var hw := 0.8  # half width of the hatch tunnel (x)
	# Two halves (west / east of the tunnel) so the hatch can open between.
	for side in [-1.0, 1.0]:
		var w := hx - hw
		var cx: float = side * (hw + w * 0.5)
		var body := StaticBody3D.new()
		body.add_to_group("navmesh_source")
		body.position = Vector3(cx, 0, 0)
		root.add_child(body)
		var shape := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w, 2.0, hz * 2.0)
		shape.shape = bs
		shape.position.y = 1.0
		body.add_child(shape)
		PropKit.place(TwistProps.engine_half(w, hz * 2.0, side), body, "Engine")
		# Two wheels that drive each other on the front.
		var big := PropKit.place(TwistProps.cog(0.5, Color("#F4A261"), 10), body, "CogBig", false)
		big.position = Vector3(-side * 0.42, 0.7, hz + 0.1)
		_gears.append(big)
		_spins.append(1.0)
		var small := PropKit.place(TwistProps.cog(0.3, Color("#E9C46A"), 6), body, "CogSmall", false)
		small.position = big.position + Vector3(side * 0.755, 0.28, 0)
		_gears.append(small)
		_spins.append(-10.0 / 6.0)
		var smoke := CPUParticles3D.new()
		smoke.emitting = false
		smoke.amount = 7
		smoke.lifetime = 1.7  # gone before it drifts over the stall names
		smoke.position = Vector3(side * 0.3, 3.0, -hz * 0.4)
		smoke.direction = Vector3.UP
		smoke.spread = 10.0
		smoke.initial_velocity_min = 0.35
		smoke.initial_velocity_max = 0.5
		smoke.gravity = Vector3(0.12, 0.05, 0)
		smoke.angular_velocity_max = 40.0
		smoke.mesh = PropKit.puff(0.42)
		smoke.scale_amount_min = 0.6
		smoke.scale_amount_curve = Juice.puff_curve()
		smoke.color = Color("#E9EDF5")
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(smoke)
		smoke.emitting = true
	# The hatch: a closed shutter (collider) between the halves.
	_hatch_body = StaticBody3D.new()
	_hatch_body.name = "Hatch"
	_hatch_body.add_to_group("navmesh_source")
	root.add_child(_hatch_body)
	var hs := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(hw * 2.0, 2.0, hz * 2.0)
	hs.shape = hb
	hs.position.y = 1.0
	_hatch_body.add_child(hs)
	_shut_mesh = PropKit.place(TwistProps.shutter(hw * 2.0, hz * 2.0), _hatch_body, "Shutter")
	# What's underneath: a striped walkway with arrows through the engine.
	PropKit.place(PropKit.cached("hatch_mat", func(k: PropKit) -> void:
		k.plate(PropKit.rounded(Vector2(hw * 2.0 - 0.16, hz * 2.0 - 0.1), 0.12), 0.03, Vector3(0, 0.015, 0), Color("#FFB81F"), 0.01, 0.0, Vector3(-PI * 0.5, 0, 0))
		k.plate(PropKit.rounded(Vector2(hw * 2.0 - 0.4, hz * 2.0 - 0.34), 0.08), 0.03, Vector3(0, 0.022, 0), Color("#46506E"), 0.01, 0.0, Vector3(-PI * 0.5, 0, 0))
		for i in 3:
			k.plate(PackedVector2Array([Vector2(-0.34, -0.16), Vector2(0, 0.14), Vector2(0.34, -0.16), Vector2(0.34, 0.0), Vector2(0, 0.3), Vector2(-0.34, 0.0)]), 0.02, Vector3(0, 0.036, (i - 1) * 0.95), Color.WHITE, 0.005, 0.15, Vector3(-PI * 0.5, 0, 0)), false), root, "Walkway", false)


# --- Upgrades --------------------------------------------------------------------

func _refresh(animate: bool) -> void:
	if has_lever() and _lever == null:
		_build_lever(animate)
	if hatch_open() and _hatch_body.process_mode != Node.PROCESS_MODE_DISABLED:
		_hatch_body.process_mode = Node.PROCESS_MODE_DISABLED
		for c in _hatch_body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", true)
		if animate:  # the shutter sinks into the floor
			EventBus.sfx_requested.emit("unlock")
			var tw := create_tween()
			tw.tween_property(_shut_mesh, "position:y", -1.5, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(_hatch_body.hide)
		else:
			_hatch_body.hide()


func _build_lever(animate: bool) -> void:
	var p: Array = cfg.get("lever", [3.2, 2.4])
	_lever = Node3D.new()
	_lever.name = "ReverseLever"
	add_child(_lever)
	_lever.global_position = Vector3(float(p[0]), 0, float(p[1]))
	PropKit.place(TwistProps.reverse_stand(), _lever, "Stand")
	var arm := PropKit.place(TwistProps.reverse_arm(), _lever, "Arm")
	arm.position = Vector3(0, 0.76, -0.5)
	arm.rotation.z = -0.5 * dir
	var tag := Label3D.new()
	tag.text = "REVERSE"
	tag.font = Fonts.heavy
	tag.font_size = 72
	tag.pixel_size = 0.0042
	tag.outline_size = 20
	tag.outline_modulate = Color("#333A55")
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 1.85, -0.5)
	_lever.add_child(tag)
	if animate:
		Juice.drop_in(_lever, 0.8)


## Flip the belt (the lever, or a jam).
func reverse() -> void:
	dir = -dir
	phase = Phase.RUN
	_t_phase = 0.0
	_mat.set_shader_parameter("warn", 0.0)
	_mat.set_shader_parameter("way", dir)
	EventBus.sfx_requested.emit("whoosh" if ResourceLoader.exists("res://assets/audio/sfx/whoosh.wav") else "jump")
	if _lever:
		_lever.create_tween().tween_property(_lever.get_node("Arm"), "rotation:z", -0.5 * dir, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func force_phase(p: int) -> void:
	phase = p
	_t_phase = 0.0


func _process(delta: float) -> void:
	_t += delta
	_offset = fposmod(_offset + delta * speed() * dir, 2.0)  # the pattern repeats every 2 m
	_mat.set_shader_parameter("offset", _offset)
	for i in _gears.size():
		_gears[i].rotation.z += delta * _spins[i] * dir * (speed() / 2.4)
	# Jams.
	_t_phase += delta
	if jams():
		var every := float(cfg.get("jam_every", 28.0))
		var warn := float(cfg.get("jam_warn", 3.0))
		if phase == Phase.RUN and _t_phase >= every:
			phase = Phase.WARN
			_t_phase = 0.0
			_mat.set_shader_parameter("warn", 1.0)
			EventBus.sfx_requested.emit("warning" if ResourceLoader.exists("res://assets/audio/sfx/warning.wav") else "pad_tick")
		elif phase == Phase.WARN and _t_phase >= warn:
			reverse()
			if _captain and on_belt(_captain.global_position):
				TwistFx.first_contact("conveyors", {"shout": "Jam!", "shout_color": "#FFB703", "sfx": "thud"}, _captain)
	for i in _lights.size():
		var on := phase == Phase.WARN and int(_t * 4.0 + i) % 2 == 0
		_lights[i].emission_energy_multiplier = 2.4 if on else 0.35
	# The lever.
	_lever_cool = maxf(0.0, _lever_cool - delta)
	if _lever and _captain and is_instance_valid(_captain) and _lever_cool <= 0.0:
		var d := Vector2(_captain.global_position.x - _lever.global_position.x, _captain.global_position.z - _lever.global_position.z).length()
		if d < 0.7:
			_lever_hold += delta
			if _lever_hold >= float(cfg.get("lever_time", 0.6)):
				_lever_hold = 0.0
				_lever_cool = 2.0
				reverse()
				TwistManager.register_success("conveyors")
		else:
			_lever_hold = 0.0
