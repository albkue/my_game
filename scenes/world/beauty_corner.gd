extends Node3D
## Milestone M10: Canal District "Beauty Corner" (24 m x 24 m playable vertical-slice benchmark).
## Faithfully recreates the exact composition, lighting, sculpted topography, and landmarks of
## art/concepts/place_canal_rice_fields.png:
##   - Left: straight earthen canal with sloped grassy banks + wooden sluice gate house straddling
##     the channel (stone piers, twin wooden doors, white spill foam, timber railing & bank stairs)
##   - Foreground-right: contrasting sunken Voronoi cracked dry clay paddies next to one lush
##     emerald-green flooded rice paddy, separated by narrow walkable raised earth bunds
##   - Center-right: raised grassy hamlet mound with 3 Khmer stilt houses, square village pond,
##     grazing water buffalo, wooden ox cart, clay jars, sugar palms & banana clusters
##   - Background: fortified crenellated laterite estate wall with carved gatehouse, lush green
##     estate garden + garden pond + Lord Virendra's yellow-tile hall, and misty 5-tower Angkor Wat.
##
## Rith is fully playable here and follows the smooth 3D sculpted terrain heightfield.
## Press C to toggle between Gameplay Camera and the Concept-Art Showcase Camera.

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const Figure := preload("res://scenes/characters/figure.gd")
const AngkorProps := preload("res://scenes/world/angkor_props.gd")
const AssetLoader := preload("res://scenes/systems/asset_loader.gd")
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
const TERRAIN_SHADER := preload("res://scenes/world/terrain_splat.gdshader")

const WORLD_SIZE := 24.0  # 24 m x 24 m hero corner (core 20x20 + 2 m natural margins)
const TERRAIN_SUBDIVS := 96  # 0.25 m heightfield resolution for crisp bunds & sloped banks
const WATER_Y := -0.42

# Key landmark zones (in world XZ coordinates; 0..24 left-to-right, 0..24 north-to-south).
const CANAL_X_CENTER := 5.0
const CANAL_HALF_W := 1.65
const GATE_Z := 18.2
const MOUND_CENTER := Vector2(14.8, 10.6)
const POND_RECT := Rect2(14.5, 11.4, 3.4, 2.4)
const WALL_Z := 4.4

# Four foreground/midground rice paddy beds (3 dry cracked clay, 1 lush emerald green).
const PADDY_DRY_1 := Rect2(8.6, 15.6, 4.6, 5.2)   # foreground center-left (cracked clay)
const PADDY_DRY_2 := Rect2(14.0, 17.8, 5.4, 4.4)  # foreground right (cracked clay)
const PADDY_GREEN := Rect2(14.2, 13.8, 5.4, 3.2)  # mid-right lush green irrigated paddy!
const PADDY_MID := Rect2(8.2, 10.4, 4.0, 4.4)     # mid-left drying green-ochre paddy

var player: CharacterBody3D
var showcase_camera: Camera3D
var environment: Environment
var sun: DirectionalLight3D
var water_material: ShaderMaterial
var checklist_nodes := {}  # verified by tests/test_m10_beauty_corner.tscn


func _ready() -> void:
	_setup_sky_and_lighting()
	_build_sculpted_terrain()
	_build_water_and_pond()
	_build_sluice_gate_house()
	_build_hamlet_mound()
	_build_rice_stalks_and_grass()
	_build_estate_wall_and_garden()
	_build_angkor_backdrop()
	_spawn_characters()
	_setup_showcase_camera()


