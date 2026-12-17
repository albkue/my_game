extends RefCounted
## Procedural 12th-century Angkor modular props, architecture, foliage and PBR materials.
## Automatically loads real sculpted .glb meshes from art/models/ and PBR texture sets from
## art/textures/ via AssetLoader, falling back cleanly to modular Khmer geometry otherwise.

const AssetLoader := preload("res://scenes/systems/asset_loader.gd")

# Map material keys to PBR folders under res://art/textures/<folder>/.
const PBR_FOLDERS := {
	"ground_earth": "ground_earth",
	"outer_ground": "ground_earth",
	"bund": "ground_earth",
	"earth_stall": "ground_earth",
	"canal_bed": "canal_bed",
	"sandstone": "sandstone",
	"wall_cap": "sandstone",
	"ford_stones": "sandstone",
	"laterite_v": "laterite",
	"wall_laterite": "laterite",
	"thatch": "thatch",
	"thatch_mkt": "thatch_dark",
	"timber": "timber",
	"timber_dark": "timber_dark",
	"gate_board_wood": "timber_dark",
	"canoe_wood": "timber_dark",
	"palm_trunk": "timber_dark",
	"bamboo": "bamboo",
	"yellow_tile": "yellow_tile",
}

# Shared palette grounded in Visual Style Guide & Artist Brief (earth tones; crimson = Virendra only).
const COL_TIMBER := Color(0.36, 0.25, 0.15)
const COL_TIMBER_DARK := Color(0.24, 0.16, 0.10)
const COL_THATCH := Color(0.68, 0.56, 0.34)
const COL_THATCH_DARK := Color(0.52, 0.42, 0.25)
const COL_BAMBOO := Color(0.58, 0.47, 0.29)
const COL_SANDSTONE := Color(0.58, 0.52, 0.41)
const COL_LATERITE := Color(0.47, 0.34, 0.26)
const COL_YELLOW_TILE := Color(0.76, 0.59, 0.22)
const COL_CRIMSON := Color(0.48, 0.12, 0.15)  # Virendra household ONLY
const COL_GOLD := Color(0.79, 0.63, 0.23)
const COL_PALM_TRUNK := Color(0.40, 0.34, 0.26)
const COL_PALM_LEAF := Color(0.24, 0.39, 0.18)
const COL_BANANA_LEAF := Color(0.30, 0.48, 0.20)
const COL_REED := Color(0.38, 0.47, 0.22)
const COL_RICE_GREEN := Color(0.40, 0.56, 0.20)
const COL_RICE_DRY := Color(0.62, 0.53, 0.31)
const COL_BUND := Color(0.58, 0.49, 0.33)
const COL_MUD_WET := Color(0.28, 0.21, 0.14)
const COL_BASKET := Color(0.64, 0.50, 0.30)
const COL_CLAY := Color(0.52, 0.31, 0.22)
const COL_CLOTH_MAT := Color(0.74, 0.66, 0.50)

static var _mat_cache: Dictionary = {}
static var _noise_cache: Dictionary = {}


## Creates a PBR material: uses real multi-map textures from res://art/textures/<folder>/ when
## present, falling back to procedural noise normal-mapped material otherwise.
static func make_textured_material(
	key: String,
	tint: Color,
	roughness := 0.88,
	noise_freq := 0.045,
	bump_scale := 2.2,
	uv_scale := Vector3(1.0, 1.0, 1.0),
	metallic := 0.0
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	if PBR_FOLDERS.has(key):
		# Use white tint for albedo-rich PBR sets so we don't double-darken them; apply slight tint on ground/outer.
		var pbr_tint := Color.WHITE
		if key == "outer_ground":
			pbr_tint = Color(0.92, 0.88, 0.82)
		elif key == "bund":
			pbr_tint = Color(0.84, 0.78, 0.70)
		var pbr := AssetLoader.load_pbr_material(key, PBR_FOLDERS[key], pbr_tint, roughness, uv_scale * 0.48, 1.15, metallic, true)
		if pbr != null:
			_mat_cache[key] = pbr
			return pbr
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_triplanar = true
	mat.uv1_scale = uv_scale
	var tex := _make_noise_texture(key, noise_freq, false, 0.0)
	mat.albedo_texture = tex
	if bump_scale > 0.0:
		mat.normal_enabled = true
		mat.normal_texture = _make_noise_texture(key + "_n", noise_freq, true, bump_scale)
		mat.normal_scale = 0.85
	_mat_cache[key] = mat
	return mat


static func _make_noise_texture(key: String, freq: float, as_normal: bool, bump_str: float) -> NoiseTexture2D:
	if _noise_cache.has(key):
		return _noise_cache[key]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = 4
	noise.seed = key.replace("_n", "").hash()
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump_str
	else:
		var ramp := Gradient.new()
		ramp.colors = PackedColorArray([Color(0.80, 0.78, 0.75), Color(1.0, 0.99, 0.97)])
		tex.color_ramp = ramp
	_noise_cache[key] = tex
	return tex


static func mat_simple(key: String, color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	_mat_cache[key] = mat
	return mat


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation = rot
	parent.add_child(node)
	return node


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, segs := 8) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = segs
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.rotation = rot
	parent.add_child(node)
	return node


## Builds a pitched Khmer A-frame gable roof from two angled slabs + ridge beam.
static func _add_gable_roof(parent: Node3D, width: float, depth: float, eave_y: float, peak_h: float, roof_mat: Material, trim_mat: Material) -> void:
	var half_d := depth * 0.5 + 0.40
	var slope_len := sqrt(half_d * half_d + peak_h * peak_h)
	var angle := atan2(peak_h, half_d)
	var mid_y := eave_y + peak_h * 0.5
	var mid_z := half_d * 0.5
	var w := width + 0.70
	# Negative Z slope tilts upward toward Z=0 (-angle around X); positive Z tilts upward toward Z=0 (+angle around X).
	_add_box(parent, Vector3(w, 0.14, slope_len), Vector3(0, mid_y, -mid_z), roof_mat, Vector3(-angle, 0, 0))
	_add_box(parent, Vector3(w, 0.14, slope_len), Vector3(0, mid_y, mid_z), roof_mat, Vector3(angle, 0, 0))
	# Ridge beam & stepped wooden gable-end infill.
	_add_box(parent, Vector3(w + 0.22, 0.16, 0.20), Vector3(0, eave_y + peak_h + 0.03, 0), trim_mat)
	for side: float in [-1.0, 1.0]:
		var gx: float = side * (width * 0.48)
		_add_box(parent, Vector3(0.09, peak_h * 0.48, depth * 0.72), Vector3(gx, eave_y + peak_h * 0.24, 0), trim_mat)
		_add_box(parent, Vector3(0.09, peak_h * 0.36, depth * 0.38), Vector3(gx, eave_y + peak_h * 0.62, 0), trim_mat)


## Common Khmer stilt house (Rith's house): raised on timber posts, ladder, woven bamboo walls,
## steep palm-thatch gable roof, and baskets/clay jars tucked beneath the floor.
static func build_stilt_house(parent: Node3D, rect: Rect2) -> void:
	var glb := AssetLoader.load_building("stilt_house", rect)
	if glb != null:
		parent.add_child(glb)
		return
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0, c.y)
	parent.add_child(root)

	var w := rect.size.x - 0.18
	var d := rect.size.y - 0.18
	var floor_y := 1.05
	var wall_h := 1.35

	var timber := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var timber_dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	var bamboo := make_textured_material("bamboo", COL_BAMBOO, 0.90, 0.09, 2.5)
	var thatch := make_textured_material("thatch", COL_THATCH, 0.95, 0.11, 3.0)
	var basket := mat_simple("basket", COL_BASKET, 0.92)
	var clay := mat_simple("clay", COL_CLAY, 0.80)

	# Stilt posts (3x3 grid supporting the raised deck).
	for ix: int in [-1, 0, 1]:
		for iz: int in [-1, 0, 1]:
			var px: float = ix * (w * 0.42)
			var pz: float = iz * (d * 0.42)
			_add_cyl(root, 0.09, 0.11, floor_y + 0.05, Vector3(px, floor_y * 0.5, pz), timber_dark, Vector3.ZERO, 6)

	# Raised timber platform & side veranda beam.
	_add_box(root, Vector3(w + 0.24, 0.14, d + 0.24), Vector3(0, floor_y, 0), timber)
	# Woven bamboo cabin walls + dark doorway on the east side (facing Rith's mat).
	_add_box(root, Vector3(w * 0.86, wall_h, d * 0.86), Vector3(0, floor_y + 0.07 + wall_h * 0.5, 0), bamboo)
	_add_box(root, Vector3(0.08, 1.05, 0.72), Vector3(w * 0.43 + 0.02, floor_y + 0.60, 0.1), timber_dark)
	# Corner wall posts.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.12, wall_h + 0.1, 0.12), Vector3(sx * w * 0.43, floor_y + wall_h * 0.5, sz * d * 0.43), timber_dark)

	# Pitched palm-thatch gable roof.
	_add_gable_roof(root, w, d, floor_y + wall_h + 0.02, 1.25, thatch, timber_dark)

	# Wooden ladder on the east front leading up to the porch.
	var lx := w * 0.5 + 0.22
	for side_z: float in [-0.22, 0.22]:
		_add_box(root, Vector3(0.06, 1.35, 0.06), Vector3(lx, 0.58, side_z), timber_dark, Vector3(0, 0, 0.38))
	for step in 4:
		var t := (step + 0.5) / 4.0
		_add_box(root, Vector3(0.07, 0.04, 0.48), Vector3(lx + (0.5 - t) * 0.42, t * floor_y, 0), timber)

	# Under-house clutter: woven baskets & clay water jars in the shade.
	_add_cyl(root, 0.24, 0.18, 0.34, Vector3(-w * 0.2, 0.17, d * 0.18), basket)
	_add_cyl(root, 0.18, 0.14, 0.28, Vector3(-w * 0.02, 0.14, -d * 0.20), basket)
	_add_cyl(root, 0.16, 0.20, 0.38, Vector3(w * 0.18, 0.19, -d * 0.14), clay)


