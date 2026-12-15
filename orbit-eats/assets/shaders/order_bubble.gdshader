shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;

// Billboarded speech bubble for a customer's order: a rounded box with a
// little tail pointing down at the customer, a dark outline, and a patience
// bar along the bottom that drains from green to red. The box widens with
// the number of different foods (customer.gd sets `size` and the quad size).
uniform vec2 size = vec2(0.8, 0.86);     // quad size in metres
uniform float body_h = 0.62;             // height of the rounded box
uniform float radius = 0.22;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ring_color : source_color = vec4(0.36, 0.72, 0.36, 1.0);  // patience bar colour
uniform vec4 ring_empty : source_color = vec4(0.87, 0.88, 0.91, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.99, 0.97, 1.0);
uniform vec4 outline_color : source_color = vec4(0.17, 0.18, 0.26, 1.0);
uniform float outline_width = 0.028;
uniform float ring_width = 0.16;         // unused (older round bubble)

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	p.y = -p.y;  // y up
	float top = size.y * 0.5;
	float half_w = size.x * 0.5 - 0.03;
	// Body and tail (a small rounded diamond under the middle).
	float d_body = rounded_box(p - vec2(0.0, top - body_h * 0.5), vec2(half_w, body_h * 0.5), radius);
	vec2 tp = p - vec2(0.0, top - body_h);
	tp = vec2(tp.x - tp.y, tp.x + tp.y) * 0.70710678;
	float d_tail = rounded_box(tp, vec2(0.085), 0.025);
	float d = min(d_body, d_tail);
	float aa = max(fwidth(d), 0.001);
	float shape = 1.0 - smoothstep(-aa, aa, d);
	float inner = 1.0 - smoothstep(-aa, aa, d + outline_width);
	vec3 col = mix(outline_color.rgb, inner_color.rgb, inner);
	// Patience bar.
	vec2 bar_half = vec2(half_w - 0.14, 0.032);
	vec2 q = p - vec2(0.0, top - body_h + 0.085);
	float d_bar = rounded_box(q, bar_half, 0.032);
	float in_bar = (1.0 - smoothstep(-aa, aa, d_bar)) * inner;
	float x01 = (q.x + bar_half.x) / (2.0 * bar_half.x);
	vec3 bar = x01 <= fill ? ring_color.rgb : ring_empty.rgb;
	col = mix(col, bar, in_bar);
	ALBEDO = col;
	ALPHA = shape;
}
