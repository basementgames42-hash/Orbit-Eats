class_name RocketBuilder
extends RefCounted
## The diner's rocket: hull, hatch, soda-fuel tanks, launch pad and engine
## flame, drawn with PropKit. The launch pad (Rocket) and the travel screen
## both use it. The hull stands on y = 0, is about 3.6 m tall and faces +Z.

const WHITE := Color("#FFF7EC")
const RED := Color("#EE3F50")
const STEEL := Color("#CBD5E4")
const DARK := Color("#3B405A")
const GOLD := Color("#FFC93C")
const WINDOW := Color("#7FDCF8")
## The rocket runs on soda, a different flavour in each tank.
const FLAVOURS: Array[Color] = [Color("#FF5FA2"), Color("#FFB81F"), Color("#2FD3C1")]
## Centre of the round hatch the crew climbs in through.
const HATCH := Vector3(0, 1.64, 0.615)
const HATCH_R := 0.21
const NOZZLE_Y := 0.22
## Metres of soda in a full tank, and where it starts.
const SODA_HEIGHT := 0.86
const SODA_FROM := 0.145
const HULL: Array[Vector2] = [Vector2(0.36, 0.44), Vector2(0.47, 0.5), Vector2(0.57, 0.7), Vector2(0.62, 1.0), Vector2(0.63, 1.4),
	Vector2(0.605, 1.8), Vector2(0.55, 2.15), Vector2(0.5, 2.34)]

