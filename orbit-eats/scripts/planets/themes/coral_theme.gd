extends PlanetTheme
## Coral Cove: a beach pier diner on the sand. Wooden post-and-rope railings,
## a thatched awning over the kitchen, tiki gate posts, a driftwood sign, the
## open sea beyond the entrance (the tide comes in from there), a lighthouse
## sweeping its beam, surfboards, starfish and gulls wheeling overhead.

const WOOD := Color("#9C6B42")
const WOOD_DARK := Color("#6E4A2C")
const ROPE := Color("#E8D5A9")
const STRAW := Color("#E2B866")

const OCEAN_SHADER := """
shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform vec4 near_col : source_color = vec4(0.36, 0.84, 0.86, 1.0);
uniform vec4 far_col : source_color = vec4(0.07, 0.42, 0.68, 1.0);
varying vec3 wpos;
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = clamp((wpos.z - 15.0) / 26.0, 0.0, 1.0);
	vec3 col = mix(near_col.rgb, far_col.rgb, d);
	// Rolling swell lines and glints.
	float t = mod(TIME, 628.3185);
	float swell = sin(wpos.z * 1.6 - t * 1.8 + noise(wpos.xz * 0.3) * 4.0);
	col += vec3(0.12) * smoothstep(0.85, 1.0, swell) * (1.0 - d * 0.6);
	float glint = step(0.8, sin(wpos.x * 2.3 + t * 0.7) * sin(wpos.z * 2.9 - t * 0.4) * sin((wpos.x + wpos.z) * 1.7 + t * 0.5));
	col += vec3(0.35) * glint * (1.0 - d);
	// Surf along the shore.
	float surf = smoothstep(0.6, 0.0, abs(wpos.z - 15.4 - sin(wpos.x * 0.5 + t) * 0.35));
	col = mix(col, vec3(1.0), surf * 0.85);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
}
"""

var _beam: Node3D
var _gulls: Array[Node3D] = []
var _lanterns: Array[OmniLight3D] = []


func _floor_mode() -> int:
	return 0


func _floor_colors() -> Array[Color]:
	return [Color("#F4E4C1"), Color("#EAD3A4"), Color("#C9AA7C"), Color.WHITE]


# --- Railings -----------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var count := maxi(1, roundi(length / 1.7))
	var post := mat(WOOD_DARK)
	var rope := mat(ROPE)
	var xs: Array[float] = []
	for i in count + 1:
		xs.append(-length * 0.5 + length * float(i) / count)
	for i in xs.size():
		var x := xs[i]
		cyl(root, 0.11, 0.13, 1.15, Vector3(x, 0.575, 0), post, 8)
		ball(root, 0.13, Vector3(x, 1.17, 0), post, Vector3(1, 0.5, 1), false)
		if i < xs.size() - 1:
			# Two sagging rope runs between posts, each from two pieces.
			for y in [0.95, 0.55]:
				var mid := (x + xs[i + 1]) * 0.5
				var half := (xs[i + 1] - x) * 0.5
				for side in [-1.0, 1.0]:
					var seg := cyl(root, 0.025, 0.025, half * 1.02, Vector3(mid + side * half * 0.5, y - 0.07, 0), rope, 6, false)
					seg.rotation.z = PI * 0.5 + side * 0.16
	# A lifebuoy and a lantern every few posts.
	for i in range(1, xs.size() - 1, 3):
		var buoy := ring(root, 0.17, 0.3, Vector3(xs[i], 0.72, 0.17), mat(Color("#E63946")))
		buoy.rotation.x = PI * 0.5
		for k in 4:
			var band := box(root, Vector3(0.1, 0.13, 0.1), Vector3(xs[i] + cos(k * PI * 0.5 + 0.785) * 0.235, 0.72 + sin(k * PI * 0.5 + 0.785) * 0.235, 0.17), mat(Color.WHITE), 0.0, false)
			band.rotation.z = k * PI * 0.5 + 0.785
	for i in range(2, xs.size() - 1, 3):
		_lantern(root, Vector3(xs[i], 1.32, 0.0))


