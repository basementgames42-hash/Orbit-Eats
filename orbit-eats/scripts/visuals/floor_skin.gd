class_name FloorSkin
extends RefCounted
## One smooth floor surface for a planet's diner instead of a grid of boxy
## tile models: soft low-contrast panels with gentle colour variation, dents
## (Moon), sparkle (snow), and darker edges where the floor meets the walls.
## Gameplay cells (Frostbite's ice, Magma's magma lanes) come from a small
## mask texture that is blurred and thresholded in the shader, so neighbouring
## cells merge into one rounded patch instead of hard squares.
##
## mask texture: R = patch (ice or magma), blurred so shapes round off.
## heat texture (magma only, one pixel per cell): G = heat 0..1, B = cooled
## by a Cooling Pipe.

const SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back;
uniform int mode = 0;                    // 0 plain, 1 ice patches, 2 magma overlay
uniform vec2 area = vec2(20.0, 16.0);    // metres covered by the plane
uniform float tile = 2.0;
uniform vec4 base_a : source_color = vec4(0.60, 0.64, 0.71, 1.0);
uniform vec4 base_b : source_color = vec4(0.55, 0.58, 0.66, 1.0);
uniform vec4 grout : source_color = vec4(0.43, 0.46, 0.54, 1.0);
uniform float grout_strength = 0.35;
uniform float dents = 0.0;
uniform float sparkle = 0.0;
uniform float checker = 0.0;               // 1 = alternate base_a / base_b per panel
uniform float edge_ao = 0.28;
uniform vec4 patch_color : source_color = vec4(0.62, 0.84, 0.93, 1.0);
uniform vec4 patch_edge : source_color = vec4(0.80, 0.94, 0.99, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.42, 0.21, 1.0);
uniform sampler2D mask : filter_linear, repeat_disable;
// Magma: one pixel per cell (G = heat, B = cooled), updated every frame.
uniform sampler2D heat_tex : filter_linear, repeat_disable;
varying vec2 pos;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}
// Distance to the nearest crack: the true distance to the border between two
// cells of a jittered grid, so every crack is equally wide.
float cracks(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 near = vec2(0.0); vec2 to = vec2(8.0); float best = 64.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + 0.1 + 0.8 * hash2(i + g) - f;
			float d = dot(r, r);
			if (d < best) { best = d; near = g; to = r; }
		}
	}
	float edge = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = near + vec2(float(x), float(y));
			vec2 r = g + 0.1 + 0.8 * hash2(i + g) - f;
			vec2 w = r - to;
			if (dot(w, w) > 0.0001) { edge = min(edge, dot(0.5 * (to + r), normalize(w))); }
		}
	}
	return edge * 2.0;
}

void vertex() { pos = VERTEX.xz; }

