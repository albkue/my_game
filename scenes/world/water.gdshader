// Angkor canal & river water: earthy olive-teal water with organic layered ripples,
// soft current streaks, sun/lantern specular glints, and Fresnel sky reflection.
// `flow` is the current in tiles (metres) per second on the ground plane (x = east, y = south).
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 water_color : source_color = vec4(0.11, 0.27, 0.25, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.18, 0.26, 0.19, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.62, 0.66, 0.60, 1.0);
uniform vec2 flow = vec2(0.0, 0.0);

varying vec2 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = p * 2.07 + vec2(7.3, 13.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float speed = length(flow);
	vec2 drift = flow * TIME * 0.75;
	vec2 uv1 = (world_pos - drift) * 1.45;
	vec2 uv2 = (world_pos - drift * 0.55) * 3.1 + vec2(TIME * 0.18, -TIME * 0.14);

	float n1 = fbm(uv1);
	float n2 = fbm(uv2);
	float ripple = (n1 * 0.65 + n2 * 0.35);

	// Soft current streaks along flow direction (no harsh zigzags).
	vec2 dir = speed > 0.01 ? normalize(flow) : vec2(0.0, 1.0);
	vec2 across = vec2(-dir.y, dir.x);
	float streak_coord = dot(world_pos - drift * 1.15, dir) * 1.1;
	float cross_coord = dot(world_pos, across) * 4.2 + n1 * 1.8;
	float streak = smoothstep(0.62, 0.92, value_noise(vec2(cross_coord, streak_coord))) * clamp(speed * 0.55, 0.0, 0.85);

	// Subtle bank edge warmth (uses mesh UV edges across 2-tile canals and river banks).
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float bank_mix = 1.0 - smoothstep(0.0, 0.18, edge);

	// Perturb normal slightly for organic sunlight & night lantern glints.
	float nx = (fbm(uv2 + vec2(0.08, 0.0)) - n2) * 2.4;
	float nz = (fbm(uv2 + vec2(0.0, 0.08)) - n2) * 2.4;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz) * 0.35);

	// Subtle Fresnel sky reflection (kept restrained so canals read clearly against warm tan earth).
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);

	vec3 base_col = mix(water_color.rgb, shallow_color.rgb, bank_mix * 0.45 + (ripple - 0.5) * 0.18);
	base_col = mix(base_col, sky_tint.rgb, fresnel * 0.24);
	base_col += vec3(0.16, 0.18, 0.14) * streak * 0.62;

	ALBEDO = base_col;
	ROUGHNESS = mix(0.12, 0.28, bank_mix * 0.5 + streak * 0.4);
	SPECULAR = 0.72;
	METALLIC = 0.06;
}
