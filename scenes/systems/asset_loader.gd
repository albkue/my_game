extends RefCounted
## Drop-in realistic asset loader for glTF/GLB 3D models (data/models.json) and PBR texture
## folders (res://art/textures/<key>/albedo.png, normal.png, roughness.png, ao.png).
## Any real sculpted character, building, prop, or photo-scanned PBR texture placed in art/
## automatically replaces its procedural placeholder with zero code changes.

const MODELS_PATH := "res://data/models.json"
const TEXTURES_DIR := "res://art/textures"
const TERRAIN_SHADER := preload("res://scenes/world/terrain_splat.gdshader")
const VisualPalette := preload("res://scenes/systems/visual_palette.gd")
const RELIEF_STONE := Color(0.72, 0.65, 0.53)
const RELIEF_PLATES := {"glory": ["king", "army", "gods"], "people": ["workers", "boatmen", "dancers"]}
const CAMP_ASH := 0.55  # share of the camp's ground under ash

static var _registry: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _pbr_cache: Dictionary = {}


static func _load_registry() -> Dictionary:
	if _registry.is_empty() and FileAccess.file_exists(MODELS_PATH):
		_registry = JSON.parse_string(FileAccess.get_file_as_string(MODELS_PATH))
	return _registry


## Attempts to load a realistic 3D character (.glb/.gltf/.tscn) from data/models.json.
## Returns {"node": Node3D, "anim": AnimationPlayer, "idle": String, "walk": String, "meshes": Array}
## or an empty Dictionary if no model file exists yet.
static func load_character(character_name: String) -> Dictionary:
	var reg := _load_registry()
	var chars: Dictionary = reg.get("characters", {})
	if not chars.has(character_name):
		return {}
	var spec: Dictionary = chars[character_name]
	var path: String = spec.get("path", "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return {}
	var packed: PackedScene = load(path)
	if packed == null:
		return {}
	var inst: Node3D = packed.instantiate()
	var wrapper := Node3D.new()
	wrapper.name = "RealisticModel"
	wrapper.add_child(inst)

	# Auto-scale to target realistic human height and ground feet cleanly at y = 0.
	var target_h: float = float(spec.get("height", 1.68))
	var bounds := _combined_aabb(inst)
	if bounds.size.y > 0.01:
		var s := target_h / bounds.size.y
		inst.scale = Vector3.ONE * s
		inst.position.y = -bounds.position.y * s
		inst.position.x = -(bounds.position.x + bounds.size.x * 0.5) * s
		inst.position.z = -(bounds.position.z + bounds.size.z * 0.5) * s
	wrapper.rotation.y = deg_to_rad(float(spec.get("yaw", 0.0)))

	var anim: AnimationPlayer = _find_animation_player(inst)
	var idle_clip := _match_clip(anim, spec.get("idle", ["Idle", "idle"]))
	var walk_clip := _match_clip(anim, spec.get("walk", ["Walk", "walk"]))
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)

	return {
		"node": wrapper,
		"anim": anim,
		"idle": idle_clip,
		"walk": walk_clip,
		"meshes": meshes,
	}


