extends Node3D
class_name CozyWorldBuilder

## Phase 1 Cozy Slice: Organic non-grid Angkor waterfront (~90x70 m playable loop).
## Builds curving canal terrain, 4 styled vista zones, arched bridge, horizon towers,
## swaying foliage, water level preview, and lantern/boat refs for mood & player scripts.

const WATER_FULL: float = -0.15
const WATER_LOW: float = -0.85
const ESTATE_WALL_POS := Vector3(31.2, 2.2, 2.5)
const ESTATE_WALL_YAW: float = 0.16

# S-curve loop from the Phase 1 Spec: (x, z, canal_width). P1 is moved east and P9 added, because
# the spec's P8 -> P1 curve ran through the market and put the stalls and the spawn under water.
const CANAL_WAYPOINTS: Array[Vector3] = [
	Vector3(-26.0, -12.5,  9.0), # P1 West landing cove
	Vector3(-14.0,   2.0,  7.0), # P2 Village bend
	Vector3(  0.0,   0.0,  6.5), # P3 Bridge throat (origin)
	Vector3( 10.0, -18.0, 14.0), # P4 Lotus moat opening
	Vector3( 24.0,  -8.0,  5.5), # P5 Reed channel behind estate
	Vector3( 18.0,  16.0,  6.0), # P6 South paddy canal
	Vector3( -6.0,  22.0,  6.5), # P7 Sluice return
	Vector3(-28.0,  12.0,  7.5), # P8 West loop return
	Vector3(-23.5,   1.0,  4.6), # P9 Between market and village bend
]

# Palette (Phase 1 Spec Section 5)
const COL_GRASS := Color("#7EA152")
const COL_GRASS_DARK := Color("#6A8E45")
const COL_GRASS_WARM := Color("#91AE5E")
const COL_PADDY_GREEN := Color("#62A44D")
const COL_CLAY_DRY := Color("#B89B73")
const COL_MUD_BED := Color("#4D3E30")
const COL_MUD_BANK := Color("#7C654A")
const COL_SAND := Color("#C9B28B")
const COL_LATERITE := Color("#8E5F47")
const COL_SANDSTONE := Color("#C9B28B")
const COL_THATCH := Color("#B58E58")
const COL_TEAK := Color("#5C402D")
const COL_TEAK_LIGHT := Color("#7D583E")
const COL_WALL_BRICK := Color("#99654B")
const COL_ESTATE_TILE := Color("#C89B42")
const COL_AWNING_1 := Color("#C97A42")
const COL_AWNING_2 := Color("#3F5D73")
const COL_AWNING_3 := Color("#D6A548")
const COL_LANTERN := Color("#FFB85C")
const COL_LOTUS_PINK := Color("#E69EB0")
const COL_LOTUS_CREAM := Color("#F7EDE0")
const COL_LOTUS_PAD := Color("#4C8547")
const COL_LEAF_DEEP := Color("#446F3B")
const COL_LEAF_BRIGHT := Color("#629143")
const COL_LEAF_PALM := Color("#55823F")
const COL_TOWER_MIST := Color("#7E766E")

var lantern_lights: Array[OmniLight3D] = []
var lantern_mats: Array[StandardMaterial3D] = []
var firefly_particles: GPUParticles3D
var day_mote_particles: GPUParticles3D
var vista_spots: Array[Dictionary] = []
var canoe_nodes: Array[Node3D] = []
var sluice_wheel_pos: Vector3 = Vector3(-6.0, 2.2, 22.0)
var shrine_steps_pos: Vector3 = Vector3(6.0, 0.85, -23.5)
var fishing_pier_pos: Vector3 = Vector3(-23.2, 0.55, -10.3)
var culvert_pos: Vector3 = Vector3(26.0, -1.2, -6.4) # Canal bed in front of the marked wall
var spout_pos: Vector3   # Catch-basin under the spout, set when built
var night_cart_pos: Vector3 # On the wheel ruts, set when built
var npc_mae_pos: Vector3 = Vector3(-31.2, 1.0, 1.2)
var npc_pheap_pos: Vector3 = Vector3(-11.2, 1.25, 13.5)
var npc_dyer_pos: Vector3 = Vector3(-33.2, 1.0, -1.8)      # Behind the ochre stall
var npc_lampwright_pos: Vector3 = Vector3(-36.6, 1.0, 0.4) # Behind the gold stall
var hearth_pos: Vector3 = Vector3(-32.2, 1.0, 0.2)
var released_lantern_color: Color = COL_LANTERN
var npc_tasom_pos: Vector3 = Vector3(3.4, 2.95, -29.8)
var _night_cart_node: Node3D
var _is_night_mood: bool = false
var _tally_mat: StandardMaterial3D
var _spout_rings: Array[MeshInstance3D] = []
var _spout_glint: OmniLight3D
var _glint_col: Color = Color.WHITE
var _glint_strength: float = 0.0

var _canal_samples: Array[Vector3] = [] # (x, z, half_width)
var _water_mesh: MeshInstance3D
var _water_mat: ShaderMaterial
var _water_level_full: bool = true
var _water_y: float = WATER_FULL
var _water_target_y: float = WATER_FULL
var _paddy_mats: Array[StandardMaterial3D] = []
var _paddy_water_meshes: Array[MeshInstance3D] = []
var _bobbing_nodes: Array[Dictionary] = []
var _sluice_wheel: Node3D
var _sluice_boards: Node3D
var _rng := RandomNumberGenerator.new()
var _time: float = 0.0
var _foliage_shader: Shader
var _water_shader: Shader
var _mat_cache: Dictionary = {}

# Exposed for player spawn / checks
var spawn_position: Vector3 = Vector3(-34.0, 1.35, -3.5)
var spawn_yaw: float = -1.6 # Facing E across the landing to the bridge; further round puts the camera inside a hut


func _ready() -> void:
	_rng.seed = 1177
	_foliage_shader = load("res://scenes/cozy_slice/cozy_foliage.gdshader")
	_water_shader = load("res://scenes/cozy_slice/cozy_water.gdshader")
	_build_canal_samples()
	_build_terrain()
	_build_water()
	_build_horizon_backdrop()
	_build_arched_bridge()
	_build_zone_a_market_landing()
	_build_zone_b_paddies_and_sluice()
	_build_zone_c_lotus_shrine()
	_build_zone_d_estate_wall()
	_build_culvert_tally()
	_build_estate_spout()
	_build_phase3_npcs_and_night_cart()
	_build_scattered_flora()
	_build_ambient_particles()


func _process(delta: float) -> void:
	_time += delta
	# Smoothly glide water surface when previewing sluice levels [G]
	_water_y = lerp(_water_y, _water_target_y, clampf(delta * 2.2, 0.0, 1.0))
	if _water_mesh:
		_water_mesh.position.y = _water_y
	if _sluice_boards:
		var board_y: float = lerp(-0.55, 0.65, 1.0 - _get_water_t())
		_sluice_boards.position.y = lerp(_sluice_boards.position.y, board_y, clampf(delta * 3.0, 0.0, 1.0))
	if _sluice_wheel:
		var target_rot: float = 0.0 if _water_level_full else PI * 0.9
		_sluice_wheel.rotation.z = lerp(_sluice_wheel.rotation.z, target_rot, clampf(delta * 2.5, 0.0, 1.0))

	_update_clue_cues()

	# Shift paddies green <-> drying clay smoothly with water state
	var wt: float = _get_water_t()
	var target_paddy_col: Color = COL_CLAY_DRY.lerp(COL_PADDY_GREEN, wt)
	for pm in _paddy_mats:
		pm.albedo_color = pm.albedo_color.lerp(target_paddy_col, clampf(delta * 2.0, 0.0, 1.0))
	for pwm in _paddy_water_meshes:
		pwm.visible = wt > 0.25
		pwm.position.y = lerp(pwm.position.y, 1.23 if _water_level_full else 1.12, clampf(delta * 2.0, 0.0, 1.0))

	# Gentle bobbing on canoes & floating lotus lanterns (plus slow lantern drift)
	for item in _bobbing_nodes:
		if item.get("paused", false):
			continue
		var n: Node3D = item["node"]
		var by: float = item["base_y"]
		var ph: float = item["phase"]
		var follow_water: bool = item.get("follow_water", true)
		if item.has("drift_target"):
			var dt: Vector3 = item["drift_target"]
			n.position.x = lerpf(n.position.x, dt.x, clampf(delta * 0.28, 0.0, 1.0))
			n.position.z = lerpf(n.position.z, dt.z, clampf(delta * 0.28, 0.0, 1.0))
		var y_off: float = (_water_y - WATER_FULL) if follow_water else 0.0
		n.position.y = by + y_off + sin(_time * 1.4 + ph) * 0.045
		if item.get("rock", true):
			n.rotation.z = item["base_rot_z"] + sin(_time * 1.05 + ph * 0.7) * 0.025
			n.rotation.x = item["base_rot_x"] + cos(_time * 0.85 + ph * 1.3) * 0.015


func toggle_water_level() -> bool:
	_water_level_full = not _water_level_full
	_water_target_y = WATER_FULL if _water_level_full else WATER_LOW
	return _water_level_full


func is_water_full() -> bool:
	return _water_level_full


func get_water_y() -> float:
	return _water_y


func get_canal_signed_dist(x: float, z: float) -> float:
	return _canal_signed_dist(x, z)


func spawn_released_lantern() -> void:
	var fp := Vector3(6.0 + _rng.randf_range(-1.4, 1.4), _water_y + 0.08, -22.2)
	var fl := Node3D.new()
	fl.position = fp
	add_child(fl)
	_add_cylinder(fl, 0.28, 0.22, 0.05, Vector3.ZERO, _mat(COL_LOTUS_CREAM, 0.65), false)
	_add_lantern(fl, Vector3(0.0, 0.16, 0.0), 2.1, 8.5)
	# Match current dusk/night glow instantly
	var cur_factor: float = 1.0
	if lantern_lights.size() > 0:
		var sample_l: OmniLight3D = lantern_lights[0]
		cur_factor = sample_l.light_energy / maxf(0.01, float(sample_l.get_meta("base_energy", 2.0)))
	var new_l: OmniLight3D = lantern_lights[lantern_lights.size() - 1]
	new_l.light_energy = float(new_l.get_meta("base_energy", 2.1)) * cur_factor
	new_l.visible = cur_factor > 0.06
	new_l.light_color = released_lantern_color
	var new_m: StandardMaterial3D = lantern_mats[lantern_mats.size() - 1]
	new_m.emission_energy_multiplier = lerpf(0.25, 2.8, cur_factor)
	new_m.albedo_color = released_lantern_color
	new_m.emission = released_lantern_color
	_bobbing_nodes.append({
		"node": fl, "base_y": WATER_FULL + 0.08, "phase": _rng.randf() * TAU,
		"base_rot_z": 0.0, "base_rot_x": 0.0, "follow_water": true, "rock": true,
		"drift_target": Vector3(8.5 + _rng.randf_range(-5.5, 5.5), 0.0, -17.5 + _rng.randf_range(-4.0, 3.8)),
	})