void fragment() {
	vec2 muv = (pos + area * 0.5) / area;
	vec4 m = texture(mask, muv);
	// --- Base floor: soft panels -------------------------------------------
	vec2 cellp = pos / tile;
	vec2 f = fract(cellp);
	vec2 e = min(f, 1.0 - f) * tile;                  // metres to the panel edge
	float edge = min(e.x, e.y);
	float seam = 1.0 - smoothstep(0.015, 0.07, edge);
	float tile_tint = hash(floor(cellp)) * 0.06 - 0.03;
	float big = noise(pos * 0.18) * 0.08 - 0.04;
	vec3 col = mix(base_a.rgb, base_b.rgb, noise(pos * 0.7));
	if (checker > 0.5) {
		col = mod(floor(cellp.x) + floor(cellp.y), 2.0) < 0.5 ? base_a.rgb : base_b.rgb;
	}
	col *= 1.0 + tile_tint + big;
	// A soft bevel: panels catch a little light on their top-left edges.
	float bevel = smoothstep(0.25, 0.0, edge) * (f.x < 0.5 || f.y < 0.5 ? 0.04 : -0.04);
	col += vec3(bevel);
	col = mix(col, grout.rgb, seam * grout_strength);
	if (dents > 0.0) {
		float d = smoothstep(0.66, 0.74, noise(pos * 1.7 + 3.0)) + smoothstep(0.7, 0.78, noise(pos * 3.1 + 9.0)) * 0.6;
		col *= 1.0 - clamp(d, 0.0, 1.0) * dents;
	}
	if (sparkle > 0.0) {
		float s = step(0.985, hash(floor(pos * 22.0))) * (0.5 + 0.5 * sin(TIME * 3.0 + hash(floor(pos * 22.0)) * 40.0));
		col += vec3(s * sparkle * 0.25);
	}
	// Darker where the floor meets the walls.
	vec2 to_edge = area * 0.5 - abs(pos);
	float ao = 1.0 - smoothstep(0.0, 1.1, min(to_edge.x, to_edge.y));
	col *= 1.0 - ao * edge_ao;
	float alpha = 1.0;
	float rough = 0.85;
	vec3 emit = vec3(0.0);
	// --- Ice patches -----------------------------------------------------------
	if (mode == 1) {
		float p = smoothstep(0.42, 0.58, m.r);
		float rim = smoothstep(0.42, 0.5, m.r) - smoothstep(0.5, 0.62, m.r);
		vec3 ice = patch_color.rgb * (0.92 + noise(pos * 0.9) * 0.12);
		// Glossy streaks and fine cracks.
		ice += vec3(0.10) * smoothstep(0.85, 1.0, sin((pos.x + pos.y) * 2.2 + noise(pos) * 2.0));
		ice = mix(ice, patch_edge.rgb, smoothstep(0.03, 0.0, cracks(pos * 1.1)) * 0.5);
		col = mix(col, ice, p);
		col = mix(col, patch_edge.rgb, rim * 0.7);
		rough = mix(rough, 0.12, p);
	}
	// --- Magma lanes (overlay on the basalt floor) --------------------------------
	if (mode == 2) {
		float p = smoothstep(0.4, 0.56, m.r);
		alpha = p;
		vec3 rock = vec3(0.17, 0.15, 0.2) * (0.9 + noise(pos * 1.3) * 0.2);
		float c = smoothstep(0.08, 0.0, cracks(pos * 0.9));
		vec4 hs = texture(heat_tex, muv);
		m.g = hs.g;
		m.b = hs.b;
		float heat = m.g;
		vec3 hot = mix(glow_color.rgb * 0.7, vec3(1.0, 0.62, 0.25), heat);
		vec3 cool_blue = vec3(0.56, 0.79, 0.90);
		vec3 crack_col = mix(hot, cool_blue, m.b);
		col = mix(rock, crack_col, c);
		// The whole lane warms up when hot (a deep orange, not white).
		col = mix(col, glow_color.rgb * 0.8, heat * heat * 0.3 * (1.0 - m.b));
		emit = crack_col * c * (0.25 + heat * 1.4) * (1.0 - m.b * 0.7) + glow_color.rgb * heat * heat * 0.3 * (1.0 - m.b);
		rough = 0.9;
	}
	ALBEDO = col;
	/*ALPHA*/
	ROUGHNESS = rough;
	EMISSION = emit;
}
"""

## Floor looks: base colours, seams, dents, sparkle.
const STYLES := {
	"moon": {"a": "#9EA7B8", "b": "#909AAD", "grout": "#737C8F", "grout_strength": 0.35, "dents": 0.1},
	"snow": {"a": "#D6E2EE", "b": "#C9D7E5", "grout": "#93A8BF", "grout_strength": 0.4, "sparkle": 1.0,
		"patch": "#4FA6DB", "patch_edge": "#CFF1FF"},
	"basalt": {"a": "#3B3544", "b": "#322D3A", "grout": "#211E27", "grout_strength": 0.5, "dents": 0.12},
	"carnival": {"a": "#E8D8CF", "b": "#E58E9C", "grout": "#B8737F", "grout_strength": 0.4, "checker": 1.0},
}


## Adds a floor plane (top at y = `height`) covering size_tiles × tile_size
## metres under `parent`, styled by `style_id`. Returns its material.
static func build(parent: Node3D, style_id: String, size_tiles: Vector2i, tile_size: float, mode: int = 0,
		height: float = 0.002) -> ShaderMaterial:
	var area := Vector2(size_tiles) * tile_size
	var mi := MeshInstance3D.new()
	mi.name = "FloorSkin" if mode != 2 else "MagmaSkin"
	var pm := PlaneMesh.new()
	pm.size = area
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	mi.mesh = pm
	mi.position.y = height
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	# Only the magma overlay is see-through; the floor itself stays opaque so
	# zone markers and shadows sort correctly on top of it.
	sh.code = SHADER.replace("/*ALPHA*/", "ALPHA = alpha;") if mode == 2 else SHADER
	mat.shader = sh
	var st: Dictionary = STYLES.get(style_id, {})
	if st.is_empty():
		# Planets 5+ give their floor colours in config ("floor": {"a", "b", "grout", ...}).
		var f: Variant = BalanceDB.get_planet_value("floor", null)
		st = f if f is Dictionary else STYLES["moon"]
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("area", area)
	mat.set_shader_parameter("tile", tile_size)
	mat.set_shader_parameter("base_a", Color(st["a"]))
	mat.set_shader_parameter("base_b", Color(st["b"]))
	mat.set_shader_parameter("grout", Color(st["grout"]))
	mat.set_shader_parameter("grout_strength", float(st.get("grout_strength", 0.3)))
	mat.set_shader_parameter("dents", float(st.get("dents", 0.0)))
	mat.set_shader_parameter("sparkle", float(st.get("sparkle", 0.0)))
	mat.set_shader_parameter("checker", float(st.get("checker", 0.0)))
	if st.has("patch"):
		mat.set_shader_parameter("patch_color", Color(st["patch"]))
		mat.set_shader_parameter("patch_edge", Color(st["patch_edge"]))
	if mode == 2:
		mat.render_priority = 1  # draw over the base floor
	mi.material_override = mat
	parent.add_child(mi)
	return mat


const LOCKED_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
uniform vec2 size = vec2(1.9, 1.9);
uniform vec4 fill : source_color = vec4(0.17, 0.18, 0.26, 0.55);
uniform vec4 line : source_color = vec4(1.0, 0.96, 0.88, 0.55);
float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = rounded_box(p, size * 0.5 - 0.05, 0.3);
	float inside = 1.0 - smoothstep(-0.01, 0.01, d);
	// A dashed outline just inside the edge, gently pulsing.
	float ring = smoothstep(-0.13, -0.1, d) - smoothstep(-0.06, -0.03, d);
	float along = atan(p.y, p.x) * 6.0;
	float dash = step(0.0, sin(along * 2.0 + TIME * 1.5));
	vec3 col = mix(fill.rgb, line.rgb, ring * dash);
	ALBEDO = col;
	ALPHA = inside * mix(fill.a, line.a, ring * dash) * (0.85 + 0.15 * sin(TIME * 2.0));
}
"""


