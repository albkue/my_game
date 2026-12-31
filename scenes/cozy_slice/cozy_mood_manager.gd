extends Node
class_name CozyMoodManager

## Cycles the 4 Phase 1 atmosphere presets smoothly with [T].
## Default = Golden Afternoon (index 1).

signal mood_changed(mood_name: String, index: int)

const PRESETS: Array[Dictionary] = [
	{
		"name": "Morning Mist",
		"sun_pitch": -24.0, "sun_yaw": -78.0,
		"sun_col": Color("#FFE8C2"), "sun_energy": 1.35,
		"ambient_col": Color("#DDE8E0"), "ambient_energy": 0.65,
		"sky_top": Color("#7EA8BE"), "sky_horizon": Color("#DCE8E0"),
		"ground_bot": Color("#6D7D6E"),
		"fog_col": Color("#DCE8E0"), "fog_density": 0.0082,
		"lantern_factor": 0.14, "glint_col": Color("#FFF5DE"), "glint_strength": 0.45,
		"ambience_night": 0.05,
	},
	{
		"name": "Golden Afternoon",
		"sun_pitch": -34.0, "sun_yaw": 102.0,
		"sun_col": Color("#FFD28A"), "sun_energy": 1.75,
		"ambient_col": Color("#EED4AC"), "ambient_energy": 0.58,
		"sky_top": Color("#5582AE"), "sky_horizon": Color("#F0CBA0"),
		"ground_bot": Color("#7A6852"),
		"fog_col": Color("#EED4AC"), "fog_density": 0.0062,
		"lantern_factor": 0.18, "glint_col": Color("#FFE2A6"), "glint_strength": 0.72,
		"ambience_night": 0.0,
	},
	{
		"name": "Dusk Lanterns",
		"sun_pitch": -7.5, "sun_yaw": 115.0,
		"sun_col": Color("#F08A5D"), "sun_energy": 0.95,
		"ambient_col": Color("#735C7A"), "ambient_energy": 0.45,
		"sky_top": Color("#2E3452"), "sky_horizon": Color("#DE8A68"),
		"ground_bot": Color("#383140"),
		"fog_col": Color("#63556B"), "fog_density": 0.0088,
		"lantern_factor": 1.15, "glint_col": Color("#FFB87A"), "glint_strength": 0.58,
		"ambience_night": 0.65,
	},
	{
		"name": "Moonlit Night",
		"sun_pitch": -42.0, "sun_yaw": -42.0,
		"sun_col": Color("#8DA8D6"), "sun_energy": 0.58,
		"ambient_col": Color("#2A3D58"), "ambient_energy": 0.36,
		"sky_top": Color("#0F1828"), "sky_horizon": Color("#24364E"),
		"ground_bot": Color("#141C28"),
		"fog_col": Color("#1C2A3B"), "fog_density": 0.0108,
		"lantern_factor": 1.45, "glint_col": Color("#B8D0F5"), "glint_strength": 0.36,
		"ambience_night": 1.0,
	},
]

var current_index: int = 1 # Golden Afternoon default
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _world: CozyWorldBuilder
var _ambience: CozyAmbience

var _lantern_cur: float = 0.18
var _night_cur: float = 0.0
var _glint_cur: float = 0.72
var _glint_col_cur: Color = Color("#FFE2A6")
var _sun_rot_cur: Vector3 = Vector3(-34.0, 102.0, 0.0)


func setup(world_env: WorldEnvironment, sun: DirectionalLight3D, world: CozyWorldBuilder, amb: CozyAmbience) -> void:
	_sun = sun
	_world = world
	_ambience = amb

	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.glow_enabled = true
	_env.glow_intensity = 0.42
	_env.glow_bloom = 0.18
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.55
	_env.fog_light_energy = 0.65
	world_env.environment = _env

	_apply_instant(PRESETS[current_index])
	emit_signal("mood_changed", PRESETS[current_index]["name"], current_index)


func cycle_mood() -> String:
	current_index = (current_index + 1) % PRESETS.size()
	var p: Dictionary = PRESETS[current_index]
	emit_signal("mood_changed", p["name"], current_index)
	return p["name"]


func get_current_name() -> String:
	return PRESETS[current_index]["name"]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_T:
			cycle_mood()


func _process(delta: float) -> void:
	if not _env or not _sun:
		return
	var p: Dictionary = PRESETS[current_index]
	var k: float = clampf(delta * 2.2, 0.0, 1.0)

	var target_rot := Vector3(p["sun_pitch"], p["sun_yaw"], 0.0)
	_sun_rot_cur.x = lerpf(_sun_rot_cur.x, target_rot.x, k)
	_sun_rot_cur.y = lerp_angle(deg_to_rad(_sun_rot_cur.y), deg_to_rad(target_rot.y), k) * 180.0 / PI
	_sun.rotation_degrees = _sun_rot_cur
	_sun.light_color = _sun.light_color.lerp(p["sun_col"], k)
	_sun.light_energy = lerpf(_sun.light_energy, p["sun_energy"], k)

	_env.ambient_light_color = _env.ambient_light_color.lerp(p["ambient_col"], k)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, p["ambient_energy"], k)
	_env.fog_light_color = _env.fog_light_color.lerp(p["fog_col"], k)
	_env.fog_density = lerpf(_env.fog_density, p["fog_density"], k)

	_sky_mat.sky_top_color = _sky_mat.sky_top_color.lerp(p["sky_top"], k)
	_sky_mat.sky_horizon_color = _sky_mat.sky_horizon_color.lerp(p["sky_horizon"], k)
	_sky_mat.ground_bottom_color = _sky_mat.ground_bottom_color.lerp(p["ground_bot"], k)
	_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color

	_lantern_cur = lerpf(_lantern_cur, p["lantern_factor"], k)
	_night_cur = lerpf(_night_cur, p["ambience_night"], k)
	_glint_cur = lerpf(_glint_cur, p["glint_strength"], k)
	_glint_col_cur = _glint_col_cur.lerp(p["glint_col"], k)

	if _world:
		_world.set_lantern_factor(_lantern_cur)
		_world.set_water_glint(_glint_col_cur, _glint_cur)
	if _ambience:
		_ambience.set_night_mix(_night_cur)


func _apply_instant(p: Dictionary) -> void:
	_sun_rot_cur = Vector3(p["sun_pitch"], p["sun_yaw"], 0.0)
	_sun.rotation_degrees = _sun_rot_cur
	_sun.light_color = p["sun_col"]
	_sun.light_energy = p["sun_energy"]
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 120.0

	_env.ambient_light_color = p["ambient_col"]
	_env.ambient_light_energy = p["ambient_energy"]
	_env.fog_light_color = p["fog_col"]
	_env.fog_density = p["fog_density"]

	_sky_mat.sky_top_color = p["sky_top"]
	_sky_mat.sky_horizon_color = p["sky_horizon"]
	_sky_mat.ground_bottom_color = p["ground_bot"]
	_sky_mat.ground_horizon_color = p["sky_horizon"]

	_lantern_cur = p["lantern_factor"]
	_night_cur = p["ambience_night"]
	_glint_cur = p["glint_strength"]
	_glint_col_cur = p["glint_col"]

	if _world:
		_world.set_lantern_factor(_lantern_cur)
		_world.set_water_glint(_glint_col_cur, _glint_cur)
	if _ambience:
		_ambience.set_night_mix(_night_cur)