## Timber sluice gate house (S): matches place_canal_rice_fields.png — open-sided wooden shelter
## on sandstone footings overlooking the reservoir gates, with thatched gable roof and railing.
static func build_gate_house(parent: Node3D, rect: Rect2) -> void:
	var glb := AssetLoader.load_building("gate_house", rect)
	if glb != null:
		parent.add_child(glb)
		return
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0, c.y)
	parent.add_child(root)

	var w := rect.size.x - 0.12
	var d := rect.size.y - 0.12
	var stone := make_textured_material("sandstone", COL_SANDSTONE, 0.90, 0.05, 2.5)
	var timber := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var timber_dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	var thatch := make_textured_material("thatch", COL_THATCH, 0.95, 0.11, 3.0)

	# Sandstone plinth & timber deck.
	_add_box(root, Vector3(w, 0.45, d), Vector3(0, 0.225, 0), stone)
	_add_box(root, Vector3(w + 0.14, 0.12, d + 0.14), Vector3(0, 0.51, 0), timber)
	# Corner & middle timber columns (open pavilion gallery).
	var col_h := 1.75
	for sx: float in [-1.0, 0.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.14, col_h, 0.14), Vector3(sx * w * 0.44, 0.55 + col_h * 0.5, sz * d * 0.42), timber_dark)
	# Low wooden balustrade rails.
	_add_box(root, Vector3(w * 0.92, 0.08, 0.08), Vector3(0, 1.15, d * 0.42), timber)
	_add_box(root, Vector3(w * 0.92, 0.08, 0.08), Vector3(0, 1.15, -d * 0.42), timber)
	# Steep palm-thatch gable roof.
	_add_gable_roof(root, w, d, 0.55 + col_h, 1.15, thatch, timber_dark)


