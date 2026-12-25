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

var _palms: Array[Node3D] = []
var _flags: Array[Node3D] = []
var _wind := 0.0


func _floor_mode() -> int:
	return 1


func _floor_colors() -> Array[Color]:
	return [Color("#E6C08A"), Color("#D9AE74"), Color("#EFCB8E"), Color.WHITE]


# --- Walls --------------------------------------------------------------------

const TEAL := Color("#1F8A9C")
const CREAM := Color("#FFF0CF")
const GOLD := Color("#FFC93C")
const FLAGS: Array[Color] = [Color("#E63946"), Color("#FFD166"), Color("#2A9D8F"), Color("#FFF3D6")]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var north := body.position.z < -4.0
	var count := maxi(1, roundi(length / 3.4))
	prop("Wall", func(k: PropKit) -> void:
		k.rough = 0.9
		var h := 1.2
		k.box(Vector3(length + 0.3, h, 0.5), Vector3(0, h * 0.5, 0), STONE, 0.05)
		k.box(Vector3(length + 0.4, 0.22, 0.66), Vector3(0, 0.11, 0), STONE_DARK, 0.05)
		k.box(Vector3(length + 0.4, 0.12, 0.64), Vector3(0, h + 0.03, 0), STONE_LIGHT, 0.04)
		# A band of painted tiles.
		k.box(Vector3(length + 0.32, 0.3, 0.53), Vector3(0, 0.76, 0), TEAL, 0.012)
		var tiles := int(length / 0.5)
		for i in tiles:
			k.box(Vector3(0.15, 0.15, 0.03), Vector3((i - (tiles - 1) * 0.5) * length / tiles, 0.76, seen * 0.268), CREAM if i % 2 == 0 else GOLD, 0.008, 0.0, Vector3(0, 0, PI * 0.25))
		# Stepped battlements.
		var step := _pts([-0.25, 0, 0.25, 0, 0.25, 0.15, 0.14, 0.15, 0.14, 0.3, -0.14, 0.3, -0.14, 0.15, -0.25, 0.15])
		var n := maxi(1, int(length / 0.85))
		for i in n:
			k.plate(step, 0.34, Vector3((i - (n - 1) * 0.5) * length / n, h + 0.08, 0), STONE.lightened(0.05), 0.03)
		for i in count + 1:
			var x := -length * 0.5 + length * float(i) / count
			k.box(Vector3(0.58, h + 0.42, 0.74), Vector3(x, (h + 0.42) * 0.5, 0), STONE_DARK, 0.05)
			k.box(Vector3(0.7, 0.12, 0.86), Vector3(x, h + 0.44, 0), STONE_LIGHT, 0.04)
			if north:   # flag poles
				k.cyl(0.05, 0.04, 1.3, Vector3(x, h + 1.05, 0), Color("#9A6638"))
			k.ball(0.17 if not north else 0.09, Vector3(x, h + (0.6 if not north else 1.72), 0), GOLD)
			if i % 2 == 1:
				_lantern(k, Vector3(x, 0.98, seen * 0.52)), Vector3.ZERO, root, true, true)
	if north:
		for i in count:
			var a := Vector3(-length * 0.5 + length * float(i) / count, 2.82, 0)
			_string_flags(root, a, a + Vector3(length / count, 0, 0), 0.34)


## Bunting that swings about its two ends.
func _string_flags(parent: Node3D, a: Vector3, b: Vector3, sag: float) -> void:
	var line := prop("Bunting", func(k: PropKit) -> void:
		SceneProps.bunting(k, Vector3.ZERO, b - a, sag, FLAGS, 0.5, 0.3, Color("#8A5A35")), a, parent, false)
	_flags.append(line)


