class_name BootBackground
extends ColorRect
## Planet art for the boot screens (splash, consent, loading) and the engine
## splash image: deep space with drifting nebula clouds, twinkling stars and
## the odd shooting star, a turning Earth with clouds and a glowing
## atmosphere, a small icy Frostbite, and the Moon's horizon with the diner
## and its rocket on top. The sky is one canvas shader so it's smooth and
## cheap; the diner is drawn on top. Shows instantly while the 3D planet
## is still loading.

const SKY_SHADER := """
shader_type canvas_item;
uniform float aspect = 1.7778;          // height / width
uniform float time_offset = 0.0;
uniform vec4 top : source_color = vec4(0.059, 0.071, 0.149, 1.0);
uniform vec4 low : source_color = vec4(0.169, 0.122, 0.302, 1.0);

// Sine-free hashes (smooth and stable on every GPU and precision).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float hash3(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float noise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1,0,0)), u.x), mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), u.x), u.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), u.x), mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), u.x), u.y), u.z);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.15; }

// One layer of stars: cells hold at most one star; returns brightness.
float stars(vec2 p, float scale, float density, float t) {
	vec2 q = p * scale;
	vec2 cell = floor(q);
	float h = hash(cell);
	if (h > density) { return 0.0; }
	vec2 c = cell + 0.5 + (vec2(hash(cell + 1.7), hash(cell + 3.1)) - 0.5) * 0.7;
	vec2 d = q - c;
	float r = length(d);
	float tw = 0.6 + 0.4 * sin(t * (1.2 + h * 5.0) + h * 50.0);
	float core = smoothstep(0.16, 0.0, r);
	// The brightest few get a soft four-point sparkle.
	float spark = h < density * 0.15 ? smoothstep(0.5, 0.0, abs(d.x) * 8.0 + r) + smoothstep(0.5, 0.0, abs(d.y) * 8.0 + r) : 0.0;
	return (core + spark * 0.35) * tw;
}

// A shaded sphere: returns rgba (a = coverage), lit from the upper left.
vec4 sphere(vec2 p, vec2 c, float r, int kind, float t) {
	vec2 d = (p - c) / r;
	float dd = dot(d, d);
	float halo = 0.0;
	if (dd > 1.0) {
		halo = smoothstep(1.35, 1.0, sqrt(dd));
		vec3 glow = kind == 0 ? vec3(0.45, 0.75, 1.0) : vec3(1.0, 0.75, 0.9);
		return vec4(glow, halo * (kind == 0 ? 0.35 : 0.2));
	}
	vec3 n = vec3(d, sqrt(1.0 - dd));
	float spin = t * (kind == 0 ? 0.06 : 0.03);
	vec3 s = vec3(n.x * cos(spin) - n.z * sin(spin), n.y, n.x * sin(spin) + n.z * cos(spin));
	vec3 col;
	if (kind == 0) {
		float land = noise3(s * 2.6) * 0.65 + noise3(s * 6.0) * 0.35;
		col = mix(vec3(0.17, 0.42, 0.68), vec3(0.36, 0.63, 0.37), step(0.54, land));
		float cl = smoothstep(0.58, 0.78, noise3(s * 3.2 + vec3(t * 0.015, 0.0, 0.0)) * 0.7 + noise3(s * 7.0) * 0.3);
		col = mix(col, vec3(1.0), cl * 0.9);
	} else {
		float streak = sin(s.y * 12.0 + noise3(s * 3.0) * 5.0) * 0.5 + 0.5;
		col = mix(vec3(0.93, 0.97, 1.0), vec3(0.56, 0.79, 0.90), streak * 0.5);
	}
	vec3 light = normalize(vec3(-0.6, -0.5, 0.65));
	float diff = clamp(dot(n, light), 0.0, 1.0);
	col *= 0.25 + 0.85 * diff;
	float rim = pow(1.0 - n.z, 3.0);
	col += (kind == 0 ? vec3(0.4, 0.7, 1.0) : vec3(1.0, 0.7, 0.85)) * rim * 0.6;
	return vec4(col, smoothstep(1.0, 0.97, sqrt(dd)));
}

void fragment() {
	float t = TIME + time_offset;
	vec2 p = vec2(UV.x, UV.y * aspect);     // width units, y down
	// Sky gradient.
	vec3 col = mix(top.rgb, low.rgb, smoothstep(0.0, 1.0, UV.y));
	// Nebula clouds drifting very slowly.
	vec2 np = p * 1.6 + vec2(t * 0.006, -t * 0.003);
	float neb = fbm(np);
	float band = smoothstep(0.42, 0.85, neb) * smoothstep(0.9, 0.2, abs(p.y - 0.55 - p.x * 0.35));
	col += mix(vec3(0.45, 0.25, 0.65), vec3(0.18, 0.55, 0.75), fbm(np * 0.7 + 4.0)) * band * 0.45;
	// Stars, slowly drifting for depth.
	col += vec3(stars(p + vec2(0.0, t * 0.002), 55.0, 0.10, t)) * 0.7;
	col += vec3(0.9, 0.95, 1.0) * stars(p + vec2(0.0, t * 0.004), 26.0, 0.08, t) * 1.0;
	col += vec3(1.0, 0.92, 0.78) * stars(p + vec2(0.0, t * 0.007), 11.0, 0.06, t) * 1.3;
	// A shooting star every few seconds.
	float period = 5.5;
	float k = floor(t / period);
	float ph = fract(t / period);
	if (ph < 0.18) {
		vec2 a = vec2(0.1 + hash(vec2(k, 1.0)) * 0.6, 0.08 + hash(vec2(k, 2.0)) * 0.5);
		vec2 dir = normalize(vec2(1.0, 0.45));
		float s = ph / 0.18;
		vec2 head = a + dir * s * 0.55;
		vec2 rel = p - head;
		float along = dot(rel, -dir);
		float across = abs(dot(rel, vec2(-dir.y, dir.x)));
		float tail = step(0.0, along) * smoothstep(0.22, 0.0, along) * smoothstep(0.004, 0.0, across);
		col += vec3(1.0, 0.95, 0.85) * tail * sin(s * 3.14159) * 1.4;
	}
	// Frostbite, small on the left; Earth, big on the right.
	vec4 ice = sphere(p, vec2(0.14, 0.22), 0.045, 1, t);
	col = mix(col, ice.rgb, ice.a);
	vec4 earth = sphere(p, vec2(0.81, 0.18), 0.1, 0, t);
	col = mix(col, earth.rgb, earth.a);
	// The Moon's horizon: a big lit sphere with darker "seas", bowl craters
	// (shadowed on the lit side, a bright rim on the far side), fine dust
	// texture, a soft shading falloff and a pale glowing rim.
	vec2 mc = vec2(0.5, 1.18 * aspect);
	float mr = 0.95;
	float md = length(p - mc);
	if (md < mr) {
		vec2 mp = (p - mc) / mr;
		vec3 n = vec3(mp, sqrt(max(1.0 - dot(mp, mp), 0.0)));
		vec3 L = normalize(vec3(-0.55, -0.75, 0.45));
		// Base dust colour with darker maria patches.
		float mare = smoothstep(0.5, 0.68, fbm(mp * 3.2 + 7.0));
		vec3 base = mix(vec3(0.68, 0.71, 0.78), vec3(0.45, 0.48, 0.58), mare * 0.75);
		base *= 0.9 + fbm(p * 22.0) * 0.14 + fbm(p * 60.0) * 0.05;
		float light = 0.0;
		// Craters: list of (centre, radius) on the horizon cap.
		vec3 cr[9] = vec3[](
			vec3(-0.36, -0.84, 0.065), vec3(0.32, -0.87, 0.05), vec3(0.06, -0.71, 0.10),
			vec3(-0.17, -0.95, 0.032), vec3(0.56, -0.73, 0.055), vec3(-0.58, -0.70, 0.07),
			vec3(0.18, -0.93, 0.025), vec3(-0.06, -0.86, 0.022), vec3(0.42, -0.78, 0.03));
		vec2 ldir = normalize(vec2(-0.6, -0.8));
		for (int i = 0; i < 9; i++) {
			vec2 q = (mp - cr[i].xy) / cr[i].z;
			q.y *= 1.7;  // seen at a slant near the horizon
			float r = length(q);
			if (r < 1.25) {
				float inside = smoothstep(1.0, 0.9, r);
				// Bowl: the side towards the light is in shadow, the far side lit.
				float facing = dot(normalize(q + 1e-4), ldir);
				base = mix(base, base * (0.78 + 0.22 * facing), inside);
				// Raised rim: bright on the far side, a thin dark line on the near side.
				float rim = smoothstep(0.85, 1.0, r) * smoothstep(1.22, 1.02, r);
				base += vec3(0.14, 0.14, 0.16) * rim * max(-facing, 0.0);
				base *= 1.0 - 0.18 * rim * max(facing, 0.0);
			}
		}
		// Sphere lighting: soft wrap so the dark side is still readable.
		float diff = clamp((dot(n, L) + 0.35) / 1.35, 0.0, 1.0);
		vec3 moon = base * (0.42 + 0.7 * diff);
		// Cool rim light along the horizon and a warm lit edge on the upper left.
		float edge = smoothstep(mr - 0.03, mr, md);
		moon += vec3(0.35, 0.4, 0.6) * edge * 0.55;
		moon += vec3(0.25, 0.22, 0.18) * smoothstep(0.0, -1.0, mp.x * 0.7 + mp.y) * 0.25;
		col = mix(col, moon, smoothstep(mr, mr - 0.0025, md));
	} else {
		// Atmosphere-like glow just above the horizon.
		float g = smoothstep(mr + 0.12, mr, md);
		col += vec3(0.4, 0.42, 0.75) * g * g * 0.35;
	}
	COLOR = vec4(col, 1.0);
}
"""