## Smooth analytical 3D terrain heightfield (metres) used for both the sculpted mesh and
## Rith's walking height (`player.ground_at`).
func terrain_height(x: float, z: float) -> float:
	var h := 0.0

	# 1. Gently raised hamlet mound (center-right, where the 3 stilt houses & buffalo sit).
	var dm := Vector2((x - MOUND_CENTER.x) / 6.2, (z - MOUND_CENTER.y) / 4.2).length()
	if dm < 1.25:
		h += 0.62 * _smoothstep(1.25, 0.35, dm)

	# 2. Slight natural terrace rise behind the north estate wall (Virendra's garden).
	if z < WALL_Z:
		h += 0.42 * _smoothstep(WALL_Z + 0.5, WALL_Z - 2.0, z)

	# 3. Sunken square village pond carved into the hamlet mound.
	var pond_d := _rect_sdf(Vector2(x, z), POND_RECT)
	if pond_d < 0.85:
		h = lerpf(h, -0.58, _smoothstep(0.85, -0.35, pond_d))

	# 4. Sunken rice paddies separated by raised narrow walkable earth bunds.
	for paddy: Rect2 in [PADDY_DRY_1, PADDY_DRY_2, PADDY_GREEN, PADDY_MID]:
		var pd := _rect_sdf(Vector2(x, z), paddy)
		if pd < 0.45:
			# Gentle raised grassy bund ridge (+0.15 m), sinking smoothly to -0.09 m inside (no harsh corner facets).
			var bund_bump := exp(-pow((pd - 0.18) / 0.28, 2.0)) * 0.15
			var basin := _smoothstep(0.10, -0.40, pd) * -0.09
			h += bund_bump + basin

	# 5. Straight earthen canal carved along the left side with smooth sloped banks!
	var canal_dx := absf(x - CANAL_X_CENTER)
	if canal_dx < CANAL_HALF_W + 1.45:
		# Subtle raised canal towpath embankment (+0.20 m) sloping down smoothly to -0.82 m bed.
		var levee := exp(-pow((canal_dx - (CANAL_HALF_W + 0.55)) / 0.58, 2.0)) * 0.24
		var channel := _smoothstep(CANAL_HALF_W + 0.30, CANAL_HALF_W - 0.45, canal_dx)
		h = lerpf(h + levee, -0.85, channel)

	# Subtle natural organic micro-undulation across dry earth (never perfectly flat CG).
	h += sin(x * 0.45) * cos(z * 0.38) * 0.035
	return h


## Computes terrain splatmap weights (R=grass, G=cracked paddy, B=wet mud, A=green paddy tint).
func _terrain_splat(x: float, z: float, h: float) -> Color:
	var r_grass := 0.0
	var g_crack := 0.0
	var b_mud := 0.0
	var a_green := 0.0

	# Canal sloped banks: wet mud near/below water, lush green grass up the slopes & towpath.
	var canal_dx := absf(x - CANAL_X_CENTER)
	if canal_dx < CANAL_HALF_W + 0.35:
		b_mud = 1.0
	elif canal_dx < CANAL_HALF_W + 1.55:
		r_grass = maxf(r_grass, _smoothstep(CANAL_HALF_W + 1.55, CANAL_HALF_W + 0.45, canal_dx) * 0.85)

	# Hamlet mound is lush rural grass.
	var dm := Vector2((x - MOUND_CENTER.x) / 5.8, (z - MOUND_CENTER.y) / 3.9).length()
	r_grass = maxf(r_grass, _smoothstep(1.15, 0.40, dm) * 0.92)

	# Estate gardens behind the north wall are shockingly lush green.
	if z < WALL_Z - 0.3:
		r_grass = maxf(r_grass, 0.95)

	# Village pond shoreline mud.
	var pond_d := _rect_sdf(Vector2(x, z), POND_RECT)
	if pond_d < 0.35:
		b_mud = maxf(b_mud, _smoothstep(0.35, -0.15, pond_d))

	# Rice paddies: dry cracked clay in DRY_1 & DRY_2; vibrant hydrated green in PADDY_GREEN & PADDY_MID.
	for paddy: Rect2 in [PADDY_DRY_1, PADDY_DRY_2]:
		var pd := _rect_sdf(Vector2(x, z), paddy)
		if pd < 0.02:
			g_crack = maxf(g_crack, _smoothstep(0.05, -0.22, pd))
			r_grass *= 0.15
		elif pd < 0.55:
			r_grass = maxf(r_grass, _smoothstep(0.55, 0.10, pd) * 0.65)

	for paddy: Rect2 in [PADDY_GREEN, PADDY_MID]:
		var pd := _rect_sdf(Vector2(x, z), paddy)
		if pd < 0.02:
			var inside := _smoothstep(0.05, -0.22, pd)
			g_crack = maxf(g_crack, inside)
			a_green = maxf(a_green, inside * (1.0 if paddy == PADDY_GREEN else 0.65))
		elif pd < 0.55:
			r_grass = maxf(r_grass, _smoothstep(0.55, 0.10, pd) * 0.72)

	# Wet dark mud anywhere near or below waterline.
	if h < WATER_Y + 0.12:
		b_mud = maxf(b_mud, _smoothstep(WATER_Y + 0.14, WATER_Y - 0.05, h))

	return Color(clampf(r_grass, 0.0, 1.0), clampf(g_crack, 0.0, 1.0), clampf(b_mud, 0.0, 1.0), clampf(a_green, 0.0, 1.0))


