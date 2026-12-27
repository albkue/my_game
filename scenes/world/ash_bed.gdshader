// The burnt ground under a fire: a ragged patch of ash and char with embers breathing near the middle.
shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ash : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 ash_color : source_color = vec4(0.23, 0.17, 0.14, 1.0);  // Act 4's ground, #3A2B24
uniform vec4 char_color : source_color = vec4(0.08, 0.075, 0.09, 1.0);  // Act 4's shadow, #141317
uniform vec4 ember : source_color = vec4(0.88, 0.42, 0.13, 1.0);

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float far = length(UV - 0.5) * 2.0;
	float n = texture(noise, world_xz * 0.21).r;
	float cracks = texture(noise, world_xz * 0.83 + 0.37).r;
	float cover = 1.0 - smoothstep(0.35, 0.95, far + (n - 0.45) * 0.9);
	ALBEDO = mix(char_color.rgb, ash_color.rgb * 1.6, smoothstep(0.35, 0.7, n + far * 0.25)) * texture(ash, world_xz * 0.4).rgb;
	float breath = 0.65 + 0.35 * sin(TIME * 1.7 + n * 9.0);
	EMISSION = ember.rgb * smoothstep(0.56, 0.72, cracks) * (1.0 - smoothstep(0.10, 0.62, far)) * breath * 1.1;
	ROUGHNESS = 0.97;
	SPECULAR = 0.1;
	ALPHA = cover * 0.92;
}
