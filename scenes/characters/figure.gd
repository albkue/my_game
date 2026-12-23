extends Node3D
## Realistic-proportion Khmer character figure (~1.70 m tall).
## Automatically loads a sculpted .glb from art/models/characters/ (data/models.json) when present;
## otherwise builds an anatomical multi-part figure with painted face, textured skin, sculpted
## pleated sampot cloth (SurfaceTool), and signature props matching Character Design & concept_*.png.

const LOOKS_PATH := "res://data/characters.json"
const AssetLoader := preload("res://scenes/systems/asset_loader.gd")
const SKIN := Color(0.52, 0.35, 0.23)
const SKIN_MUD := Color(0.42, 0.32, 0.22)
const GOLD := Color(0.84, 0.67, 0.24)
const WOOD_ROD := Color(0.60, 0.44, 0.25)
const CLOTH_BAG := Color(0.86, 0.81, 0.70)
const CORD_COLOR := Color(0.76, 0.64, 0.42)
const BASKET := Color(0.64, 0.50, 0.30)

static var _looks: Dictionary = {}

var cloth_material: StandardMaterial3D  # main lower-cloth colour; glows when highlighted
var _glb_anim: AnimationPlayer
var _glb_idle := ""
var _glb_walk := ""
var _glb_meshes: Array[MeshInstance3D] = []
var _glb_playing := ""
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _torso_pivot: Node3D
var _idle_arm_base := {}


## The look for a character name: {"cloth": Color, "hair": Color, "top": Color or null}.
static func look_for(character: String) -> Dictionary:
	if _looks.is_empty():
		_looks = JSON.parse_string(FileAccess.get_file_as_string(LOOKS_PATH))
	var spec: Dictionary = _looks["characters"].get(character, _looks["default"])
	var cloth := Color.html(spec["cloth"])
	return {
		"cloth": cloth,
		"hair": Color.html(spec.get("hair", "#1A1714")),
		"top": Color.html(spec["top"]) if spec.has("top") else null,
		"height": float(spec["height"]) if spec.has("height") else 0.0,  # 0 = the body template's own
		"width": float(spec["width"]) if spec.has("width") else 0.0,
		"stoop": float(spec["stoop"]) if spec.has("stoop") else NAN,  # torso lean in radians; NAN = the template's own
		"skin": Color.html(spec["skin"]) if spec.has("skin") else null,
		"hair_style": String(spec.get("hair_style", "bun")),
		"accent": Color.html(spec["accent"]) if spec.has("accent") else cloth.lightened(0.28),
		"accessories": Array(spec.get("accessories", [])),
	}