## Market corner (M): open Khmer market pavilion on timber posts with thatched roof, display mats,
## baskets of dried fish/produce, and a clay cooking pot.
static func build_market(parent: Node3D, rect: Rect2) -> void:
	var glb := AssetLoader.load_building("market", rect)
	if glb != null:
		parent.add_child(glb)
		return
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0, c.y)
	parent.add_child(root)

	var w := rect.size.x - 0.15
	var d := rect.size.y - 0.15
	var timber := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var timber_dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	var thatch := make_textured_material("thatch_mkt", COL_THATCH_DARK, 0.95, 0.11, 3.0)
	var mat_cloth := mat_simple("cloth_mat", COL_CLOTH_MAT, 0.94)
	var basket := mat_simple("basket", COL_BASKET, 0.92)
	var clay := mat_simple("clay", COL_CLAY, 0.80)

	# Low packed-earth raised stall floor.
	_add_box(root, Vector3(w, 0.14, d), Vector3(0, 0.07, 0), make_textured_material("earth_stall", Color(0.64, 0.54, 0.39), 0.94))
	# Two thatched market stalls side-by-side under the pavilion footprint.
	var col_h := 1.85
	for sx: float in [-1.0, 0.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_cyl(root, 0.08, 0.09, col_h, Vector3(sx * w * 0.44, 0.14 + col_h * 0.5, sz * d * 0.44), timber_dark, Vector3.ZERO, 6)
	_add_gable_roof(root, w, d, 0.14 + col_h, 1.1, thatch, timber)

	# Woven display mats & market baskets underneath.
	for ix: int in [-1, 1]:
		for iz: int in [-1, 1]:
			var mx: float = ix * w * 0.24
			var mz: float = iz * d * 0.22
			_add_box(root, Vector3(1.5, 0.04, 1.1), Vector3(mx, 0.16, mz), mat_cloth)
			_add_cyl(root, 0.26, 0.20, 0.22, Vector3(mx - 0.35, 0.28, mz), basket)
			_add_cyl(root, 0.22, 0.17, 0.26, Vector3(mx + 0.30, 0.30, mz + 0.15), clay)


## Lord Virendra's office (V): elevated laterite/sandstone terrace, dark timber hall, yellow
## pottery-tile roof (noble rank per Zhou Daguan), and deep crimson + gold household banners.
static func build_virendra_office(parent: Node3D, rect: Rect2) -> void:
	var glb := AssetLoader.load_building("virendra_office", rect)
	if glb != null:
		parent.add_child(glb)
		return
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0, c.y)
	parent.add_child(root)

	var w := rect.size.x - 0.10
	var d := rect.size.y - 0.10
	var stone := make_textured_material("laterite_v", COL_LATERITE, 0.88, 0.05, 2.6)
	var sandstone := make_textured_material("sandstone", COL_SANDSTONE, 0.90, 0.05, 2.5)
	var timber := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.86, 0.06, 1.8)
	var tile := make_textured_material("yellow_tile", COL_YELLOW_TILE, 0.58, 0.08, 2.2)
	var crimson := mat_simple("virendra_crimson", COL_CRIMSON, 0.65)
	var gold := mat_simple("virendra_gold", COL_GOLD, 0.32, 0.82)

	# Stepped sandstone/laterite noble terrace.
	_add_box(root, Vector3(w, 0.42, d), Vector3(0, 0.21, 0), stone)
	_add_box(root, Vector3(w - 0.35, 0.26, d - 0.35), Vector3(0, 0.55, 0), sandstone)
	# Timber hall walls & carved corner pillars.
	var hall_h := 1.75
	_add_box(root, Vector3(w - 0.85, hall_h, d - 0.85), Vector3(0, 0.68 + hall_h * 0.5, 0), timber)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_box(root, Vector3(0.18, hall_h + 0.15, 0.18), Vector3(sx * (w * 0.44), 0.68 + hall_h * 0.5, sz * (d * 0.42)), timber)
	# Yellow ceramic-tile roof with gold ridge crest.
	_add_gable_roof(root, w - 0.35, d - 0.35, 0.68 + hall_h, 1.25, tile, gold)

	# Two unmistakable deep-crimson + gold household banners flanking the west entrance.
	for sz: float in [-0.75, 0.75]:
		var bx := -w * 0.46
		_add_box(root, Vector3(0.06, 1.15, 0.34), Vector3(bx, 1.55, sz), crimson)
		_add_box(root, Vector3(0.08, 0.10, 0.38), Vector3(bx, 1.02, sz), gold)
		_add_box(root, Vector3(0.08, 0.10, 0.38), Vector3(bx, 2.08, sz), gold)


## Sandstone & laterite wall segment (#) with weathered capstone trim & Angkor buttress pilasters.
static func build_wall_strip(parent: Node3D, rect: Rect2, height: float) -> void:
	var stone := make_textured_material("wall_laterite", COL_LATERITE, 0.90, 0.05, 2.6)
	var cap := make_textured_material("wall_cap", COL_SANDSTONE, 0.88, 0.05, 2.2)
	var c := rect.get_center()
	_add_box(parent, Vector3(rect.size.x, height - 0.16, rect.size.y), Vector3(c.x, (height - 0.16) * 0.5, c.y), stone)
	_add_box(parent, Vector3(rect.size.x + 0.08, 0.18, rect.size.y + 0.08), Vector3(c.x, height - 0.08, c.y), cap)
	# Periodic Angkor parapet crenellations & pilasters on long wall runs (matches place_canal_rice_fields.png).
	if rect.size.x >= 4.0:
		var steps := int(rect.size.x / 3.0)
		for i in steps:
			var px := rect.position.x + 1.5 + i * 3.0
			_add_box(parent, Vector3(0.42, 0.24, rect.size.y + 0.14), Vector3(px, height + 0.12, c.y), cap)
			_add_box(parent, Vector3(0.32, height - 0.10, rect.size.y + 0.20), Vector3(px, (height - 0.10) * 0.5, c.y), stone)


