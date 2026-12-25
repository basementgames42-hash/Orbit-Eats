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
var _perched: Array[Node3D] = []
var _flames: Array[Node3D] = []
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
	prop("Railing", func(k: PropKit) -> void:
		k.rough = 0.85
		for i in count + 1:
			var x := -length * 0.5 + length * float(i) / count
			k.lathe(_pts([0, 0, 0.16, 0, 0.145, 0.05, 0.125, 1.06, 0.1, 1.16, 0, 1.18]), Vector3(x, 0, 0), WOOD_DARK.lightened(0.06 * (i % 2)))
			for y: float in [0.92, 0.98, 0.54]:
				k.torus(0.135, 0.027, Vector3(x, y, 0), ROPE)
			if i < count:
				var to := x + length / count
				for y: float in [0.95, 0.54]:
					k.tube(PackedVector3Array([Vector3(x, y, 0), Vector3(lerpf(x, to, 0.25), y - 0.13, 0), Vector3((x + to) * 0.5, y - 0.18, 0), Vector3(lerpf(x, to, 0.75), y - 0.13, 0), Vector3(to, y, 0)]), 0.026, ROPE)
			if i > 0 and i < count and i % 3 == 1:
				SceneProps.lifebuoy(k, Vector3(x, 0.68, 0.2), 0.23)
			elif i > 0 and i < count and i % 3 == 2:
				_lantern(k, root, Vector3(x, 1.16, 0.0)), Vector3.ZERO, root, true, true)
	if body.position.z > 4.0 and body.position.x < 0.0:
		_perch(root, Vector3(-length * 0.5 + length * 3.0 / count, 1.17, 0), 0.5)  # a gull on a post by the gate


func _lantern(k: PropKit, parent: Node3D, pos: Vector3) -> void:
	k.lathe(_pts([0, 0, 0.13, 0, 0.13, 0.04, 0.05, 0.07, 0, 0.07]), pos, WOOD_DARK)
	k.lathe(_pts([0, 0.06, 0.09, 0.07, 0.125, 0.17, 0.11, 0.29, 0.07, 0.34, 0, 0.35]), pos, Color("#FFD98A"), 0.75)
	k.lathe(_pts([0, 0.31, 0.15, 0.31, 0.13, 0.36, 0.04, 0.44, 0, 0.45]), pos, WOOD_DARK)
	if _lanterns.size() < 4:
		var l := OmniLight3D.new()
		l.light_color = Color("#FFC870")
		l.light_energy = 0.6
		l.omni_range = 3.5
		l.position = pos + Vector3(0, 0.25, 0)
		parent.add_child(l)
		_lanterns.append(l)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "TikiGate"
	airlock.add_child(root)
	prop("Totems", func(k: PropKit) -> void:
		for side in [-1.0, 1.0]:
			_totem(k, Vector3(side * 1.5, 0, 0))
		# A plank lashed between them with rope.
		k.box(Vector3(2.6, 0.46, 0.09), Vector3(0, 1.72, 0.05), Color("#C98F58"), 0.035)
		k.box(Vector3(2.6, 0.03, 0.095), Vector3(0, 1.72, 0.05), Color("#AD7644"), 0.008)
		for side in [-1.0, 1.0]:
			for i in 3:
				k.tube(PackedVector3Array([Vector3(side * 1.12 + (i - 1) * 0.05, 1.47, 0.11), Vector3(side * 1.12 + (i - 1) * 0.05, 1.97, 0.11)]), 0.022, ROPE, 0.0, -1.0, true), Vector3.ZERO, root, false, true)
	label(root, "WELCOME!", Vector3(0, 1.72, 0.105), Color("#FFFFFF"), Color("#1F7FB8"), 66)
	for side in [-1.0, 1.0]:
		var flame := PropKit.place(PropKit.cached("tiki_flame", func(k: PropKit) -> void:
			k.lathe(_pts([0, 0, 0.1, 0.05, 0.12, 0.14, 0.07, 0.28, 0, 0.42]), Vector3.ZERO, Color("#FF9F2E"), 1.1)
			k.lathe(_pts([0, 0.0, 0.06, 0.04, 0.07, 0.1, 0.03, 0.2, 0, 0.26]), Vector3(0, 0.0, 0.07), Color("#FFE27A"), 1.4), false), root, "Flame", false)
		flame.position = Vector3(side * 1.5, 1.9, 0)
		_flames.append(flame)
	return true


