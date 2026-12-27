// One tongue of fire on a particle sprite: a leaning, tapering shape torn by rising noise. Alpha-blended rather than
// additive, so many tongues stay orange instead of burning out to white.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 core : source_color = vec4(0.95, 0.70, 0.36, 1.0);
uniform vec4 body : source_color = vec4(0.88, 0.42, 0.13, 1.0);  // Act 4's accent, #E06A22
uniform vec4 edge : source_color = vec4(0.40, 0.12, 0.05, 1.0);

varying flat vec2 life_seed;

void vertex() {
	life_seed = INSTANCE_CUSTOM.yz;
	// Faces the camera, but leans back towards upright: seen from above, a flame still rises.
	vec3 side = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.45));
	float size_x = length(MODEL_MATRIX[0].xyz);
	float size_y = length(MODEL_MATRIX[1].xyz);
	vec3 world = MODEL_MATRIX[3].xyz + side * VERTEX.x * size_x + up * VERTEX.y * size_y;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = world;
}

void fragment() {
	float life = life_seed.x;
	float seed = life_seed.y;
	float y = 1.0 - UV.y;
	float n = texture(noise, vec2(UV.x * 0.55 + seed * 7.0, UV.y * 0.45 + TIME * 0.55 + seed * 3.0)).r;
	float fine = texture(noise, vec2(UV.x * 1.4 - seed * 5.0, UV.y * 1.1 + TIME * 0.95)).r;
	float across = (UV.x - 0.5) * 2.0 + (n - 0.5) * 1.1 * y;
	float width = mix(0.72, 0.10, pow(y, 0.8));
	float inside = 1.0 - abs(across) / width;
	float heat = inside * 1.15 - y * 0.35 - (fine - 0.35) * 0.9 * (0.35 + y) - life * 0.55;
	heat *= smoothstep(0.0, 0.10, y) * (1.0 - smoothstep(0.80, 1.0, y));
	vec3 col = mix(edge.rgb, body.rgb, smoothstep(0.05, 0.32, heat));
	col = mix(col, core.rgb, smoothstep(0.38, 0.85, heat));
	ALBEDO = col * 1.25;
	ALPHA = smoothstep(0.02, 0.22, heat) * COLOR.a;
}