func _build_sculpted_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var min_x := -10.0
	var max_x := WORLD_SIZE + 14.0
	var min_z := -16.0
	var max_z := WORLD_SIZE + 8.0
	var nx := TERRAIN_SUBDIVS
	var nz := TERRAIN_SUBDIVS
	var dx := (max_x - min_x) / float(nx)
	var dz := (max_z - min_z) / float(nz)

	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	verts.resize((nx + 1) * (nz + 1))
	cols.resize((nx + 1) * (nz + 1))

	for iz in nz + 1:
		var z := min_z + iz * dz
		for ix in nx + 1:
			var x := min_x + ix * dx
			var h := terrain_height(x, z)
			var idx := iz * (nx + 1) + ix
			verts[idx] = Vector3(x, h, z)
			cols[idx] = _terrain_splat(x, z, h)

	for iz in nz:
		for ix in nx:
			var i00 := iz * (nx + 1) + ix
			var i10 := i00 + 1
			var i01 := i00 + (nx + 1)
			var i11 := i01 + 1

			st.set_color(cols[i00]); st.add_vertex(verts[i00])
			st.set_color(cols[i10]); st.add_vertex(verts[i10])
			st.set_color(cols[i11]); st.add_vertex(verts[i11])

			st.set_color(cols[i00]); st.add_vertex(verts[i00])
			st.set_color(cols[i11]); st.add_vertex(verts[i11])
			st.set_color(cols[i01]); st.add_vertex(verts[i01])

	st.generate_normals()
	var mesh := st.commit()

	var smat := ShaderMaterial.new()
	smat.shader = TERRAIN_SHADER
	smat.set_shader_parameter("earth_albedo", AssetLoader.load_texture("ground_earth", "albedo"))
	smat.set_shader_parameter("earth_normal", AssetLoader.load_texture("ground_earth", "normal"))
	smat.set_shader_parameter("cracked_albedo", AssetLoader.load_texture("paddy_cracked", "albedo"))
	smat.set_shader_parameter("cracked_normal", AssetLoader.load_texture("paddy_cracked", "normal"))
	smat.set_shader_parameter("mud_albedo", AssetLoader.load_texture("canal_bed", "albedo"))
	smat.set_shader_parameter("mud_normal", AssetLoader.load_texture("canal_bed", "normal"))

	var terrain := MeshInstance3D.new()
	terrain.name = "SculptedTerrain"
	terrain.mesh = mesh
	terrain.material_override = smat
	add_child(terrain)
	checklist_nodes["terrain"] = terrain

	# Keep player out of the canal water channel using invisible bank colliders along the canal.
	for side_x: float in [CANAL_X_CENTER - CANAL_HALF_W, CANAL_X_CENTER + CANAL_HALF_W]:
		var body := StaticBody3D.new()
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 2.0, 44.0)
		col.shape = box
		body.position = Vector3(side_x, 0.5, 12.0)
		body.add_child(col)
		add_child(body)


func _build_water_and_pond() -> void:
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	water_material.set_shader_parameter("water_color", Color(0.14, 0.28, 0.25))
	water_material.set_shader_parameter("shallow_color", Color(0.24, 0.28, 0.20))
	water_material.set_shader_parameter("sky_tint", Color(0.86, 0.78, 0.62))
	water_material.set_shader_parameter("flow", Vector2(0.0, 0.65))

	# Main straight canal water strip.
	var canal_plane := PlaneMesh.new()
	canal_plane.size = Vector2(CANAL_HALF_W * 2.15, 48.0)
	var canal_water := MeshInstance3D.new()
	canal_water.name = "CanalWater"
	canal_water.mesh = canal_plane
	canal_water.material_override = water_material
	canal_water.position = Vector3(CANAL_X_CENTER, WATER_Y, 10.0)
	add_child(canal_water)
	checklist_nodes["water"] = canal_water

	# Still reflective village pond on the hamlet mound (with floating lotus pads).
	var pond_mat := water_material.duplicate()
	pond_mat.set_shader_parameter("flow", Vector2.ZERO)
	pond_mat.set_shader_parameter("water_color", Color(0.16, 0.29, 0.24))
	var pond_plane := PlaneMesh.new()
	pond_plane.size = Vector2(POND_RECT.size.x + 0.4, POND_RECT.size.y + 0.4)
	var pond := MeshInstance3D.new()
	pond.name = "VillagePond"
	pond.mesh = pond_plane
	pond.material_override = pond_mat
	var pc := POND_RECT.get_center()
	pond.position = Vector3(pc.x, -0.20, pc.y)
	add_child(pond)
	checklist_nodes["village_pond"] = pond

	# Floating green lotus pads on the village pond.
	var pad_mat := AngkorProps.mat_simple("lotus_pad", Color(0.24, 0.42, 0.16), 0.72)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in 9:
		var cyl := CylinderMesh.new()
		cyl.top_radius = rng.randf_range(0.14, 0.24)
		cyl.bottom_radius = cyl.top_radius
		cyl.height = 0.02
		var pnode := MeshInstance3D.new()
		pnode.mesh = cyl
		pnode.material_override = pad_mat
		pnode.position = Vector3(
			rng.randf_range(POND_RECT.position.x + 0.4, POND_RECT.end.x - 0.4),
			-0.185,
			rng.randf_range(POND_RECT.position.y + 0.35, POND_RECT.end.y - 0.35)
		)
		add_child(pnode)