## Wooden sluice viewing walkway, railing, and bank stairs linking Gate House (S) to North Gate (G),
## matching the timber sluice structure in place_canal_rice_fields.png.
static func build_gate_catwalk(parent: Node3D, gate_pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = gate_pos
	parent.add_child(root)
	var timber := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	# Side rail posts along west & east stone piers flanking the canal mouth.
	for sx: float in [-1.18, 1.18]:
		for sz: float in [-0.45, 0.45, 1.15]:
			_add_box(root, Vector3(0.10, 0.95, 0.10), Vector3(sx, 0.48, sz), dark)
		_add_box(root, Vector3(0.08, 0.08, 1.75), Vector3(sx, 0.88, 0.35), timber)
	# Short wooden bank stairs descending south-west beside the gate house.
	for s in 4:
		var t := float(s) / 3.0
		_add_box(root, Vector3(0.75, 0.09, 0.26), Vector3(-1.62, 0.38 - t * 0.34, 0.42 + s * 0.25), timber)


## Sculpted 3D Cambodian water buffalo grazing near the hamlet / rice fields (place_canal_rice_fields.png).
static func add_water_buffalo(parent: Node3D, at: Vector3, yaw := 0.4) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	var hide := mat_simple("buffalo_hide", Color(0.24, 0.24, 0.25), 0.78)
	var horn := mat_simple("buffalo_horn", Color(0.16, 0.15, 0.14), 0.55)
	# Heavy barrel torso + shoulder hump.
	_add_cyl(root, 0.38, 0.36, 1.25, Vector3(0, 0.98, 0), hide, Vector3(PI * 0.5, 0, 0), 12)
	var hump := SphereMesh.new()
	hump.radius = 0.36
	hump.height = 0.65
	var hn := MeshInstance3D.new()
	hn.mesh = hump
	hn.material_override = hide
	hn.position = Vector3(0, 1.08, 0.42)
	root.add_child(hn)
	# Four sturdy legs.
	for sx: float in [-0.22, 0.22]:
		for sz: float in [-0.46, 0.46]:
			_add_cyl(root, 0.085, 0.065, 0.82, Vector3(sx, 0.41, sz), hide, Vector3.ZERO, 8)
	# Neck, lowered grazing head, snout, and iconic sweeping curved buffalo horns.
	_add_cyl(root, 0.18, 0.24, 0.48, Vector3(0, 0.94, 0.72), hide, Vector3(1.15, 0, 0), 10)
	_add_box(root, Vector3(0.26, 0.24, 0.44), Vector3(0, 0.80, 1.02), hide, Vector3(0.35, 0, 0))
	for sx: float in [-1.0, 1.0]:
		_add_cyl(root, 0.032, 0.052, 0.44, Vector3(sx * 0.26, 0.96, 0.88), horn, Vector3(-0.35, 0, -sx * 1.15), 7)
		_add_cyl(root, 0.014, 0.032, 0.36, Vector3(sx * 0.48, 1.08, 0.76), horn, Vector3(-0.95, 0, -sx * 0.42), 7)
	# Tail.
	_add_cyl(root, 0.024, 0.016, 0.58, Vector3(0, 0.78, -0.68), hide, Vector3(0.22, 0, 0), 6)


## Traditional Khmer wooden ox cart with spoked wheels, timber cargo bed & yoke pole (Bayon reliefs / place_canal_rice_fields.png).
static func add_ox_cart(parent: Node3D, at: Vector3, yaw := -0.35) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	var wood := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	var basket := mat_simple("basket", COL_BASKET, 0.92)
	var clay := mat_simple("clay", COL_CLAY, 0.80)

	# Axle & two tall spoked wooden wheels.
	_add_cyl(root, 0.06, 0.06, 1.65, Vector3(0, 0.58, 0), dark, Vector3(0, 0, PI * 0.5), 8)
	for sx: float in [-0.78, 0.78]:
		var rim := TorusMesh.new()
		rim.inner_radius = 0.50
		rim.outer_radius = 0.58
		var rnode := MeshInstance3D.new()
		rnode.mesh = rim
		rnode.material_override = dark
		rnode.position = Vector3(sx, 0.58, 0)
		rnode.rotation = Vector3(0, 0, PI * 0.5)
		root.add_child(rnode)
		for sp in 4:
			var ang := float(sp) * PI * 0.25
			_add_box(root, Vector3(0.05, 1.06, 0.06), Vector3(sx, 0.58, 0), wood, Vector3(ang, 0, 0))

	# Wooden cargo bed, slatted sides, and curved front draught poles resting forward.
	_add_box(root, Vector3(1.22, 0.08, 1.85), Vector3(0, 0.72, 0), wood)
	for sx: float in [-0.58, 0.58]:
		_add_box(root, Vector3(0.07, 0.42, 1.85), Vector3(sx, 0.96, 0), dark)
		_add_box(root, Vector3(0.07, 0.07, 1.65), Vector3(sx * 0.55, 0.52, 1.55), wood, Vector3(0.24, 0, 0))
	_add_box(root, Vector3(1.18, 0.42, 0.07), Vector3(0, 0.96, -0.90), dark)
	# Front yoke crossbar.
	_add_box(root, Vector3(1.15, 0.08, 0.08), Vector3(0, 0.34, 2.28), dark)
	# Baskets & clay jars inside the cart.
	_add_cyl(root, 0.26, 0.20, 0.34, Vector3(-0.22, 0.94, -0.25), basket)
	_add_cyl(root, 0.19, 0.24, 0.42, Vector3(0.24, 0.98, 0.15), clay)


## Village cooking hearth: clay pot over stones, glowing embers, and gentle rising smoke wisps.
static func add_cooking_fire(parent: Node3D, at: Vector3) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var stone := mat_simple("hearth_stone", Color(0.32, 0.30, 0.28), 0.92)
	var pot := mat_simple("clay_pot", Color(0.38, 0.22, 0.15), 0.75)
	for i in 5:
		var a := float(i) / 5.0 * TAU
		_add_box(root, Vector3(0.16, 0.14, 0.14), Vector3(cos(a) * 0.22, 0.07, sin(a) * 0.22), stone, Vector3(0, a, 0))
	# Glowing ember core.
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(1.0, 0.45, 0.12)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.42, 0.08)
	ember_mat.emission_energy_multiplier = 2.6
	_add_cyl(root, 0.15, 0.18, 0.08, Vector3(0, 0.05, 0), ember_mat, Vector3.ZERO, 8)
	# Clay cooking pot perched on the stones.
	_add_cyl(root, 0.16, 0.22, 0.28, Vector3(0, 0.26, 0), pot, Vector3.ZERO, 10)
	# Rising woodsmoke particles (subtle, atmospheric).
	var smoke := GPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 3.2
	smoke.position = Vector3(0, 0.42, 0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.18, 1.0, -0.08)
	pm.spread = 16.0
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 0.75
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.22
	pm.scale_max = 0.65
	pm.color = Color(0.86, 0.82, 0.76, 0.26)
	smoke.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.65, 0.65)
	var puff_grad := Gradient.new()
	puff_grad.colors = PackedColorArray([Color(0.92, 0.88, 0.82, 0.36), Color(0.92, 0.88, 0.82, 0.0)])
	var puff_tex := GradientTexture2D.new()
	puff_tex.width = 64
	puff_tex.height = 64
	puff_tex.fill = GradientTexture2D.FILL_RADIAL
	puff_tex.fill_from = Vector2(0.5, 0.5)
	puff_tex.fill_to = Vector2(0.5, 0.02)
	puff_tex.gradient = puff_grad
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.albedo_texture = puff_tex
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = smat
	smoke.draw_pass_1 = quad
	root.add_child(smoke)