func set_canoe_bobbing(canoe: Node3D, enabled: bool) -> void:
	for item in _bobbing_nodes:
		if item["node"] == canoe:
			item["paused"] = not enabled


func update_canoe_base(canoe: Node3D, pos: Vector3, yaw: float) -> void:
	for item in _bobbing_nodes:
		if item["node"] == canoe:
			item["base_y"] = WATER_FULL + 0.04
			item["base_rot_z"] = 0.0
			item["base_rot_x"] = 0.0
	canoe.position = Vector3(pos.x, _water_y + 0.04, pos.z)
	canoe.rotation = Vector3(0.0, yaw, 0.0)


func spawn_ripple(pos: Vector3, max_scale: float = 2.6, col: Color = Color(0.92, 0.98, 0.96, 0.55)) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.42
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position = Vector3(pos.x, _water_y + 0.04, pos.z)
	ring.scale = Vector3(0.4, 0.25, 0.4)
	add_child(ring)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(max_scale, 0.15, max_scale), 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 1.05)
	tw.chain().tween_callback(ring.queue_free)


func spawn_hearth_steam() -> void:
	for i in range(5):
		var puff := MeshInstance3D.new()
		puff.mesh = SphereMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.97, 0.9, 0.5)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = mat
		puff.position = hearth_pos + Vector3(_rng.randf_range(-0.3, 0.3), 0.45, _rng.randf_range(-0.3, 0.3))
		puff.scale = Vector3.ONE * 0.2
		add_child(puff)
		var tw := create_tween().set_parallel(true)
		var wait: float = float(i) * 0.18
		tw.tween_property(puff, "position:y", puff.position.y + 1.8, 1.8).set_delay(wait)
		tw.tween_property(puff, "scale", Vector3.ONE * 0.75, 1.8).set_delay(wait)
		tw.tween_property(mat, "albedo_color:a", 0.0, 1.8).set_delay(wait)
		tw.chain().tween_callback(puff.queue_free)


func _get_water_t() -> float:
	return clampf((_water_y - WATER_LOW) / (WATER_FULL - WATER_LOW), 0.0, 1.0)


func set_lantern_factor(factor: float) -> void:
	for i in range(lantern_lights.size()):
		var l: OmniLight3D = lantern_lights[i]
		var base_e: float = float(l.get_meta("base_energy", 2.0))
		l.light_energy = base_e * factor
		l.visible = factor > 0.06
	for m in lantern_mats:
		m.emission_energy_multiplier = lerpf(0.25, 2.8, factor)
	if firefly_particles:
		firefly_particles.emitting = factor > 0.35
	if day_mote_particles:
		day_mote_particles.emitting = factor < 0.75
	_is_night_mood = factor > 0.55
	if _night_cart_node:
		_night_cart_node.visible = _is_night_mood
		# Disabled bodies leave the physics world, so nobody bumps into an absent cart by day
		_night_cart_node.process_mode = Node.PROCESS_MODE_INHERIT if _is_night_mood else Node.PROCESS_MODE_DISABLED


func is_night_mood() -> bool:
	return _is_night_mood


func _build_phase3_npcs_and_night_cart() -> void:
	var grp := Node3D.new()
	grp.name = "Phase3CharactersAndHooks"
	add_child(grp)

	# 1) Mae Srey — warm mother by the cooking hearth
	var mae_y: float = sample_ground_height(npc_mae_pos.x, npc_mae_pos.z)
	npc_mae_pos = Vector3(npc_mae_pos.x, mae_y, npc_mae_pos.z)
	_add_npc(grp, "MaeSrey", npc_mae_pos, 0.8, Color("#B58058"), Color("#7E493E"), Color("#D8A658"))

	# 2) Pheap — farmer beside curved rice paddies
	var ph_y: float = sample_ground_height(npc_pheap_pos.x, npc_pheap_pos.z)
	npc_pheap_pos = Vector3(npc_pheap_pos.x, ph_y, npc_pheap_pos.z)
	_add_npc(grp, "Pheap", npc_pheap_pos, 0.35, Color("#A9754D"), Color("#526F4C"), Color("#C9B28B"))

	# 3) Old Ta Som — mentor seated/standing near Shrine terrace
	npc_tasom_pos = Vector3(3.4, 2.95, -29.8)
	_add_npc(grp, "TaSom", npc_tasom_pos, -0.45, Color("#A87A56"), Color("#6C5F52"), Color("#DFD5C3"))

	# Two stallholders who barter for fish
	npc_dyer_pos.y = sample_ground_height(npc_dyer_pos.x, npc_dyer_pos.z)
	_add_npc(grp, "ClothDyer", npc_dyer_pos, -0.35, Color("#A9754D"), Color("#3F5D73"), Color("#C97A42"))
	npc_lampwright_pos.y = sample_ground_height(npc_lampwright_pos.x, npc_lampwright_pos.z)
	_add_npc(grp, "LampMaker", npc_lampwright_pos, 0.45, Color("#B58058"), Color("#6C5F52"), Color("#D6A548"))

	# Wheel ruts are there at every hour; the cart stands on them only at dusk and night
	var ruts := Node3D.new()
	ruts.name = "CartRuts"
	grp.add_child(ruts)
	var path: Array[Vector2] = _build_cart_ruts(ruts)
	var at: Vector2 = path[path.size() - 7]
	var ahead: Vector2 = path[path.size() - 1] - at
	night_cart_pos = Vector3(at.x, _mesh_height(at.x, at.y), at.y)
	_night_cart_node = Node3D.new()
	_night_cart_node.name = "NightCart"
	_night_cart_node.position = night_cart_pos
	_night_cart_node.rotation.y = atan2(-ahead.x, -ahead.y)
	_night_cart_node.visible = false
	_night_cart_node.process_mode = Node.PROCESS_MODE_DISABLED
	grp.add_child(_night_cart_node)

	var mat_teak := _mat(COL_TEAK, 0.88)
	var mat_tarp := _mat(Color("#23252B"), 0.97)
	_add_box(_night_cart_node, Vector3(1.85, 0.24, 3.1), Vector3(0.0, 0.72, 0.0), mat_teak, true)
	for sx in [-1.05, 1.05]:
		var wh := _add_cylinder(_night_cart_node, 0.62, 0.62, 0.14, Vector3(sx, 0.62, 0.0), mat_teak, false)
		wh.rotation.z = PI * 0.5
	# Dark cloth over the load, with rounded shapes pushing up from below
	_add_box(_night_cart_node, Vector3(1.95, 0.5, 2.7), Vector3(0.0, 1.05, 0.1), mat_tarp, false)
	for jp in [Vector3(-0.38, 1.38, -0.6), Vector3(0.42, 1.36, -0.35), Vector3(0.0, 1.4, 0.65)]:
		_add_cylinder(_night_cart_node, 0.2, 0.48, 0.3, jp, mat_tarp, false)
	# Hooded lamp, turned low
	_add_lantern(_night_cart_node, Vector3(0.0, 1.0, -1.7), 0.9, 5.5)
	_add_box(_night_cart_node, Vector3(0.4, 0.05, 0.4), Vector3(0.0, 1.2, -1.7), mat_tarp, false)


func _add_npc(parent: Node3D, npc_name: String, pos: Vector3, yaw: float, skin: Color, lower_col: Color, wrap_col: Color) -> void:
	var n := Node3D.new()
	n.name = npc_name
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	var mat_skin := _mat(skin, 0.76)
	var mat_low := _mat(lower_col, 0.88)
	var mat_wrap := _mat(wrap_col, 0.86)
	_add_cylinder(n, 0.2, 0.26, 0.72, Vector3(0.0, 0.36, 0.0), mat_low, true)
	_add_box(n, Vector3(0.42, 0.52, 0.25), Vector3(0.0, 0.96, 0.0), mat_wrap, false)
	var hd := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.165
	sp.height = 0.33
	hd.mesh = sp
	hd.material_override = mat_skin
	hd.position = Vector3(0.0, 1.44, 0.0)
	n.add_child(hd)
	_add_box(n, Vector3(0.28, 0.12, 0.28), Vector3(0.0, 1.56, -0.02), _mat(Color("#2D2522"), 0.86), false)


func set_water_glint(glint_col: Color, strength: float) -> void:
	_glint_col = glint_col
	_glint_strength = strength
	if _water_mat:
		_water_mat.set_shader_parameter("glint_color", glint_col)
		_water_mat.set_shader_parameter("sun_glint_strength", strength)


# --- Spline & terrain height math ---

func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _build_canal_samples() -> void:
	_canal_samples.clear()
	var n: int = CANAL_WAYPOINTS.size()
	var steps: int = 18
	for i in range(n):
		var p0: Vector3 = CANAL_WAYPOINTS[(i - 1 + n) % n]
		var p1: Vector3 = CANAL_WAYPOINTS[i]
		var p2: Vector3 = CANAL_WAYPOINTS[(i + 1) % n]
		var p3: Vector3 = CANAL_WAYPOINTS[(i + 2) % n]
		for s in range(steps):
			var t: float = float(s) / float(steps)
			var pt: Vector3 = _catmull_rom(p0, p1, p2, p3, t)
			_canal_samples.append(Vector3(pt.x, pt.y, pt.z * 0.5))


func _canal_signed_dist(x: float, z: float) -> float:
	var min_edge: float = 9999.0
	for s in _canal_samples:
		var dx: float = x - s.x
		var dz: float = z - s.y
		var d: float = sqrt(dx * dx + dz * dz) - s.z
		if d < min_edge:
			min_edge = d
	# Widen Lotus Moat basin seamlessly around (+10, -18)
	var ldx: float = (x - 8.5) / 10.5
	var ldz: float = (z - (-18.0)) / 8.0
	var lotus_d: float = (sqrt(ldx * ldx + ldz * ldz) - 1.0) * 8.0
	return _smooth_min(min_edge, lotus_d, 3.2)


