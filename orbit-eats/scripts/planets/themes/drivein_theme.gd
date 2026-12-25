extends PlanetTheme
## Starlight Drive-In (weekend event diner): a retro open-air movie lot at
## night. A big screen shows "Attack of the 50 ft Pancake" behind the north
## fence, a snack bar runs along the east side, the ticket booth (the
## counter) stands out west by the gate, and tables sit beside parked
## convertibles with speaker posts. White picket fence with string lights,
## and the projection booth (the Prize Booth) throwing its beam at the screen.

const CARS := [Vector3(-4.8, 0, -5.0), Vector3(0.6, 0, -5.0), Vector3(-4.8, 0, -0.8), Vector3(0.6, 0, -0.8)]
const CAR_COLORS: Array[Color] = [Color("#FF6F9F"), Color("#2FC2B4"), Color("#FFC63D"), Color("#6DB8EC")]
const PINK := Color("#FF6F9F")
const TEAL := Color("#3DDCCB")
const NAVY := Color("#2B2A5E")
const SCREEN_POS := Vector3(0, 3.95, -12.9)
const SCREEN_SIZE := Vector2(10.4, 4.5)
## The snack bar takes the place of the fence between these two z's.
const BAR_FROM := -7.0
const BAR_TO := 3.8

var _beam: ShaderMaterial

