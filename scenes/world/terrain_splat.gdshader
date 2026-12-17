// Multi-layer PBR terrain splatmap shader for sculpted Angkor landscapes (M10 Beauty Corner).
// Vertex COLOR channels blend four seamless PBR surfaces organically with no grid seams:
//   R = lush tropical grass (canal slopes, hamlet mound, bund edges)
//   G = Voronoi cracked dry clay (dry rice paddies)
//   B = glistening wet mud (canal & pond shorelines, submerged beds)
//   remaining weight = warm Cambodian dry laterite earth (paths, open ground)
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D earth_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D cracked_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cracked_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 grass_color_a : source_color = vec4(0.32, 0.44, 0.18, 1.0);
uniform vec4 grass_color_b : source_color = vec4(0.45, 0.50, 0.22, 1.0);
uniform vec4 dry_paddy_tint : source_color = vec4(0.84, 0.72, 0.50, 1.0);
uniform vec4 green_paddy_tint : source_color = vec4(0.36, 0.50, 0.19, 1.0);

varying vec2 world_xz;
varying vec4 splat;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	splat = COLOR;
}

void fragment() {
	vec2 uv_earth = world_xz * 0.24;
	vec2 uv_crack = world_xz * 0.36;
	vec2 uv_mud = world_xz * 0.30;

	float macro = vnoise(world_xz * 0.18);
	float fine = vnoise(world_xz * 1.8);

	// Sample real PBR textures.
	vec3 col_earth = texture(earth_albedo, uv_earth).rgb * (0.94 + 0.14 * macro);
	vec3 nrm_earth = texture(earth_normal, uv_earth).rgb;

	// Grass uses organic multi-tone olive/sunlit green modulated by earth micro-grain.
	vec3 col_grass = mix(grass_color_a.rgb, grass_color_b.rgb, clamp(macro * 0.7 + fine * 0.3, 0.0, 1.0));
	col_grass *= (0.86 + 0.24 * col_earth.g);

	// Cracked dry paddy clay (splat.a > 0.5 shifts from cracked dry clay to hydrated green paddy floor).
	vec3 raw_crack = texture(cracked_albedo, uv_crack).rgb;
	vec3 col_crack = raw_crack * mix(dry_paddy_tint.rgb, green_paddy_tint.rgb, splat.a);
	vec3 nrm_crack = texture(cracked_normal, uv_crack).rgb;

	vec3 col_mud = texture(mud_albedo, uv_mud).rgb;
	vec3 nrm_mud = texture(mud_normal, uv_mud).rgb;

	// Organic edge breakup using micro noise so transitions look hand-painted, not blurry gradients.
	float w_grass = clamp(splat.r + (fine - 0.5) * 0.16 * step(0.05, splat.r), 0.0, 1.0);
	float w_crack = clamp(splat.g, 0.0, 1.0);
	float w_mud = clamp(splat.b + (macro - 0.5) * 0.12 * step(0.05, splat.b), 0.0, 1.0);
	float total_other = w_grass + w_crack + w_mud;
	float w_earth = max(1.0 - total_other, 0.0);
	float inv_sum = 1.0 / max(w_earth + total_other, 0.001);
	w_earth *= inv_sum;
	w_grass *= inv_sum;
	w_crack *= inv_sum;
	w_mud *= inv_sum;

	ALBEDO = col_earth * w_earth + col_grass * w_grass + col_crack * w_crack + col_mud * w_mud;
	NORMAL_MAP = normalize(nrm_earth * (w_earth + w_grass) + nrm_crack * w_crack + nrm_mud * w_mud);
	NORMAL_MAP_DEPTH = mix(1.05, 1.45, w_crack + w_mud * 0.6);
	ROUGHNESS = clamp(0.92 * w_earth + 0.88 * w_grass + 0.94 * w_crack + 0.42 * w_mud, 0.35, 0.98);
	SPECULAR = mix(0.22, 0.58, w_mud);
}