## A pierced brass lantern on a bracket.
func _lantern(k: PropKit, pos: Vector3) -> void:
	var brass := Color("#C98A3A")
	var back := -signf(pos.z)
	k.tube(PackedVector3Array([pos + Vector3(0, 0.36, back * 0.16), pos + Vector3(0, 0.44, 0), pos + Vector3(0, 0.3, 0)]), 0.022, Color("#5A3A22"))
	k.lathe(_pts([0, 0.14, 0.1, 0.15, 0.05, 0.22, 0.02, 0.3, 0, 0.3]), pos, brass)
	k.lathe(_pts([0, -0.17, 0.06, -0.16, 0.13, -0.04, 0.13, 0.06, 0.09, 0.15, 0, 0.15]), pos, Color("#FFC766"), 1.0)
	k.torus(0.128, 0.018, pos, brass)
	k.lathe(_pts([0, -0.24, 0.03, -0.2, 0.07, -0.15, 0, -0.15]), pos, brass)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "ArchGate"
	airlock.add_child(root)
	prop("Arch", func(k: PropKit) -> void:
		k.rough = 0.9
		for side in [-1.0, 1.0]:
			var x: float = side * 1.68
			k.box(Vector3(0.84, 1.5, 0.84), Vector3(x, 0.75, 0), STONE, 0.06)
			k.box(Vector3(0.96, 0.24, 0.96), Vector3(x, 0.12, 0), STONE_DARK, 0.05)
			k.box(Vector3(0.98, 0.14, 0.98), Vector3(x, 1.53, 0), STONE_LIGHT, 0.05)
			k.lathe(_pts([0, 0, 0.36, 0, 0.36, 0.2, 0, 0.2]), Vector3(x, 1.58, 0), STONE_DARK)
			SceneProps.onion_dome(k, Vector3(x, 1.76, 0), 0.4, Color("#2A9D8F"))
			# A pointed niche on the front of each tower.
			var niche := _pts([-0.2, 0, 0.2, 0, 0.2, 0.62, 0.12, 0.82, 0, 0.94, -0.12, 0.82, -0.2, 0.62])
			k.plate(niche, 0.05, Vector3(x, 0.32, 0.42), TEAL, 0.02)
			_lantern(k, Vector3(x, 1.14, 0.62))
		var arch := _pts([-1.35, 0.98, -1.35, 2.14, 1.35, 2.14, 1.35, 0.98])
		for i in 13:
			var a := PI * i / 12.0
			arch.append(Vector2(cos(a) * 1.22, 0.98 + sin(a) * 0.6))
		k.plate(arch, 0.5, Vector3(0, 0, 0), STONE.lightened(0.06), 0.04)
		k.box(Vector3(2.86, 0.14, 0.64), Vector3(0, 2.18, 0), STONE_LIGHT, 0.05)
		k.plate(PropKit.rounded(Vector2(2.2, 0.44), 0.2), 0.05, Vector3(0, 1.85, 0.255), GOLD, 0.015)
		k.plate(PropKit.rounded(Vector2(2.1, 0.35), 0.16), 0.06, Vector3(0, 1.85, 0.262), Color("#7A3E1D"), 0.012), Vector3.ZERO, root, false, true)
	label(root, "WELCOME", Vector3(0, 1.85, 0.3), Color("#FFE08A"), Color("#4A220C"), 58)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "StoneSign"
	root.position = Vector3(0, 2.0, 0.0)  # above the stall in the middle, so it stays readable
	north.add_child(root)
	prop("Tablet", func(k: PropKit) -> void:
		k.rough = 0.9
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.42, 3.6, 0.42), Vector3(s * 2.3, -0.2, -0.12), STONE, 0.05)
			SceneProps.onion_dome(k, Vector3(s * 2.62, 2.62, 0), 0.24, Color("#2A9D8F"))
		k.box(Vector3(5.7, 1.24, 0.42), Vector3(0, 2.0, 0), STONE_DARK, 0.09)
		k.box(Vector3(5.1, 0.98, 0.46), Vector3(0, 2.0, 0), GOLD, 0.03)
		k.box(Vector3(4.98, 0.86, 0.5), Vector3(0, 2.0, 0), Color("#7A3E1D"), 0.03)
		k.box(Vector3(3.0, 0.2, 0.4), Vector3(0, 2.7, 0), STONE_LIGHT, 0.05)
		# A rising sun on top.
		k.plate(PropKit.star(12, 0.52, 0.36), 0.1, Vector3(0, 2.95, 0), Color("#FF9F1C"), 0.03)
		k.lathe(_pts([0, 0, 0.32, 0, 0.3, 0.05, 0.14, 0.11, 0, 0.12]), Vector3(0, 2.95, 0.05), GOLD, 0.25, Vector3(PI * 0.5, 0, 0)), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.0, 0.27), Color("#FFD166"), Color("#4A220C"), 112, 0.0054)


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_oasis()
	_rugs()
	_pots()
	_outside()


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
	cm.radial_segments = 48
	water.mesh = cm
	water.position.y = 0.12
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = POOL_SHADER
	m.shader = sh
	water.material_override = m
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	prop("Basin", func(k: PropKit) -> void:
		k.rough = 0.85
		# A smooth stone curb with a mosaic running round it.
		k.lathe(_pts([POOL_R + 0.42, 0.0, POOL_R + 0.38, 0.27, POOL_R + 0.3, 0.33, POOL_R + 0.02, 0.33, POOL_R - 0.06, 0.27, POOL_R - 0.08, 0.0]), Vector3.ZERO, STONE_LIGHT, 0.0, Vector3.ZERO, 48)
		for i in 36:
			var a := TAU * i / 36.0
			k.box(Vector3(0.15, 0.03, 0.27), Vector3(cos(a) * (POOL_R + 0.16), 0.342, sin(a) * (POOL_R + 0.16)), [TEAL, CREAM, Color("#E4683C")][i % 3], 0.012, 0.0, Vector3(0, -a, 0))
		# Tufts and rocks tucked against the curb, clear of the path.
		for i in 5:
			var a: float = [0.45, 2.7, 3.7, 5.65, 1.95][i]
			var at := Vector3(cos(a), 0, sin(a)) * (POOL_R + 0.5)
			Flora.tuft(k, at, 0.5, Color("#5DAA4A"), 7, a)
			k.rock(0.2, at + Vector3(0.25, 0.06, 0.08), STONE_DARK, Vector3(1.2, 0.7, 1), i, a)
		for i in 4:
			var a := i * 1.7 + 0.5
			Flora.lily(k, Vector3(cos(a) * 1.55, 0.175, sin(a) * 1.4), 0.3, a, Color("#FF7EB6") if i % 2 == 0 else Color(0, 0, 0, 0))
		# A two-bowl fountain.
		k.lathe(_pts([0, 0, 0.42, 0, 0.4, 0.14, 0.17, 0.24, 0.13, 0.42, 0.22, 0.5, 0.6, 0.6, 0.68, 0.7, 0.6, 0.72, 0.5, 0.66, 0, 0.62]), Vector3(0, 0.05, 0), STONE)
		k.lathe(_pts([0, 0, 0.56, 0, 0, 0.02]), Vector3(0, 0.72, 0), Color("#7FE0E6"), 0.25)
		k.lathe(_pts([0, 0, 0.12, 0, 0.08, 0.3, 0.13, 0.36, 0.3, 0.42, 0.34, 0.49, 0.28, 0.5, 0, 0.46]), Vector3(0, 0.7, 0), STONE_LIGHT)
		k.torus(0.66, 0.025, Vector3(0, 0.755, 0), GOLD), Vector3.ZERO, root, true, true)
	var spray := CPUParticles3D.new()
	spray.amount = 30
	spray.lifetime = 0.95
	spray.preprocess = 1.0
	spray.position = Vector3(0, 1.18, 0)
	spray.direction = Vector3.UP
	spray.spread = 20.0
	spray.initial_velocity_min = 2.0
	spray.initial_velocity_max = 2.7
	spray.gravity = Vector3(0, -6.5, 0)
	var qm := SphereMesh.new()
	qm.radius = 0.045
	qm.height = 0.09
	qm.radial_segments = 8
	qm.rings = 4
	qm.material = mat(Color("#BDF4FF"), 0.8, 0.1)
	spray.mesh = qm
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(spray)
	# Palms on either side, leaning away so the stalls behind stay in view.
	_palm(root, Vector3(-2.35, 0, -1.35), 3.3, 0.9, PI)
	_palm(root, Vector3(2.35, 0, -1.35), 3.0, 0.8, 0.0)


