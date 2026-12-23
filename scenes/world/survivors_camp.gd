extends "res://scenes/world/district_base.gd"
## Survivors' camp at the old reservoir (Act 5: Chenda, and the Epilogue).
## Built from data/maps/survivors_camp.txt (40 x 30 tiles, 1 tile = 1 m).
## Reuses DistrictBase for zones, sealed doors, sky/lighting, HUD, board, journal and pause.

const MAP_PATH := "res://data/maps/survivors_camp.txt"
const PEOPLE_PATH := "res://data/maps/survivors_camp_people.json"
const WATCHMEN_PATH := "res://data/maps/survivors_camp_watchmen.json"
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
const Camp := preload("res://scenes/systems/act5_camp.gd")
const EndRules := preload("res://scenes/systems/act5_end_rules.gd")
const CampPanel := preload("res://scenes/ui/camp_panel.gd")
const HEIGHT := {"#": 1.6, "H": 1.9, "k": 0.7, "X": DOOR_HEIGHT}
const GROUND := Color(0.62, 0.54, 0.39)
const ROAD := Color(0.56, 0.48, 0.35)
const SHELTER := Color(0.46, 0.36, 0.22)
const LAMP_PLACES: Array[Vector2] = [
	Vector2(15.5, 11.5), Vector2(10.5, 12.5), Vector2(22.5, 11.5), Vector2(20.5, 25.5),
]

var reservoir_water: ShaderMaterial
var camp_panel: CanvasLayer
var _lamps: Array[OmniLight3D] = []


func _ready() -> void:
	if GameState.act != 5:
		GameState.start_act(5)
	people_path = PEOPLE_PATH
	watchmen_path = WATCHMEN_PATH
	sight_blockers = "#HX"
	make_runner()
	load_map(MAP_PATH)
	load_site_data(JSON.parse_string(FileAccess.get_file_as_string(people_path)))

	reservoir_water = ShaderMaterial.new()
	reservoir_water.shader = WATER_SHADER
	reservoir_water.set_shader_parameter("water_color", Color(0.08, 0.25, 0.26))
	reservoir_water.set_shader_parameter("flow", Vector2(0.03, 0.0))
	var earth := AngkorProps.make_textured_material("ground_earth", GROUND, 0.94, 0.04, 2.2, Vector3(0.45, 0.45, 0.45))
	var road_mat := _material(ROAD)
	var shelter_mat := _material(SHELTER)

	var player_start := Vector3.ZERO
	for y in map_rows.size():
		var row := map_rows[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			var run := 1
			while x + run < row.length() and row[x + run] == ch:
				run += 1
			var rect := Rect2(x, y, run, 1)
			if ch != "~":
				_add_ground(rect, earth)
			match ch:
				"~":
					_add_water(rect, reservoir_water)
				"r":
					_add_floor(rect, road_mat)
				"#":
					AngkorProps.build_wall_strip(self, rect, HEIGHT[ch])
					_add_collider(rect, HEIGHT[ch])
				"H":
					_add_collider(rect, HEIGHT[ch])
					_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), shelter_mat, _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
				"k":
					for i in run:
						var at := Vector3(rect.position.x + i + 0.5, 0, rect.position.y + 0.5)
						_add_collider(Rect2(at.x - 0.5, at.z - 0.5, 1, 1), HEIGHT[ch])
						AngkorProps.add_cooking_fire(self, at)
				"X":
					for i in run:
						_add_sealed_door(Vector2i(int(rect.position.x) + i, int(rect.position.y)))
				"P":
					player_start = _center(rect)
			x += run

	_add_gates()
	_add_labels()
	_add_lamps()
	_decorate()
	build_common(player_start)
	_update_sealed()