## Hero wooden sluice gate house straddling the canal (foreground-left of place_canal_rice_fields.png):
## fitted sandstone wing walls, twin panelled timber sluice doors, frothy spill foam below,
## elevated timber deck with railing posts, wooden bank stairs, and steep overhanging thatch roof.
func _build_sluice_gate_house() -> void:
	var root := Node3D.new()
	root.name = "SluiceGateHouse"
	root.position = Vector3(CANAL_X_CENTER, 0.0, GATE_Z)
	add_child(root)
	checklist_nodes["gate_house"] = root

	var stone := AngkorProps.make_textured_material("sandstone", AngkorProps.COL_SANDSTONE, 0.90)
	var timber := AngkorProps.make_textured_material("timber", AngkorProps.COL_TIMBER, 0.88)
	var dark := AngkorProps.make_textured_material("timber_dark", AngkorProps.COL_TIMBER_DARK, 0.90)
	var thatch := AngkorProps.make_textured_material("thatch", AngkorProps.COL_THATCH, 0.95)

	# Heavy stone sluice abutment walls planted in the canal banks.
	for sx: float in [-1.72, 1.72]:
		AngkorProps._add_box(root, Vector3(0.85, 1.45, 2.55), Vector3(sx, -0.15, 0), stone)

	# Twin vertical panelled timber sluice gates blocking the canal mouth.
	for sx: float in [-0.66, 0.66]:
		AngkorProps._add_box(root, Vector3(1.24, 1.45, 0.16), Vector3(sx, -0.12, 0.25), dark)
		# Horizontal timber cross-battens & vertical lifting beams.
		for by: float in [-0.35, 0.15, 0.52]:
			AngkorProps._add_box(root, Vector3(1.28, 0.10, 0.22), Vector3(sx, by, 0.25), timber)
	# Center sluice post.
	AngkorProps._add_box(root, Vector3(0.18, 1.95, 0.26), Vector3(0, 0.18, 0.25), dark)

	# Subtle white spill foam bubbling underneath the sluice doors!
	var foam_mat := StandardMaterial3D.new()
	foam_mat.albedo_color = Color(0.88, 0.90, 0.84, 0.62)
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.roughness = 0.45
	AngkorProps._add_box(root, Vector3(2.45, 0.05, 0.52), Vector3(0, WATER_Y + 0.02, 0.68), foam_mat)

	# Elevated timber bridge deck & open thatched gate shelter straddling the canal.
	var deck_y := 0.72
	AngkorProps._add_box(root, Vector3(4.35, 0.14, 2.35), Vector3(0, deck_y, 0), timber)
	# Corner & middle wooden columns supporting the thatched roof.
	var col_h := 1.65
	for sx: float in [-1.85, 0.0, 1.85]:
		for sz: float in [-0.95, 0.95]:
			AngkorProps._add_box(root, Vector3(0.14, col_h, 0.14), Vector3(sx, deck_y + col_h * 0.5, sz), dark)
	# Waist-high wooden balustrade railings around the walkway & west deck apron.
	for sz: float in [-0.95, 0.95]:
		AngkorProps._add_box(root, Vector3(4.10, 0.08, 0.08), Vector3(0, deck_y + 0.68, sz), timber)
	# West timber access platform + wooden bank stairs descending south (exact place_canal_rice_fields.png silhouette!).
	AngkorProps._add_box(root, Vector3(1.35, 0.12, 2.25), Vector3(-2.65, deck_y - 0.18, 0.15), timber)
	for sz: float in [-0.90, 0.90]:
		AngkorProps._add_box(root, Vector3(0.10, 1.35, 0.10), Vector3(-3.22, deck_y - 0.18, sz), dark)
	AngkorProps._add_box(root, Vector3(1.30, 0.08, 0.08), Vector3(-2.62, deck_y + 0.46, -0.90), timber)
	for step in 5:
		var t := float(step) / 4.0
		AngkorProps._add_box(root, Vector3(0.88, 0.09, 0.24), Vector3(-2.45, deck_y - 0.24 - t * 0.62, 1.35 + step * 0.26), timber)

	# Steep pitched palm-thatch gable roof directly over the canal gate house.
	AngkorProps._add_gable_roof(root, 3.85, 2.15, deck_y + col_h, 1.25, thatch, dark)


