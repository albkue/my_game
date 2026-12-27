extends RefCounted
## Reads data/visual_palette.json: the light, fog, sky, water and core colours of each act and phase.
## Static, no state but the parsed file. Districts ask for `mood(act, phase)` and set what it returns.

const PATH := "res://data/visual_palette.json"
const COLORS: Array[String] = ["light_color", "ambient_color", "fog_color", "sky_top", "sky_horizon", "ground_bottom"]
## How far each phase (Morning .. Night) leans to the act's own colours when it is not the act's anchor phase.
const ACT_SHARE: Array[float] = [0.35, 0.35, 0.35, 0.25, 0.0]

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("%s is missing or is not valid JSON" % PATH)
	return _data


## The act's entry; an act without one uses the prologue's.
static func act_entry(act: int) -> Dictionary:
	var acts: Dictionary = data()["acts"]
	return acts.get(str(act), acts["0"])


## The act's surface colours by name, six at most.
static func core_colors(act: int) -> Dictionary:
	var colors := {}
	var palette: Dictionary = act_entry(act)["palette"]
	for key: String in palette:
		colors[key] = Color.html(palette[key])
	return colors


## `low`: a canal whose gate is closed.
static func water_color(act: int, low := false) -> Color:
	return Color.html(act_entry(act)["water_low" if low else "water_color"])


## The act's water look on one water material. The base colour is left alone: a canal's depends on its gate.
static func apply_water(material: ShaderMaterial, act: int, phase: int) -> void:
	var entry := act_entry(act)
	var now := mood(act, phase)
	material.set_shader_parameter("shallow_color", now["shallow_color"])
	material.set_shader_parameter("sky_tint", now["sky_horizon"])
	material.set_shader_parameter("roughness", float(entry["water_roughness"]))
	material.set_shader_parameter("normal_scale", float(entry["water_normal_scale"]))


## Everything the sun, sky, fog and water need. "sun" is (elevation, yaw, energy), angles in degrees.
static func mood(act: int, phase: int) -> Dictionary:
	var own := act_entry(act)
	var overrides: Dictionary = own.get("phase_overrides", {})
	own = own.merged(overrides.get(str(phase), {}), true)
	var exact: bool = own["lock_mood"] or phase == int(own["anchor_phase"])
	var base: Dictionary = own if exact else data()["phases"][phase]
	var sun: Array = base["sun"]
	var result := {
		"sun": Vector3(sun[0], sun[1], sun[2]),
		"ambient_energy": float(base["ambient_energy"]),
		"fog_density": float(own["fog_density"]),
		"glow_intensity": float(own["glow_intensity"]),
		"glow_bloom": float(own["glow_bloom"]),
		"water_color": Color.html(own["water_color"]),
		"shallow_color": Color.html(own["shallow_color"]),
	}
	for key in COLORS:
		result[key] = Color.html(base[key]).lerp(Color.html(own[key]), ACT_SHARE[phase])
	return result
