extends Node
## The visual palette: every act and phase resolves, each act keeps to six colours and cites a reference,
## and the colour rules of the style guide hold.

const VisualPalette := preload("res://scenes/systems/visual_palette.gd")
const AssetLoader := preload("res://scenes/systems/asset_loader.gd")
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
const VIRENDRA_CRIMSON := "7a1e26"

var _passed := 0
var _failed := 0


func _ready() -> void:
	for act in 6:
		var entry := VisualPalette.act_entry(act)
		var colors := VisualPalette.core_colors(act)
		_check(VisualPalette.data()["acts"].has(str(act)), "act %d has its own entry" % act)
		_check(colors.size() > 0 and colors.size() <= 6, "act %d keeps to six colours" % act)
		_check(not entry["references"].is_empty() and entry["uncertain"] != "", "act %d cites a reference and marks what is uncertain" % act)
		_check(colors.values().all(func(c: Color) -> bool: return c.to_html(false) != VIRENDRA_CRIMSON), "act %d leaves crimson to Virendra's household" % act)
		_check(colors["water"] == VisualPalette.water_color(act), "act %d water matches its core colour" % act)
		_check(_all_hex_valid(entry), "act %d colours are valid hex" % act)
		for phase in 5:
			var mood := VisualPalette.mood(act, phase)
			var sun: Vector3 = mood["sun"]
			_check(mood.size() == 13 and sun.x > 0.0 and sun.x < 90.0 and sun.z > 0.0 and mood["fog_density"] < 0.01, "act %d phase %d resolves" % [act, phase])
		var energy := func(phase: int) -> float: return VisualPalette.mood(act, phase)["sun"].z
		if act != 4:  # Act 4 is one night
			_check(energy.call(4) < energy.call(1) * 0.5, "act %d nights are darker than its days" % act)
	_check(VisualPalette.mood(4, 0) == VisualPalette.mood(4, 4), "the Night of Fire looks the same at every phase")
	_check(VisualPalette.mood(1, 1)["fog_color"] == Color.html(VisualPalette.act_entry(1)["fog_color"]), "an act shows its own colours at its anchor phase")
	_check(VisualPalette.water_color(1, true) != VisualPalette.water_color(1), "a closed canal has its own colour")
	_check(VisualPalette.act_entry(99) == VisualPalette.act_entry(0), "an unknown act falls back to the prologue")
	var water := ShaderMaterial.new()
	water.shader = WATER_SHADER
	water.set_shader_parameter("water_color", Color.RED)
	var known: Array = WATER_SHADER.get_shader_uniform_list().map(func(u: Dictionary) -> String: return u["name"])
	for act in 6:
		VisualPalette.apply_water(water, act, 1)
		var rough: float = water.get_shader_parameter("roughness")
		_check(rough >= 0.1 and rough <= 0.4, "act %d water is neither a mirror nor matte" % act)
	_check(["shallow_color", "sky_tint", "roughness", "normal_scale"].all(func(u: String) -> bool: return known.has(u)), "the water shader has every value the palette sets")
	_check(water.get_shader_parameter("water_color") == Color.RED, "apply_water leaves the canal's own colour alone")
	var camp := AssetLoader.camp_ground_material()
	_check(camp.get_shader_parameter("earth_albedo") != null and camp.get_shader_parameter("ash_amount") > 0.0, "the camp ground has its textures and ash")
	_check(camp.get_shader_parameter("ash_color") == VisualPalette.core_colors(5)["primary_ground"], "the ash is an Act 5 colour")
	for set_name: String in ["laterite", "sandstone", "timber", "thatch", "packed_earth", "ash", "moss"]:
		var maps: Array = ["albedo", "normal", "roughness"].map(func(stem: String) -> Texture2D: return AssetLoader.load_texture(set_name, stem))
		_check(maps.all(func(t: Texture2D) -> bool: return t != null and t.get_width() <= 1024 and t.get_image().has_mipmaps()), "%s has its three maps, 1K at most, with mipmaps" % set_name)
	_check(camp.get_shader_parameter("ash_albedo") != null and AssetLoader.packed_earth_material() != null, "the ash and packed earth are in use")
	var room := Node3D.new()
	add_child(room)
	for prop: String in ["lean_to", "canoe", "fish_trap", "ox_cart", "water_jars", "oil_lamp", "scaffold", "capstan", "relief_bay",
			"noodle_stall", "fish_stall", "sweets_stall", "krama_rack", "kite", "sign_market",
			"old_channel", "old_channel_broken", "root_spill", "root_arch", "root_tree",
			"pagoda_hall", "stupa", "rest_hall", "boat_landing", "offerings", "temple_banner", "channel_outlet",
			"raft_house_a", "raft_house_b", "raft_house_c", "fish_cage", "net_rack", "ducks"]:
		var node := AssetLoader.place_prop(room, prop, Vector3(1, 0, 2), 0.5)
		_check(node != null and node.position == Vector3(1, 0, 2) and _triangles(node) > 0 and _triangles(node) < 6000, "%s loads from models.json, under 6000 triangles" % prop)
	_check(AssetLoader.place_prop(room, "no_such_prop", Vector3.ZERO) == null, "an unknown prop gives null, so the old one is used")
	var house := AssetLoader.load_building("stilt_house", Rect2(0, 0, 4, 3))
	_check(house.get_child_count() == 1 and house.get_child(0).scale == Vector3.ONE and house.get_child(0).has_node("Roof"), "a 4 x 3 plot gets one full-size house with its parts")
	_check(AssetLoader.load_building("stilt_house", Rect2(0, 0, 25, 3)).get_child_count() == 6, "a 25 m row gets six houses, not one stretched")
	var raft := AssetLoader.place_prop(room, "raft_house_a", Vector3.ZERO)
	await get_tree().create_timer(0.7).timeout
	_check((raft.get_node("Bob") as AnimationPlayer).is_playing() and raft.position == Vector3.ZERO and absf(raft.get_node("Float").position.y) < 0.03, "a raft house rides the water gently and its place stays put")
	var bay := AssetLoader.place_prop(room, "relief_bay", Vector3.ZERO)
	var plates := {}
	for theme: String in ["glory", "people"]:
		for i in 6:
			plates[AssetLoader.relief_material(i, theme).albedo_texture] = true
	_check(plates.size() == 6 and not plates.has(null) and not plates.has(AssetLoader.relief_material(0, "").albedo_texture), "six different plates, and the uncarved stone is none of them")
	AssetLoader.set_relief(bay, "boatmen")
	_check((bay.get_node("Plate") as MeshInstance3D).material_override.albedo_texture == AssetLoader.load_texture("relief_boatmen", "albedo"), "a bay's plate can be swapped")
	for sign: String in ["sign_market", "sign_entrance", "sign_noodles", "sign_fish", "sign_krama", "sign_sweets"]:
		var label: Label3D = AssetLoader.place_prop(room, sign, Vector3.ZERO).get_node("Text")
		var line := TextLine.new()
		line.add_string(label.text, label.font, 96)
		var missing := TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid()).filter(func(g: Dictionary) -> bool: return not (g["font_rid"] as RID).is_valid()).size()
		_check(missing == 0 and line.get_size().x * label.pixel_size < 1.0, "%s shows its Khmer text and fits the board" % sign)
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _triangles(node: Node3D) -> int:
	var total := 0
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		total += part.mesh.get_faces().size() / 3
	return total


func _all_hex_valid(value: Variant) -> bool:
	if value is Dictionary:
		return value.values().all(_all_hex_valid)
	return not (value is String and value.begins_with("#")) or Color.html_is_valid(value)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)
