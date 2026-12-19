// Angkor canal & river water: stylized teal water, 
// moving ripple crests, current streaks, sun/lantern glints and sky reflection.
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
	float ripple = n1 * 0.65 + n2 * 0.35;

	// Current streaks along the flow; none on still water.
	vec2 dir = speed > 0.01 ? normalize(flow) : vec2(0.0, 1.0);
	vec2 across = vec2(-dir.y, dir.x);
	float streak_coord = dot(world_pos - drift * 1.15, dir) * 1.1;
	float cross_coord = dot(world_pos, across) * 4.2 + n1 * 1.8;
	float streak = smoothstep(0.6, 0.9, value_noise(vec2(cross_coord, streak_coord))) * clamp(speed * 0.6, 0.0, 0.9);

	// Wavier normals for sun and lantern glints.
	float nx = (fbm(uv2 + vec2(0.08, 0.0)) - n2) * 2.4;
	float nz = (fbm(uv2 + vec2(0.0, 0.08)) - n2) * 2.4;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz) * 0.6);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	// Ripple crests: soft light bands that move with the water (stylized, reads from the high camera).
	float crest = smoothstep(0.58, 0.72, ripple) * 0.5 + smoothstep(0.78, 0.86, n2) * 0.6;

	// No bank shading: water meshes are split per tile, so UV edges are not banks.
	vec3 col = mix(water_color.rgb, shallow_color.rgb, (ripple - 0.5) * 0.4);
	col = mix(col, sky_tint.rgb, fresnel * 0.22);
	col += vec3(0.16, 0.22, 0.2) * crest * 0.4;
	col += vec3(0.2, 0.24, 0.22) * streak * 0.5;

	ALBEDO = col;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	METALLIC = 0.0;
}