const SODA_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec3 tint : source_color = vec3(1.0, 0.4, 0.6);
uniform float level = 1.0;
uniform float fizz = 0.4;
varying vec3 v_pos;
void vertex() { v_pos = VERTEX * vec3(1.0, level, 1.0); }
void fragment() {
	float t = mod(TIME, 628.3185);
	float side = atan(v_pos.z, v_pos.x);
	float band = sin(v_pos.y * 24.0 - t * 4.0 + sin(side * 3.0 + t) * 1.3) * 0.5 + 0.5;
	ALBEDO = mix(tint, vec3(1.0), 0.16 * band);
	EMISSION = tint * (0.18 + fizz * band);
	ROUGHNESS = 0.2;
}
"""
const LAMP_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float ready = 0.0;     // 0: a sleepy glow, 1: a light runs round the pad
uniform float clock = 0.0;
void fragment() {
	float chase = smoothstep(0.45, 1.0, fract(clock - UV.x));
	float on = mix(0.18, 0.25 + 0.75 * chase, ready);
	ALBEDO = mix(COLOR.rgb * 0.62, mix(COLOR.rgb, vec3(1.0), 0.55), on);
}
"""
const FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 hot : source_color = vec3(1.0, 0.86, 0.45);
uniform vec3 cool : source_color = vec3(1.0, 0.36, 0.12);
uniform float power = 1.0;
varying float v_k;
void vertex() {
	v_k = -VERTEX.y;
	float t = mod(TIME, 628.3185);
	float wave = sin(v_k * 9.0 - t * 24.0) * 0.11 + sin(v_k * 17.0 - t * 39.0) * 0.05;
	VERTEX.xz *= 1.0 + wave * v_k * 1.6;
	VERTEX.y *= power * (1.0 + sin(t * 33.0) * 0.07);
}
void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	ALBEDO = mix(hot, cool, smoothstep(0.05, 0.75, v_k + (1.0 - facing) * 0.25));
	ALPHA = smoothstep(0.0, 0.55, facing) * (1.0 - smoothstep(0.45, 1.0, v_k)) * min(power * 1.6, 1.0);
}
"""

static var _shaders: Dictionary = {}


static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


## The hull's radius at height `y`.
static func radius_at(y: float) -> float:
	for i in HULL.size() - 1:
		if y <= HULL[i + 1].y:
			return lerpf(HULL[i].x, HULL[i + 1].x, clampf((y - HULL[i].y) / (HULL[i + 1].y - HULL[i].y), 0.0, 1.0))
	return HULL[-1].x


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


static func shader_material(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader(code)
	return m


# --- Hull -------------------------------------------------------------------------------

static func hull() -> ArrayMesh:
	return PropKit.cached("rocket_hull", _hull, false)


static func _hull(k: PropKit) -> void:
	k.rough = 0.42
	var side := PackedVector2Array([Vector2(0, 0.44)])
	side.append_array(PackedVector2Array(HULL))
	k.lathe(side, Vector3.ZERO, WHITE, 0.0, Vector3.ZERO, 32)
	var nose := PackedVector2Array()
	for i in 12:
		var u := i / 11.0
		nose.append(Vector2(0.5 * (1.0 - pow(u, 1.75)), 2.34 + 0.95 * u))
	k.lathe(nose, Vector3.ZERO, RED, 0.0, Vector3.ZERO, 32)
	k.torus(0.503, 0.036, Vector3(0, 2.34, 0), GOLD)
	for band: Array in [[0.74, 0.92], [2.02, 2.1]]:
		var pts := PackedVector2Array([Vector2(radius_at(band[0]) - 0.01, band[0])])
		for i in 4:
			var y := lerpf(band[0], band[1], i / 3.0)
			pts.append(Vector2(radius_at(y) + 0.009, y))
		pts.append(Vector2(radius_at(band[1]) - 0.01, band[1]))
		k.lathe(pts, Vector3.ZERO, RED, 0.0, Vector3.ZERO, 32)
	for i in 16:
		var a := TAU * i / 16.0
		k.ball(0.017, Vector3(cos(a) * radius_at(1.0), 1.0, sin(a) * radius_at(1.0)), STEEL)
	# Engine bell.
	k.lathe(_p([0.26, 0.13, 0.33, 0.12, 0.345, 0.15, 0.26, 0.38, 0.22, 0.46, 0, 0.46]), Vector3.ZERO, DARK)
	k.torus(0.335, 0.022, Vector3(0, 0.14, 0), STEEL)
	k.lathe(_p([0, 0.36, 0.12, 0.33, 0.29, 0.135]), Vector3.ZERO, Color("#FFB05A"), 0.5)
	# Four swept fins: two at the front between the tanks, two behind.
	for a: float in [1.12, 2.02, -0.55, -2.6]:
		k.push(Vector3.ZERO, Vector3(0, -a, 0))
		k.plate(_p([0.4, 1.3, 0.6, 1.2, 0.8, 0.9, 0.97, 0.5, 1.05, 0.12, 1.02, 0.05, 0.88, 0.05, 0.78, 0.27, 0.6, 0.47, 0.4, 0.52]), 0.095, Vector3.ZERO, RED, 0.032)
		k.plate(_p([0.72, 0.79, 0.84, 0.62, 0.93, 0.42, 0.83, 0.37, 0.72, 0.52, 0.62, 0.6]), 0.112, Vector3.ZERO, WHITE, 0.02)
		k.cyl(0.115, 0.08, 0.085, Vector3(0.95, 0.045, 0), DARK)
		k.pop()
	# Portholes either side of the hatch, a star above it.
	for s in [-1.0, 1.0]:
		k.push(Vector3.ZERO, Vector3(0, s * 0.98, 0))
		k.torus(0.115, 0.027, Vector3(0, 1.64, radius_at(1.64) - 0.004), GOLD, 0.0, Vector3(PI * 0.5, 0, 0))
		k.ball(1.0, Vector3(0, 1.64, radius_at(1.64) - 0.012), WINDOW, Vector3(0.11, 0.11, 0.045), 0.35)
		k.ball(0.022, Vector3(-0.038, 1.682, radius_at(1.64) + 0.022), Color.WHITE, Vector3(1, 1, 0.5), 0.6)
		k.pop()
	k.plate(PropKit.star(5, 0.135, 0.064), 0.05, Vector3(0, 2.21, radius_at(2.21) + 0.012), GOLD, 0.014, 0.12, Vector3(-0.17, 0, 0))
	# The lit inside of the hatch, and its frame.
	k.cyl(HATCH_R, HATCH_R, 0.03, HATCH - Vector3(0, 0, 0.012), Color("#FFE2A0"), 0.55, Vector3(PI * 0.5, 0, 0))
	k.torus(HATCH_R + 0.02, 0.034, HATCH + Vector3(0, 0, 0.004), GOLD, 0.0, Vector3(PI * 0.5, 0, 0))
	# Radio mast.
	k.cyl(0.03, 0.014, 0.24, Vector3(0, 3.38, 0), STEEL)


## The hatch, hinged on its left edge (the node's origin).
static func hatch() -> ArrayMesh:
	return PropKit.cached("rocket_hatch", func(k: PropKit) -> void:
		k.rough = 0.4
		var c := Vector3(HATCH_R, 0, 0.02)
		k.cyl(HATCH_R - 0.012, HATCH_R - 0.012, 0.05, c, WHITE, 0.0, Vector3(PI * 0.5, 0, 0), 0.014)
		k.torus(HATCH_R - 0.055, 0.026, c + Vector3(0, 0, 0.026), STEEL, 0.0, Vector3(PI * 0.5, 0, 0))
		k.ball(1.0, c + Vector3(0, 0, 0.022), WINDOW, Vector3(HATCH_R - 0.06, HATCH_R - 0.06, 0.05), 0.35)
		k.ball(0.028, c + Vector3(-0.05, 0.055, 0.058), Color.WHITE, Vector3(1, 1, 0.5), 0.6)
		k.cyl(0.024, 0.024, 0.14, Vector3(0, 0, 0.02), STEEL), false)


## The blinking lamp on the mast.
static func beacon() -> ArrayMesh:
	return PropKit.cached("rocket_beacon", func(k: PropKit) -> void:
		k.ball(0.06, Vector3.ZERO, Color("#FFD166"), Vector3.ONE, 0.8), false)


# --- Tanks -------------------------------------------------------------------------------

## A glass tank: steel caps, a level gauge and a pipe into the hull (which is
## behind it, towards -Z).
static func tank() -> ArrayMesh:
	return PropKit.cached("rocket_tank", func(k: PropKit) -> void:
		k.rough = 0.4
		k.lathe(_p([0, 0, 0.215, 0, 0.235, 0.025, 0.235, 0.11, 0.205, 0.145, 0, 0.145]), Vector3.ZERO, STEEL)
		k.torus(0.232, 0.016, Vector3(0, 0.07, 0), RED)
		k.lathe(_p([0, 1.01, 0.205, 1.01, 0.235, 1.04, 0.235, 1.1, 0.18, 1.19, 0.08, 1.235, 0, 1.24]), Vector3.ZERO, WHITE)
		k.torus(0.232, 0.016, Vector3(0, 1.07, 0), RED)
		k.tube(PackedVector3Array([Vector3(0, 1.22, 0), Vector3(0, 1.36, -0.02), Vector3(0, 1.42, -0.14), Vector3(0, 1.38, -0.34)]), 0.042, STEEL)
		k.torus(0.05, 0.016, Vector3(0, 1.25, 0), GOLD)
		for i in 3:
			k.box(Vector3(0.05 if i == 1 else 0.034, 0.014, 0.012), Vector3(0, SODA_FROM + SODA_HEIGHT * (0.25 + 0.25 * i), 0.19), Color.WHITE, 0.004, 0.3)
		k.cyl(0.188, 0.188, 0.87, Vector3(0, 0.578, 0), Color(0.84, 0.95, 1.0, 0.2), 0.0, Vector3.ZERO, 0.004), false)


## The soda inside, one metre tall: scale its height to the level.
static func soda() -> ArrayMesh:
	return PropKit.cached("rocket_soda", func(k: PropKit) -> void:
		k.lathe(_p([0, 0, 0.17, 0, 0.17, 0.985, 0.15, 1.0, 0, 1.0]), Vector3.ZERO, Color.WHITE), false)


# --- Launch pad ----------------------------------------------------------------------------

static func pad() -> ArrayMesh:
	return PropKit.cached("rocket_pad", _pad, false)


static func _pad(k: PropKit) -> void:
	k.lathe(_p([0, 0, 1.5, 0, 1.58, 0.02, 1.56, 0.075, 1.47, 0.1, 0, 0.1]), Vector3.ZERO, Color("#DCE4EF"), 0.0, Vector3.ZERO, 40)
	k.cyl(1.36, 1.36, 0.02, Vector3(0, 0.104, 0), DARK, 0.0, Vector3.ZERO, 0.006, 40)
	var steps := 18
	for i in steps:   # slanted warning stripes
		var a0 := TAU * i / steps
		var a1 := a0 + TAU / steps * 0.5
		var pts := PackedVector2Array()
		for j in 3:
			pts.append(Vector2.from_angle(lerpf(a0, a1, j / 2.0)) * 1.15)
		for j in 3:
			pts.append(Vector2.from_angle(lerpf(a1, a0, j / 2.0) + 0.12) * 1.33)
		k.plate(pts, 0.012, Vector3(0, 0.115, 0), GOLD, 0.003, 0.0, Vector3(-PI * 0.5, 0, 0))
	k.cyl(1.08, 1.08, 0.014, Vector3(0, 0.115, 0), Color("#565E7E"), 0.0, Vector3.ZERO, 0.004, 32)
	k.torus(0.7, 0.018, Vector3(0, 0.122, 0), Color("#8C97B5"))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		k.box(Vector3(0.3, 0.012, 0.045), Vector3(cos(a) * 0.9, 0.124, sin(a) * 0.9), Color("#8C97B5"), 0.004, 0.0, Vector3(0, -a, 0))
		k.cyl(0.085, 0.075, 0.05, Vector3(cos(a) * 1.46, 0.115, sin(a) * 1.46), DARK)


## The eight lamps round the pad, in one mesh (LAMP_SHADER lights them).
static func lamps() -> ArrayMesh:
	return PropKit.cached("rocket_lamps", func(k: PropKit) -> void:
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			k.ball(0.058, Vector3(cos(a) * 1.46, 0.15, sin(a) * 1.46), Color("#FFD23F") if i % 2 == 0 else Color("#4FE0D0"), Vector3.ONE, i / 8.0), false)


# --- Engine flame -------------------------------------------------------------------------------

## A soft flame hanging from the nozzle. `power` 0-1 is its size; returned
## materials are in the node's "mats" meta (see set_flame).
static func flame() -> Node3D:
	var root := Node3D.new()
	root.name = "Flame"
	var shape := PropKit.cached("rocket_flame", func(k: PropKit) -> void:
		k.lathe(_p([0, -1.0, 0.06, -0.92, 0.17, -0.68, 0.26, -0.4, 0.285, -0.2, 0.25, -0.05, 0.2, 0.0]), Vector3.ZERO, Color.WHITE), false)
	var mats: Array[ShaderMaterial] = []
	for layer in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = shape
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := shader_material(FLAME_SHADER)
		if layer == 1:
			m.set_shader_parameter("hot", Color("#FFFFFF"))
			m.set_shader_parameter("cool", Color("#FFE27A"))
			m.render_priority = 1
		mi.material_override = m
		mi.scale = Vector3(1.1, 2.3, 1.1) if layer == 0 else Vector3(0.62, 1.35, 0.62)
		mats.append(m)
		root.add_child(mi)
	root.set_meta("mats", mats)
	set_flame(root, 0.0)
	return root


static func set_flame(root: Node3D, power: float) -> void:
	root.visible = power > 0.01
	for m: ShaderMaterial in root.get_meta("mats"):
		m.set_shader_parameter("power", power)


## Cartoon smoke: round puffs, `size` metres across, that swell and shrink
## away. `hot` puffs start out the colour of the flame. Set `emitting` to
## start it.
static func smoke(amount: int, size: float, life: float, hot: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.mesh = PropKit.puff(size)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.local_coords = false
	p.randomness = 0.3
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.2
	p.scale_amount_curve = Juice.puff_curve()
	var tint := Gradient.new()
	if hot:
		tint.offsets = PackedFloat32Array([0.0, 0.12, 0.3, 0.6])
		tint.colors = PackedColorArray([Color("#FFD75E"), Color("#FF9A52"), Color("#FFE3D2"), Color("#F6F7FF")])
	else:
		tint.offsets = PackedFloat32Array([0.0, 1.0])
		tint.colors = PackedColorArray([Color("#FFFFFF"), Color("#EDF1FF")])
	p.color_ramp = tint
	return p
