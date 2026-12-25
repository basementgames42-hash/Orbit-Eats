shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled;

// The dark rounded card behind a price circle's words. Always faces the camera
// and is drawn over everything, so the words never mix with a sign behind them.
uniform vec2 size = vec2(2.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.13, 0.13, 0.22, 0.94);
uniform vec4 rim_color : source_color = vec4(1.0, 0.79, 0.24, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float r = 0.2;
	vec2 q = abs(p) - size * 0.5 + r;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float aa = max(fwidth(d), 0.001);
	vec4 c = mix(rim_color, fill_color, 1.0 - smoothstep(-aa, aa, d + 0.045));
	ALBEDO = c.rgb;
	ALPHA = c.a * (1.0 - smoothstep(-aa, aa, d));
}
