// A puff of smoke on a particle sprite: torn by noise instead of a clean disc, lit warm from below while it is young.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 glow : source_color = vec4(0.43, 0.20, 0.11, 1.0);  // Act 4's horizon, #6E321D

varying flat vec2 life_seed;

void vertex() {
	life_seed = INSTANCE_CUSTOM.yz;
	float turn = INSTANCE_CUSTOM.x;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	VERTEX = MODEL_MATRIX[3].xyz + normalize(INV_VIEW_MATRIX[0].xyz) * at.x + normalize(INV_VIEW_MATRIX[1].xyz) * at.y;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float life = life_seed.x;
	vec2 from = UV - 0.5;
	float n = texture(noise, UV * 0.55 + life_seed.y * 9.0 + vec2(0.0, life * 0.25)).r;
	float puff = 1.0 - length(from) * 2.0;
	float thick = smoothstep(0.0, 0.55, puff - (n - 0.30) * (0.55 + life * 0.75));
	ALBEDO = mix(COLOR.rgb * (0.75 + 0.5 * n), glow.rgb, (1.0 - smoothstep(0.0, 0.35, life)) * 0.75);
	ALPHA = thick * COLOR.a;
}
