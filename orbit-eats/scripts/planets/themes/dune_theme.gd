extends PlanetTheme
## Dune Diner: an open-air oasis bazaar at sunset. Crenellated sandstone
## walls with lanterns, an arched gateway with domed towers, a palm-fringed
## oasis pool in the middle of the dining yard, patterned rugs under the
## tables, clay pots, market stalls and dunes outside, and drifting sand.

const STONE := Color("#E3B77E")
const STONE_DARK := Color("#C9935A")
const STONE_LIGHT := Color("#F2CF98")
const POOL_CENTRE := Vector3(0, 0, -2.2)
const POOL_R := 2.3

const POOL_SHADER := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform vec4 shallow : source_color = vec4(0.3, 0.8, 0.75, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.45, 0.6, 1.0);
varying vec3 lp;
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { lp = VERTEX; }
void fragment() {
	float r = length(lp.xz);
	vec3 col = mix(deep.rgb, shallow.rgb, smoothstep(0.2, 1.0, r / 2.3));
	float t = mod(TIME, 628.3185);
	float cw = sin(lp.x * 3.0 + sin(lp.z * 2.6 + t * 0.9) * 1.2 + t * 0.5) * sin(lp.z * 3.7 + sin(lp.x * 2.2 - t * 0.8) * 1.2 - t * 0.4);
	float caustic = pow(clamp(1.0 - abs(cw) * 1.2, 0.0, 1.0), 4.0) * 0.9;
	col += vec3(caustic * 0.35);
	float rip = smoothstep(0.92, 1.0, sin(r * 9.0 - t * 2.0)) * 0.12;
	ALBEDO = col + rip;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
}
"""

var _fronds: Array[Node3D] = []
var _lanterns: Array[MeshInstance3D] = []
var _flags: Array[Node3D] = []


func _floor_mode() -> int:
	return 1


func _floor_colors() -> Array[Color]:
	return [Color("#E6C08A"), Color("#D9AE74"), Color("#EFCB8E"), Color.WHITE]


# --- Walls --------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var h := 1.25
	box(root, Vector3(length + 0.3, h, 0.55), Vector3(0, h * 0.5, 0), mat(STONE))
	box(root, Vector3(length + 0.4, 0.14, 0.68), Vector3(0, h + 0.07, 0), mat(STONE_LIGHT))
	box(root, Vector3(length + 0.35, 0.18, 0.62), Vector3(0, 0.09, 0), mat(STONE_DARK))
	# Merlons along the top.
	var n := maxi(1, int(length / 0.9))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		if i % 2 == 0:
			box(root, Vector3(0.5, 0.32, 0.55), Vector3(x, h + 0.3, 0), mat(STONE), 0.0, false)
	# Pilasters with lanterns every few metres, and painted bands.
	var count := maxi(1, roundi(length / 3.4))
	for i in count + 1:
		var x := -length * 0.5 + length * float(i) / count
		box(root, Vector3(0.6, h + 0.55, 0.75), Vector3(x, (h + 0.55) * 0.5, 0), mat(STONE_DARK))
		ball(root, 0.24, Vector3(x, h + 0.66, 0), mat(STONE_LIGHT), Vector3(1, 0.8, 1), false)
		if i % 2 == 1:
			_lantern(root, Vector3(x, 1.05, 0.48))
	box(root, Vector3(length + 0.32, 0.08, 0.57), Vector3(0, 0.85, 0), mat(Color("#1F7A8C")), 0.0, false)


func _lantern(parent: Node3D, pos: Vector3) -> void:
	box(parent, Vector3(0.06, 0.06, 0.25), pos + Vector3(0, 0.25, -0.12), mat(Color("#5A3A22")), 0.0, false)
	var glass := ball(parent, 0.14, pos, mat(Color("#FFB547"), 2.6), Vector3(0.9, 1.3, 0.9), false)
	cyl(parent, 0.02, 0.11, 0.14, pos + Vector3(0, 0.22, 0), mat(Color("#B5835A")), 8, false)
	_lanterns.append(glass)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "ArchGate"
	airlock.add_child(root)
	for side in [-1.0, 1.0]:
		var x: float = side * 1.65
		box(root, Vector3(0.75, 2.1, 0.75), Vector3(x, 1.05, 0), mat(STONE_DARK))
		box(root, Vector3(0.9, 0.14, 0.9), Vector3(x, 2.15, 0), mat(STONE_LIGHT))
		ball(root, 0.36, Vector3(x, 2.3, 0), mat(Color("#2A9D8F")), Vector3(1, 1.25, 1))
		cyl(root, 0.0, 0.08, 0.5, Vector3(x, 2.85, 0), mat(Color("#FFD166"), 0.5), 6, false)
		_lantern(root, Vector3(x, 1.5, -0.52 * side * 0 + 0.55))
	# The arch: a lintel and a curved row of voussoirs.
	box(root, Vector3(2.6, 0.4, 0.7), Vector3(0, 2.25, 0), mat(STONE))
	for k in 9:
		var a := PI * float(k) / 8.0
		box(root, Vector3(0.32, 0.26, 0.82), Vector3(cos(a) * 1.1, 1.6 + sin(a) * 0.45, 0), mat(STONE_LIGHT if k % 2 == 0 else STONE), 0.0, false).rotation.z = a - PI * 0.5
	label(root, "WELCOME", Vector3(0, 2.25, 0.37), Color("#FFE8B0"), Color("#8D4F1F"), 60)
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "StoneSign"
	root.position = Vector3(0, 0.9, 0.05)  # above the stalls, so it stays readable
	north.add_child(root)
	box(root, Vector3(5.2, 1.2, 0.5), Vector3(0, 2.0, 0), mat(STONE_DARK))
	box(root, Vector3(4.8, 0.9, 0.52), Vector3(0, 2.0, 0), mat(Color("#7A3E1D")))
	# Stepped top and a little dome.
	box(root, Vector3(3.2, 0.3, 0.5), Vector3(0, 2.75, 0), mat(STONE_DARK))
	ball(root, 0.45, Vector3(0, 2.95, 0), mat(Color("#2A9D8F")), Vector3(1, 1.1, 0.8))
	label(root, "ORBIT EATS", Vector3(0, 2.0, 0.27), Color("#FFD166"), Color("#5A2A10"), 110, 0.0052)


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_oasis()
	_rugs()
	_pots()
	_outside()
	_station_frames()


func _oasis() -> void:
	obstacle_round(POOL_R + 0.25, 1.0, POOL_CENTRE)
	var root := Node3D.new()
	root.name = "Oasis"
	root.position = POOL_CENTRE
	add_child(root)
	var water := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = POOL_R
	cm.bottom_radius = POOL_R
	cm.height = 0.1
	cm.radial_segments = 40
	water.mesh = cm
	water.position.y = 0.12
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = POOL_SHADER
	m.shader = sh
	water.material_override = m
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	# Rim of rounded stones.
	var n := 22
	for k in n:
		var a := TAU * k / n
		ball(root, 0.36, Vector3(cos(a) * (POOL_R + 0.12), 0.16, sin(a) * (POOL_R + 0.12)),
			mat(STONE_LIGHT if k % 3 else STONE_DARK), Vector3(1.2, 0.55, 1.0), false).rotation.y = -a
	# Lily pads and a little fountain.
	for k in 4:
		var a := k * 1.7 + 0.4
		var pad := cyl(root, 0.26, 0.26, 0.02, Vector3(cos(a) * 1.4, 0.18, sin(a) * 1.2), mat(Color("#52B788")), 12, false)
		pad.name = "Lily"
		if k % 2 == 0:
			ball(root, 0.08, pad.position + Vector3(0.05, 0.05, 0), mat(Color("#FF7EB6"), 0.3), Vector3.ONE, false)
	cyl(root, 0.35, 0.5, 0.5, Vector3(0, 0.3, 0), mat(STONE_LIGHT), 12)
	cyl(root, 0.08, 0.12, 0.6, Vector3(0, 0.8, 0), mat(STONE_LIGHT), 8, false)
	var spray := CPUParticles3D.new()
	spray.amount = 30
	spray.lifetime = 1.0
	spray.position = Vector3(0, 1.1, 0)
	spray.direction = Vector3.UP
	spray.spread = 18.0
	spray.initial_velocity_min = 2.0
	spray.initial_velocity_max = 2.6
	spray.gravity = Vector3(0, -6, 0)
	var qm := SphereMesh.new()
	qm.radius = 0.04
	qm.height = 0.08
	qm.material = mat(Color("#BDF4FF"), 0.8, 0.1)
	spray.mesh = qm
	root.add_child(spray)
	# Palms leaning out over the water.
	_palm(root, Vector3(-1.9, 0, -1.2), Vector3(-0.3, 0, -0.1), 3.4)
	_palm(root, Vector3(1.9, 0, -1.1), Vector3(0.3, 0, -0.2), 3.0)
	_palm(root, Vector3(0.3, 0, -2.2), Vector3(0.0, 0, -0.3), 3.8)


func _palm(parent: Node3D, base: Vector3, lean: Vector3, height: float) -> void:
	var root := Node3D.new()
	root.position = base
	parent.add_child(root)
	var segs := 7
	var top := Vector3.ZERO
	for k in segs:
		var t := float(k) / segs
		var p := Vector3(lean.x * t * t, height * t, lean.z * t * t) * Vector3(height, 1, height)
		cyl(root, 0.16 - t * 0.05, 0.2 - t * 0.05, height / segs * 1.05, p + Vector3(0, height / segs * 0.5, 0), mat(Color("#8D6E63").darkened(0.08 * float(k % 2))), 8)
		top = p + Vector3(0, height / segs, 0)
	var crown := Node3D.new()
	crown.position = top
	root.add_child(crown)
	for k in 7:
		var frond := Node3D.new()
		frond.rotation.y = TAU * k / 7.0
		crown.add_child(frond)
		var leaf := box(frond, Vector3(0.36, 0.04, 1.25), Vector3(0, -0.1, 0.6), mat(Color("#3E9B4F") if k % 2 else Color("#4FB35E")))
		leaf.rotation.x = 0.45
		frond.set_meta("base", 0.0)
		_fronds.append(frond)
	for k in 3:
		ball(crown, 0.12, Vector3(cos(k * 2.1) * 0.15, -0.15, sin(k * 2.1) * 0.15), mat(Color("#6B4226")), Vector3.ONE, false)


## Patterned rugs under the tables.
func _rugs() -> void:
	var cols := [[Color("#B23A48"), Color("#FFD166")], [Color("#1F7A8C"), Color("#FFF3D6")], [Color("#7B2CBF"), Color("#FFB547")]]
	var i := 0
	for t in get_parent().get_node("Dining").get_children():
		if not (t is Node3D):
			continue
		var c: Array = cols[i % 3]
		var rug := Node3D.new()
		rug.position = (t as Node3D).position + Vector3(0, 0.012, 0)
		rug.rotation.y = 0.0
		add_child(rug)
		box(rug, Vector3(3.4, 0.015, 2.5), Vector3.ZERO, mat(c[0]), 0.0, false)
		box(rug, Vector3(3.0, 0.02, 2.1), Vector3.ZERO, mat(c[1]), 0.0, false)
		box(rug, Vector3(2.7, 0.025, 1.8), Vector3.ZERO, mat(c[0]), 0.0, false)
		for k in 3:
			var d := box(rug, Vector3(0.36, 0.03, 0.36), Vector3(-0.9 + k * 0.9, 0, 0), mat(c[1]), PI * 0.25, false)
			d.name = "Diamond"
		i += 1


func _pots() -> void:
	var spots := [Vector3(-9.3, 0, 6.6), Vector3(-8.7, 0, 7.2), Vector3(9.3, 0, 6.8), Vector3(-9.3, 0, -7.4),
		Vector3(3.4, 0, -7.4), Vector3(-3.4, 0, -7.4), Vector3(9.2, 0, 2.6)]
	var cols := [Color("#C9822B"), Color("#B5583A"), Color("#1F7A8C")]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var s := 0.8 + 0.25 * float(i % 3)
		ball(self, 0.32 * s, p + Vector3(0, 0.3 * s, 0), mat(cols[i % 3]), Vector3(1, 1.15, 1))
		cyl(self, 0.12 * s, 0.18 * s, 0.22 * s, p + Vector3(0, 0.68 * s, 0), mat(cols[i % 3].darkened(0.1)), 10, false)
	for p in [Vector3(-9.3, 0, -7.4), Vector3(3.4, 0, -7.4), Vector3(-3.4, 0, -7.4)]:
		obstacle_round(0.35, 1.0, p)


## Wooden frames behind each station, ready for the awnings.
func _station_frames() -> void:
	for st in get_parent().get_node("Stations").get_children():
		if not (st is Node3D):
			continue
		var back := (st as Node3D).global_transform.basis.z.normalized()
		var p := (st as Node3D).global_position + back * 1.05
		var rug := box(self, Vector3(2.2, 0.012, 2.6), (st as Node3D).global_position + Vector3(0, 0.01, 0) - back * 0.3,
			mat(Color("#C98A4A")), (st as Node3D).global_rotation.y, false)
		rug.name = "StallMat"
		box(self, Vector3(0.12, 1.4, 0.12), p + Vector3(0, 0.7, 0), mat(Color("#8D6E63")), 0.0, false)


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# Dunes all round.
	for i in 14:
		var a := TAU * i / 14.0 + rng.randf() * 0.2
		var r := rng.randf_range(15.0, 19.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r * 0.85)
		if p.z > 8.0 and absf(p.x) < 6.0:
			continue
		ball(self, rng.randf_range(3.0, 5.0), p + Vector3(0, -1.2, 0), mat(Color("#E9C46A").darkened(rng.randf() * 0.12)), Vector3(1.6, 0.55, 1.0), false)
	# Distant pyramids behind the diner.
	for p in [[Vector3(-9.0, 0, -18.0), 4.0], [Vector3(-3.0, 0, -21.0), 6.0], [Vector3(6.5, 0, -19.0), 3.2]]:
		var py := cyl(self, 0.0, float(p[1]), float(p[1]) * 1.1, p[0] + Vector3(0, float(p[1]) * 0.55, 0), mat(Color("#D9A066")), 4)
		py.rotation.y = PI * 0.25
	# Market stalls along the outside of the side walls.
	var stall_cols := [Color("#E63946"), Color("#2A9D8F"), Color("#FFB547"), Color("#7B2CBF")]
	var spots := [Vector3(-12.4, 0, -4.5), Vector3(-12.4, 0, 1.5), Vector3(12.4, 0, -3.0), Vector3(12.4, 0, 3.0)]
	for i in spots.size():
		var st := Node3D.new()
		st.position = spots[i]
		add_child(st)
		box(st, Vector3(1.8, 0.9, 1.0), Vector3(0, 0.45, 0), mat(Color("#B5835A")))
		for x in [-0.85, 0.85]:
			cyl(st, 0.04, 0.04, 2.2, Vector3(x, 1.1, 0.45), mat(Color("#8D6E63")), 6, false)
		var roof := box(st, Vector3(2.0, 0.05, 1.4), Vector3(0, 2.2, 0.1), mat(stall_cols[i]))
		roof.rotation.x = 0.25
		for k in 4:
			ball(st, 0.14, Vector3(-0.6 + k * 0.4, 0.98, 0), mat([Color("#FFD166"), Color("#E63946"), Color("#52B788"), Color("#FF9F1C")][k]), Vector3.ONE, false)
	# Bunting strung across the yard: corners to the oasis.
	var flag_cols := [Color("#E63946"), Color("#FFD166"), Color("#2A9D8F"), Color("#FFF3D6")]
	for line in [[Vector3(-9.6, 2.4, -7.6), Vector3(9.6, 2.4, -7.6)], [Vector3(-9.6, 2.4, 7.6), Vector3(-1.9, 3.2, 8.2)], [Vector3(9.6, 2.4, 7.6), Vector3(1.9, 3.2, 8.2)]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var n := int(a.distance_to(b) / 0.7)
		for k in n:
			var t := (k + 0.5) / n
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.4, 0)
			var f := Node3D.new()
			f.position = p
			add_child(f)
			var tri := box(f, Vector3(0.24, 0.24, 0.02), Vector3(0, -0.12, 0), mat(flag_cols[k % 4]), 0.0, false)
			tri.rotation.z = PI * 0.25
			f.rotation.y = atan2(b.x - a.x, b.z - a.z) + PI * 0.5
			_flags.append(f)


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	particles(40, 6.0, Vector3(11, 1.5, 9), Vector3(0, 1.2, 0), Color(1.0, 0.9, 0.7, 0.5), 0.07, Vector3(-0.6, 0.05, 0.1), 25.0)


func _animate(_delta: float) -> void:
	var storm := get_tree().get_first_node_in_group("sandstorm") as Sandstorm
	var gust := storm.strength if storm else 0.0
	for i in _fronds.size():
		_fronds[i].rotation.x = sin(_t * (1.4 + gust * 4.0) + i * 0.7) * (0.06 + gust * 0.25)
	for i in _flags.size():
		_flags[i].rotation.x = sin(_t * (3.0 + gust * 8.0) + i * 0.5) * (0.15 + gust * 0.5)
	for i in _lanterns.size():
		_lanterns[i].scale = Vector3(0.9, 1.3, 0.9) * (1.0 + sin(_t * 7.0 + i * 1.3) * 0.04)