## A cartoon monster film: a giant stack of pancakes, arms in the air,
## stomping about behind a town under the searchlights.
const SCREEN_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform float aspect = 2.3;
float fill(float d) { return smoothstep(0.006, -0.006, d); }
float pill(vec2 p, vec2 a, vec2 b, float r) { vec2 pa = p - a; vec2 ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r; }
float slab(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
float hash(float n) { return fract(sin(n * 12.9898) * 437.585); }
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, 0.5 - UV.y);
	float t = mod(TIME, 628.3185);
	vec3 col = mix(vec3(0.98, 0.45, 0.52), vec3(0.26, 0.15, 0.52), smoothstep(-0.35, 0.45, p.y));
	// The moon and two searchlights.
	col = mix(col, vec3(1.0, 0.93, 0.72), fill(length(p - vec2(0.78, 0.24)) - 0.13));
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? -1.0 : 1.0;
		float a = side * (0.35 + 0.22 * sin(t * 0.7 + side));
		vec2 q = p - vec2(side * -0.85, -0.5);
		vec2 way = vec2(sin(a), cos(a));
		float along = dot(q, way);
		float off = abs(dot(q, vec2(way.y, -way.x)));
		col += vec3(0.30, 0.28, 0.16) * smoothstep(0.03 + along * 0.13, along * 0.09, off) * step(0.0, along);
	}
	// Houses far off, then the monster, then the houses in front.
	float x = p.x * 5.0 + 0.4;
	float h = 0.10 + 0.14 * hash(floor(x) + 3.0);
	col = mix(col, vec3(0.36, 0.20, 0.52), step(p.y, -0.5 + h + 0.08));
	float walk = sin(t * 0.5) * 0.42;
	float stomp = abs(sin(t * 2.4)) * 0.03;
	vec2 m = p - vec2(walk, -0.20 + stomp);
	m.x += m.y * 0.10 * sin(t * 2.4);
	float wave = sin(t * 4.8) * 0.05;
	float arms = min(pill(m, vec2(-0.30, 0.02), vec2(-0.47, 0.22 + wave), 0.032), pill(m, vec2(0.30, 0.02), vec2(0.47, 0.22 - wave), 0.032));
	col = mix(col, vec3(0.72, 0.42, 0.18), fill(arms - 0.012));
	col = mix(col, vec3(0.96, 0.72, 0.36), fill(arms));
	for (int i = 0; i < 4; i++) {
		vec2 q = m - vec2(sin(t * 2.4 + float(i)) * 0.012, -0.14 + float(i) * 0.105);
		float d = slab(q, vec2(0.36 - float(i) * 0.012, 0.062), 0.06);
		col = mix(col, vec3(0.70, 0.40, 0.17), fill(d - 0.012));
		col = mix(col, mix(vec3(0.90, 0.60, 0.28), vec3(1.0, 0.82, 0.48), smoothstep(-0.03, 0.03, q.y)), fill(d));
	}
	// Syrup running over the top, and a pat of butter.
	vec2 s = m - vec2(0.0, 0.225);
	float drip = slab(s, vec2(0.30, 0.035), 0.034);
	drip = min(drip, pill(s, vec2(-0.2, 0.0), vec2(-0.2, -0.13), 0.03));
	drip = min(drip, pill(s, vec2(0.23, 0.0), vec2(0.23, -0.19), 0.03));
	drip = min(drip, pill(s, vec2(0.05, 0.0), vec2(0.05, -0.06), 0.028));
	col = mix(col, vec3(0.62, 0.27, 0.10), fill(drip));
	col = mix(col, vec3(1.0, 0.90, 0.45), fill(slab(m - vec2(0.0, 0.275), vec2(0.085, 0.035), 0.018)));
	// Its face: wide eyes under cross brows and a toothy grin.
	for (int i = 0; i < 2; i++) {
		float side = i == 0 ? -1.0 : 1.0;
		vec2 e = m - vec2(side * 0.115, 0.075);
		col = mix(col, vec3(1.0), fill(length(e) - 0.062));
		col = mix(col, vec3(0.16, 0.09, 0.26), fill(length(e - vec2(sin(t * 0.9) * 0.025, -0.012)) - 0.028));
		col = mix(col, vec3(0.42, 0.20, 0.10), fill(pill(e, vec2(side * 0.07, 0.085), vec2(side * -0.045, 0.05), 0.013)));
	}
	vec2 g = m - vec2(0.0, -0.075);
	float mouth = max(length(g * vec2(1.0, 1.25)) - 0.13, g.y - 0.02);
	col = mix(col, vec3(0.42, 0.10, 0.16), fill(mouth));
	col = mix(col, vec3(1.0), fill(max(mouth, 0.0 - g.y - 0.012 - 0.02 * abs(fract(g.x * 12.0) - 0.5))));
	x = p.x * 7.0 + 0.2;
	h = 0.08 + 0.12 * hash(floor(x) + 21.0);
	float front = step(p.y, -0.5 + h) * step(0.03, fract(x));
	col = mix(col, vec3(0.17, 0.10, 0.33), front);
	vec2 w = vec2(fract(x) * 4.0, (p.y + 0.5) * 22.0);
	float lit = step(0.5, hash(floor(w.x) + floor(w.y) * 7.0 + floor(x) * 31.0)) * step(0.3, fract(w.x)) * step(0.35, fract(w.y)) * step(1.0, w.x) * step(w.x, 3.9) * step(p.y, -0.53 + h);
	col = mix(col, vec3(1.0, 0.82, 0.42), front * lit);
	// Old film: soft corners and a hint of flicker.
	col *= 1.0 - 0.35 * smoothstep(0.35, 1.25, length(p * vec2(0.85, 1.5)));
	ALBEDO = col * (0.97 + 0.03 * sin(t * 21.0));
}
"""

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float t = mod(TIME, 628.3185);
	float across = abs(UV.x * 2.0 - 1.0);
	float rays = 0.8 + 0.2 * sin(UV.x * 26.0 + sin(t * 0.6) * 2.0);
	ALBEDO = vec3(0.80, 0.76, 1.0);
	ALPHA = mix(0.5, 0.03, sqrt(UV.y)) * smoothstep(1.0, 0.1, across) * rays * (0.95 + 0.05 * sin(t * 21.0));
}
"""


func _floor_mode() -> int:
	return 4


func _floor_colors() -> Array[Color]:
	return [Color("#34365A"), Color("#434670"), Color("#F1FAEE"), Color.WHITE]


# --- Fence ---------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var half: float = wall_axis(size)[0] * 0.5
	var south := str(body.name).begins_with("South")
	var k := PropKit.new()
	if body.name == "East":   # the snack bar stands in the middle of this one
		_pickets(k, -half, BAR_FROM - 0.2, false)
		_pickets(k, BAR_TO + 0.2, half, false)
	else:
		_pickets(k, -half, half, south)
	k.commit(root, "Fence", false, true)