## Raised grassy hamlet mound with 3 staggered Khmer stilt houses, grazing water buffalo, wooden
## ox cart, sugar palms, banana clusters, and village cooking hearth (matching place_canal_rice_fields.png).
func _build_hamlet_mound() -> void:
	# Staggered organic hamlet placement (front-left, back-middle, mid-right) with subtle angle variety.
	var stilt_specs := [
		[Rect2(11.0, 9.0, 2.6, 2.1), 0.14],
		[Rect2(13.8, 6.4, 2.6, 2.1), -0.08],
		[Rect2(18.2, 7.8, 2.7, 2.2), -0.18],
	]
	var houses := Node3D.new()
	houses.name = "HamletStiltHouses"
	add_child(houses)
	for entry in stilt_specs:
		var rect: Rect2 = entry[0]
		var yaw: float = entry[1]
		var c := rect.get_center()
		var y := terrain_height(c.x, c.y) - 0.06
		var pivot := Node3D.new()
		pivot.position = Vector3(c.x, y, c.y)
		pivot.rotation.y = yaw
		houses.add_child(pivot)
		AngkorProps.build_stilt_house(pivot, Rect2(-rect.size * 0.5, rect.size))
	checklist_nodes["stilt_houses"] = houses

	# Small wooden footbridge crossing the canal further north (matching place_canal_rice_fields.png upper left).
	var bridge_holder := Node3D.new()
	bridge_holder.position = Vector3(0, 0.04, 0)
	add_child(bridge_holder)
	AngkorProps.build_bridge(bridge_holder, Rect2(CANAL_X_CENTER - CANAL_HALF_W, 7.6, CANAL_HALF_W * 2.0, 1.0))

	# Grazing water buffalo & traditional wooden ox cart beside the village pond.
	var by := terrain_height(17.4, 10.7)
	AngkorProps.add_water_buffalo(self, Vector3(17.4, by, 10.7), -1.25)
	checklist_nodes["buffalo"] = get_child(get_child_count() - 1)

	var cy := terrain_height(19.9, 11.4)
	AngkorProps.add_ox_cart(self, Vector3(19.9, cy, 11.4), 0.72)
	checklist_nodes["ox_cart"] = get_child(get_child_count() - 1)

	# Warm village cooking fire between the stilt houses.
	AngkorProps.add_cooking_fire(self, Vector3(13.8, terrain_height(13.8, 9.8), 9.8))

	# Iconic Cambodian sugar palms (various heights framing the hamlet, canal & estate wall).
	var palm_positions := [
		[Vector2(10.6, 8.4), 6.2, Vector2(-0.14, 0.10), 101],
		[Vector2(14.2, 5.6), 7.2, Vector2(0.10, 0.06), 102],
		[Vector2(16.6, 5.9), 6.5, Vector2(-0.08, 0.12), 103],
		[Vector2(20.6, 6.2), 6.8, Vector2(-0.16, 0.08), 104],
		[Vector2(22.2, 9.6), 6.0, Vector2(-0.12, -0.08), 105],
		[Vector2(1.8, 13.8), 5.6, Vector2(0.18, 0.06), 106],
		[Vector2(1.4, 19.6), 5.2, Vector2(0.14, -0.10), 107],
		[Vector2(3.2, 2.2), 6.8, Vector2(0.12, 0.14), 108],
		[Vector2(11.8, 2.0), 7.0, Vector2(-0.10, 0.10), 109],
	]
	var palms_root := Node3D.new()
	palms_root.name = "SugarPalms"
	add_child(palms_root)
	for p in palm_positions:
		var v: Vector2 = p[0]
		AngkorProps.add_sugar_palm(palms_root, Vector3(v.x, terrain_height(v.x, v.y) - 0.05, v.y), p[1], p[2], p[3])
	checklist_nodes["palms"] = palms_root

	# Banana clusters tucked beside the stilt houses and village pond.
	for bpos: Vector2 in [Vector2(13.2, 10.6), Vector2(18.6, 7.6), Vector2(10.8, 10.2), Vector2(21.0, 12.6)]:
		AngkorProps.add_banana_cluster(self, Vector3(bpos.x, terrain_height(bpos.x, bpos.y) - 0.05, bpos.y), 1.05, int(bpos.x * 19))