func _palm(parent: Node3D, foot: Vector3, h: float, lean: float, turn: float) -> void:
	_palms.append(prop("Palm", func(k: PropKit) -> void: Flora.palm(k, Vector3.ZERO, h, lean, turn), foot, parent, true, true))


## Woven rugs under the tables.
func _rugs() -> void:
	var looks := [[Color("#C2414E"), Color("#FFD166")], [Color("#1F7F90"), Color("#FFF3D6")], [Color("#7F3FB5"), Color("#FFB547")]]
	var i := 0
	for t in get_parent().get_node("Dining").get_children():
		if not (t is Node3D):
			continue
		var a: Color = looks[i % 3][0]
		var b: Color = looks[i % 3][1]
		var rug := PropKit.place(PropKit.cached("dune_rug%d" % (i % 3), func(k: PropKit) -> void:
			k.rough = 0.98
			k.box(Vector3(3.3, 0.024, 2.4), Vector3(0, 0.012, 0), a, 0.01)
			for s in [-1.0, 1.0]:
				k.box(Vector3(2.96, 0.012, 0.09), Vector3(0, 0.028, s * 0.98), b, 0.004)
				k.box(Vector3(0.09, 0.012, 2.05), Vector3(s * 1.44, 0.028, 0), b, 0.004)
				k.box(Vector3(2.66, 0.012, 0.035), Vector3(0, 0.028, s * 0.86), b, 0.004)
				k.box(Vector3(0.035, 0.012, 1.75), Vector3(s * 1.32, 0.028, 0), b, 0.004)
				for f in 13:   # tassels
					k.box(Vector3(0.2, 0.014, 0.05), Vector3(s * 1.74, 0.01, (f - 6) * 0.185), b.darkened(0.06), 0.006)
				k.box(Vector3(0.34, 0.012, 0.34), Vector3(s * 0.98, 0.028, 0), b, 0.004, 0.0, Vector3(0, PI * 0.25, 0))
				k.box(Vector3(0.18, 0.012, 0.18), Vector3(s * 0.98, 0.036, 0), a, 0.004, 0.0, Vector3(0, PI * 0.25, 0))
				for z in [-0.52, 0.52]:
					k.box(Vector3(0.13, 0.012, 0.13), Vector3(s * 0.98, 0.028, z), b, 0.004, 0.0, Vector3(0, PI * 0.25, 0)), false), self, "Rug", false)
		rug.position = (t as Node3D).position
		i += 1