func _lantern(parent: Node3D, pos: Vector3) -> void:
	cyl(parent, 0.02, 0.02, 0.3, pos + Vector3(0, 0.15, 0), mat(WOOD_DARK), 6, false)
	var glow := ball(parent, 0.12, pos + Vector3(0, 0.36, 0), mat(Color("#FFD27A"), 2.2), Vector3(1, 1.25, 1), false)
	cyl(parent, 0.09, 0.13, 0.05, glow.position + Vector3(0, 0.17, 0), mat(WOOD_DARK), 8, false)
	if _lanterns.size() < 4:
		var l := OmniLight3D.new()
		l.light_color = Color("#FFC870")
		l.light_energy = 0.6
		l.omni_range = 3.5
		l.position = glow.position
		parent.add_child(l)
		_lanterns.append(l)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "TikiGate"
	airlock.add_child(root)
	for side in [-1.0, 1.0]:
		var x: float = side * 1.45
		cyl(root, 0.2, 0.24, 2.6, Vector3(x, 1.3, 0), mat(WOOD), 10)
		# Carved tiki faces: stacked bands with glowing eyes.
		for k in 3:
			var y := 0.55 + k * 0.72
			cyl(root, 0.25, 0.25, 0.12, Vector3(x, y, 0), mat(WOOD_DARK), 10)
			for e in [-0.08, 0.08]:
				ball(root, 0.04, Vector3(x + e, y + 0.22, 0.2 * -side * 0 + 0.21), mat(Color("#FFE38A"), 1.5), Vector3.ONE, false)
		_torch(root, Vector3(x, 2.75, 0))
	# Rope with hanging plank: WELCOME.
	var board := box(root, Vector3(2.2, 0.42, 0.08), Vector3(0, 2.25, 0), mat(Color("#C08A58")))
	board.rotation.z = 0.03
	label(root, "WELCOME!", Vector3(0, 2.25, -0.05), Color("#FFF4E0"), Color("#1F7FB8"), 64).rotation.y = PI
	label(root, "WELCOME!", Vector3(0, 2.25, 0.05), Color("#FFF4E0"), Color("#1F7FB8"), 64)
	for side in [-1.0, 1.0]:
		var r := cyl(root, 0.02, 0.02, 0.7, Vector3(side * 0.95, 2.6, 0), mat(ROPE), 6, false)
		r.rotation.z = side * 0.6
	no_shadows(root)
	return true


func _torch(parent: Node3D, pos: Vector3) -> void:
	cyl(parent, 0.1, 0.06, 0.25, pos, mat(Color("#5A3A22")), 8, false)
	var flame := ball(parent, 0.11, pos + Vector3(0, 0.22, 0), mat(Color("#FF9F1C"), 3.0), Vector3(1, 1.6, 1), false)
	flame.set_meta("flame", true)


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "DriftwoodSign"
	root.position = Vector3(0, 1.0, -0.1)  # above the stalls, so it stays readable
	north.add_child(root)
	for x in [-2.0, 2.0]:
		cyl(root, 0.12, 0.14, 2.7, Vector3(x, 1.35, 0), mat(WOOD_DARK), 8)
	var board := box(root, Vector3(4.8, 0.95, 0.14), Vector3(0, 2.35, 0), mat(Color("#B58A5E")))
	board.rotation.z = -0.02
	box(root, Vector3(4.9, 0.08, 0.16), Vector3(0, 2.84, 0), mat(Color("#8A6340")))
	label(root, "ORBIT EATS", Vector3(0, 2.36, 0.08), Color("#FFFFFF"), Color("#1F7FB8"), 110, 0.0055)
	# Shells and a starfish nailed on.
	ball(root, 0.14, Vector3(-2.2, 2.6, 0.1), mat(Color("#FFB4A2")), Vector3(1, 0.6, 0.4), false)
	_starfish(root, Vector3(2.2, 2.1, 0.1), Color("#FF7F50"), true)


