shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Billboarded round speech bubble with a patience ring around the edge.
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform vec4 ring_color : source_color = vec4(0.36, 0.72, 0.36, 1.0);
uniform vec4 ring_empty : source_color = vec4(0.75, 0.75, 0.78, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float ring_width = 0.16;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2] * length(MODEL_MATRIX[2].xyz),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	vec3 col = inner_color.rgb;
	if (r > 1.0 - ring_width) {
		float frac = mod(atan(p.x, -p.y) / TAU + 1.0, 1.0);
		col = frac <= fill ? ring_color.rgb : ring_empty.rgb;
	}
	ALBEDO = col;
}