## Populates the lush green flooded paddy with dense emerald rice stalks, plus wild grass tufts &
## reeds hugging the sloped canal banks, pond rim, and paddy bunds.
func _build_rice_stalks_and_grass() -> void:
	var grass_tex := AssetLoader.load_texture("grass_tuft", "albedo")
	if grass_tex == null:
		return

	# Crossed alpha-cutout tuft mesh (shared by rice stalks & bank grass).
	var tuft_mesh := _make_crossed_tuft(0.32, 0.42)
	var rice_mesh := _make_crossed_tuft(0.24, 0.36)

	# 1. Dense bright-green rice stalks inside PADDY_GREEN (and sparser yellowish-green in PADDY_MID).
	var rice_mat := StandardMaterial3D.new()
	rice_mat.albedo_texture = grass_tex
	rice_mat.albedo_color = Color(0.82, 1.08, 0.58)
	rice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	rice_mat.alpha_scissor_threshold = 0.40
	rice_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rice_mat.roughness = 0.84

	var rng := RandomNumberGenerator.new()
	rng.seed = 202612
	var rice_xforms: Array[Transform3D] = []
	for paddy: Rect2 in [PADDY_GREEN, PADDY_MID]:
		var step := 0.36 if paddy == PADDY_GREEN else 0.56
		var z := paddy.position.y + 0.25
		while z < paddy.end.y - 0.25:
			var x := paddy.position.x + 0.25
			while x < paddy.end.x - 0.25:
				var jx := x + rng.randf_range(-0.10, 0.10)
				var jz := z + rng.randf_range(-0.10, 0.10)
				var sy := rng.randf_range(0.85, 1.25) if paddy == PADDY_GREEN else rng.randf_range(0.45, 0.72)
				var b := Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3(1.0, sy, 1.0))
				rice_xforms.append(Transform3D(b, Vector3(jx, terrain_height(jx, jz) - 0.02, jz)))
				x += step
			z += step

	var rice_mmi := _make_multimesh("GreenRicePaddy", rice_mesh, rice_mat, rice_xforms)
	add_child(rice_mmi)
	checklist_nodes["paddies"] = rice_mmi

	# 2. Wild grass tufts hugging canal banks, paddy bund edges, pond rim, and stilt house bases.
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_texture = grass_tex
	grass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	grass_mat.alpha_scissor_threshold = 0.42
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.roughness = 0.90

	var grass_xforms: Array[Transform3D] = []
	# Canal bank slopes (both sides).
	var cz := 5.0
	while cz < 24.5:
		for side: float in [-1.0, 1.0]:
			var gx := CANAL_X_CENTER + side * rng.randf_range(CANAL_HALF_W + 0.18, CANAL_HALF_W + 1.05)
			var gz := cz + rng.randf_range(-0.22, 0.22)
			var sc := rng.randf_range(0.85, 1.45)
			var b := Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc)
			grass_xforms.append(Transform3D(b, Vector3(gx, terrain_height(gx, gz) - 0.04, gz)))
		cz += 0.48

	# Paddy bund rims & hamlet grass tufts.
	for _i in 260:
		var gx := rng.randf_range(7.2, 23.0)
		var gz := rng.randf_range(5.2, 22.8)
		# Keep inside of dry cracked paddies clean so Voronoi mud cracks show dramatically!
		if PADDY_DRY_1.grow(-0.25).has_point(Vector2(gx, gz)) or PADDY_DRY_2.grow(-0.25).has_point(Vector2(gx, gz)):
			continue
		if POND_RECT.has_point(Vector2(gx, gz)):
			continue
		var sc := rng.randf_range(0.65, 1.25)
		var b := Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc)
		grass_xforms.append(Transform3D(b, Vector3(gx, terrain_height(gx, gz) - 0.03, gz)))

	add_child(_make_multimesh("BankAndBundGrass", tuft_mesh, grass_mat, grass_xforms))

	# Reeds along the water edge beside the sluice gate house.
	for rp: Vector2 in [Vector2(6.55, 16.4), Vector2(3.45, 16.8), Vector2(6.55, 20.6), Vector2(3.45, 21.2)]:
		AngkorProps.add_reed_clump(self, Vector3(rp.x, WATER_Y, rp.y), 10, 0.36, int(rp.y * 17))