func _starfish(parent: Node3D, pos: Vector3, color: Color, upright: bool = false) -> Node3D:
	var s := Node3D.new()
	s.position = pos
	if upright:
		s.rotation.x = PI * 0.5
	parent.add_child(s)
	for k in 5:
		var arm := box(s, Vector3(0.08, 0.05, 0.26), Vector3(sin(k * TAU / 5.0) * 0.12, 0, cos(k * TAU / 5.0) * 0.12), mat(color), k * TAU / 5.0, false)
		arm.scale = Vector3(1, 1, 1)
	ball(s, 0.07, Vector3.ZERO, mat(color.lightened(0.1)), Vector3(1, 0.5, 1), false)
	return s


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_ocean()
	_lighthouse(Vector3(13.0, 0, -9.0))
	_awning()
	_rocks()
	# Surfboards leaning on the railings, starfish and shells on the sand.
	var boards := [[Vector3(-9.55, 0, 1.6), Color("#FF7EB6"), 0.0], [Vector3(-9.55, 0, 2.3), Color("#2EC4B6"), 0.0],
		[Vector3(9.55, 0, 1.0), Color("#FFD166"), PI]]
	for b in boards:
		var sb := Node3D.new()
		sb.position = b[0]
		sb.rotation.y = PI * 0.5 + float(b[2])
		add_child(sb)
		var deck := ball(sb, 0.5, Vector3(0, 0.85, 0.06), mat(b[1], 0.0, 0.4), Vector3(0.5, 1.75, 0.08))
		deck.rotation.x = -0.18
		box(sb, Vector3(0.05, 1.6, 0.02), Vector3(0, 0.85, 0.11), mat(Color.WHITE), 0.0, false).rotation.x = -0.18
	var stars := [Vector3(-4.6, 0.03, -2.6), Vector3(3.6, 0.03, -1.0), Vector3(-1.6, 0.03, 6.9), Vector3(5.2, 0.03, 7.4)]
	var cols := [Color("#FF7F50"), Color("#C77DFF"), Color("#FFD166"), Color("#FF5D8F")]
	for i in stars.size():
		_starfish(self, stars[i], cols[i]).rotation.y = i * 1.3
	# Beach umbrellas and a crate stack outside the railings.
	_umbrella(Vector3(-12.4, 0, 4.0), Color("#E63946"))
	_umbrella(Vector3(12.6, 0, 5.4), Color("#2EC4B6"))
	for i in 3:
		box(self, Vector3(0.7, 0.55, 0.7), Vector3(-12.0 + i * 0.25, 0.28 + (0.55 if i == 2 else 0.0), -4.0 - (0.75 if i == 1 else 0.0) + (0.4 if i == 2 else 0.0)), mat(Color("#B58A5E")))


func _ocean() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Ocean"
	var pm := PlaneMesh.new()
	pm.size = Vector2(90, 34)
	mi.mesh = pm
	mi.position = Vector3(0, 0.0, 32.0)
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = OCEAN_SHADER
	m.shader = sh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# A short wooden jetty out into the sea beside the entrance.
	var jetty := Node3D.new()
	jetty.position = Vector3(-5.5, 0, 17.4)
	add_child(jetty)
	for k in 14:
		box(jetty, Vector3(1.6, 0.07, 0.32), Vector3(0, 0.12, -2.6 + k * 0.4), mat(Color("#B07D4F") if k % 2 == 0 else Color("#9C6B42")), 0.0, false)
	for z in [-2.4, 0.6, 2.6]:
		for x in [-0.75, 0.75]:
			cyl(jetty, 0.08, 0.08, 0.9, Vector3(x, -0.25, z), mat(WOOD_DARK), 6, false)


func _lighthouse(pos: Vector3) -> void:
	var lh := Node3D.new()
	lh.name = "Lighthouse"
	lh.position = pos
	add_child(lh)
	cyl(lh, 2.0, 2.4, 0.8, Vector3(0, 0.4, 0), mat(Color("#8D99AE")), 14)
	var bands := 5
	for k in bands:
		var r0 := 1.25 - k * 0.12
		cyl(lh, r0 - 0.12, r0, 1.4, Vector3(0, 0.8 + 0.7 + k * 1.4, 0), mat(Color("#E63946") if k % 2 == 0 else Color("#FFFFFF")), 16)
	var top_y := 0.8 + bands * 1.4
	cyl(lh, 0.95, 0.95, 0.12, Vector3(0, top_y + 0.06, 0), mat(Color("#2B2D42")), 16)
	cyl(lh, 0.55, 0.55, 0.8, Vector3(0, top_y + 0.5, 0), mat(Color("#FFF3B0"), 2.5), 12)
	cyl(lh, 0.05, 0.7, 0.55, Vector3(0, top_y + 1.18, 0), mat(Color("#E63946")), 12)
	_beam = Node3D.new()
	_beam.position = Vector3(0, top_y + 0.5, 0)
	lh.add_child(_beam)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 1.6
	cm.height = 11.0
	cm.radial_segments = 12
	beam.mesh = cm
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1, 0.96, 0.7, 0.16)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.rotation.z = PI * 0.5
	beam.position.x = 5.6
	_beam.add_child(beam)