## Scatters dense MultiMesh alpha-cutout wild grass tufts along canal banks, wall feet, building
## perimeters, and rice-field bunds so the district feels organically rooted like place_canal_rice_fields.png.
static func scatter_district_grass(parent: Node3D, map_rows: Array[String]) -> void:
	var grass_tex := AssetLoader.load_texture("grass_tuft", "albedo")
	if grass_tex == null:
		return
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = grass_tex
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	gmat.alpha_scissor_threshold = 0.42
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gmat.roughness = 0.90
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	# Build a crossed 2-quad tuft mesh so grass reads full from any 360-degree camera yaw.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for yaw: float in [0.0, PI * 0.5]:
		var hw := 0.34
		var h := 0.44
		var dx := cos(yaw) * hw
		var dz := sin(yaw) * hw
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
	var tuft_mesh := st.commit()

	var rng := RandomNumberGenerator.new()
	rng.seed = 117755
	var transforms: Array[Transform3D] = []
	var rows_n := map_rows.size()
	var cols_n := map_rows[0].length()

	for y in range(1, rows_n - 1):
		for x in range(1, cols_n - 1):
			var ch := map_rows[y][x]
			if ch != ".":
				continue
			# Check if this ground tile borders water, a wall, a building, or Pheap's rice field.
			var near_water := false
			var near_edge := false
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nch := map_rows[y + off.y][x + off.x]
				if nch == "~" or nch == "o":
					near_water = true
				elif nch in ["#", "H", "S", "M", "V", "f"]:
					near_edge = true
			if not near_water and not near_edge:
				# Sparse scattered dry grass tufts in open earth (keeps walking spaces crisp).
				if rng.randf() < 0.08:
					var pos := Vector3(x + rng.randf_range(0.15, 0.85), 0.0, y + rng.randf_range(0.15, 0.85))
					var sc := rng.randf_range(0.55, 0.85)
					transforms.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3.ONE * sc), pos))
				continue
			var count := 4 if near_water else 2
			for k in count:
				var jx := x + rng.randf_range(0.08, 0.92)
				var jz := y + rng.randf_range(0.08, 0.92)
				var sc := rng.randf_range(0.75, 1.35) if near_water else rng.randf_range(0.60, 1.05)
				var basis := Basis.from_euler(Vector3(0, rng.randf_range(0, TAU), 0)).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.2), sc))
				transforms.append(Transform3D(basis, Vector3(jx, 0.0, jz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = tuft_mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "DistrictGrass"
	mmi.multimesh = mm
	mmi.material_override = gmat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


## Dense lush green estate-garden tropical canopy tree using layered alpha-cutout foliage cards
## (no plastic green spheres!) rising behind the estate wall.
static func add_lush_tree(parent: Node3D, at: Vector3, scale_val := 1.0, seed_val := 50) -> void:
	var root := Node3D.new()
	root.position = at
	root.scale = Vector3.ONE * scale_val
	parent.add_child(root)
	var trunk := make_textured_material("palm_trunk", COL_PALM_TRUNK, 0.92)
	var frond_tex := AssetLoader.load_texture("palm_frond", "albedo")
	var mat_dark: StandardMaterial3D = _mat_cache.get("lush_tree_card_dark")
	var mat_mid: StandardMaterial3D = _mat_cache.get("lush_tree_card_mid")
	if mat_dark == null:
		mat_dark = StandardMaterial3D.new()
		mat_dark.albedo_texture = frond_tex
		mat_dark.albedo_color = Color(0.72, 0.86, 0.65)
		mat_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat_dark.alpha_scissor_threshold = 0.40
		mat_dark.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat_dark.roughness = 0.85
		_mat_cache["lush_tree_card_dark"] = mat_dark
	if mat_mid == null:
		mat_mid = mat_dark.duplicate()
		mat_mid.albedo_color = Color(0.95, 1.05, 0.78)
		_mat_cache["lush_tree_card_mid"] = mat_mid

	_add_cyl(root, 0.14, 0.24, 2.9, Vector3(0, 1.45, 0), trunk, Vector3.ZERO, 7)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# 14 crossed leafy canopy planes arranged in an organic tropical dome.
	for i in 14:
		var ang := (float(i) / 14.0) * TAU + rng.randf_range(-0.2, 0.2)
		var ring_r := rng.randf_range(0.25, 1.15)
		var y := rng.randf_range(2.35, 3.65)
		var plane := PlaneMesh.new()
		var sz := rng.randf_range(1.6, 2.35)
		plane.size = Vector2(sz, sz)
		var leaf := MeshInstance3D.new()
		leaf.mesh = plane
		leaf.material_override = mat_mid if i % 2 == 0 else mat_dark
		leaf.position = Vector3(cos(ang) * ring_r, y, sin(ang) * ring_r)
		leaf.rotation = Vector3(rng.randf_range(-0.65, 0.65), ang, rng.randf_range(-0.55, 0.55))
		root.add_child(leaf)


## Water gate masonry piers & timber winch beam flanking a 2-tile canal mouth (G).
static func build_water_gate(parent: Node3D, rect: Rect2) -> void:
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0, c.y)
	parent.add_child(root)

	var stone := make_textured_material("sandstone", COL_SANDSTONE, 0.90, 0.05, 2.5)
	var timber := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.88, 0.06, 1.8)
	var w := rect.size.x
	var d := rect.size.y

	# Left & right sandstone piers flanking the sluice channel.
	for sx: float in [-1.0, 1.0]:
		_add_box(root, Vector3(0.42, 1.05, d + 0.18), Vector3(sx * (w * 0.5 - 0.12), 0.45, 0), stone)
		_add_box(root, Vector3(0.14, 1.55, 0.14), Vector3(sx * (w * 0.5 - 0.12), 0.85, 0), timber)
	# Overhead wooden sluice lintel beam + vertical lifting pegs (matches place_river_embankment.png).
	_add_box(root, Vector3(w + 0.35, 0.18, 0.20), Vector3(0, 1.52, 0), timber)
	_add_box(root, Vector3(w + 0.15, 0.12, 0.14), Vector3(0, 1.24, 0), timber)
	for px: float in [-0.45, 0.45]:
		_add_box(root, Vector3(0.09, 0.55, 0.09), Vector3(px, 1.58, 0), timber)


## Wooden plank bridge across a canal (=) with side rails and pilings.
static func build_bridge(parent: Node3D, rect: Rect2) -> void:
	var root := Node3D.new()
	var c := rect.get_center()
	root.position = Vector3(c.x, 0, c.y)
	parent.add_child(root)

	var timber := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	var w := rect.size.x + 0.22
	var d := rect.size.y

	# Main plank deck.
	_add_box(root, Vector3(w, 0.08, d), Vector3(0, 0.03, 0), timber)
	# Cross planks for visual texture.
	var planks := maxi(int(w * 3.0), 4)
	for i in planks:
		var px := -w * 0.46 + i * (w * 0.92 / float(planks - 1))
		_add_box(root, Vector3(0.16, 0.03, d * 0.94), Vector3(px, 0.075, 0), dark)
	# Low timber edge curbs & corner posts (visual only, no collision).
	for sz: float in [-1.0, 1.0]:
		_add_box(root, Vector3(w, 0.08, 0.08), Vector3(0, 0.10, sz * (d * 0.46)), dark)
		for sx: float in [-1.0, 1.0]:
			_add_cyl(root, 0.05, 0.06, 0.52, Vector3(sx * (w * 0.45), 0.16, sz * (d * 0.46)), dark, Vector3.ZERO, 6)


## Raised earthen paddy bunds + rice-stalk clusters across Pheap's field, matching place_canal_rice_fields.png.
## Returns the shared rice-stalk material so canal_district can shift it from green to dry straw.
static func build_rice_paddies(parent: Node3D, field_rect: Rect2) -> StandardMaterial3D:
	var bund_mat := make_textured_material("bund", COL_BUND, 0.94, 0.07, 2.2)
	var rice_mat := mat_simple("rice_stalks", COL_RICE_GREEN, 0.92)

	# Perimeter and dividing narrow earth bunds (3x3 paddy grid look; low enough to walk cleanly).
	var x0 := field_rect.position.x
	var x1 := field_rect.end.x
	var z0 := field_rect.position.y
	var z1 := field_rect.end.y
	var w := field_rect.size.x
	var h := field_rect.size.y

	for row_frac: float in [0.0, 0.34, 0.67, 1.0]:
		var bz: float = lerpf(z0, z1, row_frac)
		_add_box(parent, Vector3(w + 0.16, 0.09, 0.22), Vector3((x0 + x1) * 0.5, 0.045, bz), bund_mat)
	for col_frac: float in [0.0, 0.5, 1.0]:
		var bx: float = lerpf(x0, x1, col_frac)
		_add_box(parent, Vector3(0.22, 0.09, h + 0.16), Vector3(bx, 0.045, (z0 + z1) * 0.5), bund_mat)

	# MultiMesh rice-stalk tufts inside the paddies (lightweight, high visual richness).
	var stalk := PrismMesh.new()
	stalk.size = Vector3(0.18, 0.28, 0.18)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = stalk

	var rng := RandomNumberGenerator.new()
	rng.seed = 117701
	var transforms: Array[Transform3D] = []
	var z := z0 + 0.45
	while z < z1 - 0.35:
		var x := x0 + 0.45
		while x < x1 - 0.35:
			# Skip bund lines.
			if absf(x - lerpf(x0, x1, 0.5)) > 0.28 and absf(z - lerpf(z0, z1, 0.34)) > 0.25 and absf(z - lerpf(z0, z1, 0.67)) > 0.25:
				var jx := x + rng.randf_range(-0.16, 0.16)
				var jz := z + rng.randf_range(-0.16, 0.16)
				var sy := rng.randf_range(0.75, 1.25)
				var basis := Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(0, TAU), rng.randf_range(-0.1, 0.1)))
				basis = basis.scaled(Vector3(1.0, sy, 1.0))
				transforms.append(Transform3D(basis, Vector3(jx, 0.15 * sy, jz)))
			x += 0.72
		z += 0.72

	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = rice_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return rice_mat