var _t: float = 0.0
var _mat: ShaderMaterial
var _diner: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color("#0F1226")
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_mat.shader = sh
	material = _mat
	_diner = Control.new()
	_diner.name = "Diner"
	_diner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_diner.draw.connect(_draw_diner)
	add_child(_diner)
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	if _mat and size.x > 0.0:
		_mat.set_shader_parameter("aspect", size.y / size.x)
	# _diner is anchored to fill this control, so it follows on its own.


func _process(delta: float) -> void:
	_t += delta
	_diner.queue_redraw()


## The diner on the Moon: a red-and-cream building with lit windows and a
## glowing EATS sign under a glass dome, and the rocket on its pad.
func _draw_diner() -> void:
	var s := size
	var w := s.x
	var moon_c := Vector2(w * 0.5, s.y * 1.18)
	var moon_r := w * 0.95
	var base := Vector2(w * 0.5, moon_c.y - moon_r + w * 0.012)
	# Rocket standing straight on a level launch base to the left; the base's
	# legs reach down to the curved surface.
	var rp := _draw_launch_base(moon_c, moon_r, w)
	_draw_boot_rocket(rp, w)
	# Diner building.
	var bw := w * 0.24
	var bh := w * 0.085
	var top_left := base + Vector2(-bw * 0.5, -bh)
	_diner.draw_rect(Rect2(top_left, Vector2(bw, bh)), Palette.DINER_RED)
	_diner.draw_rect(Rect2(top_left + Vector2(0, bh * 0.28), Vector2(bw, bh * 0.16)), Palette.CREAM)
	# Lit windows, flickering gently.
	for i in 4:
		var flick := 0.85 + 0.15 * sin(_t * 3.0 + i * 1.7)
		var wx := top_left.x + bw * (0.12 + i * 0.21)
		_diner.draw_rect(Rect2(Vector2(wx, top_left.y + bh * 0.52), Vector2(bw * 0.13, bh * 0.3)), Color(1.0, 0.85, 0.45, flick))
	# Glowing sign on the roof.
	var glow := 0.65 + 0.35 * sin(_t * 2.5)
	var sign_rect := Rect2(base + Vector2(-w * 0.055, -bh - w * 0.04), Vector2(w * 0.11, w * 0.034))
	_diner.draw_rect(sign_rect.grow(w * 0.006), Color(Palette.COIN_GOLD, 0.25 * glow))
	_diner.draw_rect(sign_rect, Color(Palette.COIN_GOLD, 0.75 + 0.25 * glow))
	var f := ThemeDB.fallback_font
	var fs := int(w * 0.026)
	_diner.draw_string(f, Vector2(sign_rect.position.x, sign_rect.position.y + sign_rect.size.y * 0.78), "EATS",
		HORIZONTAL_ALIGNMENT_CENTER, sign_rect.size.x, fs, Palette.DARK)
	# Glass dome with a highlight arc.
	var dome_r := w * 0.17
	var dome := PackedVector2Array()
	for i in 33:
		var a := PI + PI * i / 32.0
		dome.append(base + Vector2(cos(a), sin(a)) * dome_r)
	_diner.draw_colored_polygon(dome, Color(Palette.DOME_BLUE, 0.22))
	_diner.draw_arc(base, dome_r, PI, TAU, 48, Color(Palette.DOME_BLUE, 0.7), w * 0.004)
	_diner.draw_arc(base, dome_r * 0.86, PI * 1.12, PI * 1.38, 16, Color(1, 1, 1, 0.45), w * 0.006)