## A stack of carved tiki heads under a crown of leaves and a torch.
func _totem(k: PropKit, at: Vector3) -> void:
	k.push(at)
	for j in 2:
		var y := j * 0.82
		var wood: Color = [Color("#A9683B"), Color("#C98A4B")][j]
		k.lathe(_pts([0, 0, 0.27, 0, 0.31, 0.06, 0.32, 0.4, 0.3, 0.74, 0.25, 0.81, 0, 0.81]), Vector3(0, y, 0), wood)
		k.box(Vector3(0.54, 0.11, 0.16), Vector3(0, y + 0.6, 0.25), WOOD_DARK, 0.045)
		k.box(Vector3(0.11, 0.19, 0.12), Vector3(0, y + 0.41, 0.31), wood.lightened(0.16), 0.04)
		k.box(Vector3(0.38, 0.17, 0.08), Vector3(0, y + 0.18, 0.29), Color("#4A2C1A"), 0.05)
		for s in [-1.0, 1.0]:
			k.ball(0.085, Vector3(s * 0.13, y + 0.46, 0.275), Color("#FFF7E3"), Vector3(1, 1, 0.6))
			k.ball(0.04, Vector3(s * 0.125, y + 0.455, 0.325), Color("#2B1A10"))
			k.box(Vector3(0.07, 0.3, 0.14), Vector3(s * 0.33, y + 0.42, 0.02), [Color("#2EC4B6"), Color("#F2545B")][j], 0.03)
			for t in 2:
				k.box(Vector3(0.065, 0.07, 0.03), Vector3(s * (0.045 + 0.085 * t), y + 0.215, 0.335), Color("#FFF7E3"), 0.012)
	for i in 8:
		var a := TAU * i / 8.0
		k.leaf(0.5, 0.2, 0.9, Vector3(cos(a) * 0.12, 1.62, sin(a) * 0.12), Vector3(-0.75, a, 0), Color("#4DAA57"), Color("#A6DB6B"), 0.25)
	k.lathe(_pts([0, 0, 0.1, 0, 0.17, 0.26, 0.13, 0.28, 0, 0.24]), Vector3(0, 1.62, 0), WOOD_DARK)
	k.pop()


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "DriftwoodSign"
	root.position = Vector3(0, 1.6, -0.1)  # above the stalls, so it stays readable
	north.add_child(root)
	prop("Board", func(k: PropKit) -> void:
		k.rough = 0.85
		for s in [-1.0, 1.0]:
			k.lathe(_pts([0, -1.6, 0.16, -1.6, 0.13, 2.75, 0.09, 2.86, 0, 2.88]), Vector3(s * 2.05, 0, -0.1), WOOD_DARK)
			for y: float in [2.02, 2.08, 2.62, 2.68]:
				k.torus(0.16, 0.026, Vector3(s * 2.05, y, -0.06), ROPE)
		var tones: Array[Color] = [Color("#C99763"), Color("#BC8853"), Color("#CFA06E")]
		for i in 3:   # staggered planks, one a little crooked
			k.box(Vector3(4.9 - 0.16 * (i % 2), 0.34, 0.12), Vector3(0.05 * (i - 1), 2.02 + 0.335 * i, 0), tones[i], 0.035, 0.0, Vector3(0, 0, 0.008 * (i - 1)))
		Flora.shell(k, Vector3(-2.28, 2.5, 0.12), 0.2, Color("#FFB4A2"))
		k.push(Vector3(2.24, 2.1, 0.09), Vector3(PI * 0.5, 0, 0))
		Flora.starfish(k, Vector3.ZERO, 0.26, Color("#FF7F50"), 0.4)
		k.pop(), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.36, 0.075), Color("#14639A"), Color("#FFFFFF"), 116, 0.0055)
	_perch(root, Vector3(1.5, 2.87, 0.0), 0.35)


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_ocean()
	_lighthouse(Vector3(13.0, 0, -9.0))
	_awning()
	_reef()
	prop("Beach", func(k: PropKit) -> void:
		# Surfboards leaning on the railings, starfish and shells on the sand.
		SceneProps.surfboard(k, Vector3(-9.62, 0, 1.55), Color("#FF8FB8"), PI * 0.5)
		SceneProps.surfboard(k, Vector3(-9.62, 0, 2.3), Color("#2EC4B6"), PI * 0.5)
		SceneProps.surfboard(k, Vector3(9.62, 0, 1.0), Color("#FFD166"), -PI * 0.5)
		var spots := [Vector3(-4.6, 0.0, -2.6), Vector3(3.6, 0.0, -1.0), Vector3(-1.6, 0.0, 6.9), Vector3(5.2, 0.0, 7.4)]
		var cols: Array[Color] = [Color("#FF7F50"), Color("#B57BEE"), Color("#FFC24D"), Color("#FF6F9C")]
		for i in spots.size():
			Flora.starfish(k, spots[i], 0.23, cols[i], i * 1.3)
		for s in [Vector3(-7.3, 0, -2.2), Vector3(7.0, 0, 0.2), Vector3(2.6, 0, 7.3), Vector3(-3.2, 0, 7.4)]:
			Flora.shell(k, s, 0.15, Color("#FFC9BC"), s.x), Vector3.ZERO, null, true, false)
	prop("Sunbathers", func(k: PropKit) -> void:
		SceneProps.umbrella(k, Vector3(-12.5, 0, 3.8), [Color("#F2545B"), Color("#FFFDF6")])
		SceneProps.towel(k, Vector3(-12.2, 0, 5.3), Color("#2E9BD6"), 0.35)
		SceneProps.beach_ball(k, Vector3(-11.3, 0, 6.6), 0.3)
		SceneProps.umbrella(k, Vector3(12.7, 0, 5.2), [Color("#2EC4B6"), Color("#FFFDF6")])
		SceneProps.towel(k, Vector3(12.4, 0, 6.8), Color("#FF8FB8"), -0.4)
		SceneProps.crate(k, Vector3(-11.9, 0, -4.4), 0.75, 0.25)
		SceneProps.crate(k, Vector3(-12.7, 0, -5.0), 0.75, -0.2)
		SceneProps.crate(k, Vector3(-12.3, 0.75, -4.7), 0.65, 0.6)
		_sandcastle(k, Vector3(12.2, 0, 1.6)))
	var boat := prop("Rowboat", func(k: PropKit) -> void: SceneProps.rowboat(k), Vector3(-12.6, 0.16, 0.2))
	boat.rotation = Vector3(0.05, 0.5, -0.22)