func setup(character: String) -> void:
	var look := look_for(character)
	var is_virendra := character == "Lord Virendra"

	# Build cloth material with woven cotton pleats (keeping exact albedo_color for test_art.gd).
	cloth_material = _make_cloth_material(look["cloth"], is_virendra)

	# If a real sculpted .glb exists in art/models/characters/ (data/models.json), use it directly!
	var glb := AssetLoader.load_character(character)
	if not glb.is_empty():
		add_child(glb["node"])
		_glb_anim = glb["anim"]
		_glb_idle = glb["idle"]
		_glb_walk = glb["walk"]
		_glb_meshes = glb["meshes"]
		if _glb_anim and not _glb_idle.is_empty():
			_glb_anim.play(_glb_idle)
			_glb_playing = _glb_idle
		return

	var is_rith := character == "Rith"
	var is_chenda := character == "Chenda"
	var is_ta_som := character == "Ta Som"
	var is_guard := character == "Night guard" or character == "Watchman"
	var is_female: bool = look["top"] != null

	# Realistic 7-8 head proportions per character silhouette (Character Design: Read from above).
	var height_scale := 1.0
	var width_scale := 1.0
	if is_chenda:
		height_scale = 0.89
		width_scale = 0.86
	elif is_ta_som:
		height_scale = 0.94
		width_scale = 0.88
	elif is_virendra:
		height_scale = 1.03
		width_scale = 1.24
	elif is_rith:
		height_scale = 1.03
		width_scale = 0.94
	elif is_female:
		height_scale = 0.96
		width_scale = 0.90

	if look["height"] > 0.0:
		height_scale = look["height"]
	if look["width"] > 0.0:
		width_scale = look["width"]
	scale = Vector3(width_scale, height_scale, width_scale)

	var skin := _make_skin_material(false)
	if look["skin"] != null:  # a darker or paler tone (sunburnt boatman, tanned soldier)
		skin.albedo_color = look["skin"]
	var mud_skin := _make_skin_material(true)
	var hair := _mat(look["hair"], 0.68)

	# Articulated legs with tapered thighs, knees, calves, and mud-splattered shins for Rith/Chenda.
	_left_leg = _make_leg(Vector3(-0.095, 0.78, 0), skin, mud_skin if (is_rith or is_chenda) else skin)
	_right_leg = _make_leg(Vector3(0.095, 0.78, 0), skin, mud_skin if (is_rith or is_chenda) else skin)

	# Upper body pivot (subtle natural stoop for Rith & Ta Som).
	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0, 0.78, 0)
	if is_rith:
		_torso_pivot.rotation.x = 0.055
	elif is_ta_som:
		_torso_pivot.rotation.x = 0.14
	if not is_nan(look["stoop"]):
		_torso_pivot.rotation.x = look["stoop"]
	add_child(_torso_pivot)

	# Sculpted pleated Khmer sampot skirt (wavy vertical folds + waist tie knot + front drape panel).
	var skirt_h := 0.62 if (is_virendra or (is_female and not is_chenda)) else 0.48
	var sampot := MeshInstance3D.new()
	sampot.mesh = _make_pleated_sampot(0.175, 0.225, skirt_h, 24, 7)
	sampot.material_override = cloth_material
	sampot.position = Vector3(0, 0.07, 0)
	_torso_pivot.add_child(sampot)

	# Wrapped front sampot knot & folded cloth flap (distinctive Khmer wrap from concept_*.png).
	_sphere(_torso_pivot, 0.062, 0.052, Vector3(0.0, 0.05, 0.165), cloth_material)
	var flap := MeshInstance3D.new()
	flap.mesh = _make_pleated_sampot(0.055, 0.085, skirt_h * 0.78, 10, 3)
	flap.material_override = cloth_material
	flap.position = Vector3(0.0, 0.04, 0.115)
	flap.scale = Vector3(1.1, 1.0, 0.45)
	_torso_pivot.add_child(flap)

	# Waist belt / sash (gold trim for Virendra, twisted cloth roll for others).
	var sash_mat := _mat(GOLD, 0.32, 0.82) if is_virendra else _make_cloth_material(look["cloth"].darkened(0.14), false)
	_cyl(_torso_pivot, 0.185, 0.185, 0.075, Vector3(0, 0.06, 0), sash_mat, Vector3.ZERO, 16)

	# Anatomical sculpted torso (narrower waist flaring to natural chest & shoulders).
	var torso_top := 0.155 if is_female else 0.185
	var torso_mid := 0.132 if is_female else 0.152
	_cyl(_torso_pivot, torso_top, torso_mid, 0.28, Vector3(0, 0.37, 0), skin, Vector3.ZERO, 14)  # chest
	_cyl(_torso_pivot, torso_mid, 0.152, 0.19, Vector3(0, 0.16, 0), skin, Vector3.ZERO, 14)  # abdomen/hips
	# Rounded anatomical shoulder girdle (wider collarbone silhouette, not a ball).
	var shoulders := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.22
	shoulders.mesh = sm
	shoulders.material_override = skin
	shoulders.position = Vector3(0, 0.49, 0)
	shoulders.scale = Vector3(1.48 if not is_female else 1.25, 0.75, 0.82)
	_torso_pivot.add_child(shoulders)

	# Breast cloth / upper wrap for Chenda, Bopha, and adult women (from characters.json).
	if look["top"] != null:
		var top_mat := _make_cloth_material(look["top"], false)
		_cyl(_torso_pivot, torso_top + 0.012, torso_mid + 0.012, 0.21, Vector3(0, 0.35, 0), top_mat, Vector3.ZERO, 16)

	# Sculpted neck + realistic oval head with painted Khmer facial features + messy topknot bun.
	_cyl(_torso_pivot, 0.048, 0.062, 0.105, Vector3(0, 0.585, 0), skin, Vector3.ZERO, 10)
	var face_key := "face_male"
	if is_rith:
		face_key = "face_rith"
	elif is_ta_som:
		face_key = "face_ta_som"
	elif is_female:
		face_key = "face_female"
	var head_mat := _make_face_material(face_key)
	if look["skin"] != null:
		head_mat.albedo_color = look["skin"]
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.112
	hm.height = 0.265
	hm.radial_segments = 18
	hm.rings = 12
	head.mesh = hm
	head.material_override = head_mat
	head.position = Vector3(0, 0.725, 0.008)
	head.scale = Vector3(0.92, 1.0, 0.98)
	head.rotation.y = -PI * 0.5  # align U=0.5 painted face directly forward along +Z
	_torso_pivot.add_child(head)

	# Subtle sculpted nose bridge & ears for side-profile realism.
	_box(_torso_pivot, Vector3(0.026, 0.048, 0.036), Vector3(0, 0.715, 0.112), skin, Vector3(-0.22, 0, 0))
	for sx: float in [-1.0, 1.0]:
		_sphere(_torso_pivot, 0.022, 0.032, Vector3(sx * 0.104, 0.72, 0.0), skin)

	# Layered hair knot (Khmer topknot bun + soft loose hair volume).
	if look["hair_style"] == "short":  # cropped hair: a close cap, no knot
		_sphere(_torso_pivot, 0.108, 0.085, Vector3(0, 0.79, -0.014), hair)
	else:
		_sphere(_torso_pivot, 0.062, 0.056, Vector3(0, 0.875, -0.032), hair)
		_sphere(_torso_pivot, 0.044, 0.038, Vector3(0, 0.845, -0.075), hair)

	# Articulated natural arms (angled slightly outward from shoulders with bent elbows).
	var shoulder_x := 0.215 if not is_female else 0.185
	_left_arm = _make_arm(_torso_pivot, Vector3(-shoulder_x, 0.495, 0), skin, -0.09)
	_right_arm = _make_arm(_torso_pivot, Vector3(shoulder_x, 0.495, 0), skin, 0.09)

	_add_accessories(look["accessories"], look["accent"], skin)

	# Signature character props (Character Design & concept_*.png).
	if is_rith:
		_add_rith_props()
	elif is_ta_som:
		_add_cane(_right_arm, 1.18)
	elif is_chenda or character == "Mae Srey" or character == "Pheap":
		_add_basket(_left_arm, character == "Chenda")
	elif is_virendra:
		_add_virendra_accents(look["cloth"])
	elif is_guard:
		_add_spear(_right_arm)