## Height of the Moon's surface at screen x.
static func _surface_y(moon_c: Vector2, moon_r: float, x: float) -> float:
	var dx := x - moon_c.x
	return moon_c.y - sqrt(maxf(moon_r * moon_r - dx * dx, 0.0))


## A level launch base built out from the Moon's curved horizon: a steel
## deck with hazard stripes and chasing lights, braced truss legs that reach
## down to footings on the slope, and a service tower with an arm to the
## rocket. Returns the point on the deck where the rocket stands.
func _draw_launch_base(moon_c: Vector2, moon_r: float, w: float) -> Vector2:
	var left := moon_c.x - w * 0.43
	var right := moon_c.x - w * 0.20
	var deck_h := w * 0.016
	# The deck sits just above the highest ground it spans (the side nearest
	# the top of the Moon), so it's level and every leg reaches the ground.
	var top := _surface_y(moon_c, moon_r, right) - w * 0.012
	var under := top + deck_h
	var steel := Color("#2C3046")
	var steel_lit := Color("#454B66")
	# Legs and bracing.
	var legs := 6
	var xs: Array[float] = []
	for i in legs:
		xs.append(lerpf(left + w * 0.012, right - w * 0.012, float(i) / float(legs - 1)))
	for i in legs - 1:
		var a := xs[i]
		var b := xs[i + 1]
		var ga := _surface_y(moon_c, moon_r, a)
		var gb := _surface_y(moon_c, moon_r, b)
		if minf(ga, gb) - under > w * 0.012:
			_diner.draw_line(Vector2(a, under), Vector2(b, gb - w * 0.004), steel, w * 0.003)
			_diner.draw_line(Vector2(b, under), Vector2(a, ga - w * 0.004), steel, w * 0.003)
			var mid := lerpf(under, minf(ga, gb), 0.5)
			_diner.draw_line(Vector2(a, mid), Vector2(b, mid), steel_lit, w * 0.0025)
	for x in xs:
		var ground := _surface_y(moon_c, moon_r, x)
		_diner.draw_rect(Rect2(x - w * 0.0035, under - 1.0, w * 0.007, ground - under + w * 0.004), steel)
		_diner.draw_rect(Rect2(x - w * 0.0035, under - 1.0, w * 0.0025, ground - under + w * 0.004), steel_lit)
		# Footing pressed into the regolith.
		_diner.draw_rect(Rect2(x - w * 0.011, ground - w * 0.002, w * 0.022, w * 0.007), Color("#5C6378"))
	# Deck: steel slab, lit top edge, hazard stripes on the front face.
	_diner.draw_rect(Rect2(left, top, right - left, deck_h), Color("#3A3F55"))
	var stripe_y := top + w * 0.006
	var stripe_h := deck_h - w * 0.009
	var sx := left + w * 0.004
	var k := 0
	while sx < right - w * 0.012:
		if k % 2 == 0:
			_diner.draw_colored_polygon(PackedVector2Array([
				Vector2(sx, stripe_y + stripe_h), Vector2(sx + w * 0.008, stripe_y + stripe_h),
				Vector2(sx + w * 0.012, stripe_y), Vector2(sx + w * 0.004, stripe_y)]), Palette.COIN_GOLD.darkened(0.1))
		sx += w * 0.008
		k += 1
	_diner.draw_rect(Rect2(left, top, right - left, w * 0.004), Color("#6A7190"))
	# Service tower on the far side, with a blinking beacon and an arm that
	# reaches the hull.
	var rocket_x := right - w * 0.09
	var tl := left + w * 0.02
	var tw := w * 0.026
	var tower_top := top - w * 0.17 * 0.8
	_diner.draw_rect(Rect2(tl, tower_top, w * 0.005, top - tower_top), steel_lit)
	_diner.draw_rect(Rect2(tl + tw - w * 0.005, tower_top, w * 0.005, top - tower_top), steel)
	var y := top
	var flip := false
	while y > tower_top + w * 0.012:
		var y2 := y - w * 0.02
		_diner.draw_line(Vector2(tl + (tw if flip else 0.0), y), Vector2(tl + (0.0 if flip else tw), maxf(y2, tower_top)), steel_lit, w * 0.0025)
		y = y2
		flip = not flip
	_diner.draw_rect(Rect2(tl - w * 0.004, tower_top - w * 0.006, tw + w * 0.008, w * 0.007), Color("#3A3F55"))
	var beacon := 1.0 if fmod(_t + 0.8, 1.6) < 0.18 else 0.2
	var bp := Vector2(tl + tw * 0.5, tower_top - w * 0.011)
	_diner.draw_circle(bp, w * 0.009 * (1.0 + beacon), Color(1.0, 0.35, 0.35, 0.22 * beacon))
	_diner.draw_circle(bp, w * 0.0045, Color(1.0, 0.45, 0.4, 0.45 + 0.55 * beacon))
	var arm_y := top - w * 0.17 * 0.5
	var arm_end := rocket_x - w * 0.042 * 0.98
	_diner.draw_rect(Rect2(tl + tw, arm_y - w * 0.004, arm_end - tl - tw, w * 0.008), Color("#3A3F55"))
	_diner.draw_rect(Rect2(tl + tw, arm_y - w * 0.004, arm_end - tl - tw, w * 0.0025), steel_lit)
	_diner.draw_rect(Rect2(arm_end - w * 0.004, arm_y - w * 0.009, w * 0.005, w * 0.018), Palette.COIN_GOLD.darkened(0.1))
	# Deck lights chasing toward the rocket.
	var n := 7
	for i in n:
		var lx := lerpf(left + w * 0.012, right - w * 0.012, float(i) / float(n - 1))
		var on := pow(1.0 - fposmod(_t * 0.9 - float(i) / float(n), 1.0), 6.0)
		_diner.draw_circle(Vector2(lx, top + w * 0.002), w * 0.006 * (0.6 + on), Color(1.0, 0.85, 0.4, 0.2 * on))
		_diner.draw_circle(Vector2(lx, top + w * 0.002), w * 0.0022, Color(1.0, 0.9, 0.55, 0.35 + 0.65 * on))
	return Vector2(rocket_x, top)