func _smooth_min(a: float, b: float, k: float) -> float:
	var h: float = maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


func _fbm_hill(x: float, z: float) -> float:
	return (
		sin(x * 0.09 + 0.4) * cos(z * 0.08 - 0.3) * 0.22
		+ sin(x * 0.21 - z * 0.16) * 0.09
		+ cos(x * 0.05 + z * 0.07) * 0.16
	)


func _smoothstep(e0: float, e1: float, x: float) -> float:
	var t: float = clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func sample_ground_height(x: float, z: float) -> float:
	var edge: float = _canal_signed_dist(x, z)
	# Default ground tier
	var land_h: float = 1.2 + _fbm_hill(x, z) * 0.65

	# Landing gently dips to +0.4 m beach by West cove (-29, -8)
	var landing_w: float = 1.0 - _smoothstep(4.5, 11.0, Vector2(x - (-27.0), z - (-6.5)).length())
	land_h = lerpf(land_h, 0.48, landing_w * 0.85)

	# Zone C Shrine high plateau around (+6, -30) -> +2.8 m
	var shrine_d: float = Vector2((x - 6.0) * 0.85, (z - (-31.0))).length()
	var shrine_w: float = 1.0 - _smoothstep(5.5, 10.5, shrine_d)
	land_h = lerpf(land_h, 2.75, shrine_w)

	# Zone D Estate terrace around (+36, +5) -> +2.35 m
	var est_d: float = Vector2((x - 38.0) * 0.72, (z - 4.0) * 0.75).length()
	var est_w: float = 1.0 - _smoothstep(7.0, 13.0, est_d)
	land_h = lerpf(land_h, 2.35, est_w)

	# Carve smooth S-curve canal bed (-1.4 m) & sloped muddy bank
	var bank_t: float = _smoothstep(-1.1, 2.5, edge)
	var h: float = lerpf(-1.4, land_h, bank_t)

	# Keep inner bridge approaches nice and flush around (0, ±6.5)
	var br_n: float = 1.0 - _smoothstep(2.0, 5.2, Vector2(x, z + 6.8).length())
	var br_s: float = 1.0 - _smoothstep(2.0, 5.2, Vector2(x, z - 6.8).length())
	h = lerpf(h, 1.25, maxf(br_n, br_s) * 0.8)

	# Rolling jungle rim outside playable 90x70 m area so horizons feel cradled
	var norm_r: float = Vector2(x / 46.0, z / 38.0).length()
	if norm_r > 0.96:
		var rim_t: float = _smoothstep(0.96, 1.42, norm_r)
		var rim_bump: float = 2.8 + sin(x * 0.08) * 1.4 + cos(z * 0.09) * 1.3
		h += rim_t * rim_bump

	return h


# --- Terrain & water builders ---

func _build_terrain() -> void:
	var half_x: float = 64.0
	var half_z: float = 52.0
	var nx: int = 128
	var nz: int = 104
	var dx: float = (half_x * 2.0) / float(nx)
	var dz: float = (half_z * 2.0) / float(nz)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iz in range(nz):
		for ix in range(nx):
			var x0: float = -half_x + float(ix) * dx
			var z0: float = -half_z + float(iz) * dz
			var x1: float = x0 + dx
			var z1: float = z0 + dz

			var p00 := Vector3(x0, sample_ground_height(x0, z0), z0)
			var p10 := Vector3(x1, sample_ground_height(x1, z0), z0)
			var p01 := Vector3(x0, sample_ground_height(x0, z1), z1)
			var p11 := Vector3(x1, sample_ground_height(x1, z1), z1)

			var c00: Color = _terrain_color(p00)
			var c10: Color = _terrain_color(p10)
			var c01: Color = _terrain_color(p01)
			var c11: Color = _terrain_color(p11)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c10); st.add_vertex(p10)
			st.set_color(c01); st.add_vertex(p01)

			st.set_color(c10); st.add_vertex(p10)
			st.set_color(c11); st.add_vertex(p11)
			st.set_color(c01); st.add_vertex(p01)

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()

	var body := StaticBody3D.new()
	body.name = "Terrain"
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.94
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


func _terrain_color(p: Vector3) -> Color:
	var n: float = sin(p.x * 0.19) * cos(p.z * 0.17) * 0.5 + 0.5
	var grass: Color = COL_GRASS_DARK.lerp(COL_GRASS_WARM, n)

	# Submerged mud & shoreline gradient
	if p.y < -0.6:
		return COL_MUD_BED.lerp(COL_MUD_BANK, _smoothstep(-1.35, -0.6, p.y))
	if p.y < 0.35:
		var landing_w: float = 1.0 - _smoothstep(4.5, 11.0, Vector2(p.x + 27.0, p.z + 6.5).length())
		var bank_c: Color = COL_MUD_BANK.lerp(COL_SAND, landing_w * 0.8)
		return bank_c.lerp(grass, _smoothstep(-0.2, 0.35, p.y))

	var col: Color = grass
	# Sandy market plaza around (-31, -3)
	var mkt_w: float = 1.0 - _smoothstep(4.0, 9.5, Vector2(p.x + 31.0, p.z + 3.0).length())
	col = col.lerp(COL_SAND.darkened(0.08), mkt_w * 0.72)

	# Laterite soil near Shrine terrace (+6, -31) & Estate wall (+28, +4)
	var shr_w: float = 1.0 - _smoothstep(4.0, 9.0, Vector2(p.x - 6.0, p.z + 31.0).length())
	col = col.lerp(COL_LATERITE.lightened(0.12), shr_w * 0.65)
	var est_w: float = 1.0 - _smoothstep(3.5, 9.0, Vector2(p.x - 36.0, p.z - 4.0).length())
	col = col.lerp(COL_LEAF_DEEP.lightened(0.16), est_w * 0.55)

	# Cozy packed dirt walking trail looping around village & bridge
	var trail_d: float = minf(
		absf(p.x + 28.0 + sin(p.z * 0.14) * 3.0) - 0.8,
		absf(p.z - 6.5 + sin(p.x * 0.12) * 1.6) - 0.9
	)
	if p.x > -34.0 and p.x < 16.0 and p.z > -16.0 and p.z < 20.0:
		var tr_w: float = 1.0 - _smoothstep(0.0, 1.4, trail_d)
		col = col.lerp(COL_SAND.darkened(0.14), tr_w * 0.38)

	return col


func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(96.0, 76.0)
	plane.subdivide_width = 72
	plane.subdivide_depth = 56
	_water_mesh = MeshInstance3D.new()
	_water_mesh.name = "CanalWaterMesh"
	_water_mesh.mesh = plane
	_water_mesh.position = Vector3(0.0, WATER_FULL, -2.0)

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = _water_shader
	_water_mesh.material_override = _water_mat
	add_child(_water_mesh)


# --- Backdrop: Iconic Angkor towers & misty jungle ---

func _build_horizon_backdrop() -> void:
	var grp := Node3D.new()
	grp.name = "HorizonBackdrop"
	add_child(grp)

	var mat_tower := _mat(COL_TOWER_MIST, 0.98)
	var mat_tower_base := _mat(COL_TOWER_MIST.darkened(0.12), 0.98)

	# Angkor-inspired 5-tower silhouette in NE vista (+48, 0, -125)
	var center := Vector3(46.0, 0.0, -124.0)
	var base := _add_box(grp, Vector3(58.0, 10.0, 26.0), center + Vector3(0.0, 4.0, 0.0), mat_tower_base, false)
	base.rotation.y = -0.34
	var tower_specs: Array[Array] = [
		[Vector3(0.0, 9.0, 0.0), 11.0, 34.0],    # Central sanctuary prang
		[Vector3(-15.0, 9.0, 2.0), 7.5, 22.0],
		[Vector3(15.0, 9.0, -2.0), 7.5, 22.0],
		[Vector3(-25.0, 9.0, 5.0), 6.2, 16.0],
		[Vector3(25.0, 9.0, -5.0), 6.2, 16.0],
	]
	for ts in tower_specs:
		var t_pos: Vector3 = center + (ts[0] as Vector3).rotated(Vector3.UP, -0.34)
		_build_corbelled_prang(grp, t_pos, ts[1], ts[2], mat_tower)

	# Soft jungle treeline silhouettes wrapping outer hills
	var far_leaf_mat := _mat(COL_LEAF_DEEP.darkened(0.18), 0.96)
	for i in range(44):
		var ang: float = (float(i) / 44.0) * TAU
		var rx: float = 56.0 + _rng.randf_range(2.0, 16.0)
		var rz: float = 46.0 + _rng.randf_range(2.0, 14.0)
		var p := Vector3(cos(ang) * rx, 0.0, sin(ang) * rz)
		p.y = maxf(1.5, sample_ground_height(p.x, p.z)) - 0.5
		var rad: float = _rng.randf_range(4.5, 9.0)
		var puff := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = rad
		sp.height = rad * 1.45
		sp.radial_segments = 10
		sp.rings = 6
		puff.mesh = sp
		puff.material_override = far_leaf_mat
		puff.position = p + Vector3(0.0, rad * 0.65, 0.0)
		grp.add_child(puff)


func _build_corbelled_prang(parent: Node3D, base_pos: Vector3, width: float, total_h: float, mat: Material) -> void:
	var tiers: int = 6
	var cur_y: float = base_pos.y
	for t in range(tiers):
		var frac: float = float(t) / float(tiers)
		var w: float = width * lerpf(1.0, 0.28, pow(frac, 0.85))
		var h: float = (total_h / float(tiers)) * lerpf(1.3, 0.72, frac)
		_add_box(parent, Vector3(w, h, w), Vector3(base_pos.x, cur_y + h * 0.5, base_pos.z), mat, false)
		cur_y += h * 0.92
	var finial := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.2
	cone.bottom_radius = width * 0.16
	cone.height = total_h * 0.14
	finial.mesh = cone
	finial.material_override = mat
	finial.position = Vector3(base_pos.x, cur_y + cone.height * 0.35, base_pos.z)
	parent.add_child(finial)


# --- Center Origin: Arched Timber Bridge (0, +2.6, 0) ---