## Iconic Cambodian sugar palm (Borassus flabellifer) with slender curving trunk and real alpha-cutout fan fronds.
static func add_sugar_palm(parent: Node3D, at: Vector3, height := 5.8, lean := Vector2(0.15, 0.08), seed_val := 1) -> void:
	var glb := AssetLoader.load_prop("sugar_palm", height)
	if glb != null:
		glb.position = at
		parent.add_child(glb)
		return
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)

	var trunk_mat := make_textured_material("palm_trunk", COL_PALM_TRUNK, 0.94, 0.08, 2.4)
	var crown_bark := mat_simple("palm_crown_bark", Color(0.28, 0.21, 0.14), 0.92)
	var frond_tex := AssetLoader.load_texture("palm_frond", "albedo")
	var frond_mat: StandardMaterial3D = _mat_cache.get("palm_frond_card")
	if frond_mat == null:
		frond_mat = StandardMaterial3D.new()
		frond_mat.albedo_texture = frond_tex
		frond_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		frond_mat.alpha_scissor_threshold = 0.45
		frond_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		frond_mat.roughness = 0.78
		frond_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mat_cache["palm_frond_card"] = frond_mat

	# 4-segment smoothly tapering curved trunk.
	var cur := Vector3.ZERO
	for s in 4:
		var t0 := float(s) / 4.0
		var t1 := float(s + 1) / 4.0
		var r_bot := lerpf(0.18, 0.09, t0)
		var r_top := lerpf(0.18, 0.09, t1)
		var next := Vector3(lean.x * t1 * t1 * height * 0.22, t1 * height, lean.y * t1 * t1 * height * 0.22)
		var mid := (cur + next) * 0.5
		var delta := next - cur
		var rot := Vector3(-atan2(delta.z, delta.y), 0, atan2(delta.x, delta.y))
		_add_cyl(root, r_top, r_bot, delta.length() + 0.06, mid, trunk_mat, rot, 8)
		cur = next

	var heart := SphereMesh.new()
	heart.radius = 0.18
	heart.height = 0.34
	var h_node := MeshInstance3D.new()
	h_node.mesh = heart
	h_node.material_override = crown_bark
	h_node.position = cur + Vector3(0, 0.02, 0)
	root.add_child(h_node)

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for tier in 3:
		var count := 6 if tier != 1 else 7
		var tier_pitch := -0.25 if tier == 0 else (0.28 if tier == 1 else 0.78)
		var tier_y := 0.22 if tier == 0 else (0.08 if tier == 1 else -0.06)
		var card_size := Vector2(1.55, 1.75) if tier == 1 else Vector2(1.35, 1.55)
		for i in count:
			var yaw := (float(i) / float(count)) * TAU + tier * 0.52 + rng.randf_range(-0.14, 0.14)
			var frond := Node3D.new()
			frond.position = cur + Vector3(0, tier_y, 0)
			frond.rotation = Vector3(0, yaw, 0)
			root.add_child(frond)
			var plane := PlaneMesh.new()
			plane.size = card_size
			var fnode := MeshInstance3D.new()
			fnode.mesh = plane
			fnode.material_override = frond_mat
			fnode.position = Vector3(0, -sin(tier_pitch) * card_size.y * 0.32, card_size.y * 0.44)
			fnode.rotation = Vector3(tier_pitch, PI, rng.randf_range(-0.18, 0.18))
			frond.add_child(fnode)


## Tropical banana plant cluster using alpha-cutout split banana-leaf cards.
static func add_banana_cluster(parent: Node3D, at: Vector3, scale_val := 1.0, seed_val := 7) -> void:
	var glb := AssetLoader.load_prop("banana", 2.2 * scale_val)
	if glb != null:
		glb.position = at
		parent.add_child(glb)
		return
	var root := Node3D.new()
	root.position = at
	root.scale = Vector3.ONE * scale_val
	parent.add_child(root)

	var stem_mat := mat_simple("banana_stem", Color(0.30, 0.42, 0.17), 0.85)
	var leaf_tex := AssetLoader.load_texture("banana_leaf", "albedo")
	var leaf_mat: StandardMaterial3D = _mat_cache.get("banana_leaf_card")
	if leaf_mat == null:
		leaf_mat = StandardMaterial3D.new()
		leaf_mat.albedo_texture = leaf_tex
		leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaf_mat.alpha_scissor_threshold = 0.45
		leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaf_mat.roughness = 0.72
		leaf_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mat_cache["banana_leaf_card"] = leaf_mat

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	_add_cyl(root, 0.08, 0.12, 1.25, Vector3(0, 0.62, 0), stem_mat, Vector3.ZERO, 7)
	for i in 8:
		var yaw := (float(i) / 8.0) * TAU + rng.randf_range(-0.2, 0.2)
		var pitch := rng.randf_range(0.18, 0.68)
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 1.12, 0)
		pivot.rotation = Vector3(0, yaw, 0)
		root.add_child(pivot)
		var plane := PlaneMesh.new()
		plane.size = Vector2(0.95, 1.55)
		var lnode := MeshInstance3D.new()
		lnode.mesh = plane
		lnode.material_override = leaf_mat
		lnode.position = Vector3(0, -sin(pitch) * 0.35, 0.72)
		lnode.rotation = Vector3(pitch, PI, 0)
		pivot.add_child(lnode)


