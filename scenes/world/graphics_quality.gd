extends RefCounted
## The graphics setting: how much of Godot's lighting the maps use. Low is the plain look the game always had
## (ambient, sun, SSAO, glow, fog). Medium adds real-time bounced light (SDFGI) and light-shaft fog; High adds
## screen-space bounce and reflections and more precise bounced light. The choice is saved in its own file, not
## the game save and not settings.cfg (which Tutorial rewrites whole). Weak laptops: Low costs nothing extra.

const LEVELS := ["Low", "Medium", "High"]
const DEFAULT_LEVEL := 1
const PATH := "user://graphics.cfg"

static var _level := -1
static var path := PATH


static func level() -> int:
	if _level < 0:
		var config := ConfigFile.new()
		_level = DEFAULT_LEVEL
		if config.load(path) == OK:
			_level = clampi(int(config.get_value("graphics", "level", DEFAULT_LEVEL)), 0, LEVELS.size() - 1)
	return _level


static func level_name() -> String:
	return LEVELS[level()]


static func set_level(value: int) -> void:
	_level = clampi(value, 0, LEVELS.size() - 1)
	var config := ConfigFile.new()
	config.set_value("graphics", "level", _level)
	config.save(path)


## Switches to the next level (High goes back to Low) and returns it.
static func cycle() -> int:
	set_level((level() + 1) % LEVELS.size())
	return _level


## Sets the lighting features of `env` for the saved level (or for `for_level`, when given: tests, screenshots).
static func apply(env: Environment, for_level := -1) -> void:
	var lv := level() if for_level < 0 else clampi(for_level, 0, LEVELS.size() - 1)
	var medium := lv >= 1
	var high := lv >= 2
	env.sdfgi_enabled = medium
	if medium:
		env.sdfgi_cascades = 4 if high else 3
		env.sdfgi_min_cell_size = 0.25 if high else 0.4
		env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_50_PERCENT  # the maps are wide and low: less leaking, same cost
		env.sdfgi_use_occlusion = high
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_read_sky_light = true
		env.sdfgi_energy = 0.7
	env.volumetric_fog_enabled = medium
	if medium:
		env.volumetric_fog_density = 0.012
		env.volumetric_fog_albedo = Color(0.9, 0.84, 0.76)
		env.volumetric_fog_anisotropy = 0.45  # light shafts show when looking towards the sun
		env.volumetric_fog_length = 64.0
		env.volumetric_fog_gi_inject = 0.5
	env.ssil_enabled = high
	if high:
		env.ssil_radius = 4.0
		env.ssil_intensity = 0.8
	env.ssr_enabled = high
	if high:
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.15
		env.ssr_fade_out = 2.0
		env.ssr_depth_tolerance = 0.2
	env.adjustment_enabled = high
	if high:
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = 1.0