func _build_arched_bridge() -> void:
	var grp := Node3D.new()
	grp.name = "ArchedBridge"
	add_child(grp)

	var mat_teak := _mat(COL_TEAK, 0.86)
	var mat_deck := _mat(COL_TEAK_LIGHT, 0.84)
	var length: float = 13.6
	var width: float = 3.2
	var segs: int = 16

	# Walkable curved bridge deck using Box planks + smooth arch collision
	var deck_body := StaticBody3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var z0: float = lerpf(-length * 0.5, length * 0.5, t0)
		var z1: float = lerpf(-length * 0.5, length * 0.5, t1)
		var y0: float = 1.2 + sin(t0 * PI) * 1.65
		var y1: float = 1.2 + sin(t1 * PI) * 1.65

		var a := Vector3(-width * 0.5, y0, z0)
		var b := Vector3( width * 0.5, y0, z0)
		var c := Vector3(-width * 0.5, y1, z1)
		var d := Vector3( width * 0.5, y1, z1)

		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)

		# Visible plank slab & handrail posts
		var mid_z: float = (z0 + z1) * 0.5
		var mid_y: float = (y0 + y1) * 0.5
		var seg_len: float = sqrt(pow(z1 - z0, 2.0) + pow(y1 - y0, 2.0)) + 0.08
		var pitch: float = -atan2(y1 - y0, z1 - z0)
		var plank := _add_box(grp, Vector3(width, 0.22, seg_len), Vector3(0.0, mid_y - 0.1, mid_z), mat_deck, false)
		plank.rotation.x = pitch

		if i % 2 == 0:
			for sx in [-1.0, 1.0]:
				_add_box(grp, Vector3(0.16, 1.05, 0.16), Vector3(sx * (width * 0.5 - 0.12), y0 + 0.48, z0), mat_teak, false)

		# Side rails
		for sx in [-1.0, 1.0]:
			var rail := _add_box(grp, Vector3(0.12, 0.12, seg_len), Vector3(sx * (width * 0.5 - 0.12), mid_y + 0.92, mid_z), mat_teak, false)
			rail.rotation.x = pitch

	st.generate_normals()
	var col := CollisionShape3D.new()
	col.shape = st.commit().create_trimesh_shape()
	deck_body.add_child(col)
	grp.add_child(deck_body)

	# Bridge support pilings down into canal bed
	for sx in [-1.3, 1.3]:
		for pz in [-3.4, 3.4]:
			_add_box(grp, Vector3(0.28, 3.8, 0.28), Vector3(sx, 0.2, pz), mat_teak, false)

	# Hanging corner lanterns at peak & entrances
	for lp in [
		Vector3(-1.48, 2.45, -6.2), Vector3(1.48, 2.45, -6.2),
		Vector3(-1.48, 3.92, 0.0), Vector3(1.48, 3.92, 0.0),
		Vector3(-1.48, 2.45, 6.2), Vector3(1.48, 2.45, 6.2),
	]:
		_add_lantern(grp, lp, 2.4, 11.0)


# --- Zone A: Market Landing & Stilt Village ---

func _build_zone_a_market_landing() -> void:
	var grp := Node3D.new()
	grp.name = "ZoneA_MarketLanding"
	add_child(grp)

	var mat_teak := _mat(COL_TEAK, 0.88)
	var mat_deck := _mat(COL_TEAK_LIGHT, 0.85)
	var mat_sand := _mat(COL_SANDSTONE, 0.9)

	# Stepped stone landing + jutting wooden pier into West cove (-29, -9)
	for s in range(4):
		var y: float = 0.55 - float(s) * 0.28
		var step := _add_box(grp, Vector3(3.4, 0.34, 1.1), Vector3(-31.8 + float(s) * 0.9, y, -7.2 - float(s) * 0.55), mat_sand, true)
		step.rotation.y = -0.58

	var pier_root := Node3D.new()
	pier_root.position = Vector3(-28.0, 0.35, -8.5)
	pier_root.rotation.y = -0.35
	grp.add_child(pier_root)
	_add_box(pier_root, Vector3(7.6, 0.22, 2.8), Vector3(1.4, 0.0, 0.0), mat_deck, true)
	for px in [-1.8, 1.2, 4.4]:
		for pz in [-1.15, 1.15]:
			_add_box(pier_root, Vector3(0.24, 2.5, 0.24), Vector3(px, -0.95, pz), mat_teak, false)
	# Pier lantern post
	_add_box(pier_root, Vector3(0.16, 2.7, 0.16), Vector3(4.9, 1.35, -1.1), mat_teak, false)
	_add_lantern(pier_root, Vector3(4.9, 2.55, -0.82), 2.8, 12.0)

	# Vista Bench on pier edge
	var bench := _add_box(pier_root, Vector3(1.7, 0.14, 0.52), Vector3(3.0, 0.48, 0.95), mat_teak, false)
	bench.name = "PierBench"
	vista_spots.append({
		"pos": pier_root.to_global(Vector3(3.0, 0.48, 0.95)),
		"cam_pos": pier_root.to_global(Vector3(2.1, 1.9, 1.35)),
		"cam_target": Vector3(8.0, 2.2, -16.0),
		"fov": 44.0,
		"label": "Market Pier"
	})

	# 2 Gently bobbing moored canoes
	_add_canoe(grp, Vector3(-24.2, WATER_FULL + 0.04, -11.2), 0.52)
	_add_canoe(grp, Vector3(-26.8, WATER_FULL + 0.04, -13.6), -0.25)

	# 4 Staggered Stilt Houses rotated 8° / -12° / 18° / -5°
	_add_stilt_house(grp, Vector3(-39.0, sample_ground_height(-39.0, -7.5), -7.5), deg_to_rad(8.0), 1.05)
	_add_stilt_house(grp, Vector3(-40.5, sample_ground_height(-40.5,  3.5),  3.5), deg_to_rad(-12.0), 0.95)
	_add_stilt_house(grp, Vector3(-35.5, sample_ground_height(-35.5, 11.5), 11.5), deg_to_rad(18.0), 1.0)
	_add_stilt_house(grp, Vector3(-37.0, sample_ground_height(-37.0, -17.5), -17.5), deg_to_rad(-5.0), 0.92)

	# 3 Colorful Market Awnings
	_add_market_stall(grp, Vector3(-33.5, sample_ground_height(-33.5, -1.0), -1.0), -0.35, COL_AWNING_1)
	_add_market_stall(grp, Vector3(-31.0, sample_ground_height(-31.0,  2.8),  2.8), -0.85, COL_AWNING_2)
	_add_market_stall(grp, Vector3(-36.2, sample_ground_height(-36.2,  1.2),  1.2),  0.45, COL_AWNING_3)

	# Massive Banyan Shade Tree overlooking landing
	_add_banyan_tree(grp, Vector3(-34.5, sample_ground_height(-34.5, -11.0), -11.0))

	# Warm Cooking Hearth (ember light + smoke particles)
	hearth_pos.y = sample_ground_height(hearth_pos.x, hearth_pos.z)
	_add_cylinder(grp, 0.65, 0.72, 0.26, hearth_pos + Vector3(0.0, 0.13, 0.0), _mat(COL_LATERITE, 0.95), false)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color("#FF7B38")
	ember_mat.emission_enabled = true
	ember_mat.emission = Color("#FF8833")
	ember_mat.emission_energy_multiplier = 2.6
	_add_cylinder(grp, 0.36, 0.42, 0.16, hearth_pos + Vector3(0.0, 0.24, 0.0), ember_mat, false)
	lantern_mats.append(ember_mat)
	var fire_light := OmniLight3D.new()
	fire_light.position = hearth_pos + Vector3(0.0, 0.75, 0.0)
	fire_light.light_color = Color("#FF9D4D")
	fire_light.light_energy = 2.2
	fire_light.omni_range = 8.5
	fire_light.set_meta("base_energy", 2.2)
	grp.add_child(fire_light)
	lantern_lights.append(fire_light)
	_add_smoke_plume(grp, hearth_pos + Vector3(0.0, 0.45, 0.0), 0.7, 3.6)


func _add_stilt_house(parent: Node3D, pos: Vector3, yaw: float, sc: float) -> void:
	var h := Node3D.new()
	h.position = pos
	h.rotation.y = yaw
	h.scale = Vector3.ONE * sc
	parent.add_child(h)

	var mat_teak := _mat(COL_TEAK, 0.88)
	var mat_wall := _mat(Color("#8F6E4A"), 0.92)
	var mat_thatch := _mat(COL_THATCH, 0.95)
	var mat_win := _emissive_lantern_mat(Color("#FFCA7A"), 0.9)

	# 6 Stilts
	for sx in [-2.0, 0.0, 2.0]:
		for sz in [-1.5, 1.5]:
			_add_box(h, Vector3(0.24, 2.3, 0.24), Vector3(sx, 0.95, sz), mat_teak, true)

	# Raised floor platform & woven walls
	_add_box(h, Vector3(5.0, 0.24, 4.0), Vector3(0.0, 2.05, 0.0), mat_teak, true)
	_add_box(h, Vector3(4.2, 2.1, 3.1), Vector3(0.0, 3.15, 0.0), mat_wall, true)

	# Glowing tiny shutter windows
	_add_box(h, Vector3(0.62, 0.52, 0.08), Vector3(-0.9, 3.2, 1.56), mat_win, false)
	_add_box(h, Vector3(0.62, 0.52, 0.08), Vector3( 0.9, 3.2, -1.56), mat_win, false)

	# Sloped golden-thatch gable roof
	var roof_l := _add_box(h, Vector3(5.6, 0.22, 2.8), Vector3(0.0, 4.78, -0.98), mat_thatch, false)
	roof_l.rotation.x = 0.52
	var roof_r := _add_box(h, Vector3(5.6, 0.22, 2.8), Vector3(0.0, 4.78,  0.98), mat_thatch, false)
	roof_r.rotation.x = -0.52
	_add_box(h, Vector3(5.75, 0.26, 0.34), Vector3(0.0, 5.45, 0.0), mat_teak, false)

	# Front ladder
	var ladder := _add_box(h, Vector3(0.75, 2.6, 0.14), Vector3(0.0, 1.05, 2.5), mat_teak, false)
	ladder.rotation.x = -0.35

	# Eave lantern
	_add_lantern(h, Vector3(1.85, 3.65, 1.85), 1.6, 7.5)