func _sandcastle(k: PropKit, at: Vector3) -> void:
	var sand := Color("#E3C282")
	k.push(at, Vector3(0, 0.4, 0))
	k.lathe(_pts([0, 0, 1.0, 0, 0.9, 0.12, 0, 0.16]), Vector3.ZERO, sand.darkened(0.06))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_turret(k, Vector3(x * 0.52, 0.08, z * 0.52), 0.2, 0.6, sand)
		k.box(Vector3(0.14, 0.36, 0.9), Vector3(x * 0.52, 0.28, 0), sand, 0.03)
		k.box(Vector3(0.9, 0.36, 0.14), Vector3(0, 0.28, x * 0.52), sand, 0.03)
	_turret(k, Vector3(0, 0.08, 0), 0.27, 1.0, sand.lightened(0.06))
	k.cyl(0.015, 0.015, 0.5, Vector3(0, 1.4, 0), Color("#8A5A35"))
	k.plate(_pts([0, -0.1, 0.3, 0.0, 0, 0.1]), 0.02, Vector3(0.01, 1.54, 0), Color("#F2545B"), 0.005)
	k.ball(0.1, Vector3(0, 0.2, 0.6), Color("#8A5A35"), Vector3(0.9, 1.4, 0.4))
	k.pop()


func _turret(k: PropKit, at: Vector3, r: float, h: float, sand: Color) -> void:
	k.lathe(_pts([0, 0, r * 1.15, 0, r, h * 0.85, r * 1.1, h * 0.88, r * 1.1, h, 0, h]), at, sand)
	for i in 6:
		var a := TAU * i / 6.0
		k.box(Vector3(r * 0.45, r * 0.45, r * 0.45), at + Vector3(cos(a) * r * 0.85, h + r * 0.15, sin(a) * r * 0.85), sand.lightened(0.05), 0.02, 0.0, Vector3(0, -a, 0))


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
	prop("Jetty", func(k: PropKit) -> void:
		for i in 14:
			k.box(Vector3(1.6, 0.08, 0.34), Vector3(0, 0.14, -2.6 + i * 0.4), Color("#C08F5C") if i % 2 == 0 else Color("#AE7C4B"), 0.02)
		for z in [-2.4, 0.2, 2.6]:
			for x in [-0.8, 0.8]:
				k.lathe(_pts([0, -0.7, 0.11, -0.7, 0.1, 0.5, 0.07, 0.56, 0, 0.57]), Vector3(x, 0, z), WOOD_DARK)
				k.torus(0.11, 0.024, Vector3(x, 0.36, z), ROPE), Vector3(-5.5, 0, 17.4), null, false)


