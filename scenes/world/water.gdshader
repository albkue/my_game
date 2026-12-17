// Grey-box water: gentle ripples everywhere, plus streaks that move with the current.
// `flow` is the current in tiles (metres) per second on the ground plane (x = east, y = south);
// 0 = still water. Darker colour = low water.
shader_type spatial;

uniform vec4 water_color : source_color = vec4(0.22, 0.45, 0.80, 1.0);
uniform vec2 flow = vec2(0.0, 0.0);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// Pattern sizes are tuned in pixels (32 per tile), as in the 2D grey box.
	vec2 p = (world_pos - flow * TIME) * 32.0;
	float ripple = sin(p.x * 0.31 + sin(p.y * 0.17 + TIME) * 2.0) * sin(p.y * 0.43 + TIME * 0.6);
	float speed = length(flow) * 32.0;
	vec2 dir = speed > 0.01 ? normalize(flow) : vec2(0.0, 1.0);
	vec2 across = vec2(-dir.y, dir.x);
	float streak = smoothstep(0.75, 1.0, sin(dot(p, dir) * 0.2 + sin(dot(p, across) * 0.5) * 1.5));
	ALBEDO = water_color.rgb + ripple * 0.035 + streak * clamp(speed / 50.0, 0.0, 1.0) * 0.16;
	ROUGHNESS = 0.55;
	SPECULAR = 0.2;
}