func _add_labels() -> void:
	_place_labels.append(_add_label("Old reservoir", Vector3(18.5, 2.2, 4.5)))
	_place_labels.append(_add_label("Survivors' camp", Vector3(18.5, 3.0, 12.5)))
	_place_labels.append(_add_label("Reservoir road", Vector3(20.5, 2.6, 25.0)))
	_place_labels.append(_add_label("Old channel gate", Vector3(20.5, 2.6, 28.5)))


func _add_lamps() -> void:
	for place in LAMP_PLACES:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(place.x, 2.0, place.y)
		lamp.light_color = Color(1.0, 0.72, 0.36)
		lamp.omni_range = 7.5
		lamp.light_energy = 0.0
		add_child(lamp)
		_lamps.append(lamp)


func _decorate() -> void:
	for p: Array in [[3.5, 14.5], [34.5, 10.5], [35.5, 20.5], [6.5, 24.5]]:
		AngkorProps.add_sugar_palm(self, Vector3(p[0], 0, p[1]), 5.8, Vector2(0.12, 0.08), int(p[0] * 3 + p[1]))
	AngkorProps.add_reed_clump(self, Vector3(12.5, 0, 6.2), 9, 0.45, 7)
	AngkorProps.add_reed_clump(self, Vector3(24.5, 0, 6.2), 9, 0.45, 13)


func _add_panels() -> void:
	camp_panel = CampPanel.new()
	camp_panel.name = "CampPanel"
	add_child(camp_panel)


func run_action(thing: Node) -> Dictionary:
	var result := {"time": 0, "sleep": false}
	if thing.action == "camp":
		if await camp_panel.edit_camp() and camp_panel.last_summary != "":
			hud.toast(camp_panel.last_summary)
	return result


func run_scene(id: String) -> void:
	if id.begins_with("go:"):
		var zone: String = id.substr(3)
		await _teleport_to(zones[zone]["pos"])
		return
	match id:
		"camp":
			if await camp_panel.edit_camp() and camp_panel.last_summary != "":
				hud.toast(camp_panel.last_summary)
		"capture":
			Camp.record_capture()
			hud.toast(tr("Captured. Escaped before dawn — a day is lost."))
		"end_resolve":
			var s := Camp.state()
			s["proof_ledger"] = s["proof_ledger"] or GameState.has_card("a5_ledger_copy")
			s["proof_dara"] = s["proof_dara"] or GameState.has_card("a5_dara_copies")
			s["proof_order"] = s["proof_order"] or GameState.has_card("a5_sealed_order")
			s["proof_breach"] = s["proof_breach"] or GameState.has_card("a5_breach_stone")
			s["has_plan"] = s["has_plan"] or GameState.has_card("a5_virendra_plan")
			s["rith_testifying"] = s["rith_testifying"] or GameState.get_flag("rith_testifying")
			s["killed_virendra"] = s["killed_virendra"] or GameState.get_flag("killed_virendra")
			var flags := {}
			for key: String in ["virendra_exposed", "sankara_alive", "bopha_alive", "bopha_said_no", "rith_alive", "kosal_alive", "khim_alive", "workers_saved", "camp_size", "chenda_confessed", "camp_under_virendra", "final_path", "warned_jayasena", "chenda_has_token", "indra_state", "refugees", "truth_count"]:
				flags[key] = GameState.get_flag(key)
			var res := EndRules.resolve_ending(flags, s)
			GameState.set_flag("exposure_score", int(res["exposure_score"]))
			GameState.set_flag("ending", str(res["ending"]))
			s["last_ending"] = res
		_:
			push_error("Unknown scene: %s" % id)


func _process(_delta: float) -> void:
	_keep_labels_off_the_hud()
	if player == null or player.frozen or _busy or dialogue_box.active:
		return
	_run_triggers()


func _update_world_story_details() -> void:
	var lit := GameState.phase >= 3
	for lamp in _lamps:
		lamp.light_energy = 2.0 if lit else 0.0


func _water_materials() -> Array[ShaderMaterial]:
	return [reservoir_water]
