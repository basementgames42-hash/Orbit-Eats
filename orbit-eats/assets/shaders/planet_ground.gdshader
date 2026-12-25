shader_type spatial;
render_mode cull_back;

// The planet's surface around the diner (the big "Outside" disc). Drawn in
// world space so it lines up across the whole disc:
//  - two-tone soft patches and a fine grain, so it never reads as a flat
//    plastic plate;
//  - a style per planet: 0 craters (Moon/rocky), 1 snow drifts and
//    sparkles (ice), 2 glowing cracks (lava), 3 sand ripples (desert),
//    4 soft mottling (everything else);
//  - a gentle shade towards the rim (the side wall keeps the ground
//    colour, so the horizon never shows a dark block).

uniform vec4 base_color : source_color = vec4(0.36, 0.38, 0.43, 1.0);
uniform vec4 accent_color : source_color = vec4(0.48, 0.5, 0.56, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform int style = 0;
uniform float disc_radius = 22.0;
uniform vec2 disc_centre = vec2(0.0, 3.0);

// Sin-free hashes (the sin() kind lost precision on some GPUs and showed
// as blocky square patches).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Nearest cell feature: x = distance to the cell's point, y = cell radius
// (0 when that cell has no crater), z = facing towards the light.
vec3 craters(vec2 p, float scale) {
	vec2 g = floor(p / scale);
	vec2 f = p / scale - g;
	vec3 best = vec3(9.0, 0.0, 0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(g + o);
			float r = h.x > 0.45 ? mix(0.16, 0.42, h.y) : 0.0;
			vec2 d = o + h * 0.7 + 0.15 - f;
			float dist = length(d);
			if (r > 0.0 && dist / r < best.x / max(best.y, 0.001)) {
				best = vec3(dist, r, dot(normalize(-d + 1e-4), normalize(vec2(-0.6, -0.8))));
			}
		}
	}
	return best;
}

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = world_pos.xz;
	float patches = smoothstep(0.35, 0.75, fbm(p * 0.07 + 3.1));
	vec3 col = mix(base_color.rgb, accent_color.rgb, patches * 0.7);
	col *= 0.92 + fbm(p * 0.9) * 0.12;          // fine grain
	// Scattered pebbles: small soft dots, faded out where they'd shimmer.
	vec2 peb = p * 1.7;
	vec2 cell = hash2(floor(peb));
	float dot_r = length(fract(peb) - 0.25 - cell * 0.5) / (0.05 + cell.x * 0.07);
	col *= 1.0 - 0.09 * step(0.72, cell.y) * (1.0 - smoothstep(0.6, 1.0, dot_r));
	vec3 emit = vec3(0.0);

	if (style == 0) {
		// Bowl craters at two sizes: shadow on the lit side, bright far rim.
		for (int k = 0; k < 2; k++) {
			float sc = k == 0 ? 6.0 : 2.6;
			vec3 c = craters(p + float(k) * 17.0, sc);
			if (c.y > 0.0) {
				float r = c.x / c.y;
				float bowl = smoothstep(1.0, 0.75, r);
				float rim = smoothstep(0.8, 1.0, r) * smoothstep(1.3, 1.02, r);
				col *= mix(1.0, 0.8 + 0.12 * c.z, bowl);
				col += vec3(0.08) * rim * max(-c.z, 0.0);
				col *= 1.0 - 0.12 * rim * max(c.z, 0.0);
			}
		}
	} else if (style == 1) {
		// Wind-swept snow drifts and tiny sparkles.
		float drift = sin(p.x * 0.55 + fbm(p * 0.25) * 6.0) * 0.5 + 0.5;
		col = mix(col, col * 1.08, smoothstep(0.55, 0.95, drift));
		col = mix(col, col * 0.9, smoothstep(0.45, 0.05, drift) * 0.6);
		vec2 sq = p * 2.6;
		vec2 sh = hash2(floor(sq) + 31.0);
		float sp = step(0.8, sh.x) * (1.0 - smoothstep(0.02, 0.07, length(fract(sq) - 0.2 - sh * 0.6)));
		emit += vec3(0.9, 0.95, 1.0) * sp * 0.5;
	} else if (style == 2) {
		// Dark basalt with thin glowing cracks.
		// (metres to the middle of the stream, so they're all equally wide)
		float f = fbm(p * 0.16 + 4.0) - 0.5;
		vec2 px = dFdx(p);
		vec2 py = dFdy(p);
		float fx = dFdx(f);
		float fy = dFdy(f);
		vec2 slope = vec2(fx * py.y - fy * px.y, fy * px.x - fx * py.x) / max(abs(px.x * py.y - px.y * py.x), 0.0000001);
		float away = abs(f) / max(length(slope), 0.03);
		float here = smoothstep(0.38, 0.6, fbm(p * 0.05 + 1.0));
		col = mix(col, col * 0.72, smoothstep(0.7, 0.1, away) * here);
		emit += glow_color.rgb * smoothstep(0.16, 0.07, away) * here * 1.0;
		emit += vec3(0.5, 0.35, 0.1) * smoothstep(0.07, 0.02, away) * here;
	} else if (style == 3) {
		// Sand ripples.
		float rip = sin(p.y * 2.2 + p.x * 0.6 + fbm(p * 0.4) * 4.0) * 0.5 + 0.5;
		col *= 0.93 + rip * 0.1;
	} else {
		col = mix(col, col * 0.9, smoothstep(0.4, 0.7, fbm(p * 0.22 + 9.0)) * 0.6);
	}

	// Fade darker towards the rim and down the side walls.
	// Only a gentle shade near the rim; the side wall keeps the ground colour
	// so the horizon never shows a dark block against space.
	float d = length(p - disc_centre) / disc_radius;
	col *= mix(1.0, 0.85, smoothstep(0.8, 1.0, d));

	ALBEDO = col;
	ROUGHNESS = 0.95;
	EMISSION = emit;
}
