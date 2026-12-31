shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec4 tint : source_color = vec4(0.45, 0.63, 0.28, 1.0);
uniform float sway_strength : hint_range(0.0, 0.6) = 0.14;
uniform float sway_speed : hint_range(0.2, 4.0) = 1.4;
uniform float sway_height_bias : hint_range(0.0, 1.0) = 0.2;
uniform float roughness_val : hint_range(0.2, 1.0) = 0.86;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h_factor = clamp((VERTEX.y + sway_height_bias), 0.0, 2.5);
	float phase = TIME * sway_speed + wp.x * 0.37 + wp.z * 0.29;
	float wind_x = sin(phase) * 0.75 + sin(phase * 2.1 + 1.3) * 0.25;
	float wind_z = cos(phase * 0.85 + 0.6) * 0.55;
	VERTEX.x += wind_x * sway_strength * h_factor;
	VERTEX.z += wind_z * sway_strength * h_factor;
}

void fragment() {
	float grad = clamp(UV.y, 0.0, 1.0);
	ALBEDO = mix(tint.rgb * 0.84, tint.rgb * 1.12, grad);
	ROUGHNESS = roughness_val;
	SPECULAR = 0.12;
}
