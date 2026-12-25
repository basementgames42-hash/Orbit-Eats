shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never, fog_disabled;

// The cooking ring round the food picture on a stall's sign: fills clockwise
// from the top, and turns green when the pile is full.
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform float inner = 0.8;
uniform vec4 fill_color : source_color = vec4(1.0, 0.72, 0.16, 1.0);
uniform vec4 full_color : source_color = vec4(0.30, 0.80, 0.42, 1.0);
uniform vec4 back_color : source_color = vec4(0.17, 0.18, 0.28, 0.22);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(fwidth(r), 0.001);
	float ring = smoothstep(inner - aa, inner + aa, r) * (1.0 - smoothstep(1.0 - aa * 2.0, 1.0, r));
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float full = step(0.999, fill);
	float on = max(full, step(turn, fill) * step(0.001, fill));
	vec4 lit = mix(fill_color, full_color, full);
	ALBEDO = mix(back_color.rgb, lit.rgb, on);
	ALPHA = ring * mix(back_color.a, 1.0, on);
}