## Long crenellated laterite estate wall across the back, carved stone gate, and Lord Virendra's
## lush green garden + yellow-tile estate hall rising behind it (upper third of place_canal_rice_fields.png).
func _build_estate_wall_and_garden() -> void:
	var estate := Node3D.new()
	estate.name = "EstateWallAndGarden"
	add_child(estate)
	checklist_nodes["estate_wall"] = estate

	# Fortified crenellated laterite wall running east-west across the north side.
	AngkorProps.build_wall_strip(estate, Rect2(-8.0, WALL_Z - 0.45, 42.0, 0.90), 1.65)
	# Carved sandstone gateway tower accent on the wall.
	var stone := AngkorProps.make_textured_material("sandstone", AngkorProps.COL_SANDSTONE, 0.90)
	AngkorProps._add_box(estate, Vector3(1.85, 2.55, 1.35), Vector3(12.2, 1.25, WALL_Z), stone)
	AngkorProps._add_box(estate, Vector3(1.35, 0.55, 1.05), Vector3(12.2, 2.75, WALL_Z), stone)

	# Shockingly lush emerald estate trees behind the wall.
	for tx: float in [0.5, 4.2, 7.6, 10.6, 15.6, 18.8, 22.4]:
		var ty := terrain_height(tx, 1.4)
		AngkorProps.add_lush_tree(estate, Vector3(tx, ty, 1.4), 1.18, int(tx * 23 + 7))

	# Lord Virendra's noble yellow-tile hall with crimson household banners overlooking his garden.
	var hall_holder := Node3D.new()
	hall_holder.position = Vector3(0, terrain_height(10.5, -1.8), 0)
	estate.add_child(hall_holder)
	AngkorProps.build_virendra_office(hall_holder, Rect2(8.0, -3.5, 5.2, 3.4))


## Far horizon backdrop: distant 5-tower Angkor Wat silhouette + misty palm treeline on the right horizon,
## matching the atmospheric background of place_canal_rice_fields.png.
func _build_angkor_backdrop() -> void:
	var root := Node3D.new()
	root.name = "AngkorWatHorizon"
	add_child(root)
	checklist_nodes["horizon"] = root

	var haze_stone := AngkorProps.mat_simple("m10_horizon_stone", Color(0.58, 0.54, 0.47), 0.96)
	var haze_tree := AngkorProps.mat_simple("m10_horizon_tree", Color(0.36, 0.44, 0.30), 0.96)

	# Distant palm & forest horizon using real feathery silhouettes (no round spheres!).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	for i in 18:
		var tx := -8.0 + i * 2.4 + rng.randf_range(-0.5, 0.5)
		var tz := rng.randf_range(-16.0, -7.5)
		if i % 3 == 0:
			AngkorProps.add_sugar_palm(root, Vector3(tx, 0.3, tz), rng.randf_range(6.4, 8.2), Vector2(rng.randf_range(-0.15, 0.15), 0.08), 500 + i)
		else:
			AngkorProps.add_lush_tree(root, Vector3(tx, 0.2, tz), rng.randf_range(1.1, 1.5), 600 + i)

	# 5-tower Angkor Wat silhouette framed cleanly in full profile in the distant golden mist.
	var temple := Node3D.new()
	temple.position = Vector3(22.0, 0.0, -38.0)
	root.add_child(temple)
	AngkorProps._add_box(temple, Vector3(17.0, 2.6, 4.2), Vector3(0, 1.3, 0), haze_stone)
	for t: Vector3 in [
		Vector3(0.0, 8.6, 0.0),
		Vector3(-3.4, 6.2, 0.6),
		Vector3(3.4, 6.2, 0.6),
		Vector3(-6.6, 4.6, 1.1),
		Vector3(6.6, 4.6, 1.1),
	]:
		var r := 1.35 if absf(t.x) < 1.0 else 0.95
		AngkorProps._add_cyl(temple, r * 0.28, r, t.y, Vector3(t.x, t.y * 0.5 + 1.8, t.z), haze_stone, Vector3.ZERO, 8)
		AngkorProps._add_cyl(temple, 0.08, r * 0.30, 1.3, Vector3(t.x, t.y + 2.3, t.z), haze_stone, Vector3.ZERO, 6)


