shader_type spatial;
// Floors for the hand-built planets 5-8 (PlanetTheme). One plane over the
// whole diner floor; `mode` picks the look:
//   0 beach sand (Coral Cove): soft ripples, shell specks, damp patches
//   1 sandstone flags under drifting sand (Dune Diner)
//   2 dark metal plates with pulsing circuit traces (Volt Vista)
//   3 moss and grass with clover and fallen petals (Fungi Grove)
//   4 night asphalt with glittery grain and painted parking bays (Starlight Drive-In)
//   5 wet cobblestones catching lantern light (Nebula Night Market)
//   6 factory diamond-plate steel with oil stains (Gearworks)
//   7 frosted candy checkerboard with sprinkles (Sugar Moon)
//   8 weathered swamp planks with moss in the cracks (Gloop Bayou)
//   9 faceted crystal tiles with rainbow glints (Prism Peak)
//  10 dark observatory deck with a glowing star chart (Nebula Night)
//  11 black-glass station floor with warped light rings (Event Horizon)
render_mode cull_back;

uniform int mode = 0;
uniform vec2 area = vec2(20.0, 16.0);
uniform vec4 col_a : source_color = vec4(0.92, 0.85, 0.70, 1.0);
uniform vec4 col_b : source_color = vec4(0.85, 0.76, 0.58, 1.0);
uniform vec4 col_c : source_color = vec4(0.70, 0.60, 0.45, 1.0);
uniform vec4 glow : source_color = vec4(0.4, 0.9, 1.0, 1.0);
uniform float glow_energy = 2.0;
uniform float power = 1.0;   // Volt Vista: 0 during a power cut (traces go dark)

varying vec2 wp;

float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void vertex() {
	wp = (UV - 0.5) * area;
}