## Attempts to load a realistic building .glb fitted to `rect` on the ground plane.
static func load_building(key: String, rect: Rect2) -> Node3D:
	var reg := _load_registry()
	var spec: Dictionary = reg.get("buildings", {}).get(key, {})
	var path: String = spec.get("path", "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path)
	if packed == null:
		return null
	if spec.has("footprint"):
		return _houses_in(packed, spec["footprint"], rect)
	var inst: Node3D = packed.instantiate()
	var wrapper := Node3D.new()
	var c := rect.get_center()
	wrapper.position = Vector3(c.x, 0, c.y)
	wrapper.rotation.y = deg_to_rad(float(spec.get("yaw", 0.0)))
	wrapper.add_child(inst)

	var bounds := _combined_aabb(inst)
	if bounds.size.x > 0.01 and bounds.size.z > 0.01:
		var s := minf(rect.size.x / bounds.size.x, rect.size.y / bounds.size.z)
		inst.scale = Vector3.ONE * s
		inst.position.y = -bounds.position.y * s
		inst.position.x = -(bounds.position.x + bounds.size.x * 0.5) * s
		inst.position.z = -(bounds.position.z + bounds.size.z * 0.5) * s
	return wrapper


## Buildings made to a known footprint [x, z]: one fills the plot, or a row of them when the plot is long. Eaves and
## ladders may hang over the plot, as they should.
static func _houses_in(packed: PackedScene, footprint: Array, rect: Rect2) -> Node3D:
	var size := Vector2(footprint[0], footprint[1])
	var fit := minf(rect.size.x / size.x, rect.size.y / size.y)
	var count := maxi(1, floori(rect.size.x / (size.x * fit) + 0.01))
	var row := Node3D.new()
	row.position = Vector3(rect.get_center().x, 0, rect.get_center().y)
	for i in count:
		var house: Node3D = packed.instantiate()
		house.scale = Vector3.ONE * fit
		house.position.x = rect.size.x * ((i + 0.5) / count - 0.5)
		row.add_child(house)
	return row


## Puts a registered prop into `parent` and returns it, or null when there is no model for it.
static func place_prop(parent: Node3D, key: String, at: Vector3, yaw := 0.0) -> Node3D:
	var prop := load_prop(key)
	if prop != null:
		prop.position = at
		prop.rotation.y = yaw
		parent.add_child(prop)
	return prop


## Attempts to load a realistic prop .glb scaled to target height.
static func load_prop(key: String, fallback_height := 1.0) -> Node3D:
	var reg := _load_registry()
	var spec: Dictionary = reg.get("props", {}).get(key, {})
	var path: String = spec.get("path", "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path)
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate()
	if spec.get("true_size", false):  # made in metres with its foot at y = 0
		return inst
	var wrapper := Node3D.new()
	wrapper.add_child(inst)
	var target_h: float = float(spec.get("height", fallback_height))
	var bounds := _combined_aabb(inst)
	if bounds.size.y > 0.01:
		var s := target_h / bounds.size.y
		inst.scale = Vector3.ONE * s
		inst.position.y = -bounds.position.y * s
		inst.position.x = -(bounds.position.x + bounds.size.x * 0.5) * s
		inst.position.z = -(bounds.position.z + bounds.size.z * 0.5) * s
	return wrapper


## Loads a Texture2D from res://art/textures/<folder>/<file>.png (or .jpg) if imported in Godot.
static func load_texture(folder: String, stem: String) -> Texture2D:
	var cache_key := "%s/%s" % [folder, stem]
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	for ext in ["png", "jpg", "webp"]:
		var path := "%s/%s/%s.%s" % [TEXTURES_DIR, folder, stem, ext]
		if ResourceLoader.exists(path):
			var tex: Texture2D = load(path)
			_tex_cache[cache_key] = tex
			return tex
	_tex_cache[cache_key] = null
	return null


## Builds a StandardMaterial3D from res://art/textures/<folder>/ (albedo + normal + roughness + ao).
## Returns null if no albedo texture exists for that folder.
static func load_pbr_material(
	cache_key: String,
	folder: String,
	tint := Color.WHITE,
	roughness := 0.90,
	uv_scale := Vector3(0.5, 0.5, 0.5),
	normal_strength := 1.0,
	metallic := 0.0,
	triplanar := true
) -> StandardMaterial3D:
	if _pbr_cache.has(cache_key):
		return _pbr_cache[cache_key]
	var albedo := load_texture(folder, "albedo")
	if albedo == null:
		return null
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo
	mat.albedo_color = tint
	mat.roughness = roughness
	mat.metallic = metallic
	mat.uv1_triplanar = triplanar
	mat.uv1_scale = uv_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var normal := load_texture(folder, "normal")
	if normal != null:
		mat.normal_enabled = true
		mat.normal_texture = normal
		mat.normal_scale = normal_strength

	var rough := load_texture(folder, "roughness")
	if rough != null:
		mat.roughness_texture = rough
		mat.roughness = 1.0

	var ao := load_texture(folder, "ao")
	if ao != null:
		mat.ao_enabled = true
		mat.ao_texture = ao
		mat.ao_light_affect = 0.65

	_pbr_cache[cache_key] = mat
	return mat


## One plate of Kosal's panel for a BoxMesh slot; the plates are near-white, so `tint` is the stone's colour.
static func relief_plate(plate: String, tint := RELIEF_STONE) -> StandardMaterial3D:
	# A box's front face uses the first third and half of its UV space.
	return load_pbr_material("relief_%s_%s" % [plate, tint.to_html()], "relief_" + plate, tint, 0.9, Vector3(3, 2, 1), 1.0, 0.0, false)


## The plate for slot `index` of the panel once `theme` ("glory" or "people") is carved there; "" is uncarved stone.
static func relief_material(index: int, theme: String, tint := RELIEF_STONE) -> StandardMaterial3D:
	return relief_plate(RELIEF_PLATES[theme][index % 3] if RELIEF_PLATES.has(theme) else "rough", tint)


## Swaps the plate of a relief_bay scene: king, army, gods, workers, boatmen, dancers or rough.
static func set_relief(bay: Node3D, plate: String) -> void:
	(bay.get_node("Plate") as MeshInstance3D).material_override = relief_plate(plate)


## Trodden road and yard earth, for the floors that are a flat colour today.
static func packed_earth_material() -> StandardMaterial3D:
	return load_pbr_material("packed_earth", "packed_earth", Color.WHITE, 0.94, Vector3.ONE * 0.24)


## The survivors' camp ground: earth under drifts of ash and char, in Act 5's own colours.
static func camp_ground_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	for layer: Array in [["earth", "ground_earth"], ["cracked", "paddy_cracked"], ["mud", "canal_bed"], ["ash", "ash"]]:
		mat.set_shader_parameter(layer[0] + "_albedo", load_texture(layer[1], "albedo"))
		mat.set_shader_parameter(layer[0] + "_normal", load_texture(layer[1], "normal"))
	mat.set_shader_parameter("use_vertex_splat", false)
	mat.set_shader_parameter("ash_amount", CAMP_ASH)
	mat.set_shader_parameter("ash_color", VisualPalette.core_colors(5)["primary_ground"])
	return mat


static func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


static func _match_clip(anim: AnimationPlayer, candidates: Array) -> String:
	if anim == null:
		return ""
	var available := anim.get_animation_list()
	for cand in candidates:
		var c_str := str(cand)
		if available.has(c_str):
			return c_str
		for clip in available:
			if clip.to_lower().contains(c_str.to_lower()):
				return clip
	return ""


static func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect_meshes(child, out)


static func _combined_aabb(node: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(node, meshes)
	var first := true
	var box := AABB()
	for m in meshes:
		if m.mesh == null:
			continue
		var m_aabb := m.mesh.get_aabb()
		if first:
			box = m_aabb
			first = false
		else:
			box = box.merge(m_aabb)
	return box
