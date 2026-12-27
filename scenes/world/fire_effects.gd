extends Node3D
## Burning places for the Night of Fire (Act 4). One child group per fire: torn flames, dark smoke lit from
## below, sparks, a flickering warm light, and on the ground charred timbers in a bed of ash and embers with
## flakes of ash coming down. Built from code and three small shaders, in Act 4's own colours.
## `SegmentRunner` adds one of these as the node "Fire" when a part has a "fire" list in
## data/segments/act4.json: [{"at": [tile_x, tile_z], "size": 1.0}, ...]. Fires stand still; the
## flicker only changes light energy. The graphics level sets how much burns (TIERS) and may change mid-scene.

const GraphicsQuality := preload("res://scenes/world/graphics_quality.gd")
const FLAME_SHADER := preload("res://scenes/world/flame.gdshader")
const SMOKE_SHADER := preload("res://scenes/world/smoke.gdshader")
const BED_SHADER := preload("res://scenes/world/ash_bed.gdshader")
const CHAR := preload("res://scenes/props/materials/char.tres")
const ASH_TEXTURE := preload("res://art/textures/ash/albedo.png")

const MAX_FIRES := 8  # more than this and the weakest laptops start to drop frames
const FLAME_LIFETIME := 1.1
const SMOKE_LIFETIME := 4.5
const EMBER_LIFETIME := 2.6
const ASH_LIFETIME := 5.0
## Particles per fire on Low, Medium and High. Low keeps under the 56 that every level had before; its light stays,
## because the player finds the way by it. Swirling sparks and the one shadow (High, first fire) are extras.
const TIERS: Array[Dictionary] = [
	{"flames": 12, "smoke": 8, "embers": 8, "ash": 0, "swirl": false, "shadow": false},
	{"flames": 20, "smoke": 14, "embers": 18, "ash": 10, "swirl": true, "shadow": false},
	{"flames": 28, "smoke": 20, "embers": 30, "ash": 20, "swirl": true, "shadow": true},
]

static var _noise: NoiseTexture2D
static var _materials := {}  # every fire shares these

var _lights: Array[OmniLight3D] = []
var _base_energy: Array[float] = []
var _offsets: Array[float] = []
var _time := 0.0


func _ready() -> void:
	add_to_group("graphics_listeners")  # the pause menu calls apply_graphics() on the group


## Builds the fires listed in `sources` (see the header); entries past MAX_FIRES are ignored.
func setup(sources: Array) -> void:
	for i in mini(sources.size(), MAX_FIRES):
		var source: Dictionary = sources[i]
		var at: Array = source["at"]
		add_fire(Vector3(float(at[0]), 0.0, float(at[1])), float(source.get("size", 1.0)))
	apply_graphics()


func add_fire(pos: Vector3, size: float) -> void:
	var fire := Node3D.new()
	fire.name = "Fire%d" % get_child_count()
	fire.position = pos
	add_child(fire)
	fire.add_child(_flames(size))
	fire.add_child(_smoke(size))
	fire.add_child(_embers(size))
	fire.add_child(_ground(size, hash(pos)))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.18)
	light.position.y = 1.4 * size
	light.omni_range = 11.0 * size
	light.omni_attenuation = 1.3
	light.light_energy = 3.0 * size
	light.shadow_enabled = false  # a shadow per fire is the first thing to cost frames
	fire.add_child(light)
	_lights.append(light)
	_base_energy.append(light.light_energy)
	_offsets.append(float(get_child_count()) * 1.7)  # each fire flickers out of step with the others


## Sets how much burns for the saved graphics level (or for `for_level`: tests, screenshots).
func apply_graphics(for_level := -1) -> void:
	var level := GraphicsQuality.level() if for_level < 0 else for_level
	var tier := TIERS[clampi(level, 0, TIERS.size() - 1)]
	for fire in get_children():
		for part: String in ["flames", "smoke", "embers", "ash"]:
			var particles: GPUParticles3D = fire.find_child(part.capitalize(), true, false)
			particles.visible = tier[part] > 0
			particles.emitting = tier[part] > 0
			var amount := maxi(tier[part], 1)
			if particles.amount != amount:  # setting it restarts the particles
				particles.amount = amount
		(fire.get_node("Embers") as GPUParticles3D).process_material.turbulence_enabled = tier["swirl"]
	for i in _lights.size():
		_lights[i].shadow_enabled = tier["shadow"] and i == 0