func _pots() -> void:
	prop("Pots", func(k: PropKit) -> void:
		k.rough = 0.85
		var clay: Array[Color] = [Color("#CF7A36"), Color("#B5583A"), Color("#2A8C9A")]
		var band: Array[Color] = [TEAL, CREAM, GOLD]
		var spots := [Vector3(-9.35, 0, 6.6), Vector3(-8.75, 0, 7.25), Vector3(9.35, 0, 6.8), Vector3(-9.35, 0, -7.4),
			Vector3(3.4, 0, -7.4), Vector3(-3.4, 0, -7.4), Vector3(9.3, 0, 2.9)]
		for i in spots.size():
			SceneProps.pot(k, spots[i], 0.95 + 0.2 * float(i % 3), clay[i % 3], band[i % 3])
		SceneProps.pot(k, Vector3(9.35, 0, -7.35), 0.9, clay[0], band[0])
		Flora.cactus(k, Vector3(9.35, 0.7, -7.35), 0.7))
	for p in [Vector3(-9.35, 0, -7.4), Vector3(3.4, 0, -7.4), Vector3(-3.4, 0, -7.4), Vector3(9.35, 0, -7.35)]:
		obstacle_round(0.35, 1.0, p)


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	prop("Dunes", func(k: PropKit) -> void:
		k.rough = 1.0
		for i in 14:
			var a := TAU * i / 14.0 + rng.randf() * 0.2
			var r := rng.randf_range(15.5, 19.5)
			var p := Vector3(cos(a) * r, 0, sin(a) * r * 0.85)
			var tall := rng.randf_range(3.0, 5.0)
			var tone := Color("#E2AF66").darkened(rng.randf() * 0.1)
			if p.z > 6.0 and absf(p.x) < 9.0:
				continue
			k.ball(tall, p + Vector3(0, -1.2, 0), tone, Vector3(1.6, 0.55, 1.0)), Vector3.ZERO, null, false, false)
	prop("Pyramids", func(k: PropKit) -> void:
		k.rough = 0.95
		SceneProps.step_pyramid(k, Vector3(-10.5, -0.4, -21.0), 3.6, 4.6, Color("#D9A066"), 7, GOLD, 0.62)
		SceneProps.step_pyramid(k, Vector3(-3.8, -0.4, -25.0), 5.2, 6.6, Color("#CF9458"), 9, GOLD, 0.8)
		SceneProps.step_pyramid(k, Vector3(8.0, -0.4, -22.0), 3.2, 4.0, Color("#D9A066"), 6, GOLD, 0.7), Vector3.ZERO, null, false, false)
	prop("Bazaar", func(k: PropKit) -> void:
		var cream := Color("#FFF3D6")
		SceneProps.market_stall(k, Vector3(-12.6, 0, -4.2), [Color("#E63946"), cream], [Color("#FF9F1C"), Color("#E63946"), Color("#8AC926")], 0.35)
		SceneProps.market_stall(k, Vector3(-12.7, 0, 1.8), [Color("#2A9D8F"), cream], [Color("#FFD166"), Color("#C77DFF"), Color("#FF8FA3")], 0.35)
		SceneProps.market_stall(k, Vector3(12.6, 0, -2.6), [Color("#F08A24"), cream], [Color("#8AC926"), Color("#FFD166"), Color("#E63946")], -0.35)
		SceneProps.market_stall(k, Vector3(12.7, 0, 3.4), [Color("#8E44C9"), cream], [Color("#FF8FA3"), Color("#FF9F1C"), Color("#FFD166")], -0.35)
		SceneProps.pot(k, Vector3(-11.3, 0, -1.4), 1.1, Color("#B5583A"), CREAM)
		SceneProps.pot(k, Vector3(11.4, 0, 0.4), 1.2, Color("#CF7A36"), TEAL)
		SceneProps.crate(k, Vector3(11.5, 0, 5.6), 0.7, 0.3)
		SceneProps.crate(k, Vector3(-11.5, 0, 4.4), 0.7, -0.2)
		Flora.cactus(k, Vector3(-13.2, 0, -8.4), 2.0, 0.4)
		Flora.cactus(k, Vector3(13.4, 0, 8.8), 1.6, -0.5)
		Flora.cactus(k, Vector3(-9.0, 0, 11.6), 1.3, 0.2)
		Flora.cactus(k, Vector3(8.2, 0, 12.4), 1.1, 0.9)
		for i in 6:
			var at: Vector3 = [Vector3(-11.6, 0, 9.4), Vector3(10.4, 0, 10.2), Vector3(-7.4, 0, 13.0), Vector3(5.6, 0, 10.8), Vector3(12.0, 0, -8.6), Vector3(-6.0, 0, 10.4)][i]
			k.rock(0.34 + 0.12 * (i % 3), at, STONE_DARK, Vector3(1.3, 0.7, 1), i, i))
	_palm(self, Vector3(-13.4, 0, 5.8), 3.6, 0.7, 2.6)
	_palm(self, Vector3(13.2, 0, -6.6), 3.8, 0.8, 0.3)


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	particles(40, 6.0, Vector3(11, 1.5, 9), Vector3(0, 1.2, 0), Color(1.0, 0.9, 0.7, 0.5), 0.09, Vector3(-0.6, 0.05, 0.1), 25.0)


func _animate(delta: float) -> void:
	var storm := get_tree().get_first_node_in_group("sandstorm") as Sandstorm
	var gust := storm.strength if storm else 0.0
	# Its own clock, so the flags speed up smoothly when the wind rises.
	_wind += delta * (1.0 + gust * 2.2)
	for i in _palms.size():
		_palms[i].rotation = Vector3(sin(_wind * 1.3 + i * 1.7) * (0.012 + gust * 0.035), 0, sin(_wind * 1.6 + i * 0.9) * (0.018 + gust * 0.05) - gust * 0.06)
	for i in _flags.size():
		_flags[i].rotation.x = 0.12 + sin(_wind * 2.6 + i * 0.8) * (0.13 + gust * 0.3) + gust * 0.35
