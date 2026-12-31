shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.349, 0.663, 0.612, 0.86);
uniform vec4 deep_color : source_color = vec4(0.169, 0.361, 0.388, 0.94);
uniform vec4 foam_color : source_color = vec4(0.94, 0.96, 0.92, 0.55);
uniform vec4 glint_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform float wave_speed : hint_range(0.05, 1.0) = 0.24;
uniform float wave_scale : hint_range(0.1, 2.0) = 0.42;
uniform float sun_glint_strength : hint_range(0.0, 1.5) = 0.55;
uniform float depth_blend : hint_range(0.0, 1.0) = 0.55;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float water_height(vec2 xz, float t) {
	float w1 = sin(xz.x * wave_scale * 1.1 + t * 1.3 + cos(xz.y * 0.35 + t * 0.7));
	float w2 = cos(xz.y * wave_scale * 0.9 - t * 1.1 + sin(xz.x * 0.42 - t * 0.5));
	float n = vnoise(xz * 0.28 + vec2(t * 0.25, -t * 0.18));
	return (w1 + w2) * 0.028 + (n - 0.5) * 0.045;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float h = water_height(wp.xz, TIME * wave_speed * 4.0);
	VERTEX.y += h;
	world_pos = wp.xyz + vec3(0.0, h, 0.0);
}

void fragment() {
	float t = TIME * wave_speed * 4.0;
	float eps = 0.22;
	float h0 = water_height(world_pos.xz, t);
	float hx = water_height(world_pos.xz + vec2(eps, 0.0), t);
	float hz = water_height(world_pos.xz + vec2(0.0, eps), t);
	vec3 ripple_n = normalize(vec3((h0 - hx) * 2.2, (h0 - hz) * 2.2, 0.45));

	vec3 view_dir = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, view_dir), 0.0, 1.0), 3.0);

	float n1 = vnoise(world_pos.xz * 0.18 + vec2(t * 0.12, t * 0.08));
	float n2 = vnoise(world_pos.xz * 0.55 - vec2(t * 0.18, -t * 0.15));
	float mix_val = clamp(depth_blend + (n1 - 0.5) * 0.45, 0.0, 1.0);
	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, mix_val);

	float shimmer = smoothstep(0.68, 0.94, n2) * 0.18 * sun_glint_strength;
	float crest = smoothstep(0.032, 0.056, h0) * 0.25;

	ALBEDO = mix(base_col, glint_color.rgb, clamp(fresnel * 0.28 + shimmer, 0.0, 0.65));
	ALBEDO = mix(ALBEDO, foam_color.rgb, crest * foam_color.a);
	ALPHA = mix(shallow_color.a, deep_color.a, mix_val);
	ROUGHNESS = mix(0.22, 0.08, fresnel);
	SPECULAR = 0.62;
	NORMAL_MAP = ripple_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.55;
}
