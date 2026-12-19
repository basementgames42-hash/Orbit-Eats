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
void fragment() {
	float x = UV.x - offset;
	float ribs = smoothstep(0.42, 0.5, abs(fract(x * 3.0) - 0.5));
	vec3 col = belt.rgb * (0.85 + 0.25 * ribs);
	// Chevrons pointing along the run.
	float cy = abs(UV.y - 0.5);
	float ch = fract(x * 0.5 + cy * 0.6);
	float chev = smoothstep(0.0, 0.03, ch) * smoothstep(0.2, 0.17, ch) * step(cy, 0.32);
	vec3 ac = mix(arrow.rgb, vec3(1.0, 0.25, 0.1), warn * step(0.5, fract(TIME * 4.0)));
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
var _lights: Array[MeshInstance3D] = []
var _gears: Array[Node3D] = []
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
	var pts := _path_points(10)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.0
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	var prev_u := 0.0
	for i in pts.size():
		var p := pts[i]
		var nxt := pts[mini(i + 1, pts.size() - 1)] if i < pts.size() - 1 else pts[1]
		var prv := pts[maxi(i - 1, 0)] if i > 0 else pts[pts.size() - 2]
		var tan := (nxt - prv).normalized()
		var nrm := Vector2(tan.y, -tan.x)
		var inner := p - nrm * _width * 0.5
		var outer := p + nrm * _width * 0.5
		if i > 0:
			length += p.distance_to(pts[i - 1])
		var a := Vector3(inner.x, 0.03, inner.y)
		var b := Vector3(outer.x, 0.03, outer.y)
		if i > 0:
			st.set_uv(Vector2(prev_u, 0)); st.add_vertex(prev_in)
			st.set_uv(Vector2(prev_u, 1)); st.add_vertex(prev_out)
			st.set_uv(Vector2(length, 1)); st.add_vertex(b)
			st.set_uv(Vector2(prev_u, 0)); st.add_vertex(prev_in)
			st.set_uv(Vector2(length, 1)); st.add_vertex(b)
			st.set_uv(Vector2(length, 0)); st.add_vertex(a)
		prev_in = a
		prev_out = b
		prev_u = length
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
	# Rollers along the outer edge.
	for i in range(0, pts.size() - 1, 3):
		var p := pts[i]
		var r: Array = _sdf(p)
		var n: Vector2 = r[1]
		var o := p + n * (_width * 0.5 + 0.08)
		var roller := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.07
		cm.height = 0.14
		roller.mesh = cm
		roller.material_override = Palette.mat(Color("#FFB703"), 0.3)
		roller.position = Vector3(o.x, 0.07, o.y)
		roller.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(roller)
		if i % 6 == 0:
			_lights.append(roller)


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
		_box(body, Vector3(w, 1.4, hz * 2.0), Vector3(0, 0.7, 0), Color("#5C677D"))
		_box(body, Vector3(w + 0.1, 0.12, hz * 2.0 + 0.1), Vector3(0, 1.42, 0), Color("#FFB703"))
		# Hazard band.
		_box(body, Vector3(w + 0.02, 0.14, hz * 2.0 + 0.02), Vector3(0, 0.15, 0), Color("#2B2D42"))
		# Gears on the side faces.
		for k in 2:
			var g := _gear(0.55 - k * 0.15, Color("#F4A261") if k == 0 else Color("#E9C46A"))
			g.position = Vector3(side * 0.2 * (k * 2 - 1), 1.0 - k * 0.25, hz + 0.05)
			body.add_child(g)
			_gears.append(g)
			var g2 := _gear(0.4, Color("#ADB5BD"))
			g2.position = Vector3(-side * 0.1, 0.8, -hz - 0.05)
			body.add_child(g2)
			_gears.append(g2)
		# Smoke stack.
		var stack := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.28
		cm.height = 1.6
		stack.mesh = cm
		stack.material_override = Palette.mat(Color("#495057"))
		stack.position = Vector3(side * 0.3, 2.2, -hz * 0.4)
		body.add_child(stack)
		var smoke := CPUParticles3D.new()
		smoke.amount = 10
		smoke.lifetime = 2.5
		smoke.position = stack.position + Vector3(0, 0.9, 0)
		smoke.direction = Vector3.UP
		smoke.spread = 12.0
		smoke.initial_velocity_min = 0.6
		smoke.initial_velocity_max = 0.9
		smoke.gravity = Vector3(0.1, 0.1, 0)
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		smoke.mesh = sm
		var smat := StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.85, 0.85, 0.9, 0.35)
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smoke.material_override = smat
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.4))
		curve.add_point(Vector2(1, 1.6))
		smoke.scale_amount_curve = curve
		body.add_child(smoke)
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
	for z in range(-int(hz * 3), int(hz * 3) + 1):
		_box(_hatch_body, Vector3(hw * 2.0, 1.3, 0.3), Vector3(0, 0.65, z / 3.0), Color("#8D99AE") if z % 2 else Color("#6C757D"))
	_box(_hatch_body, Vector3(hw * 2.0, 0.2, hz * 2.0), Vector3(0, 1.4, 0), Color("#FFB703"))
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _box(parent: Node3D, size: Vector3, pos: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = Palette.mat(c, 0.0, 0.5)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _gear(r: float, c: Color) -> Node3D:
	var g := Node3D.new()
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.12
	disc.mesh = cm
	disc.material_override = Palette.mat(c, 0.0, 0.4)
	disc.rotation.x = PI * 0.5
	g.add_child(disc)
	for k in 8:
		var a := TAU * k / 8.0
		var tooth := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(r * 0.35, r * 0.35, 0.12)
		tooth.mesh = bm
		tooth.material_override = disc.material_override
		tooth.position = Vector3(cos(a) * r, sin(a) * r, 0)
		tooth.rotation.z = a
		g.add_child(tooth)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = r * 0.25
	hm.bottom_radius = r * 0.25
	hm.height = 0.16
	hub.mesh = hm
	hub.material_override = Palette.mat(Color("#2B2D42"))
	hub.rotation.x = PI * 0.5
	g.add_child(hub)
	return g


# --- Upgrades --------------------------------------------------------------------

func _refresh(animate: bool) -> void:
	if has_lever() and _lever == null:
		_build_lever(animate)
	if hatch_open() and _hatch_body.visible:
		_hatch_body.visible = false
		_hatch_body.process_mode = Node.PROCESS_MODE_DISABLED
		for c in _hatch_body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = true
		if animate:
			EventBus.sfx_requested.emit("unlock")


func _build_lever(animate: bool) -> void:
	var p: Array = cfg.get("lever", [3.2, 2.4])
	_lever = Node3D.new()
	_lever.name = "ReverseLever"
	add_child(_lever)
	_lever.global_position = Vector3(float(p[0]), 0, float(p[1]))
	_box(_lever, Vector3(1.0, 0.06, 1.0), Vector3(0, 0.03, 0), Color("#FFB703"))
	_box(_lever, Vector3(0.5, 0.8, 0.3), Vector3(0, 0.4, -0.35), Color("#5C677D"))
	var arm := _box(_lever, Vector3(0.08, 0.7, 0.08), Vector3(0, 1.0, -0.35), Color("#E63946"))
	arm.name = "Arm"
	var tag := Label3D.new()
	tag.text = "REVERSE"
	tag.font_size = 48
	tag.pixel_size = 0.005
	tag.outline_size = 14
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 1.7, -0.35)
	_lever.add_child(tag)
	if animate:
		Juice.drop_in(_lever, 0.8)


## Flip the belt (the lever, or a jam).
func reverse() -> void:
	dir = -dir
	phase = Phase.RUN
	_t_phase = 0.0
	_mat.set_shader_parameter("warn", 0.0)
	EventBus.sfx_requested.emit("whoosh" if ResourceLoader.exists("res://assets/audio/sfx/whoosh.wav") else "jump")
	if _lever:
		var arm := _lever.get_node("Arm") as Node3D
		arm.rotation.x = 0.5 * dir


func force_phase(p: int) -> void:
	phase = p
	_t_phase = 0.0


func _process(delta: float) -> void:
	_t += delta
	_offset += delta * speed() * dir
	_mat.set_shader_parameter("offset", _offset)
	for g in _gears:
		g.rotation.z += delta * 1.2 * dir * (1.0 if int(g.get_index()) % 2 == 0 else -1.0)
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
		var on := phase == Phase.WARN and int(_t * 6.0 + i) % 2 == 0
		_lights[i].scale = Vector3.ONE * (1.6 if on else 1.0)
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