## A thatched awning over the back of the kitchen.
func _awning() -> void:
	var root := Node3D.new()
	root.name = "Thatch"
	add_child(root)
	for x in [-8.6, -4.3, 0.0, 4.3, 8.6]:
		cyl(root, 0.1, 0.12, 2.5, Vector3(x, 1.25, -8.55), mat(WOOD_DARK), 8)
	var roof := box(root, Vector3(18.6, 0.14, 1.1), Vector3(0, 2.6, -8.55), mat(STRAW))
	roof.rotation.x = 0.32
	# Straw fringe.
	for k in 46:
		var x := -9.2 + k * 0.4
		var tuft := box(root, Vector3(0.36, 0.34, 0.05), Vector3(x, 2.3 + (0.04 if k % 2 == 0 else 0.0), -8.0), mat(STRAW.darkened(0.08 * float(k % 3))), 0.0, false)
		tuft.rotation.x = 0.25
	# Bunting along the front edge.
	var flags := [Color("#E63946"), Color("#FFD166"), Color("#2EC4B6"), Color("#FF7EB6")]
	for k in 23:
		var f := box(root, Vector3(0.26, 0.26, 0.02), Vector3(-8.8 + k * 0.8, 2.05, -7.95), mat(flags[k % 4]), 0.0, false)
		f.rotation.z = PI * 0.25


## Reef rocks with coral behind the back wall.
func _rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9:
		var p := Vector3(-11.5 + i * 2.9 + rng.randf_range(-0.6, 0.6), 0, -10.2 + rng.randf_range(-0.6, 0.4))
		var r := rng.randf_range(0.9, 1.6)
		ball(self, r, p + Vector3(0, r * 0.3, 0), mat(Color("#8D99AE").darkened(rng.randf() * 0.2)), Vector3(1.3, 0.75, 1.0))
		var cc: Color = [Color("#FF7F7F"), Color("#C77DFF"), Color("#FFB4A2"), Color("#2A9D8F")][i % 4]
		for k in 3:
			var a := rng.randf() * TAU
			var branch := cyl(self, 0.05, 0.09, rng.randf_range(0.6, 1.1), p + Vector3(cos(a) * 0.4, r * 0.75, sin(a) * 0.3), mat(cc), 6, false)
			branch.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
			ball(self, 0.1, branch.position + branch.basis.y * branch.mesh.height * 0.5, mat(cc.lightened(0.2)), Vector3.ONE, false)


func _umbrella(pos: Vector3, color: Color) -> void:
	var u := Node3D.new()
	u.position = pos
	add_child(u)
	cyl(u, 0.04, 0.04, 2.3, Vector3(0, 1.15, 0), mat(Color("#F1FAEE")), 6, false)
	var canopy := cyl(u, 0.05, 1.3, 0.45, Vector3(0, 2.2, 0), mat(color), 8)
	canopy.rotation.z = 0.12
	box(u, Vector3(1.4, 0.06, 0.7), Vector3(0.4, 0.05, 0.6), mat(Color("#F1FAEE")), 0.4, false)


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	for i in 3:
		var g := Node3D.new()
		g.name = "Gull%d" % i
		add_child(g)
		var body := ball(g, 0.14, Vector3.ZERO, mat(Color.WHITE), Vector3(1, 0.8, 1.8), false)
		body.name = "Body"
		for side in [-1.0, 1.0]:
			var wing := box(g, Vector3(0.55, 0.03, 0.18), Vector3(side * 0.3, 0.02, 0), mat(Color("#E9ECEF")), 0.0, false)
			wing.name = "WingL" if side < 0 else "WingR"
			box(wing, Vector3(0.16, 0.035, 0.12), Vector3(side * 0.22, 0, 0), mat(Color("#2B2D42")), 0.0, false)
		g.set_meta("r", 6.0 + i * 3.0)
		g.set_meta("h", 6.0 + i * 1.2)
		g.set_meta("speed", 0.35 - i * 0.07)
		g.set_meta("phase", i * 2.1)
		_gulls.append(g)
		_place_gull(g, 0.0)


func _place_gull(g: Node3D, t: float) -> void:
	var a: float = t * float(g.get_meta("speed")) + float(g.get_meta("phase"))
	var r: float = g.get_meta("r")
	g.position = Vector3(cos(a) * r, float(g.get_meta("h")) + sin(t * 0.8 + a) * 0.4, sin(a) * r * 0.7 - 2.0)
	g.rotation.y = -a
	var flap := sin(t * 7.0 + float(g.get_meta("phase"))) * 0.45
	(g.get_node("WingL") as Node3D).rotation.z = flap
	(g.get_node("WingR") as Node3D).rotation.z = -flap


func _animate(_delta: float) -> void:
	if _beam:
		_beam.rotation.y = _t * 0.9
	for g in _gulls:
		_place_gull(g, _t)
	for i in _lanterns.size():
		_lanterns[i].light_energy = 0.55 + sin(_t * 9.0 + i * 2.0) * 0.05 + sin(_t * 23.0 + i) * 0.04
