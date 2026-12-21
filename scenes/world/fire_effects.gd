extends Node3D
## Burning places for the Night of Fire (Act 4). One child group per fire: rising flames, dark smoke,
## sparks, and a flickering warm light. Built from code (no assets), so it works in the grey box.
## `SegmentRunner` adds one of these as the node "Fire" when a part has a "fire" list in
## data/segments/act4.json: [{"at": [tile_x, tile_z], "size": 1.0}, ...]. Fires stand still; the
## flicker only changes light energy, so it costs a few particle systems per fire and nothing else.

const MAX_FIRES := 8  # more than this and the weakest laptops start to drop frames
const FLAME_LIFETIME := 1.1
const SMOKE_LIFETIME := 4.5
const EMBER_LIFETIME := 3.2

static var _soft_texture: GradientTexture2D

var _lights: Array[OmniLight3D] = []
var _base_energy: Array[float] = []
var _offsets: Array[float] = []
var _time := 0.0


## Builds the fires listed in `sources` (see the header); entries past MAX_FIRES are ignored.
func setup(sources: Array) -> void:
	for i in mini(sources.size(), MAX_FIRES):
		var source: Dictionary = sources[i]
		var at: Array = source["at"]
		add_fire(Vector3(float(at[0]), 0.0, float(at[1])), float(source.get("size", 1.0)))


func add_fire(pos: Vector3, size: float) -> void:
	var fire := Node3D.new()
	fire.name = "Fire%d" % get_child_count()
	fire.position = pos
	add_child(fire)
	fire.add_child(_flames(size))
	fire.add_child(_smoke(size))
	fire.add_child(_embers(size))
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
	var particles := _particles(22, FLAME_LIFETIME, size)
	particles.position.y = 0.45 * size  # above the ground, so the flat sprites do not cut into it
	var process := _process_material(size * 0.35, Vector3(0, 0.7, 0), 1.4 * size, 2.6 * size, 12.0)
	process.scale_min = 0.7 * size
	process.scale_max = 1.2 * size
	process.scale_curve = _curve_texture([Vector2(0.0, 0.6), Vector2(0.25, 1.0), Vector2(1.0, 0.1)])
	process.color_ramp = _gradient_texture(
		[0.0, 0.35, 1.0],
		[Color(1.0, 0.72, 0.28, 0.9), Color(1.0, 0.4, 0.08, 0.7), Color(0.4, 0.07, 0.03, 0.0)]
	)
	particles.process_material = process
	particles.draw_pass_1 = _quad(Vector2(0.9, 1.7) * size, _material(BaseMaterial3D.BLEND_MODE_ADD, Color.WHITE))
	return particles


func _smoke(size: float) -> GPUParticles3D:
	var particles := _particles(16, SMOKE_LIFETIME, size)
	particles.position.y = 1.2 * size  # starts above the flames
	var process := _process_material(size * 0.5, Vector3(0.12, 0.25, 0), 0.9 * size, 1.5 * size, 20.0)
	process.scale_min = 1.6 * size
	process.scale_max = 2.6 * size
	process.scale_curve = _curve_texture([Vector2(0.0, 0.5), Vector2(1.0, 1.6)])
	process.color_ramp = _gradient_texture(
		[0.0, 0.25, 1.0],
		[Color(0.1, 0.09, 0.09, 0.0), Color(0.13, 0.12, 0.12, 0.5), Color(0.2, 0.19, 0.19, 0.0)]
	)
	particles.process_material = process
	particles.draw_pass_1 = _quad(Vector2(1.6, 1.6) * size, _material(BaseMaterial3D.BLEND_MODE_MIX, Color.WHITE))
	return particles


func _embers(size: float) -> GPUParticles3D:
	var particles := _particles(18, EMBER_LIFETIME, size)
	var process := _process_material(size * 0.4, Vector3(0.1, 0.1, 0), 2.0 * size, 4.0 * size, 35.0)
	process.scale_min = 0.5
	process.scale_max = 1.0
	process.color_ramp = _gradient_texture(
		[0.0, 0.6, 1.0],
		[Color(1.0, 0.75, 0.3, 1.0), Color(1.0, 0.4, 0.1, 0.8), Color(0.6, 0.1, 0.05, 0.0)]
	)
	particles.process_material = process
	particles.draw_pass_1 = _quad(Vector2(0.12, 0.12), _material(BaseMaterial3D.BLEND_MODE_ADD, Color.WHITE))
	return particles


func _particles(amount: int, lifetime: float, size: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime  # already burning when the part starts, not lighting up in front of the player
	particles.visibility_aabb = AABB(Vector3(-6, -1, -6) * size, Vector3(12, 14, 12) * size)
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
	return process


func _material(blend: BaseMaterial3D.BlendMode, tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = blend
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = tint
	material.albedo_texture = _soft()
	return material


func _quad(extent: Vector2, material: Material) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = extent
	quad.material = material
	return quad


## A soft round blob (opaque centre, clear edge), shared by every particle.
func _soft() -> GradientTexture2D:
	if _soft_texture == null:
		var gradient := Gradient.new()
		gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		_soft_texture = GradientTexture2D.new()
		_soft_texture.gradient = gradient
		_soft_texture.fill = GradientTexture2D.FILL_RADIAL
		_soft_texture.fill_from = Vector2(0.5, 0.5)
		_soft_texture.fill_to = Vector2(0.5, 0.0)
		_soft_texture.width = 64
		_soft_texture.height = 64
	return _soft_texture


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
