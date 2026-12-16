shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never, fog_disabled;

// Billboarded speech bubble for a customer's order: a clean white rounded box
// with a little tail pointing down at the customer, a dark outline, a soft
// drop shadow, one cream "plate" per food, and a patience bar along the
// bottom that drains from green to red. The box widens with the number of
// different foods (customer.gd sets `size`, `slots` and the quad size).
uniform vec2 size = vec2(0.66, 0.8);     // quad size in metres
uniform float body_h = 0.58;             // height of the rounded box
uniform float radius = 0.2;
uniform int slots = 1;
uniform float slot_w = 0.46;
uniform float plate_y = 0.165;           // plate centre, from the quad centre
uniform float plate_r = 0.185;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ring_color : source_color = vec4(0.36, 0.72, 0.36, 1.0);  // patience bar colour
uniform vec4 ring_empty : source_color = vec4(0.88, 0.87, 0.85, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 plate_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform vec4 outline_color : source_color = vec4(0.17, 0.18, 0.26, 1.0);
uniform float outline_width = 0.026;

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

float bubble_sdf(vec2 p, float top, float half_w) {
	float d_body = rounded_box(p - vec2(0.0, top - body_h * 0.5), vec2(half_w, body_h * 0.5), radius);
	vec2 tp = p - vec2(0.0, top - body_h);
	tp = vec2(tp.x - tp.y, tp.x + tp.y) * 0.70710678;
	float d_tail = rounded_box(tp, vec2(0.075), 0.022);
	return min(d_body, d_tail);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	p.y = -p.y;  // y up
	float top = size.y * 0.5 - 0.02;
	float half_w = size.x * 0.5 - 0.04;
	float d = bubble_sdf(p, top, half_w);
	float aa = max(fwidth(d), 0.001);
	float shape = 1.0 - smoothstep(-aa, aa, d);
	float inner = 1.0 - smoothstep(-aa, aa, d + outline_width);
	vec3 col = mix(outline_color.rgb, inner_color.rgb, inner);
	// A soft top-to-bottom shade inside so it reads as a puffy card.
	col = mix(col, col * vec3(0.93, 0.94, 0.97), inner * smoothstep(top, top - body_h, p.y) * 0.6);
	// Plates, one per food.
	float first_x = -float(slots - 1) * 0.5 * slot_w;
	for (int i = 0; i < 6; i++) {
		if (i >= slots) break;
		vec2 c = vec2(first_x + float(i) * slot_w, plate_y);
		float dp = length(p - c) - plate_r;
		float in_plate = (1.0 - smoothstep(-aa, aa, dp)) * inner;
		float rim = (1.0 - smoothstep(-aa, aa, abs(dp + 0.012) - 0.006)) * inner;
		col = mix(col, plate_color.rgb, in_plate);
		col = mix(col, plate_color.rgb * 0.88, rim);
	}
	// Patience bar.
	vec2 bar_half = vec2(half_w - 0.12, 0.028);
	vec2 q = p - vec2(0.0, top - body_h + 0.075);
	float d_bar = rounded_box(q, bar_half, 0.028);
	float in_bar = (1.0 - smoothstep(-aa, aa, d_bar)) * inner;
	float x01 = (q.x + bar_half.x) / (2.0 * bar_half.x);
	vec3 bar = x01 <= fill ? ring_color.rgb : ring_empty.rgb;
	col = mix(col, bar, in_bar);
	// Drop shadow under/behind the bubble.
	float ds = bubble_sdf(p + vec2(-0.02, 0.035), top, half_w);
	float shadow = (1.0 - smoothstep(0.0, 0.04, ds)) * 0.3 * (1.0 - shape);
	ALBEDO = mix(vec3(0.0), col, shape);
	ALPHA = max(shape, shadow);
}
