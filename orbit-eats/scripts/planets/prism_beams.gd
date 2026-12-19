class_name PrismBeams
extends Node3D
## Prism Peak's twist (planet_prism.json "prism"). The giant crystal in the
## middle of the cavern splits light into rainbow beams that sweep round the
## diner like a lighthouse. Food the captain is carrying when a beam passes
## over them starts to sparkle and sells for `bonus` more. The "prism_N"
## unlocks add beams, widen them and slow the sweep (easier to catch).
##
##   "prism": {"crystal": [x, z, r], "beams": 1, "width": 0.16, "speed": 0.55, "bonus": 0.5,
##             "upgrades": {"prism_1": {"beams": 1}, "prism_2": {"width": 0.06}, ...}}

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float alpha = 0.55;
void fragment() {
	// UV.x across the beam (0..1), UV.y along it.
	vec3 rainbow = 0.5 + 0.5 * cos(6.283 * (UV.x + vec3(0.0, 0.33, 0.67)));
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	float fade = smoothstep(1.0, 0.6, UV.y) * smoothstep(0.0, 0.08, UV.y);
	float shimmer = 0.85 + 0.15 * sin(UV.y * 40.0 - TIME * 6.0);
	ALBEDO = rainbow * edge * fade * shimmer * alpha;
}
"""

var cfg: Dictionary = {}
var _crystal := Vector3(0, 0, -2.2)
var _crystal_r: float = 1.1
var _angle: float = 0.0
var _beams: Array[MeshInstance3D] = []
var _beam_root: Node3D
var _captain: Captain
var _core: MeshInstance3D
var _t: float = 0.0
var _caught_cool: float = 0.0


func _ready() -> void:
	add_to_group("prism_beams")
	cfg = BalanceDB.get_planet_value("prism", {})
	var c: Array = cfg.get("crystal", [0, -2.2, 1.1])
	_crystal = Vector3(float(c[0]), 0, float(c[1]))
	_crystal_r = float(c[2])
	_captain = get_parent().get_node_or_null("Captain") as Captain
	_build_crystal()
	_beam_root = Node3D.new()
	_beam_root.position = _crystal + Vector3(0, 0.08, 0)
	add_child(_beam_root)
	_rebuild_beams()
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _rebuild_beams())


func _stat(key: String) -> float:
	var v := float(cfg.get(key, 0.0))
	var ups: Dictionary = cfg.get("upgrades", {})
	for u: String in ups:
		if GameState.is_unlocked(u):
			v += float((ups[u] as Dictionary).get(key, 0.0))
	return v


func beam_count() -> int:
	return int(_stat("beams"))


func beam_width() -> float:
	return _stat("width")


func sweep_speed() -> float:
	return _stat("speed")


## Angles (radians, from +x toward +z) of the beams right now.
func beam_angles() -> Array[float]:
	var out: Array[float] = []
	var n := beam_count()
	for i in n:
		out.append(_angle + TAU * i / n)
	return out


func in_beam(pos: Vector3) -> bool:
	var d := Vector2(pos.x - _crystal.x, pos.z - _crystal.z)
	if d.length() < _crystal_r:
		return false
	var a := atan2(d.y, d.x)
	for b in beam_angles():
		if absf(angle_difference(a, b)) <= beam_width() * 0.5 + 0.12 / maxf(d.length(), 1.0):
			return true
	return false


# --- Build -----------------------------------------------------------------------

func _build_crystal() -> void:
	var body := StaticBody3D.new()
	body.name = "GiantPrism"
	body.add_to_group("navmesh_source")
	body.position = _crystal
	add_child(body)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = _crystal_r
	cs.height = 3.0
	shape.shape = cs
	shape.position.y = 1.5
	body.add_child(shape)
	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = _crystal_r * 0.9
	pm.bottom_radius = _crystal_r
	pm.height = 0.4
	pm.radial_segments = 6
	ped.mesh = pm
	ped.material_override = Palette.mat(Color("#4A4E69"), 0.0, 0.3)
	ped.position.y = 0.2
	body.add_child(ped)
	_core = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = _crystal_r * 0.75
	cm.height = 2.8
	cm.radial_segments = 3
	_core.mesh = cm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.92, 1.0, 0.55)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.0
	gm.metallic_specular = 1.0
	gm.emission_enabled = true
	gm.emission = Color("#A2D2FF")
	gm.emission_energy_multiplier = 1.2
	_core.material_override = gm
	_core.position.y = 1.8
	body.add_child(_core)
	# Small crystals round the base.
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var sc := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.0
		sm.bottom_radius = 0.16
		sm.height = 0.7
		sm.radial_segments = 5
		sc.mesh = sm
		sc.material_override = Palette.mat([Color("#FFAFCC"), Color("#A2D2FF"), Color("#CDB4DB"), Color("#B9FBC0")][k % 4], 1.0, 0.1)
		sc.position = Vector3(cos(a) * (_crystal_r - 0.1), 0.5, sin(a) * (_crystal_r - 0.1))
		sc.rotation = Vector3(sin(a) * 0.3, 0, -cos(a) * 0.3)
		body.add_child(sc)
	var light := OmniLight3D.new()
	light.light_color = Color("#CDE7FF")
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.position.y = 2.2
	body.add_child(light)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _rebuild_beams() -> void:
	for b in _beams:
		b.queue_free()
	_beams.clear()
	var sh := Shader.new()
	sh.code = BEAM_SHADER
	for i in beam_count():
		var mi := MeshInstance3D.new()
		mi.mesh = _wedge(beam_width(), 14.0)
		var m := ShaderMaterial.new()
		m.shader = sh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam_root.add_child(mi)
		_beams.append(mi)


## A flat fan along +x, `width` radians wide, from the crystal out to `reach`.
func _wedge(width: float, reach: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 6
	for i in steps:
		var a0 := -width * 0.5 + width * float(i) / steps
		var a1 := -width * 0.5 + width * float(i + 1) / steps
		var u0 := float(i) / steps
		var u1 := float(i + 1) / steps
		var r0 := _crystal_r
		var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p10 := Vector3(cos(a0) * reach, 0, sin(a0) * reach)
		var p11 := Vector3(cos(a1) * reach, 0, sin(a1) * reach)
		st.set_uv(Vector2(u0, 0)); st.add_vertex(p00)
		st.set_uv(Vector2(u0, 1)); st.add_vertex(p10)
		st.set_uv(Vector2(u1, 1)); st.add_vertex(p11)
		st.set_uv(Vector2(u0, 0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1)); st.add_vertex(p11)
		st.set_uv(Vector2(u1, 0)); st.add_vertex(p01)
	return st.commit()


# --- Sweep -----------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_angle = wrapf(_angle + delta * sweep_speed(), -PI, PI)
	var angles := beam_angles()
	for i in _beams.size():
		_beams[i].rotation.y = -angles[i]  # rotation.y turns +x toward -z, so negate
	if _core:
		_core.rotation.y += delta * 0.4
	_caught_cool = maxf(0.0, _caught_cool - delta)
	if _captain and is_instance_valid(_captain) and not _captain.carry.is_empty() and in_beam(_captain.global_position):
		sparkle_items(_captain.carry.items)


## Make these carried items sparkle (once each).
func sparkle_items(items: Array) -> int:
	var n := 0
	for it: FoodItem in items:
		if it == null or it.has_meta("sparkle"):
			continue
		it.set_meta("sparkle", true)
		_add_sparkle(it)
		n += 1
	if n > 0 and _caught_cool <= 0.0:
		_caught_cool = 1.0
		TwistFx.first_contact("prism", cfg, _captain)
		FloatingText.spawn(get_parent(), _captain.global_position + Vector3.UP * 2.2, str(cfg.get("sparkle_text", "Sparkly!")), Color("#A2D2FF"), 64)
		TwistManager.register_success("prism")
	return n


func _add_sparkle(item: Node3D) -> void:
	var p := CPUParticles3D.new()
	p.name = "Sparkle"
	p.amount = 6
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	p.direction = Vector3.UP
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.3
	p.gravity = Vector3.ZERO
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.material = Palette.mat(Color("#FFFFFF"), 3.0)
	p.mesh = sm
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#FFAFCC"), Color("#A2D2FF"), Color("#B9FBC0")])
	p.color_ramp = grad
	item.add_child(p)
	p.position = Vector3(0, 0.12, 0)