void fragment() {
	vec3 col = col_a.rgb;
	float rough = 0.9;
	vec3 emit = vec3(0.0);
	if (mode == 0) {
		float n = fbm(wp * 0.35);
		col = mix(col_a.rgb, col_b.rgb, smoothstep(0.35, 0.7, n));
		// Wind ripples.
		float r = sin(wp.x * 2.2 + wp.y * 0.7 + fbm(wp * 0.6) * 5.0);
		col *= 1.0 - 0.06 * smoothstep(0.6, 1.0, r);
		// Damp patches.
		float damp = smoothstep(0.62, 0.7, fbm(wp * 0.18 + 7.0));
		col = mix(col, col_c.rgb, damp * 0.5);
		rough = mix(0.95, 0.45, damp);
		// Shell and pebble specks.
		vec2 c = floor(wp * 3.0);
		float s = step(0.985, hash(c)) * smoothstep(0.35, 0.1, length(fract(wp * 3.0) - 0.5));
		col = mix(col, vec3(1.0, 0.86, 0.82), s);
	} else if (mode == 1) {
		// Staggered flagstones, 1.6 m x 1.1 m.
		vec2 q = wp / vec2(1.6, 1.1);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		vec2 id = floor(q);
		float edge = min(min(f.x, 1.0 - f.x) * 1.6, min(f.y, 1.0 - f.y) * 1.1);
		float seam = smoothstep(0.03, 0.07, edge);
		vec3 stone = mix(col_a.rgb, col_b.rgb, hash(id)) * (0.92 + 0.12 * fbm(wp * 1.3));
		col = mix(col_c.rgb * 0.8, stone, seam);
		// Drifting sand piles in the corners of the stones and in swirls.
		float drift = smoothstep(0.5, 0.68, fbm(wp * 0.25 + vec2(TIME * 0.01, 0.0)) + (1.0 - seam) * 0.2);
		col = mix(col, col_c.rgb * 1.15, drift * 0.85);
		rough = 0.92;
	} else if (mode == 2) {
		// Metal plates.
		vec2 q = wp / 2.0;
		vec2 f = fract(q);
		vec2 id = floor(q);
		float seam = smoothstep(0.0, 0.03, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		col = mix(col_c.rgb, mix(col_a.rgb, col_b.rgb, hash(id) * 0.6), seam);
		// Rivets in the plate corners.
		vec2 rv = abs(f - 0.5);
		float rivet = smoothstep(0.035, 0.02, length(rv - vec2(0.43)));
		col += vec3(0.08) * rivet;
		// Circuit traces: each cell links to some of its neighbours, so the
		// lines join up, and every loose end gets a round solder pad.
		vec2 g = wp * 0.9;
		vec2 gi = floor(g);
		vec2 gf = fract(g) - 0.5;
		float to_r = step(0.6, hash(gi + 11.0));
		float to_l = step(0.6, hash(gi - vec2(1.0, 0.0) + 11.0));
		float to_u = step(0.66, hash(gi + 57.0));
		float to_d = step(0.66, hash(gi - vec2(0.0, 1.0) + 57.0));
		float lx = smoothstep(0.036, 0.018, abs(gf.y)) * (gf.x > 0.0 ? to_r : to_l);
		float ly = smoothstep(0.036, 0.018, abs(gf.x)) * (gf.y > 0.0 ? to_u : to_d);
		float trace = max(lx, ly);
		float links = to_r + to_l + to_u + to_d;
		float node = step(0.5, links) * step(links, 1.5) * smoothstep(0.1, 0.075, length(gf)) * 0.8;
		// A pulse runs along the traces, out from the centre.
		float pulse = 0.35 + 0.65 * smoothstep(0.7, 1.0, sin(length(wp) * 1.4 - TIME * 4.0));
		float lit = max(trace * pulse, node);
		col = mix(col, glow.rgb * 0.5, lit * 0.6);
		emit = glow.rgb * lit * glow_energy * 0.55 * power;
		rough = mix(0.45, 0.3, seam);
		METALLIC = 0.55;
	} else if (mode == 4) {
		float n = fbm(wp * 1.7);
		col = mix(col_a.rgb, col_b.rgb, n) * (0.92 + 0.14 * noise(wp * 9.0));
		// Glitter in the grain.
		vec2 gq = wp * 5.0;
		float gh = hash(floor(gq));
		float sp = step(0.86, gh) * (1.0 - smoothstep(0.05, 0.13, length(fract(gq) - 0.5))) * (0.5 + 0.5 * sin(TIME * 3.0 + gh * 40.0));
		col += vec3(0.35) * sp;
		// Painted lines either side of each parking bay (a table and a car).
		float bx = abs(fract((wp.x + 3.4) / 5.4 + 0.5) - 0.5) * 5.4;
		float line = smoothstep(0.075, 0.045, bx) * smoothstep(3.5, 3.46, abs(wp.y + 2.9)) * step(wp.x, 3.0);
		float paint = line * (0.6 + 0.4 * noise(wp * 6.0));
		col = mix(col, col_c.rgb, paint);
		// A dashed centre lane from the gate.
		float dash = smoothstep(0.08, 0.05, abs(wp.x)) * step(0.5, fract(wp.y * 0.6)) * step(1.5, wp.y);
		col = mix(col, vec3(1.0, 0.85, 0.3), dash * 0.8);
		emit = col_c.rgb * paint * 0.25 * glow_energy;
		rough = 0.75;
	} else if (mode == 5) {
		// Rounded cobbles in staggered rows.
		vec2 q = wp * vec2(1.6, 2.0);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 id = floor(q);
		vec2 f = fract(q) - 0.5;
		vec2 a = abs(f);
		float d = length(max(a - vec2(0.3, 0.26), 0.0));
		float stone = smoothstep(0.2, 0.13, d);
		vec3 sc = mix(col_a.rgb, col_b.rgb, hash(id)) * (0.85 + 0.25 * fbm(wp * 3.0));
		col = mix(col_c.rgb, sc, stone);
		// Wet sheen: puddles that mirror the lantern glow.
		float wet = smoothstep(0.55, 0.75, fbm(wp * 0.35 + 7.0));
		col = mix(col, col * 0.7 + glow.rgb * 0.18, wet);
		emit = glow.rgb * wet * 0.12 * glow_energy * (0.8 + 0.2 * sin(TIME * 1.5 + wp.x));
		rough = mix(0.85, 0.2, wet);
	} else if (mode == 6) {
		vec2 q = wp / 2.5;
		vec2 f = fract(q);
		float seam = smoothstep(0.0, 0.025, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		// Diamond-plate bumps.
		vec2 d = fract(wp * 2.2) - 0.5;
		vec2 dr = vec2(d.x + d.y, d.x - d.y) * 0.707;
		float bump = smoothstep(0.1, 0.04, abs(dr.x) * 0.6 + abs(dr.y) * 2.2 - 0.02) * step(0.5, fract((floor(wp.x * 2.2) + floor(wp.y * 2.2)) * 0.5));
		col = mix(col_a.rgb, col_b.rgb, fbm(wp * 0.6)) * (0.92 + 0.12 * bump);
		col = mix(col_c.rgb * 0.5, col, seam);
		float oil = smoothstep(0.62, 0.72, fbm(wp * 0.3 + 2.0));
		col = mix(col, col * 0.78, oil * 0.6);
		rough = mix(0.45, 0.3, oil);
		METALLIC = 0.6;
	} else if (mode == 7) {
		vec2 c = floor(wp / 1.6);
		float chk = mod(c.x + c.y, 2.0);
		col = mix(col_a.rgb, col_b.rgb, chk);
		// Frosting drips along the tile edges.
		vec2 f = fract(wp / 1.6);
		float edge = smoothstep(0.06, 0.0, min(f.y, 1.0 - f.y) - 0.04 * sin(wp.x * 6.0));
		col = mix(col, vec3(1.0, 0.97, 0.98), edge * 0.7);
		// Sprinkles.
		vec2 sc = floor(wp * 4.0);
		vec2 sf = fract(wp * 4.0) - 0.5;
		float h = hash(sc);
		float ang = h * 6.283;
		vec2 r = vec2(cos(ang) * sf.x + sin(ang) * sf.y, -sin(ang) * sf.x + cos(ang) * sf.y);
		float spr = step(0.86, h) * smoothstep(0.05, 0.02, abs(r.y)) * step(abs(r.x), 0.18);
		vec3 sprc = mix(mix(vec3(1.0, 0.35, 0.55), vec3(0.4, 0.8, 1.0), step(0.93, h)), vec3(1.0, 0.85, 0.3), step(0.965, h));
		col = mix(col, sprc, spr);
		rough = 0.5;
	} else if (mode == 8) {
		float plank = floor(wp.x / 0.9);
		float off = hash(vec2(plank, 3.0)) * 4.0;
		float along = fract((wp.y + off) / 3.2);
		float gap = smoothstep(0.0, 0.04, min(fract(wp.x / 0.9), 1.0 - fract(wp.x / 0.9))) * smoothstep(0.0, 0.01, min(along, 1.0 - along));
		vec3 wood = mix(col_a.rgb, col_b.rgb, hash(vec2(plank, 1.0)));
		wood *= 0.85 + 0.2 * noise(vec2(wp.x * 6.0, wp.y * 0.6 + plank));
		col = mix(col_c.rgb, wood, gap);
		float moss = smoothstep(0.55, 0.75, fbm(wp * 0.5 + 9.0)) * (1.0 - gap * 0.6);
		col = mix(col, vec3(0.35, 0.5, 0.2), moss * 0.7);
		rough = 0.9;
	} else if (mode == 9) {
		// Voronoi-ish facets.
		vec2 g = wp * 0.7;
		vec2 gi = floor(g);
		vec2 gf = fract(g);
		float md = 8.0;
		float md2 = 8.0;
		vec2 mid = vec2(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				vec2 o = vec2(float(x), float(y));
				vec2 pnt = o + vec2(hash(gi + o), hash(gi + o + 7.0));
				float dd = length(gf - pnt);
				if (dd < md) { md2 = md; md = dd; mid = gi + o; } else if (dd < md2) { md2 = dd; }
			}
		}
		float edge = smoothstep(0.0, 0.06, md2 - md);
		float hh = hash(mid);
		col = mix(col_a.rgb, col_b.rgb, hh);
		vec3 rainbow = 0.5 + 0.5 * cos(6.283 * (hh + vec3(0.0, 0.33, 0.67)) + TIME * 0.5);
		col = mix(col, rainbow, 0.18);
		col = mix(col_c.rgb, col, edge);
		emit = rainbow * (1.0 - edge) * 0.4 * glow_energy;
		rough = 0.15;
		METALLIC = 0.2;
	} else if (mode == 10) {
		vec2 q = wp / 2.0;
		vec2 f = fract(q);
		float seam = smoothstep(0.0, 0.02, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		col = mix(col_c.rgb, mix(col_a.rgb, col_b.rgb, hash(floor(q)) * 0.5), seam);
		// Star chart: dots, a few joined by faint lines, and a big circle.
		vec2 sc = floor(wp * 1.5);
		vec2 sf = fract(wp * 1.5) - 0.5;
		float star = step(0.9, hash(sc)) * smoothstep(0.08, 0.02, length(sf));
		float ringd = abs(length(wp - vec2(0.0, -1.0)) - 6.5);
		float circle = smoothstep(0.04, 0.0, ringd) + smoothstep(0.03, 0.0, abs(length(wp - vec2(0.0, -1.0)) - 4.0)) * 0.6;
		float lit = max(star, circle * 0.7);
		col = mix(col, glow.rgb, lit * 0.5);
		emit = glow.rgb * lit * glow_energy * (0.7 + 0.3 * sin(TIME * 2.0 + hash(sc) * 20.0));
		rough = 0.5;
	} else if (mode == 11) {
		// Dark glass tiles, with rings of light sinking towards the black hole.
		float r = length(wp - vec2(-3.0, -22.0));
		float k = abs(fract(r * 0.4 + mod(TIME, 20.0) * 0.1) - 0.5);
		float ring = smoothstep(0.022, 0.004, k) + smoothstep(0.12, 0.0, k) * 0.22;
		vec3 ring_col = mix(glow.rgb, vec3(0.62, 0.38, 0.98), smoothstep(16.0, 30.0, r));
		vec2 q = wp / 1.8;
		vec2 f = fract(q);
		float seam = smoothstep(0.0, 0.02, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		col = mix(col_c.rgb, mix(col_a.rgb, col_b.rgb, hash(floor(q))), seam);
		col = mix(col, ring_col, ring * 0.45);
		emit = ring_col * ring * 0.3 * glow_energy;
		rough = 0.4;
	} else {
		float n = fbm(wp * 0.45);
		col = mix(col_a.rgb, col_b.rgb, smoothstep(0.3, 0.75, n));
		// Little tufts of grass: short strokes leaning every way.
		vec2 tq = wp * 2.4;
		vec2 ti = floor(tq);
		vec2 tf = fract(tq) - 0.5;
		float th = hash(ti + 40.0);
		float lean = (th - 0.5) * 1.6;
		float blade = 0.0;
		for (int k = -1; k <= 1; k++) {
			float bx = tf.x - float(k) * 0.13 - (tf.y + 0.22) * (lean + float(k) * 0.5) * -0.4;
			blade = max(blade, (1.0 - smoothstep(0.012, 0.05, abs(bx))) * smoothstep(-0.24, -0.14, tf.y) * smoothstep(0.26, 0.05, tf.y));
		}
		col = mix(col, col_b.rgb * 1.16, blade * step(0.45, th) * 0.55);
		// Darker soil showing through.
		float soil = smoothstep(0.66, 0.74, fbm(wp * 0.22 + 3.0));
		col = mix(col, col_c.rgb, soil * 0.7);
		// Clover and fallen petals.
		vec2 c = floor(wp * 2.5);
		vec2 f = fract(wp * 2.5) - 0.5;
		float h = hash(c);
		float petal = step(0.975, h) * smoothstep(0.2, 0.12, length(f));
		col = mix(col, vec3(1.0, 0.72, 0.84), petal);
		float clover = step(0.93, hash(c + 9.0)) * step(h, 0.975) * smoothstep(0.25, 0.15, length(f));
		col = mix(col, col_b.rgb * 1.25, clover * 0.6);
		rough = 0.95;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = emit;
}