func _add_market_stall(parent: Node3D, pos: Vector3, yaw: float, awning_col: Color) -> void:
	var s := Node3D.new()
	s.position = pos
	s.rotation.y = yaw
	parent.add_child(s)

	var mat_teak := _mat(COL_TEAK, 0.88)
	var mat_table := _mat(COL_TEAK_LIGHT, 0.85)
	var mat_awn := _foliage_mat(awning_col, 0.05, 1.8, 0.05)

	for px in [-1.5, 1.5]:
		for pz in [-0.9, 0.9]:
			_add_box(s, Vector3(0.12, 2.35 if pz < 0.0 else 1.95, 0.12), Vector3(px, 1.05, pz), mat_teak, false)

	var roof := _add_box(s, Vector3(3.4, 0.08, 2.45), Vector3(0.0, 2.18, 0.0), mat_awn, false)
	roof.rotation.x = -0.22
	_add_box(s, Vector3(2.9, 0.14, 1.1), Vector3(0.0, 0.82, 0.1), mat_table, true)

	# Stacked baskets & clay jars
	_add_cylinder(s, 0.24, 0.18, 0.34, Vector3(-0.85, 1.05, 0.1), _mat(COL_THATCH, 0.9), false)
	_add_cylinder(s, 0.2, 0.16, 0.42, Vector3(0.75, 1.08, 0.15), _mat(COL_LATERITE, 0.78), false)
	_add_cylinder(s, 0.18, 0.22, 0.24, Vector3(0.1, 1.01, 0.12), _mat(COL_AWNING_3, 0.9), false)