## Body profile of the boot-screen rocket: (height 0..1, radius 0..1).
const ROCKET_PROFILE := [
	Vector2(0.0, 0.82), Vector2(0.08, 0.96), Vector2(0.3, 1.0), Vector2(0.52, 0.97),
	Vector2(0.66, 0.86), Vector2(0.78, 0.68), Vector2(0.88, 0.45), Vector2(0.95, 0.22), Vector2(1.0, 0.0)]


## The rocket on its pad: a rounded hull with shading, a red nose, swept fins,
## a porthole with a glint, stripes, a blinking tip light and a soft idle
## exhaust glow.
func _draw_boot_rocket(rp: Vector2, w: float) -> void:
	var rh := w * 0.17
	var rw := w * 0.042
	# Standing on the deck: the fin tips (rh * 0.03 below rb) touch rp.
	var rb := rp + Vector2(0, -rh * 0.03)
	# Idle engine glow spread flat across the deck under the bell.
	var g := 0.6 + 0.4 * sin(_t * 9.0) * sin(_t * 5.3)
	_diner.draw_set_transform(rp, 0.0, Vector2(1.0, 0.3))
	_diner.draw_circle(Vector2.ZERO, rw * (1.5 + 0.2 * g), Color(1.0, 0.55, 0.2, 0.16))
	_diner.draw_circle(Vector2.ZERO, rw * (0.8 + 0.12 * g), Color(1.0, 0.75, 0.35, 0.3))
	_diner.draw_set_transform(Vector2.ZERO)
	_diner.draw_colored_polygon(PackedVector2Array([rb + Vector2(-rw * 0.3, rw * 0.04), rb + Vector2(rw * 0.3, rw * 0.04),
		rb + Vector2(0, rw * (0.08 + 0.04 * g))]), Color(1.0, 0.8, 0.45, 0.7))
	# Engine bell.
	_diner.draw_colored_polygon(PackedVector2Array([rb + Vector2(-rw * 0.45, rw * 0.05), rb + Vector2(rw * 0.45, rw * 0.05),
		rb + Vector2(rw * 0.3, -rw * 0.3), rb + Vector2(-rw * 0.3, -rw * 0.3)]), Color("#4A4F66"))
	# Swept fins behind the hull (back fin as a sliver, side fins).
	for side in [-1.0, 1.0]:
		var fin := PackedVector2Array([rb + Vector2(side * rw * 0.8, -rh * 0.38), rb + Vector2(side * rw * 1.85, -rh * 0.02),
			rb + Vector2(side * rw * 1.75, rh * 0.03), rb + Vector2(side * rw * 0.7, -rh * 0.06)])
		_diner.draw_colored_polygon(fin, Palette.DINER_RED.darkened(0.15 if side > 0 else 0.0))
	# Hull with shading.
	var hull := PackedVector2Array()
	var shade := PackedVector2Array()
	for p: Vector2 in ROCKET_PROFILE:
		hull.append(rb + Vector2(-p.y * rw, -p.x * rh))
	for i in range(ROCKET_PROFILE.size() - 1, -1, -1):
		var p: Vector2 = ROCKET_PROFILE[i]
		hull.append(rb + Vector2(p.y * rw, -p.x * rh))
	for p: Vector2 in ROCKET_PROFILE:
		shade.append(rb + Vector2(p.y * rw * 0.35, -p.x * rh))
	for i in range(ROCKET_PROFILE.size() - 1, -1, -1):
		var p: Vector2 = ROCKET_PROFILE[i]
		shade.append(rb + Vector2(p.y * rw, -p.x * rh))
	_diner.draw_colored_polygon(hull, Palette.CREAM)
	_diner.draw_colored_polygon(shade, Palette.CREAM.darkened(0.14))
	# Red nose (the hull above 66%).
	var nose := PackedVector2Array()
	for p: Vector2 in ROCKET_PROFILE:
		if p.x >= 0.66:
			nose.append(rb + Vector2(-p.y * rw, -p.x * rh))
	for i in range(ROCKET_PROFILE.size() - 1, -1, -1):
		var p: Vector2 = ROCKET_PROFILE[i]
		if p.x >= 0.66:
			nose.append(rb + Vector2(p.y * rw, -p.x * rh))
	_diner.draw_colored_polygon(nose, Palette.DINER_RED)
	# Stripes.
	_diner.draw_rect(Rect2(rb + Vector2(-rw * 0.97, -rh * 0.2), Vector2(rw * 1.94, rh * 0.045)), Palette.DINER_RED)
	# Highlight down the lit side.
	_diner.draw_rect(Rect2(rb + Vector2(-rw * 0.62, -rh * 0.62), Vector2(rw * 0.16, rh * 0.5)), Color(1, 1, 1, 0.45))
	# Porthole: chrome rim, glass, glint.
	var ph := rb + Vector2(0, -rh * 0.47)
	_diner.draw_circle(ph, rw * 0.5, Color("#B8C2D6"))
	_diner.draw_circle(ph, rw * 0.38, Color("#2E6F95"))
	_diner.draw_circle(ph + Vector2(rw * 0.06, rw * 0.06), rw * 0.26, Color("#457B9D"))
	_diner.draw_circle(ph + Vector2(-rw * 0.13, -rw * 0.13), rw * 0.11, Color(1, 1, 1, 0.8))
	# Front fin over the hull.
	_diner.draw_colored_polygon(PackedVector2Array([rb + Vector2(-rw * 0.1, -rh * 0.3), rb + Vector2(rw * 0.1, -rh * 0.3),
		rb + Vector2(rw * 0.12, rh * 0.03), rb + Vector2(-rw * 0.12, rh * 0.03)]), Palette.DINER_RED.lightened(0.08))
	# Blinking tip light.
	var blink := 1.0 if fmod(_t, 1.6) < 0.18 else 0.25
	var tip := rb + Vector2(0, -rh * 1.0 - w * 0.006)
	_diner.draw_circle(tip, w * 0.008 * (1.0 + blink), Color(1.0, 0.35, 0.35, 0.25 * blink))
	_diner.draw_circle(tip, w * 0.0045, Color(1.0, 0.45, 0.4, 0.5 + 0.5 * blink))