func light_count() -> int:
	return _lights.size()


## The flicker of a flame: a number between 0.56 and 1.0 that wanders quickly and never stops.
static func flicker(t: float) -> float:
	return 0.78 + 0.14 * sin(t) + 0.08 * sin(t * 2.7 + 1.3)


func _process(delta: float) -> void:
	_time += delta
	for i in _lights.size():
		_lights[i].light_energy = _base_energy[i] * flicker(_time * 9.0 + _offsets[i])


func _flames(size: float) -> GPUParticles3D:
	var particles := _particles("Flames", FLAME_LIFETIME, size)
	particles.position.y = 0.55 * size
	var process := _process_material(size * 0.45, Vector3(0.15, 0.7, 0), 0.5 * size, 1.3 * size, 10.0)
	process.scale_min = 0.6
	process.scale_max = 1.25
	process.scale_curve = _curve_texture([Vector2(0.0, 0.55), Vector2(0.25, 1.0), Vector2(1.0, 0.55)])
	process.color_ramp = _gradient_texture([0.0, 0.12, 0.7, 1.0], [Color(1, 1, 1, 0), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	particles.process_material = process
	particles.draw_pass_1 = _quad(Vector2(1.0, 1.9) * size, _shader_material(FLAME_SHADER))
	return particles


func _smoke(size: float) -> GPUParticles3D:
	var particles := _particles("Smoke", SMOKE_LIFETIME, size)
	particles.position.y = 1.5 * size  # starts above the flames
	var process := _process_material(size * 0.45, Vector3(0.22, 0.22, 0.05), 0.9 * size, 1.5 * size, 16.0)
	process.scale_min = 0.8
	process.scale_max = 1.3
	process.scale_curve = _curve_texture([Vector2(0.0, 0.45), Vector2(1.0, 1.9)])
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.color_ramp = _gradient_texture(
		[0.0, 0.15, 0.50, 1.0],
		[Color(0.055, 0.050, 0.050, 0.0), Color(0.060, 0.054, 0.054, 0.58), Color(0.080, 0.073, 0.073, 0.34), Color(0.10, 0.092, 0.092, 0.0)]
	)
	particles.process_material = process
	particles.draw_pass_1 = _quad(Vector2(2.6, 2.6) * size, _shader_material(SMOKE_SHADER))
	return particles


## Sparks: short streaks along their path, not dots.
func _embers(size: float) -> GPUParticles3D:
	var particles := _particles("Embers", EMBER_LIFETIME, size)
	particles.position.y = 0.5 * size
	particles.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var process := _process_material(size * 0.4, Vector3(0.3, 0.1, 0), 1.6 * size, 3.6 * size, 28.0)
	process.scale_min = 0.5
	process.scale_max = 1.1
	process.turbulence_noise_strength = 1.2
	process.turbulence_noise_scale = 3.0
	process.turbulence_influence_min = 0.04
	process.turbulence_influence_max = 0.12
	process.color_ramp = _gradient_texture(
		[0.0, 0.5, 1.0],
		[Color(1.0, 0.70, 0.34, 1.0), Color(0.88, 0.42, 0.13, 0.9), Color(0.35, 0.10, 0.05, 0.0)]
	)
	particles.process_material = process
	particles.draw_pass_1 = _quad(Vector2(0.022, 0.11), _flat_material("spark"))
	return particles


## What the fire stands on: a ragged bed of ash, fallen timbers, and ash coming down around it.
func _ground(size: float, seed_value: int) -> Node3D:
	var ground := Node3D.new()
	ground.name = "Ground"
	var bed := MeshInstance3D.new()
	bed.name = "Bed"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 4.2 * size
	plane.material = _shader_material(BED_SHADER)
	bed.mesh = plane
	bed.position.y = 0.07  # clear of the floors laid on the ground
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(bed)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pile := SurfaceTool.new()  # one mesh, so a fire's timbers are one draw call
	for i in 5:
		var beam := BoxMesh.new()
		beam.size = Vector3(rng.randf_range(1.1, 1.9), 0.13, 0.15) * size
		var turn := i * TAU / 5.0 + rng.randf_range(-0.3, 0.3)
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), turn, rng.randf_range(0.15, 0.55)))
		pile.append_from(beam, 0, Transform3D(lean, Vector3(cos(turn) * -0.42, 0.30, sin(turn) * 0.42) * size))
	var timbers := MeshInstance3D.new()
	timbers.name = "Timbers"
	timbers.mesh = pile.commit()
	timbers.material_override = CHAR
	timbers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.add_child(timbers)

	var ash := _particles("Ash", ASH_LIFETIME, size)
	ash.position = Vector3(0.6, 3.2, 0) * size
	var process := _process_material(1.0, Vector3(0.06, -0.10, 0.02), 0.05, 0.25, 180.0)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(2.6, 0.8, 2.6) * size
	process.direction = Vector3(0.4, -1.0, 0.1)
	process.spread = 40.0
	process.initial_velocity_min = 0.35
	process.initial_velocity_max = 0.65
	process.scale_min = 0.5
	process.scale_max = 1.2
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -90.0
	process.angular_velocity_max = 90.0
	process.color_ramp = _gradient_texture([0.0, 0.2, 0.8, 1.0], [Color(0.16, 0.145, 0.13, 0), Color(0.16, 0.145, 0.13, 0.85), Color(0.13, 0.12, 0.11, 0.75), Color(0.1, 0.09, 0.085, 0)])
	ash.process_material = process
	ash.draw_pass_1 = _quad(Vector2(0.06, 0.04), _flat_material("flake"))
	ground.add_child(ash)
	return ground