## White pickets from `from` to `to` along the wall, with string lights
## between taller posts (not on the south side, where they'd hang in the way).
func _pickets(k: PropKit, from: float, to: float, low: bool) -> void:
	var length := to - from
	var white := Color("#F4F6FF")
	k.rough = 0.7
	var n := maxi(1, roundi(length / 0.3))
	for i in n:
		k.plate(_pts([-0.09, 0.06, 0.09, 0.06, 0.09, 0.82, 0, 0.94, -0.09, 0.82]), 0.06, Vector3(from + (i + 0.5) * length / n, 0, 0.03), white, 0.018)
	for y: float in [0.28, 0.66]:
		k.box(Vector3(length, 0.09, 0.05), Vector3((from + to) * 0.5, y, -0.03), white.darkened(0.12), 0.015)
	var posts := maxi(1, roundi(length / 3.4))
	for i in posts + 1:
		var x := from + length * float(i) / posts
		k.box(Vector3(0.17, 1.04, 0.17), Vector3(x, 0.52, 0), white, 0.035)
		k.ball(0.1, Vector3(x, 1.08, 0), TEAL if i % 2 else PINK)
		if low:
			continue
		k.cyl(0.035, 0.03, 1.4, Vector3(x, 1.75, 0), Color("#6E76A8"))
		k.ball(0.06, Vector3(x, 2.46, 0), FairProps.GOLD)
		if i > 0:
			SceneProps.bulbs(k, Vector3(from + length * float(i - 1) / posts, 2.42, 0), Vector3(x, 2.42, 0), 0.28,
					[Color("#FFE7AE"), PINK.lightened(0.25), TEAL.lightened(0.25)], 0.5, 0.065, 0.95)


# --- Gate and sign ---------------------------------------------------------------

## Low, so the queue behind it shows.
func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "MarqueeArch"
	airlock.add_child(root)
	prop("Arch", func(k: PropKit) -> void:
		k.rough = 0.4
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(0.62, 0.22, 0.62), Vector3(s * 1.66, 0.11, 0), NAVY, 0.06)
			k.box(Vector3(0.4, 1.7, 0.4), Vector3(s * 1.66, 0.95, 0), Color("#F2545B"), 0.09)
			for y: float in [0.62, 0.74, 0.86]:
				k.box(Vector3(0.43, 0.05, 0.43), Vector3(s * 1.66, y, 0), FairProps.CREAM, 0.018)
			k.lathe(_pts([0, 0, 0.16, 0, 0.1, 0.1, 0, 0.1]), Vector3(s * 1.66, 2.16, 0), FairProps.GOLD)
			k.plate(PropKit.star(5, 0.24, 0.115), 0.09, Vector3(s * 1.66, 2.42, 0), FairProps.GOLD, 0.03, 0.45)
		k.plate(PropKit.rounded(Vector2(4.1, 0.66), 0.3), 0.34, Vector3(0, 1.86, 0), TEAL.darkened(0.12), 0.07)
		k.plate(PropKit.rounded(Vector2(3.1, 0.46), 0.2), 0.08, Vector3(0, 1.86, 0.17), NAVY, 0.025), Vector3.ZERO, root, false, true)
	label(root, "DRIVE-IN", Vector3(0, 1.86, 0.23), Color("#FFF3D0"), Color("#C4305E"), 84, 0.0048)
	ChaseLights.add(root, ChaseLights.line(Vector3(-1.75, 2.12, 0.19), Vector3(1.75, 2.12, 0.19), 16), 0.05)
	ChaseLights.add(root, ChaseLights.line(Vector3(-1.75, 1.6, 0.19), Vector3(1.75, 1.6, 0.19), 16), 0.05)
	return true


## The drive-in's name in the middle of the back fence, on a boomerang board.
func _build_sign() -> void:
	var root := Node3D.new()
	root.name = "GoogieSign"
	root.position = Vector3(0, -0.2, -8.15)
	add_child(root)
	prop("Board", func(k: PropKit) -> void:
		k.rough = 0.4
		for x: float in [-2.3, 2.3]:
			k.cyl(0.07, 0.07, 1.9, Vector3(x, 0.95, -0.12), Color("#6E76A8"))
		k.plate(_pts([-3.55, 1.32, -2.9, 1.24, 2.9, 1.24, 3.4, 1.34, 3.95, 2.3, 3.5, 2.28, -2.75, 2.28, -3.3, 2.2]), 0.18, Vector3.ZERO, Color("#F2545B"), 0.06)
		k.plate(_pts([-3.3, 1.42, -2.8, 1.36, 2.8, 1.36, 3.2, 1.44, 3.6, 2.16, -2.7, 2.16, -3.1, 2.1]), 0.08, Vector3(0, 0, 0.08), NAVY, 0.025)
		k.tube(PackedVector3Array([Vector3(-3.2, 1.46, 0.13), Vector3(-2.75, 1.41, 0.13), Vector3(2.75, 1.41, 0.13), Vector3(3.12, 1.48, 0.13), Vector3(3.48, 2.1, 0.13), Vector3(-2.65, 2.1, 0.13), Vector3(-3.0, 2.05, 0.13), Vector3(-3.2, 1.46, 0.13)]), 0.024, TEAL, 1.0, -1.0, true)
		# An atomic starburst on the corner.
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			var far := 0.62 if i % 2 == 0 else 0.42
			k.tube(PackedVector3Array([Vector3(-3.35, 2.4, 0.06), Vector3(-3.35 + cos(a) * far, 2.4 + sin(a) * far, 0.06)]), 0.035, FairProps.GOLD, 0.3, 0.015, true)
			k.ball(0.055, Vector3(-3.35 + cos(a) * far, 2.4 + sin(a) * far, 0.06), [PINK, TEAL][i % 2], Vector3.ONE, 0.8)
		k.ball(0.15, Vector3(-3.35, 2.4, 0.06), FairProps.GOLD, Vector3.ONE, 0.4), Vector3.ZERO, root, false, true)
	label(root, "STARLIGHT DRIVE-IN", Vector3(0.05, 1.76, 0.15), Color("#FFF3D0"), Color("#C4305E"), 104, 0.0052)


# --- Scenery ---------------------------------------------------------------------

func _architecture() -> void:
	_screen()
	_cars()
	_snack_bar()
	_projection_booth()
	_outside()


func _screen() -> void:
	var root := Node3D.new()
	root.name = "MovieScreen"
	root.position = Vector3(SCREEN_POS.x, 0, SCREEN_POS.z)
	add_child(root)
	var w := SCREEN_SIZE.x
	var h := SCREEN_SIZE.y
	prop("Frame", func(k: PropKit) -> void:
		k.rough = 0.5
		for x: float in [-4.2, -1.4, 1.4, 4.2]:
			k.box(Vector3(0.26, 3.0, 0.26), Vector3(x, 1.5, -0.45), Color("#6E76A8"), 0.05)
			k.tube(PackedVector3Array([Vector3(x, 0.1, -1.7), Vector3(x, 2.6, -0.5)]), 0.09, Color("#6E76A8"), 0.0, -1.0, true)
		k.plate(PropKit.rounded(Vector2(w + 0.9, h + 0.9), 0.5), 0.4, Vector3(0, SCREEN_POS.y, -0.24), NAVY, 0.1)
		k.push(Vector3(0, SCREEN_POS.y, -0.02), Vector3(PI * 0.5, 0, 0))
		k.tube(PropKit.loop(Vector2(w + 0.42, h + 0.42), 0.28), 0.07, FairProps.GOLD, 0.15)
		k.pop()
		# The letter board under it.
		k.plate(PropKit.rounded(Vector2(8.4, 0.74), 0.2), 0.22, Vector3(0, SCREEN_POS.y - h * 0.5 - 0.74, 0.05), Color("#F2545B"), 0.06)
		k.plate(PropKit.rounded(Vector2(8.1, 0.52), 0.1), 0.06, Vector3(0, SCREEN_POS.y - h * 0.5 - 0.74, 0.16), Color("#FFF8E2"), 0.02, 0.25), Vector3.ZERO, root, false, true)
	var scr := MeshInstance3D.new()
	scr.name = "Picture"
	var qm := QuadMesh.new()
	qm.size = SCREEN_SIZE
	scr.mesh = qm
	scr.material_override = _shader(SCREEN_SHADER)
	(scr.material_override as ShaderMaterial).set_shader_parameter("aspect", w / h)
	scr.position = Vector3(0, SCREEN_POS.y, 0.0)
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(scr)
	label(root, "NOW SHOWING: ATTACK OF THE 50 FT PANCAKE", Vector3(0, SCREEN_POS.y - h * 0.5 - 0.74, 0.2), Color("#2B2A5E"), Color("#FFF8E2"), 64, 0.0052)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFA9C8")
	glow.light_energy = 1.3
	glow.omni_range = 13.0
	glow.position = Vector3(0, 4.0, 4.0)
	root.add_child(glow)


static func _shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	return m


## Parked convertibles beside the tables, each with a speaker post.
func _cars() -> void:
	for i in CARS.size():
		var p: Vector3 = CARS[i]
		obstacle_box(Vector3(1.3, 1.0, 2.5), p)
		prop("Car%d" % i, FairProps.car.bind(Vector3.ZERO, CAR_COLORS[i]), p, null, true, true)
	prop("Speakers", func(k: PropKit) -> void:
		for p: Vector3 in CARS:
			FairProps.speaker_post(k, p + Vector3(-0.95, 0, -0.45)), Vector3.ZERO, null, true, true)


## The long low bar behind the east stalls, and its sign facing the lot.
func _snack_bar() -> void:
	var mid := (BAR_FROM + BAR_TO) * 0.5
	var length := BAR_TO - BAR_FROM
	prop("SnackBar", func(k: PropKit) -> void:
		k.rough = 0.4
		k.box(Vector3(0.62, 0.16, length + 0.1), Vector3(10.2, 0.08, mid), NAVY, 0.05)
		k.box(Vector3(0.5, 1.5, length), Vector3(10.2, 0.85, mid), FairProps.CREAM, 0.12)
		for band: Array in [[0.36, TEAL.darkened(0.1)], [0.5, PINK], [0.64, FairProps.GOLD]]:
			k.box(Vector3(0.53, 0.09, length + 0.03), Vector3(10.2, float(band[0]), mid), band[1], 0.025)
		k.box(Vector3(0.74, 0.16, length + 0.2), Vector3(10.16, 1.64, mid), Color("#F2545B"), 0.07)
		k.tube(PackedVector3Array([Vector3(9.8, 1.6, BAR_FROM), Vector3(9.8, 1.6, BAR_TO)]), 0.035, TEAL, 1.0, -1.0, true)
		for i in 6:   # round windows
			k.plate(PropKit.circle(0.24), 0.06, Vector3(9.95, 1.12, BAR_FROM + 0.9 + i * (length - 1.8) / 5.0), FairProps.CHROME, 0.02, 0.0, Vector3(0, -PI * 0.5, 0))
			k.plate(PropKit.circle(0.18), 0.05, Vector3(9.93, 1.12, BAR_FROM + 0.9 + i * (length - 1.8) / 5.0), Color("#FFD98A"), 0.015, 0.6, Vector3(0, -PI * 0.5, 0))
		FairProps.popcorn(k, Vector3(12.4, 0, -4.4), 2.0)
		FairProps.soda_cup(k, Vector3(12.5, 0, -1.2), 1.7, PINK), Vector3.ZERO, null, false, true)
	var sign_root := Node3D.new()
	sign_root.name = "SnackSign"
	sign_root.position = Vector3(8.0, 2.95, -7.9)
	add_child(sign_root)
	prop("Board", func(k: PropKit) -> void:
		k.rough = 0.4
		for x: float in [-1.0, 1.0]:
			k.cyl(0.06, 0.06, 2.8, Vector3(x, -1.55, -0.1), Color("#6E76A8"))
		k.plate(PropKit.rounded(Vector2(3.1, 0.86), 0.4), 0.16, Vector3.ZERO, FairProps.GOLD, 0.05)
		k.plate(PropKit.rounded(Vector2(2.9, 0.68), 0.32), 0.06, Vector3(0, 0, 0.075), Color("#D93A4B"), 0.02)
		k.push(Vector3(0, 0, 0.115), Vector3(PI * 0.5, 0, 0))
		k.tube(PropKit.loop(Vector2(2.76, 0.54), 0.25), 0.02, Color("#FFE7AE"), 1.0)
		k.pop(), Vector3.ZERO, sign_root, false, false)
	label(sign_root, "SNACKS", Vector3(0, 0, 0.13), Color("#FFF3D0"), Color("#7A1E2C"), 88, 0.0052)