const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying float far;
void vertex() { far = 0.5 - VERTEX.y / 11.0; }
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = vec3(1.0, 0.93, 0.66) * 0.34 * edge * pow(1.0 - far, 1.4);
}
"""


func _lighthouse(pos: Vector3) -> void:
	var lh := Node3D.new()
	lh.name = "Lighthouse"
	lh.position = pos
	add_child(lh)
	var red := Color("#EF4B55")
	var white := Color("#FFFDF6")
	var top := 7.8
	prop("Tower", func(k: PropKit) -> void:
		for i in 6:
			var a := TAU * i / 6.0
			k.rock(1.1, Vector3(cos(a) * 1.7, 0.1, sin(a) * 1.7), Color("#8E9BAE").darkened(0.05 * (i % 3)), Vector3(1.1, 0.7, 1), i, a)
		k.lathe(_pts([0, 0, 1.75, 0, 1.7, 0.7, 1.55, 0.85, 0, 0.85]), Vector3.ZERO, Color("#9FACBE"))
		for i in 5:
			var r0 := 1.3 - i * 0.125
			k.lathe(_pts([0, 0, r0, 0, r0 - 0.125, 1.4, 0, 1.4]), Vector3(0, 0.8 + i * 1.4, 0), red if i % 2 == 0 else white, 0.0, Vector3.ZERO, 36)
		# A door and round windows on the side we see.
		k.push(Vector3(0, 0.8, 1.27), Vector3(-0.09, 0, 0))
		k.box(Vector3(0.72, 1.1, 0.1), Vector3(0, 0.55, 0), white, 0.04)
		k.box(Vector3(0.54, 0.98, 0.12), Vector3(0, 0.5, 0.02), Color("#2E7D9A"), 0.05)
		k.ball(0.045, Vector3(0.17, 0.5, 0.1), Color("#FFD166"))
		k.pop()
		for i: int in [1, 3]:
			var y := 1.5 + i * 1.4
			var z := 1.3 - (y - 0.8) * 0.0893
			k.torus(0.23, 0.05, Vector3(0, y, z), red, 0.0, Vector3(PI * 0.5 - 0.09, 0, 0))
			k.ball(0.21, Vector3(0, y, z - 0.03), Color("#FFE8A3"), Vector3(1, 1, 0.35), 0.4)
		# Gallery, lamp room, roof.
		k.lathe(_pts([0, 0, 0.75, 0, 1.0, 0.14, 1.0, 0.24, 0, 0.24]), Vector3(0, top, 0), Color("#3A4560"))
		for i in 10:
			var a := TAU * i / 10.0
			k.cyl(0.025, 0.025, 0.42, Vector3(cos(a) * 0.93, top + 0.44, sin(a) * 0.93), white)
			k.cyl(0.03, 0.03, 0.85, Vector3(cos(a) * 0.52, top + 0.66, sin(a) * 0.52), Color("#3A4560"))
		k.torus(0.93, 0.03, Vector3(0, top + 0.64, 0), white)
		k.lathe(_pts([0, 0.24, 0.5, 0.24, 0.5, 1.08, 0, 1.08]), Vector3(0, top, 0), Color("#FFF0B0"), 0.8)
		k.lathe(_pts([0, 1.06, 0.74, 1.06, 0.72, 1.14, 0.4, 1.46, 0.12, 1.68, 0, 1.7]), Vector3(0, top, 0), red)
		k.ball(0.11, Vector3(0, top + 1.76, 0), Color("#FFD166")), Vector3.ZERO, lh, true, true)
	_beam = Node3D.new()
	_beam.position = Vector3(0, top + 0.66, 0)
	lh.add_child(_beam)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 1.7
	cm.height = 11.0
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	beam.mesh = cm
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = BEAM_SHADER
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.rotation.z = PI * 0.5
	beam.position.x = 5.6
	_beam.add_child(beam)


## A thatched awning over the back of the kitchen, hung with bunting.
func _awning() -> void:
	var xs: Array[float] = [-8.6, -4.3, 0.0, 4.3, 8.6]
	prop("Thatch", func(k: PropKit) -> void:
		k.rough = 0.95
		for x in xs:   # bamboo posts
			k.cyl(0.11, 0.1, 2.65, Vector3(x, 1.32, -9.15), Color("#C9A45A"))
			for y: float in [0.55, 1.15, 1.75, 2.3]:
				k.torus(0.108, 0.02, Vector3(x, y, -9.15), Color("#A9853F"))
		k.box(Vector3(18.4, 0.1, 1.15), Vector3(0, 2.62, -9.15), Color("#C79B4B"), 0.03, 0.0, Vector3(0.36, 0, 0))
		for row in 3:   # overlapping rows of straw
			var n := 44
			for i in n:
				var tone := STRAW.lerp(Color("#C9953F"), 0.45 * float((i * 5 + row * 3) % 4) / 3.0)
				k.leaf(0.66 + 0.06 * (i % 3), 0.62, 0.25, Vector3(-9.2 + 18.4 * (i + 0.5 * (row % 2)) / (n - 1), 2.93 - row * 0.17, -9.6 + row * 0.33), Vector3(0.46, 0.05 * ((i % 3) - 1), 0), tone, tone.lightened(0.25), 0.04, 0, 1.9)
		k.tube(PackedVector3Array([Vector3(-9.35, 2.95, -9.6), Vector3(9.35, 2.95, -9.6)]), 0.1, Color("#D9AC55"), 0.0, -1.0, true)
		for i in 24:
			k.torus(0.1, 0.02, Vector3(-9.2 + i * 0.8, 2.95, -9.6), ROPE, 0.0, Vector3(0, 0, PI * 0.5)))
	prop("Bunting", func(k: PropKit) -> void:
		for i in 4:
			SceneProps.bunting(k, Vector3(xs[i], 2.3, -8.5), Vector3(xs[i + 1], 2.3, -8.5), 0.22), Vector3.ZERO, null, false)


## Reef rocks with coral behind the back wall.
func _reef() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	prop("Reef", func(k: PropKit) -> void:
		var corals: Array[Color] = [Color("#FF7F7F"), Color("#B57BEE"), Color("#FFA07A"), Color("#2EB8A6")]
		for i in 9:
			var at := Vector3(-11.8 + i * 2.95 + rng.randf_range(-0.5, 0.5), 0, -10.6 + rng.randf_range(-0.6, 0.3))
			Flora.reef(k, at, rng.randf_range(0.85, 1.35), Color("#8E9BB0").darkened(rng.randf() * 0.14), corals[i % 4], rng.randf() * 3.0))


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	# Three gulls wheel over the reef, one sits by the gate (another on the sign).
	for i in 3:
		var g := Node3D.new()
		g.name = "Gull%d" % i
		add_child(g)
		PropKit.place(SceneProps.gull(), g, "Body", false)
		for side in [-1.0, 1.0]:
			var wing := PropKit.place(SceneProps.gull_wing(side), g, "WingL" if side < 0.0 else "WingR", false)
			wing.position = Vector3(side * 0.12, 0.08, 0.06)
		g.scale = Vector3.ONE * (1.25 - i * 0.12)
		g.set_meta("r", 6.5 + i * 3.0)
		g.set_meta("h", 5.6 + i * 0.9)
		g.set_meta("speed", (0.36 - i * 0.07) * (-1.0 if i == 1 else 1.0))
		g.set_meta("phase", i * 2.1)
		_gulls.append(g)
		_place_gull(g, 0.0)


## A gull sitting still, looking about now and then.
func _perch(parent: Node3D, at: Vector3, turn: float) -> void:
	var g := PropKit.place(SceneProps.gull(true), parent, "PerchedGull", false)
	g.position = at
	g.rotation.y = turn
	g.set_meta("turn", turn)
	_perched.append(g)


## Along a wide oval behind the kitchen, up over the reef: flap, then glide.
func _place_gull(g: Node3D, t: float) -> void:
	var phase: float = g.get_meta("phase")
	var speed: float = g.get_meta("speed")
	var a := t * speed + phase
	var r: float = g.get_meta("r")
	g.position = Vector3(cos(a) * r, float(g.get_meta("h")) + sin(t * 0.7 + phase) * 0.45, sin(a) * r * 0.32 - 11.5)
	var way := Vector3(-sin(a), 0, cos(a) * 0.32) * signf(speed)
	g.rotation = Vector3(0.0, atan2(way.x, way.z), sin(a) * 0.18 * signf(speed))
	var effort := smoothstep(-0.25, 0.35, sin(t * 0.75 + phase * 1.7))
	var flap := 0.16 + sin(t * 8.5 + phase) * 0.55 * effort
	(g.get_node("WingL") as Node3D).rotation.z = -flap
	(g.get_node("WingR") as Node3D).rotation.z = flap


func _animate(_delta: float) -> void:
	if _beam:
		_beam.rotation.y = _t * 0.7
	for g in _gulls:
		_place_gull(g, _t)
	for i in _perched.size():
		var look := sin(_t * 0.5 + i * 2.0) + sin(_t * 1.3 + i)
		_perched[i].rotation.y = float(_perched[i].get_meta("turn")) + smoothstep(-0.4, 0.4, look) * 0.9 - 0.45
	for i in _flames.size():
		_flames[i].scale = Vector3(1.0 + sin(_t * 11.0 + i) * 0.08, 1.0 + sin(_t * 8.0 + i * 2.0) * 0.14, 1.0)
	for i in _lanterns.size():
		_lanterns[i].light_energy = 0.55 + sin(_t * 9.0 + i * 2.0) * 0.05 + sin(_t * 23.0 + i) * 0.04