## Dense cluster of river/canal reeds (used along canal banks and the hidden side gate).
static func add_reed_clump(parent: Node3D, at: Vector3, count := 12, radius := 0.55, seed_val := 3) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var mat := mat_simple("reeds", COL_REED, 0.90)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for i in count:
		var ang := rng.randf_range(0, TAU)
		var r := rng.randf_range(0.0, radius)
		var h := rng.randf_range(0.65, 1.25)
		_add_box(
			root,
			Vector3(0.05, h, 0.05),
			Vector3(cos(ang) * r, h * 0.45, sin(ang) * r),
			mat,
			Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0, TAU), rng.randf_range(-0.22, 0.22))
		)


## Tapered Khmer wooden dugout canoe with plank seats and paddle.
static func build_canoe(parent: Node3D, at: Vector3) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var wood := make_textured_material("canoe_wood", Color(0.38, 0.25, 0.14), 0.85, 0.07, 1.6)
	var dark := mat_simple("canoe_dark", COL_TIMBER_DARK, 0.88)
	# Main hull + tapered bow & stern tips.
	_add_box(root, Vector3(1.85, 0.24, 0.62), Vector3(0, 0.06, 0), wood)
	_add_box(root, Vector3(0.65, 0.20, 0.36), Vector3(-1.12, 0.12, 0), wood, Vector3(0, 0, -0.18))
	_add_box(root, Vector3(0.65, 0.20, 0.36), Vector3(1.12, 0.12, 0), wood, Vector3(0, 0, 0.18))
	# Recessed interior dark floor + cross benches.
	_add_box(root, Vector3(1.65, 0.04, 0.46), Vector3(0, 0.17, 0), dark)
	for bx: float in [-0.45, 0.45]:
		_add_box(root, Vector3(0.18, 0.05, 0.56), Vector3(bx, 0.21, 0), wood)


## Builds a custom 3D prop for each interactable object so yellow cubes are replaced by real
## Khmer items (gate winch wheel, notched measuring post, palm-leaf desk, investigation mat, etc.).
## Returns the primary StandardMaterial3D so Interactable.set_highlight() glows cleanly.
static func build_interactable_prop(parent: Node3D, display_name: String, action: String) -> StandardMaterial3D:
	var primary := StandardMaterial3D.new()
	primary.roughness = 0.82

	var timber := make_textured_material("timber", COL_TIMBER, 0.88, 0.06, 1.8)
	var dark := make_textured_material("timber_dark", COL_TIMBER_DARK, 0.90, 0.06, 1.8)
	var stone := make_textured_material("sandstone", COL_SANDSTONE, 0.90, 0.05, 2.5)
	var palm_leaf := mat_simple("palm_leaf_doc", Color(0.84, 0.76, 0.54), 0.88)

	match action:
		"gates":
			# Timber sluice winch wheel on frame.
			primary.albedo_color = Color(0.54, 0.36, 0.18)
			_add_box(parent, Vector3(0.12, 0.95, 0.12), Vector3(-0.32, 0.48, 0), dark)
			_add_box(parent, Vector3(0.12, 0.95, 0.12), Vector3(0.32, 0.48, 0), dark)
			_add_cyl(parent, 0.06, 0.06, 0.78, Vector3(0, 0.72, 0), primary, Vector3(0, 0, PI * 0.5), 8)
			var wheel := TorusMesh.new()
			wheel.inner_radius = 0.24
			wheel.outer_radius = 0.32
			var wnode := MeshInstance3D.new()
			wnode.mesh = wheel
			wnode.material_override = primary
			wnode.position = Vector3(0.38, 0.72, 0)
			wnode.rotation = Vector3(0, 0, PI * 0.5)
			parent.add_child(wnode)
			_add_box(parent, Vector3(0.06, 0.56, 0.06), Vector3(0.38, 0.72, 0), primary)
			_add_box(parent, Vector3(0.06, 0.06, 0.56), Vector3(0.38, 0.72, 0), primary)
		"measure":
			# Tall notched wooden measuring gauge post with white water-level ticks.
			primary.albedo_color = Color(0.62, 0.46, 0.24)
			_add_box(parent, Vector3(0.28, 0.16, 0.28), Vector3(0, 0.08, 0), stone)
			_add_box(parent, Vector3(0.14, 1.35, 0.14), Vector3(0, 0.72, 0), primary)
			for notch in 5:
				_add_box(parent, Vector3(0.17, 0.03, 0.17), Vector3(0, 0.28 + notch * 0.22, 0), palm_leaf)
		"water_log":
			# Wooden clerk's writing table with palm-leaf water ledger & ink pot.
			primary.albedo_color = Color(0.76, 0.65, 0.42)
			_add_box(parent, Vector3(0.86, 0.08, 0.58), Vector3(0, 0.62, 0), timber)
			for sx in [-0.36, 0.36]:
				for sz in [-0.22, 0.22]:
					_add_box(parent, Vector3(0.08, 0.62, 0.08), Vector3(sx, 0.31, sz), dark)
			_add_box(parent, Vector3(0.46, 0.04, 0.24), Vector3(-0.08, 0.68, 0), primary)
			_add_cyl(parent, 0.06, 0.07, 0.10, Vector3(0.26, 0.71, -0.08), mat_simple("ink", Color(0.14, 0.13, 0.15), 0.45))
		"board":
			# Investigation table: woven mat with palm-leaf clue strips and indigo/crimson threads.
			primary.albedo_color = Color(0.82, 0.72, 0.48)
			_add_box(parent, Vector3(0.95, 0.08, 0.68), Vector3(0, 0.58, 0), timber)
			for sx in [-0.40, 0.40]:
				for sz in [-0.26, 0.26]:
					_add_box(parent, Vector3(0.08, 0.58, 0.08), Vector3(sx, 0.29, sz), dark)
			_add_box(parent, Vector3(0.82, 0.03, 0.56), Vector3(0, 0.635, 0), primary)
			_add_box(parent, Vector3(0.22, 0.02, 0.14), Vector3(-0.20, 0.66, -0.10), palm_leaf, Vector3(0, 0.15, 0))
			_add_box(parent, Vector3(0.22, 0.02, 0.14), Vector3(0.18, 0.66, 0.10), palm_leaf, Vector3(0, -0.12, 0))
			_add_box(parent, Vector3(0.46, 0.015, 0.025), Vector3(0.0, 0.665, 0.0), mat_simple("virendra_crimson", COL_CRIMSON, 0.7), Vector3(0, -0.45, 0))
		"boat":
			# Mooring bollard with coiled rope & lantern peg at river landing.
			primary.albedo_color = Color(0.56, 0.42, 0.24)
			_add_cyl(parent, 0.12, 0.14, 0.82, Vector3(0, 0.41, 0), primary, Vector3.ZERO, 8)
			var rope := TorusMesh.new()
			rope.inner_radius = 0.12
			rope.outer_radius = 0.18
			var rnode := MeshInstance3D.new()
			rnode.mesh = rope
			rnode.material_override = palm_leaf
			rnode.position = Vector3(0, 0.52, 0)
			parent.add_child(rnode)
		_:
			# Dialogue objects by name: Rith's mat, Reservoir road, Reeds, Estate wall.
			if display_name.contains("mat"):
				primary.albedo_color = Color(0.78, 0.68, 0.46)
				_add_box(parent, Vector3(0.88, 0.06, 1.35), Vector3(0, 0.03, 0), primary)
				_add_cyl(parent, 0.12, 0.12, 0.52, Vector3(0, 0.12, -0.46), mat_simple("pillow", Color(0.32, 0.38, 0.52), 0.9), Vector3(0, 0, PI * 0.5), 8)
			elif display_name.contains("Reeds"):
				primary.albedo_color = COL_REED
				add_reed_clump(parent, Vector3.ZERO, 16, 0.48, 404)
				# Hidden wooden side-gate beam peeking behind the reeds.
				_add_box(parent, Vector3(0.55, 0.48, 0.14), Vector3(0, 0.24, -0.22), primary)
			elif display_name.contains("Reservoir road"):
				# Timber marker post + sealed clay water jar left near the road.
				primary.albedo_color = Color(0.56, 0.36, 0.24)
				_add_cyl(parent, 0.08, 0.10, 0.95, Vector3(-0.22, 0.47, 0), dark, Vector3.ZERO, 6)
				_add_cyl(parent, 0.18, 0.24, 0.46, Vector3(0.16, 0.23, 0.10), primary, Vector3.ZERO, 8)
				_add_cyl(parent, 0.12, 0.12, 0.08, Vector3(0.16, 0.48, 0.10), mat_simple("virendra_crimson", COL_CRIMSON, 0.7), Vector3.ZERO, 8)
			elif display_name.contains("Estate wall"):
				# Climbing tree trunk & stone bench beside the wall, with lush green canopy peeking over.
				primary.albedo_color = Color(0.34, 0.54, 0.22)
				_add_cyl(parent, 0.14, 0.18, 1.6, Vector3(0.28, 0.8, 0), make_textured_material("palm_trunk", COL_PALM_TRUNK, 0.92), Vector3(0, 0, 0.12), 6)
				var canopy := SphereMesh.new()
				canopy.radius = 0.75
				canopy.height = 1.05
				var cnode := MeshInstance3D.new()
				cnode.mesh = canopy
				cnode.material_override = primary
				cnode.position = Vector3(0.38, 1.75, 0)
				parent.add_child(cnode)
			elif display_name.contains("Hidden culvert"):
				# Custom culvert timber drain & crimson wax seal are attached directly by canal_district.gd.
				primary.albedo_color = COL_CRIMSON
			else:
				primary.albedo_color = Color(0.68, 0.54, 0.30)
				_add_box(parent, Vector3(0.65, 0.48, 0.65), Vector3(0, 0.24, 0), primary)
	return primary