## The projection booth: a little cinema hut with the projector on its roof.
func _projection_booth() -> void:
	var at := Vector3(4.2, 0, -6.9)
	PrizeBooth.build(self, at, Vector3(2.4, 2.2, 1.4), Vector3(0, 1.07, 0.36), Vector3(0, 2.66, 0.62),
			[Vector3(-1.1, 1.05, 0.72), Vector3(1.1, 1.05, 0.72)], NAVY, PINK, func(k: PropKit) -> void:
		k.rough = 0.5
		k.box(Vector3(2.4, 1.0, 1.36), Vector3(0, 0.5, 0), Color("#4A4A8C"), 0.08)
		for band: Array in [[0.3, TEAL.darkened(0.1)], [0.42, PINK], [0.54, FairProps.GOLD]]:
			k.box(Vector3(2.43, 0.08, 1.39), Vector3(0, float(band[0]), 0), band[1], 0.02)
		k.box(Vector3(2.56, 0.11, 1.52), Vector3(0, 1.02, 0), FairProps.CREAM, 0.04)
		k.box(Vector3(2.3, 1.3, 0.12), Vector3(0, 1.7, -0.6), Color("#5E5FA8"), 0.03)
		for x: float in [-1.12, 1.12]:
			k.box(Vector3(0.12, 1.3, 1.24), Vector3(x, 1.7, 0), Color("#4A4A8C"), 0.03)
		k.box(Vector3(2.66, 0.17, 1.4), Vector3(0, 2.42, -0.06), Color("#F2545B"), 0.07)
		k.box(Vector3(2.7, 0.05, 1.44), Vector3(0, 2.38, -0.06), FairProps.GOLD, 0.02)
		# The projector: two reels and a lens.
		k.box(Vector3(0.34, 0.4, 0.62), Vector3(0.62, 2.72, -0.28), Color("#8A94B8"), 0.08)
		k.lathe(_pts([0, 0, 0.09, 0, 0.14, 0.24, 0.1, 0.24, 0, 0.2]), Vector3(0.62, 2.74, -0.58), Color("#5E6890"), 0.0, Vector3(-PI * 0.5, 0, 0))
		for z: float in [-0.48, 0.0]:
			k.cyl(0.24, 0.24, 0.07, Vector3(0.62, 3.1, z), FairProps.CHROME, 0.0, Vector3(0, 0, PI * 0.5), 0.02)
			for i in 5:
				var a := TAU * i / 5.0
				k.ball(0.055, Vector3(0.62, 3.1 + sin(a) * 0.14, z + cos(a) * 0.14), NAVY, Vector3(0.75, 1, 1)))
	_throw_beam(at + Vector3(0.62, 2.76, -0.85))


## The projector's light: a soft fan from `from` to the middle of the screen.
func _throw_beam(from: Vector3) -> void:
	var to := SCREEN_POS + Vector3(0, 0.1, 0.1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 17:   # in short steps, so the picture on it isn't skewed
		var f := i / 16.0
		for s: float in [-1.0, 1.0]:
			st.set_uv(Vector2(s * 0.5 + 0.5, f))
			st.add_vertex(from.lerp(to, f) + Vector3(s * lerpf(0.07, SCREEN_SIZE.x * 0.4, f), 0, 0))
	var mi := MeshInstance3D.new()
	mi.name = "Beam"
	mi.mesh = st.commit()
	mi.material_override = _shader(BEAM_SHADER)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## More cars waiting outside, palms, cacti and rocks round the lot.
func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	prop("Outside", func(k: PropKit) -> void:
		var spots: Array[Vector3] = [Vector3(-13.6, 0, 11.6), Vector3(-9.2, 0, 12.0), Vector3(-4.4, 0, 11.7), Vector3(9.2, 0, 11.8), Vector3(13.4, 0, 11.5)]
		for i in spots.size():
			FairProps.car(k, spots[i], CAR_COLORS[(i + 1) % 4], rng.randf_range(-0.16, 0.16))
		for t: Array in [[Vector3(-12.8, 0, -7.0), 4.2], [Vector3(-9.0, 0, -11.6), 3.8], [Vector3(9.6, 0, -11.8), 4.0], [Vector3(13.6, 0, -8.6), 4.4], [Vector3(-13.8, 0, 2.4), 3.8], [Vector3(14.4, 0, 3.4), 4.0]]:
			var at: Vector3 = t[0]
			Flora.palm(k, at, float(t[1]), 0.5 * signf(at.x), rng.randf() * 3.0, Color("#3E9C6C"))
			k.rock(0.4, at + Vector3(0.7, 0.05, 0.5), Color("#6B5F9A"), Vector3(1.2, 0.7, 1), rng.randi() % 6, rng.randf() * 3.0)
		for at: Vector3 in [Vector3(-12.4, 0, -2.4), Vector3(-7.0, 0, -10.6), Vector3(12.6, 0, 6.6), Vector3(-12.6, 0, 7.2)]:
			Flora.cactus(k, at, 1.5, rng.randf() * 3.0), Vector3.ZERO, null, false, true)


func _fx() -> void:
	particles(18, 6.0, Vector3(10, 1.5, 8), Vector3(0, 1.6, 0), Color(1.0, 0.93, 0.6, 0.9), 0.07, Vector3(0.05, 0.08, 0.0), 180.0, 1.0)