## Builds a smooth flared pleated cloth mesh (draped Khmer sampot) using SurfaceTool.
static func _make_pleated_sampot(r_top: float, r_bot: float, height: float, radial_segs: int, pleats: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 5
	for y_i in rings:
		var v0 := float(y_i) / float(rings)
		var v1 := float(y_i + 1) / float(rings)
		var y0 := -v0 * height
		var y1 := -v1 * height
		for i in radial_segs:
			var u0 := float(i) / float(radial_segs)
			var u1 := float(i + 1) / float(radial_segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU
			var p00 := _sampot_pt(a0, v0, y0, r_top, r_bot, pleats)
			var p10 := _sampot_pt(a1, v0, y0, r_top, r_bot, pleats)
			var p01 := _sampot_pt(a0, v1, y1, r_top, r_bot, pleats)
			var p11 := _sampot_pt(a1, v1, y1, r_top, r_bot, pleats)

			st.set_uv(Vector2(u0 * 2.0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1 * 2.0, v0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1 * 2.0, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0 * 2.0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1 * 2.0, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0 * 2.0, v1))
			st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


static func _sampot_pt(angle: float, v: float, y: float, r_top: float, r_bot: float, pleats: int) -> Vector3:
	var base_r := lerpf(r_top, r_bot, v)
	var fold := sin(angle * float(pleats)) * 0.016 * (0.25 + 0.75 * v)
	var rx := (base_r + fold) * 1.06
	var rz := (base_r + fold) * 0.88
	return Vector3(cos(angle) * rx, y, sin(angle) * rz)


func _make_cloth_material(color: Color, is_virendra_silk: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.62 if is_virendra_silk else 0.88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if is_virendra_silk:
		var silk_alb := AssetLoader.load_texture("virendra_silk", "albedo")
		var silk_nrm := AssetLoader.load_texture("virendra_silk", "normal")
		var silk_rgh := AssetLoader.load_texture("virendra_silk", "roughness")
		if silk_alb != null:
			# Keep exact crimson albedo_color for test_art.gd while using silk normal/roughness sheen.
			mat.normal_enabled = silk_nrm != null
			mat.normal_texture = silk_nrm
			mat.normal_scale = 0.9
			mat.roughness_texture = silk_rgh
	else:
		var alb := AssetLoader.load_texture("cloth_weave", "albedo")
		var nrm := AssetLoader.load_texture("cloth_weave", "normal")
		var rgh := AssetLoader.load_texture("cloth_weave", "roughness")
		if alb != null:
			mat.albedo_texture = alb
		if nrm != null:
			mat.normal_enabled = true
			mat.normal_texture = nrm
			mat.normal_scale = 0.85
		if rgh != null:
			mat.roughness_texture = rgh
	return mat


func _make_skin_material(muddy: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.78, 0.72) if muddy else Color.WHITE
	mat.roughness = 0.88 if muddy else 0.58
	var alb := AssetLoader.load_texture("skin_tone", "albedo")
	var nrm := AssetLoader.load_texture("skin_tone", "normal")
	if alb != null:
		mat.albedo_texture = alb
		if muddy:
			mat.albedo_color = Color(0.76, 0.72, 0.64)
	else:
		mat.albedo_color = SKIN_MUD if muddy else SKIN
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
		mat.normal_scale = 0.45
	return mat


func _make_face_material(face_key: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.58
	var tex := AssetLoader.load_texture(face_key, "albedo")
	if tex != null:
		mat.albedo_texture = tex
	else:
		mat.albedo_color = SKIN
	return mat


func _make_leg(hip_pos: Vector3, skin: Material, shin_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = hip_pos
	add_child(pivot)
	_cyl(pivot, 0.068, 0.052, 0.39, Vector3(0, -0.20, 0), skin, Vector3.ZERO, 10)  # thigh
	_sphere(pivot, 0.050, 0.048, Vector3(0, -0.39, 0.008), skin)  # knee
	_cyl(pivot, 0.052, 0.036, 0.35, Vector3(0, -0.57, -0.005), shin_mat, Vector3.ZERO, 10)  # calf & mud shin
	_box(pivot, Vector3(0.072, 0.042, 0.165), Vector3(0, -0.755, 0.035), shin_mat)  # bare foot
	return pivot


func _make_arm(parent: Node3D, shoulder_pos: Vector3, skin: Material, outward_tilt: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = shoulder_pos
	pivot.rotation.z = outward_tilt
	parent.add_child(pivot)
	_sphere(pivot, 0.054, 0.054, Vector3.ZERO, skin)  # deltoid
	_cyl(pivot, 0.046, 0.038, 0.25, Vector3(0, -0.13, 0), skin, Vector3.ZERO, 10)  # upper arm
	_sphere(pivot, 0.038, 0.038, Vector3(0, -0.255, 0), skin)  # elbow
	_cyl(pivot, 0.037, 0.030, 0.23, Vector3(0, -0.37, 0.025), skin, Vector3(-0.18, 0, 0), 10)  # forearm
	_sphere(pivot, 0.036, 0.042, Vector3(0, -0.49, 0.05), skin)  # hand
	return pivot


## Small details that tell people apart at a glance, named in data/characters.json "accessories". `accent` is the
## colour of the cloth ones. A cane, spear or basket takes the right or left hand like the signature props do.
func _add_accessories(names: Array, accent: Color, _skin: Material) -> void:
	if names.is_empty():
		return
	var cloth := _make_cloth_material(accent, false)
	for accessory: String in names:
		match accessory:
			"headband":
				_cyl(_torso_pivot, 0.113, 0.113, 0.034, Vector3(0, 0.79, 0.006), cloth, Vector3.ZERO, 16)
			"rope_band":  # the coiled-rope body protection of the Bayon reliefs: a thick diagonal band of coils
				var rope := _mat(accent, 0.95)
				_box(_torso_pivot, Vector3(0.42, 0.085, 0.34), Vector3(0, 0.33, 0), rope, Vector3(0, 0, -0.68))
				for coil in 5:
					_sphere(_torso_pivot, 0.05, 0.05, Vector3(-0.14 + coil * 0.07, 0.43 - coil * 0.08, 0.17), rope)
			"arm_cloth":  # an old cloth bound round the forearm
				_cyl(_left_arm, 0.045, 0.041, 0.13, Vector3(0, -0.40, 0.03), cloth, Vector3(-0.18, 0, 0), 10)
			"shoulder_cloth":  # a cloth thrown over one shoulder
				_box(_torso_pivot, Vector3(0.10, 0.42, 0.24), Vector3(-0.13, 0.35, -0.005), cloth, Vector3(0.1, 0, 0.22))
			"apron":
				_box(_torso_pivot, Vector3(0.22, 0.40, 0.025), Vector3(0, -0.12, 0.205), cloth, Vector3(-0.04, 0, 0))
			"gold_ornament":
				_sphere(_torso_pivot, 0.034, 0.034, Vector3(0.05, 0.885, -0.01), _mat(GOLD, 0.3, 0.85))
			"cane":
				_add_cane(_right_arm, 1.0)
			"spear":
				_add_spear(_right_arm)
			"basket":
				_add_basket(_left_arm, false)


func _add_rith_props() -> void:
	# Tall marked measuring rod held in Rith's right hand (taller than his head: concept_rith.png).
	var rod_mat := _mat(WOOD_ROD, 0.84)
	var notch_mat := _mat(Color(0.24, 0.16, 0.10), 0.90)
	_right_arm.rotation.x = -0.30
	_cyl(_right_arm, 0.022, 0.025, 2.04, Vector3(0.04, -0.18, 0.16), rod_mat, Vector3(0.28, 0, 0), 8)
	for n in 8:
		var y_off := -0.78 + n * 0.22
		_cyl(_right_arm, 0.025, 0.025, 0.015, Vector3(0.04, y_off, 0.16 - (y_off + 0.18) * 0.28), notch_mat, Vector3(0.28, 0, 0), 8)
	# Undyed woven cotton cloth sling bag draped over left shoulder (concept_rith.png).
	var bag_mat := _make_cloth_material(CLOTH_BAG, false)
	_box(_torso_pivot, Vector3(0.085, 0.44, 0.24), Vector3(-0.125, 0.35, -0.01), bag_mat, Vector3(0.14, 0, 0.20))
	_sphere(_torso_pivot, 0.135, 0.165, Vector3(-0.17, 0.09, -0.12), bag_mat)
	# Knotted water-day counting cord hanging at Rith's waist.
	var cord_mat := _mat(CORD_COLOR, 0.90)
	_cyl(_torso_pivot, 0.010, 0.010, 0.32, Vector3(0.11, -0.09, 0.15), cord_mat, Vector3(0.06, 0, -0.12), 6)
	for k in 3:
		_sphere(_torso_pivot, 0.016, 0.016, Vector3(0.12 + k * 0.01, -0.08 - k * 0.08, 0.155), cord_mat)


func _add_cane(arm: Node3D, length: float) -> void:
	arm.rotation.x = -0.25
	_cyl(arm, 0.020, 0.016, length, Vector3(0.02, -length * 0.44, 0.13), _mat(Color(0.32, 0.22, 0.14), 0.90), Vector3(0.22, 0, 0), 6)


func _add_basket(arm: Node3D, is_fish_basket: bool) -> void:
	var bmat := _mat(BASKET, 0.92)
	var r := 0.15 if is_fish_basket else 0.18
	_cyl(arm, r, r * 0.72, 0.26, Vector3(-0.07, -0.44, 0.06), bmat, Vector3.ZERO, 10)


func _add_virendra_accents(crimson: Color) -> void:
	var gold := _mat(GOLD, 0.28, 0.86)
	var sash := _make_cloth_material(crimson, true)
	# Diagonal crimson-and-gold sash across chest, heavy gold armbands, bracelets, and hair band.
	_box(_torso_pivot, Vector3(0.42, 0.085, 0.34), Vector3(0, 0.33, 0), sash, Vector3(0, 0, 0.68))
	_cyl(_left_arm, 0.056, 0.056, 0.065, Vector3(0, -0.13, 0), gold, Vector3.ZERO, 10)
	_cyl(_right_arm, 0.056, 0.056, 0.065, Vector3(0, -0.13, 0), gold, Vector3.ZERO, 10)
	_cyl(_left_arm, 0.042, 0.042, 0.045, Vector3(0, -0.43, 0.03), gold, Vector3(-0.18, 0, 0), 10)
	_cyl(_right_arm, 0.042, 0.042, 0.045, Vector3(0, -0.43, 0.03), gold, Vector3(-0.18, 0, 0), 10)
	_cyl(_torso_pivot, 0.068, 0.068, 0.028, Vector3(0, 0.855, -0.032), gold, Vector3.ZERO, 10)


func _add_spear(arm: Node3D) -> void:
	arm.rotation.x = -0.26
	_cyl(arm, 0.018, 0.020, 1.98, Vector3(0.02, -0.08, 0.14), _mat(Color(0.30, 0.20, 0.12), 0.88), Vector3(0.22, 0, 0), 6)
	_cyl(arm, 0.004, 0.032, 0.24, Vector3(0.02, 0.96, -0.08), _mat(Color(0.62, 0.64, 0.68), 0.35, 0.80), Vector3(0.22, 0, 0), 6)


## Standing still, alive: breathing, weight shifting, loose arms, and (talk 0..1) the nod and hand gesture of
## someone speaking. `t` is a running clock (each person gets her own offset). Procedural figures only: a rigged
## .glb plays its own idle clip.
func idle(t: float, talk := 0.0, wary := 0.0) -> void:
	if _glb_anim != null or _torso_pivot == null or _left_arm == null:
		return
	if _idle_arm_base.is_empty():  # props (a cane, a spear, a rod) set their arm's resting angle
		_idle_arm_base = {"left": _left_arm.rotation.x, "right": _right_arm.rotation.x}
	var shift := sin(t * 0.37)
	_left_leg.rotation.x = 0.0
	_right_leg.rotation.x = 0.0
	_left_leg.rotation.z = shift * 0.025
	_right_leg.rotation.z = shift * 0.025
	_torso_pivot.position.y = 0.78 + sin(t * 1.7) * 0.006
	_torso_pivot.position.x = shift * 0.012
	_torso_pivot.rotation.z = -shift * 0.03
	_torso_pivot.rotation.x = talk * 0.035 * sin(t * 3.7) + wary * 0.2  # wary: head and shoulders down
	_left_arm.rotation.x = float(_idle_arm_base["left"]) + sin(t * 1.3 + 1.0) * 0.035 - talk * 0.15 * (0.5 + 0.5 * sin(t * 3.1))
	_right_arm.rotation.x = float(_idle_arm_base["right"]) + sin(t * 1.1) * 0.035 - talk * (0.55 + 0.3 * sin(t * 4.3))


## Animates either a real rigged .glb AnimationPlayer (walk/idle clips) or procedural limbs.
func set_walk_cycle(phase: float, moving: bool) -> void:
	if _glb_anim != null:
		var want := _glb_walk if (moving and not _glb_walk.is_empty()) else _glb_idle
		if not want.is_empty() and _glb_playing != want:
			_glb_anim.play(want, 0.2)
			_glb_playing = want
		return
	if not _left_leg:
		return
	var swing := sin(phase) * 0.40 if moving else 0.0
	_left_leg.rotation.x = swing
	_right_leg.rotation.x = -swing
	_left_arm.rotation.x = -swing * 0.60
	if _torso_pivot:
		_torso_pivot.position.y = 0.78 + (absf(sin(phase)) * 0.03 if moving else 0.0)


## Applies a gentle warm rim highlight to realistic .glb character meshes when targeted.
func set_model_highlight(on: bool) -> void:
	if _glb_meshes.is_empty():
		return
	var overlay: StandardMaterial3D = null
	if on:
		overlay = StandardMaterial3D.new()
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.albedo_color = Color(1.0, 0.90, 0.65, 0.18)
	for m in _glb_meshes:
		m.material_overlay = overlay


func _mat(color: Color, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_part(parent, mesh, pos, material, rot)


func _cyl(parent: Node3D, top_r: float, bot_r: float, height: float, pos: Vector3, material: Material, rot := Vector3.ZERO, segs := 8) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = segs
	_part(parent, mesh, pos, material, rot)


func _sphere(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height * 2.0
	mesh.radial_segments = 14
	mesh.rings = 10
	_part(parent, mesh, pos, material, Vector3.ZERO)


func _part(parent: Node3D, mesh: Mesh, pos: Vector3, material: Material, rot: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = pos
	part.rotation = rot
	parent.add_child(part)