func _particles(part: String, lifetime: float, size: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = part
	particles.lifetime = lifetime
	particles.preprocess = lifetime  # already burning when the part starts, not lighting up in front of the player
	particles.visibility_aabb = AABB(Vector3(-6, -5, -6) * size, Vector3(12, 18, 12) * size)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


func _process_material(radius: float, gravity: Vector3, speed_min: float, speed_max: float, spread: float) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = radius
	process.direction = Vector3.UP
	process.spread = spread
	process.initial_velocity_min = speed_min
	process.initial_velocity_max = speed_max
	process.gravity = gravity
	process.anim_offset_min = 0.0  # the shaders read this as each sprite's own seed
	process.anim_offset_max = 1.0
	return process


func _shader_material(shader: Shader) -> ShaderMaterial:
	if not _materials.has(shader):
		if _noise == null:
			_noise = NoiseTexture2D.new()
			_noise.width = 128
			_noise.height = 128
			_noise.seamless = true
			_noise.generate_mipmaps = true
			_noise.noise = FastNoiseLite.new()
			_noise.noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			_noise.noise.frequency = 0.028
			_noise.noise.seed = 1177
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("noise", _noise)
		if shader == BED_SHADER:
			material.set_shader_parameter("ash", ASH_TEXTURE)
		_materials[shader] = material
	return _materials[shader]


## Plain coloured scraps: sparks (already turned along their path) and ash flakes (they tumble).
func _flat_material(kind: String) -> StandardMaterial3D:
	if not _materials.has(kind):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		if kind == "flake":
			material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_materials[kind] = material
	return _materials[kind]


func _quad(extent: Vector2, material: Material) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = extent
	quad.material = material
	return quad


func _gradient_texture(offsets: Array, colors: Array) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	gradient.colors = PackedColorArray(colors)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


func _curve_texture(points: Array) -> CurveTexture:
	var curve := Curve.new()
	for point: Vector2 in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture
