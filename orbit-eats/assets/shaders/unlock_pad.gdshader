shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Flat round unlock pad: glowing rim, payment progress ring, pulsing centre.
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.79, 0.24, 1.0);
uniform vec4 base_color : source_color = vec4(0.17, 0.18, 0.26, 1.0);
uniform float ring_inner = 0.72;
uniform float pulse_speed = 3.0;
uniform float active = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float pulse = 0.5 + 0.5 * sin(TIME * pulse_speed);
	vec3 col = base_color.rgb;
	if (r > 0.94) {
		col = glow_color.rgb * 1.4;
	} else if (r > ring_inner) {
		float frac = mod(atan(p.x, -p.y) / TAU + 1.0, 1.0);
		col = frac <= fill ? glow_color.rgb * 1.6 : mix(base_color.rgb, glow_color.rgb, 0.25);
	} else {
		float glow = smoothstep(ring_inner, 0.0, r) * (0.18 + 0.12 * pulse + 0.25 * active);
		col = mix(base_color.rgb, glow_color.rgb, glow);
	}
	ALBEDO = col;
}