## Wet mud ox-cart wheel ruts on the reservoir road (shown from Day 4 onward when night carts run).
static func build_cart_ruts(parent: Node3D, at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var mud := mat_simple("wet_mud_ruts", COL_MUD_WET, 0.35)
	for sz: float in [-0.36, 0.36]:
		_add_box(root, Vector3(8.5, 0.025, 0.16), Vector3(0, 0.015, sz), mud)
	return root


## Distant Angkor Wat five-tower temple silhouette + misty palm treeline on the north horizon,
## matching place_canal_rice_fields.png and place_river_embankment.png.
static func build_angkor_horizon(parent: Node3D, map_size: Vector2i) -> void:
	var root := Node3D.new()
	root.name = "AngkorHorizon"
	parent.add_child(root)

	var haze_stone := mat_simple("horizon_stone", Color(0.56, 0.51, 0.43), 0.96)
	var haze_tree := mat_simple("horizon_tree", Color(0.33, 0.40, 0.27), 0.96)
	var mid_x := map_size.x * 0.5

	# Far outer ground apron placed safely below canal beds (-0.35 m) so water and beds never get covered.
	var apron_mat := make_textured_material("outer_ground", Color(0.66, 0.59, 0.42), 0.95, 0.03, 1.2, Vector3(0.25, 0.25, 0.25))
	_add_box(root, Vector3(170.0, 0.4, 150.0), Vector3(mid_x, -0.62, map_size.y * 0.5), apron_mat)

	# Distant palm treeline band around north, west, and east outskirts.
	var rng := RandomNumberGenerator.new()
	rng.seed = 117799
	for i in 38:
		var tx := -16.0 + i * 2.2 + rng.randf_range(-0.6, 0.6)
		var tz := rng.randf_range(-24.0, -9.0)
		var th := rng.randf_range(3.2, 6.2)
		var crown := SphereMesh.new()
		crown.radius = rng.randf_range(1.4, 2.5)
		crown.height = crown.radius * 1.35
		var cnode := MeshInstance3D.new()
		cnode.mesh = crown
		cnode.material_override = haze_tree
		cnode.position = Vector3(tx, th * 0.65, tz)
		cnode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cnode)

	# Iconic 5-tower Angkor Wat silhouette far to the northeast (matching place_canal_rice_fields.png).
	var temple := Node3D.new()
	temple.position = Vector3(mid_x + 12.0, 0.0, -34.0)
	root.add_child(temple)
	# Gallery base.
	_add_box(temple, Vector3(26.0, 3.2, 6.0), Vector3(0, 1.6, 0), haze_stone)
	# Five lotus-bud prang towers (tall central, two mid, two outer).
	var towers := [
		Vector3(0.0, 11.5, 0.0),
		Vector3(-4.8, 8.2, 0.8),
		Vector3(4.8, 8.2, 0.8),
		Vector3(-9.5, 6.2, 1.4),
		Vector3(9.5, 6.2, 1.4),
	]
	for t: Vector3 in towers:
		var base_r := 1.8 if absf(t.x) < 1.0 else 1.25
		_add_cyl(temple, base_r * 0.35, base_r, t.y, Vector3(t.x, t.y * 0.5 + 2.4, t.z), haze_stone, Vector3.ZERO, 8)
		_add_cyl(temple, 0.12, base_r * 0.38, 1.8, Vector3(t.x, t.y + 3.1, t.z), haze_stone, Vector3.ZERO, 6)
