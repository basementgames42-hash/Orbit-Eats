shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never, fog_disabled;

// A station's cooking bar: a rounded dark pill with a white outline and a
// warm fill that grows left to right. Always faces the camera.
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(0.9, 0.16);
uniform vec4 fill_color : source_color = vec4(1.0, 0.79, 0.24, 1.0);
uniform vec4 full_color : source_color = vec4(0.36, 0.85, 0.45, 1.0);
uniform vec4 back_color : source_color = vec4(0.13, 0.14, 0.22, 0.85);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = size.y * 0.5;
	float d = rounded_box(p, size * 0.5, r);
	float aa = max(fwidth(d), 0.001);
	float shape = 1.0 - smoothstep(-aa, aa, d);
	float outline = 1.0 - smoothstep(-aa, aa, d + 0.018);
	vec3 col = mix(vec3(1.0), back_color.rgb, outline);
	// Fill, inset inside the outline.
	vec2 inner = size * 0.5 - 0.034;
	float di = rounded_box(p, inner, inner.y);
	float x01 = (p.x + inner.x) / (2.0 * inner.x);
	float in_fill = (1.0 - smoothstep(-aa, aa, di)) * step(x01, fill);
	vec3 fc = fill >= 0.999 ? full_color.rgb : fill_color.rgb;
	fc *= 0.9 + 0.2 * smoothstep(-inner.y, inner.y, -p.y);  // a little shine on top
	col = mix(col, fc, in_fill);
	ALBEDO = col;
	ALPHA = shape * mix(1.0, back_color.a, outline * (1.0 - in_fill));
}