## The rounded "not bought yet" plate under locked stations and tables.
static func locked_material(size: Vector2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = LOCKED_SHADER
	mat.shader = sh
	mat.set_shader_parameter("size", size)
	return mat


## A soft mask texture from per-cell values: each cell is drawn as a block of
## `res` pixels, then box-blurred so the shader's threshold gives rounded,
## merged shapes. `cells` maps Vector2i -> Color (r = patch, g, b as above).
static func mask_texture(size_tiles: Vector2i, cells: Dictionary, res: int = 8) -> ImageTexture:
	var img := mask_image(size_tiles, cells, res)
	return ImageTexture.create_from_image(img)


static func mask_image(size_tiles: Vector2i, cells: Dictionary, res: int = 8) -> Image:
	var w := size_tiles.x * res
	var h := size_tiles.y * res
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	for c: Vector2i in cells:
		img.fill_rect(Rect2i(c.x * res, c.y * res, res, res), cells[c])
	_blur(img, int(res * 0.35))
	return img


## Simple separable box blur (a few px), so cell corners round off.
static func _blur(img: Image, radius: int) -> void:
	if radius <= 0:
		return
	var w := img.get_width()
	var h := img.get_height()
	for pass_i in 2:
		var src := img.duplicate() as Image
		for y in h:
			for x in w:
				var acc := Color(0, 0, 0, 0)
				var n := 0
				for k in range(-radius, radius + 1):
					var sx := x + k if pass_i == 0 else x
					var sy := y if pass_i == 0 else y + k
					if sx < 0 or sy < 0 or sx >= w or sy >= h:
						continue
					acc += src.get_pixel(sx, sy)
					n += 1
				var avg := acc / float(maxi(n, 1))
				avg.a = 1.0
				img.set_pixel(x, y, avg)