func _add_banyan_tree(parent: Node3D, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	parent.add_child(t)

	var mat_bark := _mat(Color("#5E4836"), 0.95)
	var mat_leaf_a := _foliage_mat(COL_LEAF_DEEP, 0.06, 1.1, 0.1)
	var mat_leaf_b := _foliage_mat(COL_LEAF_BRIGHT, 0.09, 1.35, 0.1)

	# Spreading trunk + hanging root props
	_add_cylinder(t, 0.95, 1.55, 4.4, Vector3(0.0, 2.1, 0.0), mat_bark, true)
	for i in range(5):
		var a: float = float(i) * TAU / 5.0 + 0.3
		var br := _add_cylinder(t, 0.22, 0.48, 3.8, Vector3(cos(a) * 1.4, 3.6, sin(a) * 1.4), mat_bark, false)
		br.rotation.z = -cos(a) * 0.62
		br.rotation.x = sin(a) * 0.62
		var rt := _add_cylinder(t, 0.06, 0.08, 3.8, Vector3(cos(a) * 2.55, 1.9, sin(a) * 2.55), mat_bark, false)
		rt.rotation.z = cos(a) * 0.08

	# Layered lush painterly canopy puffs
	var puffs: Array[Array] = [
		[Vector3(0.0, 5.4, 0.0), 3.4, mat_leaf_a],
		[Vector3(-2.6, 4.9, 1.4), 2.5, mat_leaf_b],
		[Vector3(2.8, 5.0, -1.2), 2.6, mat_leaf_a],
		[Vector3(1.1, 5.8, 2.3), 2.3, mat_leaf_b],
		[Vector3(-1.4, 5.6, -2.5), 2.4, mat_leaf_b],
		[Vector3(0.2, 6.7, 0.3), 2.5, mat_leaf_b],
	]
	for pf in puffs:
		var mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = pf[1]
		sp.height = pf[1] * 1.28
		sp.radial_segments = 14
		sp.rings = 8
		mi.mesh = sp
		mi.material_override = pf[2]
		mi.position = pf[0]
		t.add_child(mi)


func _add_canoe(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = yaw
	parent.add_child(c)

	var mat_hull := _mat(COL_TEAK, 0.8)
	var mat_trim := _mat(COL_TEAK_LIGHT, 0.82)
	_add_box(c, Vector3(4.2, 0.36, 0.92), Vector3(0.0, 0.05, 0.0), mat_hull, false)
	# Tapered prow & stern
	for sx in [-1.0, 1.0]:
		var tip := _add_box(c, Vector3(0.95, 0.42, 0.56), Vector3(sx * 2.25, 0.14, 0.0), mat_hull, false)
		tip.rotation.z = sx * 0.28
	_add_box(c, Vector3(0.55, 0.08, 0.82), Vector3(-0.7, 0.2, 0.0), mat_trim, false)
	_add_box(c, Vector3(0.55, 0.08, 0.82), Vector3( 0.7, 0.2, 0.0), mat_trim, false)

	_bobbing_nodes.append({
		"node": c, "base_y": pos.y, "phase": _rng.randf() * TAU,
		"base_rot_z": 0.0, "base_rot_x": 0.0, "follow_water": true, "rock": true
	})
	canoe_nodes.append(c)


# --- Zone B: Curved Rice Paddies & Sluice Gate House ---

func _build_zone_b_paddies_and_sluice() -> void:
	var grp := Node3D.new()
	grp.name = "ZoneB_PaddiesAndSluice"
	add_child(grp)

	# 3 Organic curved terraced paddies nestled inside south bend
	var paddy_specs: Array[Array] = [
		[Vector3(-7.0, 1.18, 12.2), Vector2(5.4, 3.6), 0.18],
		[Vector3( 3.2, 1.18, 11.4), Vector2(6.0, 3.8), -0.14],
		[Vector3( 8.8, 1.18, 15.8), Vector2(4.4, 2.9), 0.35],
	]
	var mat_bund := _mat(COL_GRASS_DARK, 0.94)
	var mat_rice := _foliage_mat(Color("#79B848"), 0.16, 1.9, 0.12)

	for ps in paddy_specs:
		var ppos: Vector3 = ps[0]
		var rad: Vector2 = ps[1]
		var rot_y: float = ps[2]
		var pnode := Node3D.new()
		pnode.position = ppos
		pnode.rotation.y = rot_y
		grp.add_child(pnode)

		# Earthen bund rim
		var rim := MeshInstance3D.new()
		var rim_cyl := CylinderMesh.new()
		rim_cyl.top_radius = 1.0
		rim_cyl.bottom_radius = 1.08
		rim_cyl.height = 0.28
		rim_cyl.radial_segments = 24
		rim.mesh = rim_cyl
		rim.scale = Vector3(rad.x + 0.55, 1.0, rad.y + 0.55)
		rim.material_override = mat_bund
		pnode.add_child(rim)

		# Dynamic paddy soil (shifts green <-> dry clay with water level)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = COL_PADDY_GREEN
		pmat.roughness = 0.88
		_paddy_mats.append(pmat)

		var bed := MeshInstance3D.new()
		var bed_cyl := CylinderMesh.new()
		bed_cyl.top_radius = 1.0
		bed_cyl.bottom_radius = 1.0
		bed_cyl.height = 0.32
		bed_cyl.radial_segments = 24
		bed.mesh = bed_cyl
		bed.scale = Vector3(rad.x, 1.0, rad.y)
		bed.position.y = 0.01
		bed.material_override = pmat
		pnode.add_child(bed)

		# Shallow reflective paddy water sheet
		var pw := MeshInstance3D.new()
		var pw_cyl := CylinderMesh.new()
		pw_cyl.top_radius = 0.96
		pw_cyl.bottom_radius = 0.96
		pw_cyl.height = 0.02
		pw_cyl.radial_segments = 20
		pw.mesh = pw_cyl
		pw.scale = Vector3(rad.x, 1.0, rad.y)
		var pw_mat := StandardMaterial3D.new()
		pw_mat.albedo_color = Color(0.45, 0.72, 0.65, 0.42)
		pw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pw_mat.roughness = 0.14
		pw.material_override = pw_mat
		grp.add_child(pw)
		pw.position = Vector3(ppos.x, 1.23, ppos.z)
		pw.rotation.y = rot_y
		_paddy_water_meshes.append(pw)

		# Swaying rice tuft clusters
		for _r in range(28):
			var a: float = _rng.randf() * TAU
			var d: float = sqrt(_rng.randf()) * 0.82
			var rx: float = cos(a) * rad.x * d
			var rz: float = sin(a) * rad.y * d
			var tuft := _add_cylinder(pnode, 0.08, 0.24, _rng.randf_range(0.55, 0.82), Vector3(rx, 0.45, rz), mat_rice, false)
			tuft.rotation.y = _rng.randf() * TAU

	# Sluice Gate House overlooking South canal (-6, +22)
	var gate := Node3D.new()
	gate.position = Vector3(-6.0, 0.0, 22.0)
	grp.add_child(gate)

	var mat_teak := _mat(COL_TEAK, 0.88)
	var mat_deck := _mat(COL_TEAK_LIGHT, 0.84)
	var mat_thatch := _mat(COL_THATCH, 0.95)
	_add_box(gate, Vector3(6.8, 0.3, 3.2), Vector3(0.0, 1.65, 0.0), mat_deck, true)
	for sx in [-2.8, 2.8]:
		for sz in [-1.2, 1.2]:
			_add_box(gate, Vector3(0.32, 4.6, 0.32), Vector3(sx, 1.4, sz), mat_teak, true)
		_add_box(gate, Vector3(0.24, 3.2, 0.24), Vector3(sx, 3.2, -1.2), mat_teak, false)
		_add_box(gate, Vector3(0.24, 3.2, 0.24), Vector3(sx, 3.2,  1.2), mat_teak, false)

	var grl := _add_box(gate, Vector3(7.4, 0.22, 2.5), Vector3(0.0, 4.85, -0.82), mat_thatch, false)
	grl.rotation.x = 0.45
	var grr := _add_box(gate, Vector3(7.4, 0.22, 2.5), Vector3(0.0, 4.85,  0.82), mat_thatch, false)
	grr.rotation.x = -0.45
	_add_lantern(gate, Vector3(2.9, 3.55, -1.45), 2.1, 10.0)

	# Animated sluice boards & giant wheel
	_sluice_boards = Node3D.new()
	_sluice_boards.position = Vector3(0.0, -0.55, 0.0)
	gate.add_child(_sluice_boards)
	for b in range(3):
		_add_box(_sluice_boards, Vector3(4.8, 0.42, 0.2), Vector3(0.0, float(b) * 0.46, 0.0), mat_teak, false)

	_sluice_wheel = Node3D.new()
	_sluice_wheel.position = Vector3(0.0, 2.8, 0.0)
	gate.add_child(_sluice_wheel)
	var torus := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 0.92
	torus.mesh = tm
	torus.rotation.x = PI * 0.5
	torus.material_override = mat_teak
	_sluice_wheel.add_child(torus)
	for k in range(4):
		var sp := _add_box(_sluice_wheel, Vector3(0.14, 1.78, 0.14), Vector3.ZERO, mat_deck, false)
		sp.rotation.z = float(k) * PI * 0.25

	# Stepping stones crossing East narrow bend (+22, +8)
	var stone_mat := _mat(COL_SANDSTONE.darkened(0.08), 0.92)
	for i in range(6):
		var t: float = float(i) / 5.0
		var st_pos := Vector3(lerpf(18.5, 25.0, t), -0.62, lerpf(6.5, 8.8, t) + sin(t * PI) * 0.4)
		_add_cylinder(grp, 0.52, 0.58, 0.52, st_pos, stone_mat, true)

	# Stylized Water Buffalo grazing calmly beside paddies
	var buf := Node3D.new()
	buf.position = Vector3(-16.0, sample_ground_height(-16.0, 14.5), 14.5)
	buf.rotation.y = 0.72
	grp.add_child(buf)
	var buf_mat := _mat(Color("#4E4744"), 0.92)
	_add_box(buf, Vector3(1.1, 0.92, 2.1), Vector3(0.0, 1.05, 0.0), buf_mat, false)
	_add_box(buf, Vector3(0.62, 0.55, 0.78), Vector3(0.0, 1.0, 1.32), buf_mat, false)
	for lx in [-0.36, 0.36]:
		for lz in [-0.72, 0.72]:
			_add_box(buf, Vector3(0.2, 0.72, 0.2), Vector3(lx, 0.36, lz), buf_mat, false)
	for sx in [-1.0, 1.0]:
		var horn := _add_box(buf, Vector3(0.45, 0.09, 0.09), Vector3(sx * 0.38, 1.32, 1.2), _mat(COL_SANDSTONE, 0.8), false)
		horn.rotation.z = sx * 0.32


# --- Zone C: Lotus Moat & Old Shrine ---

func _build_zone_c_lotus_shrine() -> void:
	var grp := Node3D.new()
	grp.name = "ZoneC_LotusMoatShrine"
	add_child(grp)

	var mat_lat := _mat(COL_LATERITE, 0.92)
	var mat_snd := _mat(COL_SANDSTONE, 0.88)
	var mat_teak := _mat(COL_TEAK, 0.86)

	var s_center := Vector3(6.0, 2.75, -31.0)
	# Stepped laterite platform + steps going straight down to lotus moat
	_add_box(grp, Vector3(11.0, 1.1, 8.8), s_center + Vector3(0.0, -0.35, 0.0), mat_lat, true)
	for i in range(6):
		_add_box(grp, Vector3(3.4, 0.44, 0.85), s_center + Vector3(0.0, -0.05 - float(i) * 0.42, 4.6 + float(i) * 0.65), mat_snd, true)

	# Small Khmer Prasat-style Shrine
	var pr := Node3D.new()
	pr.position = s_center + Vector3(0.0, 0.2, -1.1)
	grp.add_child(pr)
	_add_box(pr, Vector3(4.8, 0.65, 4.8), Vector3(0.0, 0.32, 0.0), mat_lat, true)
	_add_box(pr, Vector3(3.4, 3.2, 3.4), Vector3(0.0, 2.2, 0.0), mat_snd, true)
	# Dark sanctum doorway + lintel
	_add_box(pr, Vector3(1.15, 1.85, 0.25), Vector3(0.0, 1.55, 1.65), _mat(Color("#2B1F1B"), 0.98), false)
	_add_box(pr, Vector3(1.85, 0.4, 0.45), Vector3(0.0, 2.6, 1.75), mat_lat, false)
	# Tiered corbelled lotus roof
	for t in range(4):
		var w: float = lerpf(3.9, 1.1, float(t) / 3.0)
		_add_box(pr, Vector3(w, 0.72, w), Vector3(0.0, 4.15 + float(t) * 0.62, 0.0), mat_snd if t % 2 == 0 else mat_lat, false)
	# Glowing incense brazier
	_add_cylinder(pr, 0.32, 0.22, 0.65, Vector3(0.0, 0.55, 2.85), mat_lat, false)
	_add_lantern(pr, Vector3(0.0, 1.08, 2.85), 2.5, 10.5)
	_add_smoke_plume(pr, Vector3(0.0, 1.12, 2.85), 0.22, 2.0)

	# Naga-inspired boundary bollards
	for sx in [-2.05, 2.05]:
		_add_box(grp, Vector3(0.45, 1.25, 0.45), s_center + Vector3(sx, 0.62, 3.85), mat_snd, false)
		_add_box(grp, Vector3(0.62, 0.5, 0.35), s_center + Vector3(sx, 1.38, 3.85), mat_snd, false)

	# Scenic wooden Vista Bench facing SW over lotus pond
	var bench_pos := s_center + Vector3(-3.3, 0.45, 3.3)
	var b := _add_box(grp, Vector3(2.0, 0.16, 0.62), bench_pos, mat_teak, false)
	b.rotation.y = 0.28
	b.name = "ShrineBench"
	vista_spots.append({
		"pos": bench_pos,
		"cam_pos": bench_pos + Vector3(0.1, 1.55, 0.6),
		"cam_target": Vector3(-2.0, 1.4, -2.0),
		"fov": 44.0,
		"label": "Shrine Terrace"
	})

	# 24 Floating Lotus Pads & Blossoms across Lotus Moat (+8.5, -18)
	var pad_mat := _mat(COL_LOTUS_PAD, 0.78)
	var pink_mat := _mat(COL_LOTUS_PINK, 0.65)
	var cream_mat := _mat(COL_LOTUS_CREAM, 0.65)
	for i in range(24):
		var a: float = _rng.randf() * TAU
		var r: float = sqrt(_rng.randf()) * 7.8
		var lp := Vector3(8.5 + cos(a) * r, WATER_FULL + 0.03, -18.0 + sin(a) * r * 0.76)
		var pad := _add_cylinder(grp, _rng.randf_range(0.42, 0.78), 0.35, 0.04, lp, pad_mat, false)
		if i % 3 == 0:
			var bloom := MeshInstance3D.new()
			var bs := SphereMesh.new()
			bs.radius = 0.18
			bs.height = 0.22
			bloom.mesh = bs
			bloom.material_override = pink_mat if i % 2 == 0 else cream_mat
			bloom.position = Vector3(0.0, 0.11, 0.0)
			pad.add_child(bloom)

	# 6 Floating Lotus Lanterns glowing warmly at Dusk & Night
	for i in range(6):
		var a: float = float(i) * TAU / 6.0 + 0.4
		var fp := Vector3(8.0 + cos(a) * 4.4, WATER_FULL + 0.08, -17.5 + sin(a) * 3.4)
		var fl := Node3D.new()
		fl.position = fp
		grp.add_child(fl)
		_add_cylinder(fl, 0.28, 0.22, 0.05, Vector3.ZERO, cream_mat, false)
		_add_lantern(fl, Vector3(0.0, 0.16, 0.0), 1.8, 7.5)
		_bobbing_nodes.append({
			"node": fl, "base_y": fp.y, "phase": _rng.randf() * TAU,
			"base_rot_z": 0.0, "base_rot_x": 0.0, "follow_water": true, "rock": true
		})


# --- Zone D: Estate Wall, Yellow-Tiled Roof & Secret Culvert ---

func _build_zone_d_estate_wall() -> void:
	var grp := Node3D.new()
	grp.name = "ZoneD_EstateWall"
	add_child(grp)

	var mat_wall := _mat(COL_WALL_BRICK, 0.92)
	var mat_cap := _mat(COL_SANDSTONE, 0.88)
	var mat_tile := _mat(COL_ESTATE_TILE, 0.55)
	var mat_teak := _mat(COL_TEAK, 0.86)

	# Long organically angled estate wall along East edge
	var wall := Node3D.new()
	wall.position = ESTATE_WALL_POS
	wall.rotation.y = ESTATE_WALL_YAW
	grp.add_child(wall)
	_add_box(wall, Vector3(1.1, 3.6, 22.0), Vector3(0.0, 1.5, 0.0), mat_wall, true)
	_add_box(wall, Vector3(1.42, 0.35, 22.4), Vector3(0.0, 3.45, 0.0), mat_cap, false)
	# Plain timber side gate, shut
	_add_box(wall, Vector3(0.12, 2.3, 1.9), Vector3(-0.6, 1.25, 6.5), mat_teak, false)
	_add_box(wall, Vector3(0.2, 0.24, 2.5), Vector3(-0.6, 2.5, 6.5), mat_cap, false)

	# Yellow-tiled noble pavilion roof peeking lushly over the wall
	var pav := Node3D.new()
	pav.position = Vector3(37.5, 2.35, 3.0)
	pav.rotation.y = 0.16
	grp.add_child(pav)
	_add_box(pav, Vector3(7.4, 3.8, 9.8), Vector3(0.0, 1.9, 0.0), _mat(Color("#D8C6A3"), 0.88), true)
	var pr_l := _add_box(pav, Vector3(5.6, 0.3, 11.4), Vector3(-2.1, 4.9, 0.0), mat_tile, false)
	pr_l.rotation.z = 0.48
	var pr_r := _add_box(pav, Vector3(5.6, 0.3, 11.4), Vector3( 2.1, 4.9, 0.0), mat_tile, false)
	pr_r.rotation.z = -0.48
	_add_box(pav, Vector3(0.42, 0.45, 11.7), Vector3(0.0, 6.08, 0.0), mat_teak, false)

	# Tall lush mango trees inside the estate garden (stark green contrast!)
	for mp in [Vector3(34.5, 2.35, -4.5), Vector3(35.8, 2.35, 9.5), Vector3(41.5, 2.35, -1.5)]:
		_add_round_tree(grp, mp, 4.2, 2.8, COL_LEAF_BRIGHT)


# --- Three quiet clues: culvert tally, estate spout, cart ruts ---

func _build_culvert_tally() -> void:
	var c := Node3D.new()
	c.name = "CulvertTally"
	c.position = Vector3(26.5, 0.0, -6.4) # Origin on the wall face; the canal is toward -X
	add_child(c)
	var stone := _mat(COL_SANDSTONE.darkened(0.12), 0.92)
	var wet := _wet_mat(COL_SANDSTONE.darkened(0.5))
	var teak := _mat(COL_TEAK, 0.88)
	_add_box(c, Vector3(1.4, 2.0, 5.0), Vector3(0.7, -0.75, 0.0), stone, true)
	_add_box(c, Vector3(1.5, 0.16, 5.2), Vector3(0.68, 0.33, 0.0), stone, false) # Lip
	# Below the usual waterline the stone stays dark; a pale mineral line marks the full level
	_add_box(c, Vector3(0.02, 1.5, 5.0), Vector3(-0.01, WATER_FULL - 0.75, 0.0), wet, false)
	_add_box(c, Vector3(0.03, 0.035, 5.0), Vector3(-0.01, WATER_FULL + 0.07, 0.0), _mat(Color("#E9DEC2"), 0.95), false)
	# Culvert mouth
	_add_box(c, Vector3(0.06, 0.7, 1.0), Vector3(-0.02, -1.0, 0.0), _mat(Color("#17130F"), 0.98), false)
	_add_box(c, Vector3(0.16, 0.16, 1.4), Vector3(-0.06, -0.6, 0.0), teak, false)
	# A loose plank that rubs the wall, and the darker stain where it does
	_add_box(c, Vector3(0.015, 1.0, 0.55), Vector3(-0.025, -0.62, -1.55), _wet_mat(Color("#2B231C")), false)
	var plank := _add_box(c, Vector3(0.09, 1.9, 0.2), Vector3(-0.2, -0.5, -1.55), teak, false)
	plank.rotation = Vector3(0.14, 0.0, -0.16)
	# Fresh scratches in fives, between the low and the full waterline
	_tally_mat = StandardMaterial3D.new()
	_tally_mat.albedo_color = Color("#F2E7CB")
	_tally_mat.roughness = 0.95
	_tally_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for g in range(4):
		var gz: float = 0.85 + float(g) * 0.4
		for i in range(4):
			var s := _add_box(c, Vector3(0.015, 0.27, 0.022), Vector3(-0.03, -0.53 + 0.015 * float((g + i) % 3), gz + float(i) * 0.065), _tally_mat, false)
			s.rotation.x = 0.05 * float((g * 3 + i) % 3 - 1)
		var slash := _add_box(c, Vector3(0.015, 0.36, 0.022), Vector3(-0.035, -0.53, gz + 0.1), _tally_mat, false)
		slash.rotation.x = 0.95
	# The dry piece of chalk left on the lip
	var chalk := _add_cylinder(c, 0.035, 0.045, 0.2, Vector3(0.12, 0.45, 1.3), _mat(Color("#F4EEDC"), 0.98), false)
	chalk.rotation = Vector3(PI * 0.5, 0.5, 0.0)


## True once the falling water has uncovered the marks.
func is_tally_exposed() -> bool:
	return _water_y < -0.72


func _build_estate_spout() -> void:
	var f := Node3D.new() # Same frame as the wall: -X is the outer face
	f.name = "EstateSpout"
	f.position = ESTATE_WALL_POS
	f.rotation.y = ESTATE_WALL_YAW
	add_child(f)
	var stone := _mat(COL_SANDSTONE, 0.88)
	var wet_stone := _wet_mat(COL_SANDSTONE.darkened(0.42))
	var moss := _mat(Color("#6CCB3C"), 0.8)
	var basin := Vector3(-1.3, -0.1, -6.5)

	# Carved head and channel through the wall
	_add_box(f, Vector3(0.4, 0.5, 0.56), Vector3(-0.68, 0.92, -6.5), stone, false)
	_add_box(f, Vector3(0.18, 0.2, 0.7), Vector3(-0.8, 1.2, -6.5), stone, false)
	_add_box(f, Vector3(0.62, 0.14, 0.3), Vector3(-1.02, 0.76, -6.5), wet_stone, false)
	var stream := StandardMaterial3D.new()
	stream.albedo_color = Color(0.72, 0.9, 0.9, 0.8)
	stream.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stream.roughness = 0.06
	_add_cylinder(f, 0.045, 0.075, 0.85, Vector3(basin.x, 0.32, basin.z), stream, false)

	# Worn basin, always brim-full
	_add_cylinder(f, 0.66, 0.78, 1.1, basin + Vector3(0.0, -0.55, 0.0), wet_stone, true)
	_add_cylinder(f, 0.5, 0.5, 0.02, basin + Vector3(0.0, 0.005, 0.0), _wet_mat(Color("#3E7F7C")), false)
	for i in range(2):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.42
		torus.outer_radius = 0.47
		torus.rings = 24
		torus.ring_segments = 6
		ring.mesh = torus
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = rm
		ring.position = basin + Vector3(0.0, 0.025, 0.0)
		f.add_child(ring)
		_spout_rings.append(ring)
	# The sun stands behind this wall in the afternoon, so a small mood-tinted light makes the wet stone shine
	_spout_glint = OmniLight3D.new()
	_spout_glint.position = basin + Vector3(-0.5, 1.0, 0.5)
	_spout_glint.omni_range = 2.6
	_spout_glint.light_specular = 12.0 # Almost only highlights, so it does not read as a lamp on the wall
	f.add_child(_spout_glint)

	# Moss down the wall and round the basin
	for m in [
		[Vector3(-0.56, 0.35, -6.5), Vector3(0.1, 0.75, 0.42)], [Vector3(-0.56, 0.1, -6.95), Vector3(0.09, 0.4, 0.3)],
		[Vector3(-0.56, 0.05, -6.05), Vector3(0.09, 0.35, 0.34)], [Vector3(-1.0, -0.13, -5.8), Vector3(0.42, 0.14, 0.34)],
		[Vector3(-0.9, -0.13, -7.2), Vector3(0.38, 0.15, 0.36)], [Vector3(-1.75, -0.32, -5.95), Vector3(0.36, 0.14, 0.3)],
	]:
		var tuft := MeshInstance3D.new()
		tuft.mesh = SphereMesh.new() # Radius 0.5, so scale is twice the half-size
		tuft.scale = m[1] * 2.0
		tuft.position = m[0]
		tuft.material_override = moss
		f.add_child(tuft)

	spout_pos = f.to_global(basin)
	var earth := _wet_mat(Color("#33251A"))
	earth.roughness = 0.5 # Damp, not shiny: a smooth surface would mirror the pale sky
	earth.metallic_specular = 0.35
	_add_ground_patch(self, Vector2(spout_pos.x - 0.1, spout_pos.z), Vector2(1.5, 1.9), earth, 0.05)
	_add_ground_patch(self, Vector2(spout_pos.x - 0.2, spout_pos.z + 1.4), Vector2(0.65, 0.5), moss, 0.075)
	_add_ground_patch(self, Vector2(spout_pos.x + 0.1, spout_pos.z - 1.5), Vector2(0.6, 0.45), moss, 0.075)
	var runnel: Array[Vector2] = []
	for i in range(8):
		runnel.append(Vector2(spout_pos.x - 0.6 - 0.27 * float(i), spout_pos.z + 0.12 * sin(float(i))))
	_add_ground_ribbon(self, runnel, 0.0, 0.34, 0.08, _wet_mat(Color("#33463F")))


## Lays the two ruts and what was left at their end. Returns the centre line; the last point is where they stop.
func _build_cart_ruts(parent: Node3D) -> Array[Vector2]:
	var w: Array[Vector3] = [
		Vector3(15.0, 25.5, 0.0), Vector3(19.0, 24.5, 0.0), Vector3(24.0, 22.8, 0.0), Vector3(28.6, 20.0, 0.0),
		Vector3(30.1, 16.0, 0.0), Vector3(29.6, 13.0, 0.0), Vector3(30.1, 10.8, 0.0), Vector3(31.0, 9.4, 0.0),
	]
	var path: Array[Vector2] = []
	for i in range(1, w.size() - 2):
		for s in range(10):
			var p: Vector3 = _catmull_rom(w[i - 1], w[i], w[i + 1], w[i + 2], float(s) / 10.0)
			path.append(Vector2(p.x, p.y))
	var spoil := _mat(COL_CLAY_DRY.darkened(0.12), 0.97)
	var groove := _mat(Color("#3B2C1F"), 0.98)
	for side in [-1.05, 1.05]: # Same track as the cart wheels
		_add_ground_ribbon(parent, path, side, 0.42, 0.025, spoil)
		_add_ground_ribbon(parent, path, side, 0.15, 0.04, groove)
	var end: Vector2 = path[path.size() - 1]
	_add_ground_patch(parent, end + Vector2(-0.1, 1.4), Vector2(1.5, 2.1), _mat(COL_GRASS_WARM.lerp(COL_CLAY_DRY, 0.45), 0.96), 0.015)
	var dark := _mat(Color("#1E1B19"), 0.95)
	var lime := _mat(Color("#E8E2D2"), 0.95)
	for i in range(11):
		var fx: float = end.x + sin(float(i) * 2.4) * 1.1
		var fz: float = end.y + 0.9 + cos(float(i) * 1.7) * 1.5
		var fleck := _add_box(parent, Vector3(0.1, 0.05, 0.08), Vector3(fx, _mesh_height(fx, fz) + 0.05, fz), lime if i % 4 == 0 else dark, false)
		fleck.rotation.y = float(i)
	return path


func _update_clue_cues() -> void:
	if _tally_mat:
		_tally_mat.albedo_color.a = clampf((-0.4 - _water_y) / 0.3, 0.0, 1.0)
	for i in range(_spout_rings.size()):
		var t: float = fposmod(_time * 0.55 + float(i) * 0.5, 1.0)
		_spout_rings[i].scale = Vector3(0.15 + t * 0.9, 0.3, 0.15 + t * 0.9)
		var col := _glint_col
		col.a = (1.0 - t) * clampf(0.25 + _glint_strength, 0.0, 1.0)
		(_spout_rings[i].material_override as StandardMaterial3D).albedo_color = col
	if _spout_glint:
		_spout_glint.light_color = _glint_col
		_spout_glint.light_energy = 0.3 * _glint_strength * (0.85 + 0.15 * sin(_time * 2.3))


func _wet_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.16
	m.metallic_specular = 0.9
	return m


## Height of the drawn terrain, which is flat between its 1 m grid points.
func _mesh_height(x: float, z: float) -> float:
	var x0: float = floorf(x)
	var z0: float = floorf(z)
	var fx: float = x - x0
	var fz: float = z - z0
	var h10: float = sample_ground_height(x0 + 1.0, z0)
	var h01: float = sample_ground_height(x0, z0 + 1.0)
	if fx + fz <= 1.0:
		var h00: float = sample_ground_height(x0, z0)
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	var h11: float = sample_ground_height(x0 + 1.0, z0 + 1.0)
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func _ground_point(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, _mesh_height(p.x, p.y) + lift, p.y)


## A strip that follows the ground, `offset` metres to the side of `path`.
func _add_ground_ribbon(parent: Node3D, path: Array[Vector2], offset: float, width: float, lift: float, mat: Material) -> void:
	var rows: Array = []
	for i in range(path.size()):
		var dir: Vector2 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x)
		rows.append([_ground_point(path[i] + side * (offset - width * 0.5), lift), _ground_point(path[i] + side * (offset + width * 0.5), lift)])
	_add_ground_mesh(parent, rows, mat)


## A soft-edged oval that follows the ground.
func _add_ground_patch(parent: Node3D, centre: Vector2, radii: Vector2, mat: Material, lift: float) -> void:
	var rows: Array = []
	for r in [0.0, 0.35, 0.7, 1.0]:
		var row: Array = []
		for s in range(21):
			var a: float = float(s % 20) * TAU / 20.0
			var wobble: float = 1.0 + 0.12 * sin(a * 3.0) + 0.07 * cos(a * 5.0)
			row.append(_ground_point(centre + Vector2(cos(a) * radii.x, sin(a) * radii.y) * r * wobble, lift))
		rows.append(row)
	_add_ground_mesh(parent, rows, mat)


func _add_ground_mesh(parent: Node3D, rows: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in range(rows.size() - 1):
		for j in range(rows[i].size() - 1):
			for v in [rows[i][j], rows[i + 1][j], rows[i][j + 1], rows[i][j + 1], rows[i + 1][j], rows[i + 1][j + 1]]:
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var two_sided: StandardMaterial3D = mat.duplicate()
	two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = two_sided
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# --- Flora: Sugar palms, swaying reeds, garden trees ---

func _build_scattered_flora() -> void:
	var grp := Node3D.new()
	grp.name = "ScatteredFlora"
	add_child(grp)

	# Iconic tall leaning Cambodian sugar palms framing vistas
	var palm_spots: Array[Vector3] = [
		Vector3(-19.0, 0.0, -16.0), Vector3(-16.0, 0.0, -22.5), Vector3(-18.5, 0.0, 17.5),
		Vector3(-12.0, 0.0, 27.0), Vector3(14.5, 0.0, 24.5), Vector3(27.5, 0.0, 18.0),
		Vector3(24.0, 0.0, -22.0), Vector3(-6.0, 0.0, -29.0), Vector3(15.0, 0.0, -31.0),
		Vector3(-42.0, 0.0, -2.0), Vector3(-39.0, 0.0, 17.0), Vector3(31.5, 0.0, -13.0),
	]
	for p in palm_spots:
		var y: float = sample_ground_height(p.x, p.z)
		_add_sugar_palm(grp, Vector3(p.x, y, p.z), _rng.randf_range(8.5, 12.2))

	# Lush swaying reed clusters hugging East channel & West banks
	var reed_mat := _foliage_mat(Color("#698B45"), 0.16, 1.75, 0.15)
	for i in range(42):
		var a: float = _rng.randf_range(-0.9, 1.1)
		var rp := Vector3(24.0 + _rng.randf_range(-3.2, 3.8), 0.0, -8.0 + a * 9.5)
		var hides_tally: bool = rp.x > 24.3 and absf(rp.z - culvert_pos.z) < 3.0
		if not hides_tally and _canal_signed_dist(rp.x, rp.z) > -1.0 and _canal_signed_dist(rp.x, rp.z) < 1.8:
			rp.y = sample_ground_height(rp.x, rp.z)
			_add_cylinder(grp, 0.05, 0.18, _rng.randf_range(1.3, 2.2), rp + Vector3(0.0, 0.65, 0.0), reed_mat, false)

	# Secondary mid-size mango/shade trees around perimeter
	for tp in [
		Vector3(-25.0, 0.0, 25.0), Vector3(2.0, 0.0, 29.0), Vector3(-11.0, 0.0, -18.0),
		Vector3(-44.0, 0.0, -16.0), Vector3(29.0, 0.0, -24.0), Vector3(22.0, 0.0, 26.0),
	]:
		var ty: float = sample_ground_height(tp.x, tp.z)
		_add_round_tree(grp, Vector3(tp.x, ty, tp.z), _rng.randf_range(2.6, 3.8), _rng.randf_range(1.9, 2.6), COL_LEAF_DEEP)


func _add_sugar_palm(parent: Node3D, pos: Vector3, height: float) -> void:
	var p := Node3D.new()
	p.position = pos
	parent.add_child(p)

	var lean_x: float = _rng.randf_range(-0.14, 0.14)
	var lean_z: float = _rng.randf_range(-0.14, 0.14)
	var trunk_mat := _mat(Color("#695443"), 0.96)
	var frond_mat := _foliage_mat(COL_LEAF_PALM, 0.12, 1.35, 0.2)

	var trunk := _add_cylinder(p, 0.2, 0.36, height, Vector3(0.0, height * 0.5, 0.0), trunk_mat, true)
	trunk.rotation = Vector3(lean_z, 0.0, lean_x)

	var crown := Node3D.new()
	crown.position = Vector3(-sin(lean_x) * height, cos(lean_x) * height, sin(lean_z) * height)
	p.add_child(crown)
	for i in range(9):
		var ang: float = float(i) * TAU / 9.0 + _rng.randf_range(-0.15, 0.15)
		var f := _add_box(crown, Vector3(0.62, 0.08, 3.1), Vector3(sin(ang) * 1.35, -0.25, cos(ang) * 1.35), frond_mat, false)
		f.rotation.y = ang
		f.rotation.x = _rng.randf_range(0.28, 0.58)


func _add_round_tree(parent: Node3D, pos: Vector3, trunk_h: float, crown_r: float, col: Color) -> void:
	var t := Node3D.new()
	t.position = pos
	parent.add_child(t)
	_add_cylinder(t, 0.26, 0.42, trunk_h, Vector3(0.0, trunk_h * 0.5, 0.0), _mat(Color("#614B39"), 0.95), true)
	var lmat := _foliage_mat(col, 0.07, 1.2, 0.15)
	for off in [Vector3.ZERO, Vector3(0.9, -0.4, 0.6), Vector3(-0.85, -0.3, -0.5)]:
		var mi := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = crown_r * (1.0 if off == Vector3.ZERO else 0.72)
		sp.height = sp.radius * 1.45
		sp.radial_segments = 12
		sp.rings = 7
		mi.mesh = sp
		mi.material_override = lmat
		mi.position = Vector3(0.0, trunk_h + crown_r * 0.35, 0.0) + off
		t.add_child(mi)


# --- Ambient Particles: smoke, day dust motes, dusk fireflies ---

func _build_ambient_particles() -> void:
	# Daytime golden dust motes
	day_mote_particles = GPUParticles3D.new()
	day_mote_particles.name = "DayMotes"
	day_mote_particles.position = Vector3(-4.0, 2.5, -4.0)
	day_mote_particles.amount = 64
	day_mote_particles.lifetime = 8.0
	var dm := ParticleProcessMaterial.new()
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dm.emission_box_extents = Vector3(36.0, 4.0, 28.0)
	dm.gravity = Vector3(0.08, 0.04, 0.04)
	dm.initial_velocity_min = 0.05
	dm.initial_velocity_max = 0.22
	dm.scale_min = 0.6
	dm.scale_max = 1.2
	day_mote_particles.process_material = dm
	var d_mesh := SphereMesh.new()
	d_mesh.radius = 0.05
	d_mesh.height = 0.1
	d_mesh.material = _emissive_lantern_mat(Color("#FFE8A8"), 0.85)
	day_mote_particles.draw_pass_1 = d_mesh
	add_child(day_mote_particles)

	# Dusk & night glowing fireflies over Lotus Moat
	firefly_particles = GPUParticles3D.new()
	firefly_particles.name = "Fireflies"
	firefly_particles.position = Vector3(8.5, 1.35, -17.5)
	firefly_particles.amount = 48
	firefly_particles.lifetime = 5.5
	firefly_particles.emitting = false
	var fm := ParticleProcessMaterial.new()
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(14.0, 1.8, 12.0)
	fm.gravity = Vector3(0.0, 0.05, 0.0)
	fm.initial_velocity_min = 0.18
	fm.initial_velocity_max = 0.45
	fm.spread = 180.0
	firefly_particles.process_material = fm
	var f_mesh := SphereMesh.new()
	f_mesh.radius = 0.055
	f_mesh.height = 0.11
	f_mesh.material = _emissive_lantern_mat(Color("#D8FF7A"), 2.8)
	firefly_particles.draw_pass_1 = f_mesh
	add_child(firefly_particles)


func _add_smoke_plume(parent: Node3D, pos: Vector3, spread: float, rise_h: float) -> void:
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = 18
	p.lifetime = rise_h * 1.15
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.18, 1.0, 0.08)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.55
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.12, 0.12, 0.0)
	pm.scale_min = spread * 0.5
	pm.scale_max = spread * 1.3
	p.process_material = pm
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.55
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.91, 0.87, 0.83, 0.24)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	p.draw_pass_1 = sm
	parent.add_child(p)


# --- Primitive & Material Helpers ---

func _add_lantern(parent: Node3D, pos: Vector3, energy: float, light_range: float) -> void:
	var bulb := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.16
	sp.height = 0.24
	bulb.mesh = sp
	bulb.position = pos
	var m := _emissive_lantern_mat(COL_LANTERN, 1.2)
	bulb.material_override = m
	lantern_mats.append(m)
	parent.add_child(bulb)

	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = COL_LANTERN
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.65
	l.set_meta("base_energy", energy)
	lantern_lights.append(l)
	parent.add_child(l)


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide: bool) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	body.add_child(col)
	parent.add_child(body)
	return body


func _add_cylinder(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, collide: bool) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	if not collide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = maxf(r_top, r_bot)
	sh.height = h
	col.shape = sh
	body.add_child(col)
	parent.add_child(body)
	return body


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var key: String = "%s_%.2f" % [col.to_html(), rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	_mat_cache[key] = m
	return m


func _emissive_lantern_mat(col: Color, mult: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = mult
	return m


func _foliage_mat(col: Color, strength: float, speed: float, bias: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _foliage_shader
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("sway_strength", strength)
	m.set_shader_parameter("sway_speed", speed)
	m.set_shader_parameter("sway_height_bias", bias)
	return m