## Spawns playable Rith on the foreground paddy bund (holding his tall measuring rod) plus
## working Khmer villagers matching place_canal_rice_fields.png.
func _spawn_characters() -> void:
	player = PLAYER_SCENE.instantiate()
	var start_xz := Vector2(13.6, 17.6)  # standing on the narrow earth bund between the cracked & green paddies!
	player.position = Vector3(start_xz.x, terrain_height(start_xz.x, start_xz.y), start_xz.y)
	add_child(player)
	player.set_camera_limits(Rect2(Vector2(1.0, 5.0), Vector2(22.0, 18.0)))
	player.ground_at = ground_at
	checklist_nodes["rith"] = player

	# Supporting villagers (Pheap tending the cracked field, Sambath on the canal bank, Mae Srey beside the pond).
	var npcs := [
		["Pheap", Vector2(10.8, 15.0), 0.9],
		["Sambath", Vector2(7.6, 12.6), 1.4],
		["Mae Srey", Vector2(13.6, 12.3), -0.4],
		["Ta Som", Vector2(7.3, 18.2), -0.9],
	]
	for spec in npcs:
		var fig := Figure.new()
		fig.setup(spec[0])
		var pos2: Vector2 = spec[1]
		fig.position = Vector3(pos2.x, terrain_height(pos2.x, pos2.y), pos2.y)
		fig.rotation.y = spec[2]
		add_child(fig)


## Returns (terrain_height, speed_factor) so Rith smoothly climbs bunds and the hamlet mound.
func ground_at(point: Vector3) -> Vector2:
	return Vector2(terrain_height(point.x, point.z), 1.0)


func _setup_sky_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.46, 0.62, 0.78)
	sky_mat.sky_horizon_color = Color(0.88, 0.79, 0.62)
	sky_mat.ground_bottom_color = Color(0.32, 0.28, 0.20)
	sky_mat.ground_horizon_color = Color(0.88, 0.79, 0.62)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.56, 0.50, 0.40)
	environment.ambient_light_energy = 0.52
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.02
	environment.ssao_enabled = true
	environment.ssao_radius = 1.1
	environment.ssao_intensity = 1.4
	environment.glow_enabled = true
	environment.glow_intensity = 0.30
	environment.glow_bloom = 0.12
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.88, 0.79, 0.62)
	environment.fog_density = 0.0052
	environment.fog_sky_affect = 0.40

	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)

	# Warm low golden-hour sunlight matching place_canal_rice_fields.png (long crisp eastward shadows).
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.89, 0.68)
	sun.light_energy = 1.42
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 80.0
	sun.rotation = Vector3(deg_to_rad(-24.0), deg_to_rad(52.0), 0.0)
	add_child(sun)


## Telephoto showcase camera framed to match place_canal_rice_fields.png (32 deg FOV).
## Press C during play to toggle between Gameplay Camera and Concept-Art Showcase Camera.
func _setup_showcase_camera() -> void:
	showcase_camera = Camera3D.new()
	showcase_camera.name = "ShowcaseCamera"
	showcase_camera.fov = 33.0
	add_child(showcase_camera)
	showcase_camera.position = Vector3(10.6, 11.4, 34.4)
	showcase_camera.look_at(Vector3(12.2, 1.4, 10.0), Vector3.UP)


func set_showcase_view(enabled: bool) -> void:
	if enabled:
		showcase_camera.make_current()
	else:
		player.camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C:
		set_showcase_view(not showcase_camera.current)


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Signed distance to a 2D rectangle (negative inside, positive outside).
static func _rect_sdf(p: Vector2, r: Rect2) -> float:
	var c := r.get_center()
	var half := r.size * 0.5
	var d := (p - c).abs() - half
	return Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0)


static func _make_crossed_tuft(half_w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yaw: float in [0.0, PI * 0.5]:
		var dx := cos(yaw) * half_w
		var dz := sin(yaw) * half_w
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(dx, h, dz)
		var p3 := Vector3(-dx, h, -dz)
		st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 1)); st.add_vertex(p1)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_uv(Vector2(0, 1)); st.add_vertex(p0)
		st.set_uv(Vector2(1, 0)); st.add_vertex(p2)
		st.set_uv(Vector2(0, 0)); st.add_vertex(p3)
	st.generate_normals()
	return st.commit()


static func _make_multimesh(node_name: String, mesh: Mesh, mat: Material, transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi
