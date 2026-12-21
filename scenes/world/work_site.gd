extends "res://scenes/world/district_base.gd"
## The work site (Act 3: Kosal), a grey box built from data/maps/work_site.txt: the unfinished gallery of the
## temple with the king's relief, the workshop yard, the workers' camp and Thon's house, the stone landing on
## the canal, and the river landing embankment with its walkway and gate. A fictional layout (vault: Open World/
## Places/Angkor Wat Work Site and River Landing and Hidden Ways). Act 4 reuses it.
## Map: . ground, g gallery floor and temple garden, e stone walkway and landing bank, r the road along the
## embankment, P start. Solid: # outer wall, W walls, p pillar, Z stone pile, H hut or house, E the embankment,
## K guard post, B stuck barge, ~ water, k the shared fire, X the gate onto the embankment, c a low curb.

const MAP_PATH := "res://data/maps/work_site.txt"
const PEOPLE_PATH := "res://data/maps/work_site_people.json"
const WATCHMEN_PATH := "res://data/maps/work_site_watchmen.json"
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
const HEIGHT := {"#": 1.8, "W": 2.8, "p": 2.8, "Z": 1.2, "H": 2.2, "E": 1.7, "K": 2.4, "B": 0.8, "k": 0.7, "X": DOOR_HEIGHT, "c": 0.5}
const GROUND := Color(0.66, 0.57, 0.41)
const STONE := Color(0.66, 0.60, 0.48)
const GALLERY_FLOOR := Color(0.58, 0.52, 0.42)
const ROAD := Color(0.60, 0.52, 0.38)
const GARDEN := Color(0.34, 0.45, 0.24)
const WALL := Color(0.62, 0.54, 0.42)
const THATCH := Color(0.45, 0.36, 0.20)
const TIMBER := Color(0.36, 0.25, 0.14)
const RELIEF_STONE := Color(0.60, 0.55, 0.46)
const GLORY_COLOUR := Color(0.88, 0.70, 0.25)
const PEOPLE_COLOUR := Color(0.25, 0.60, 0.60)
const Act3Rules := preload("res://scenes/systems/act3_rules.gd")
const RELIEF_SLOTS := 6
const LAMP_PLACES: Array[Vector2] = [Vector2(13.5, 31.5), Vector2(18.5, 4.5), Vector2(29.5, 35.5), Vector2(40.5, 13.0), Vector2(60.5, 27.5)]

var canal_water: ShaderMaterial
var river_water: ShaderMaterial
var relief_slots: Array[MeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _repair_left := 0  # tasks left of the night's repair (0 outside it)
var _repaired := {}  # objects already mended tonight


func _ready() -> void:
	if GameState.act != 3 and GameState.act != 4:  # Act 4 revisits the work site
		GameState.start_act(3)  # the work site is Kosal's act
	people_path = PEOPLE_PATH
	watchmen_path = WATCHMEN_PATH
	sight_blockers = "#WpZHEKBXk"  # a low curb hides nobody
	make_runner()
	load_map(MAP_PATH)
	load_site_data(JSON.parse_string(FileAccess.get_file_as_string(people_path)))

	canal_water = ShaderMaterial.new()
	canal_water.shader = WATER_SHADER
	canal_water.set_shader_parameter("water_color", Color(0.10, 0.27, 0.25))
	canal_water.set_shader_parameter("flow", Vector2(0.05, 0.0))
	river_water = ShaderMaterial.new()
	river_water.shader = WATER_SHADER
	river_water.set_shader_parameter("water_color", Color(0.09, 0.24, 0.26))
	river_water.set_shader_parameter("flow", Vector2(0.25, 0.0))
	var earth := AngkorProps.make_textured_material("ground_earth", GROUND, 0.94, 0.04, 2.2, Vector3(0.45, 0.45, 0.45))
	var stone := AngkorProps.make_textured_material("sandstone", STONE, 0.90, 0.05, 2.5)
	var floors := {"g": _material(GALLERY_FLOOR), "r": _material(ROAD)}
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
			_build_run(ch, rect, earth, stone, floors)
			if ch == "P":
				player_start = _center(rect)
			x += run
	_add_gates()
	_add_relief_panel()
	_add_labels()
	_add_lamps()
	_decorate()
	build_common(player_start)
	_update_sealed()
	_update_relief()
	if GameState.act == 4 and GameState.systems.get("act4", {}).get("part", "") == "s3_kosal":
		_add_night_boats()
	GameState.flag_changed.connect(_on_relief_flag)
	_begin_story()


func _build_run(ch: String, rect: Rect2, earth: Material, stone: Material, floors: Dictionary) -> void:
	var run := int(rect.size.x)
	if ch not in "~":
		_add_ground(rect, stone if ch in "ce" else earth)
	if floors.has(ch):
		_add_floor(rect, floors[ch])
	if ch == "e":
		_add_floor(rect, stone)
	match ch:
		"~":
			_add_water(rect, river_water if rect.position.y > 34 else canal_water)
		"#":
			AngkorProps.build_wall_strip(self, rect, HEIGHT[ch])
			_add_collider(rect, HEIGHT[ch])
		"W":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(WALL), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"E":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), stone, _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"H":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(THATCH), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"Z":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), stone, _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"K":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(TIMBER), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"B":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(TIMBER), _center(rect) + Vector3(0, HEIGHT[ch] / 2 - 0.1, 0))
		"c":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 0.6)), stone, _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"p":
			for i in run:
				var at := Vector3(rect.position.x + i + 0.5, 0, rect.position.y + 0.5)
				_add_collider(Rect2(at.x - 0.5, at.z - 0.5, 1, 1), HEIGHT[ch])
				var shaft := CylinderMesh.new()
				shaft.top_radius = 0.28
				shaft.bottom_radius = 0.32
				shaft.height = HEIGHT[ch]
				_add_mesh(shaft, stone, at + Vector3(0, HEIGHT[ch] / 2, 0))
		"k":
			for i in run:
				var at := Vector3(rect.position.x + i + 0.5, 0, rect.position.y + 0.5)
				_add_collider(Rect2(at.x - 0.5, at.z - 0.5, 1, 1), HEIGHT[ch])
				AngkorProps.add_cooking_fire(self, at)
		"X":
			for i in run:
				_add_sealed_door(Vector2i(int(rect.position.x) + i, int(rect.position.y)))
		"g":
			if rect.position.x >= 36 and rect.position.y >= 38:  # the temple garden is green
				_add_floor(rect, _material(GARDEN))


## The relief panel on the gallery's north wall: six slots, grey until carved, then gold (Glory) or teal (People).
func _add_relief_panel() -> void:
	for i in RELIEF_SLOTS:
		var slot := _add_mesh(_box(Vector3(1.8, 1.8, 0.2)), _material(RELIEF_STONE), Vector3(12.5 + 2.0 * i + 0.4, 1.6, 3.1))
		relief_slots.append(slot)


## Colours the slots by what was carved, in order (systems["act3"]["relief"]: "glory" or "people").
func _update_relief() -> void:
	var carved: Array = GameState.systems.get("act3", {}).get("relief", [])
	for i in RELIEF_SLOTS:
		var colour := RELIEF_STONE
		if i < carved.size():
			colour = GLORY_COLOUR if carved[i] == "glory" else PEOPLE_COLOUR
		relief_slots[i].material_override = _material(colour)


func _on_relief_flag(flag: String, _value: Variant) -> void:
	if flag == "relief_phases":
		_update_relief()


func _add_labels() -> void:
	_place_labels.append(_add_label("The unfinished gallery", Vector3(18.5, 3.6, 5.5)))
	_place_labels.append(_add_label("Workshop yard", Vector3(16.5, 2.4, 18.5)))
	_place_labels.append(_add_label("Workers' camp", Vector3(12.5, 3.0, 33.5)))
	_place_labels.append(_add_label("Master Thon's house", Vector3(29.5, 3.6, 31.0)))
	_place_labels.append(_add_label("Overseer's office", Vector3(39.5, 3.4, 13.5)))
	_place_labels.append(_add_label("Stone landing", Vector3(54.5, 2.4, 19.0)))
	_place_labels.append(_add_label("River landing embankment", Vector3(60.5, 3.0, 33.0)))
	_place_labels.append(_add_label("River gate", Vector3(75.5, 3.4, 31.0)))


func _add_lamps() -> void:
	for place in LAMP_PLACES:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(place.x, 2.3, place.y)
		lamp.light_color = Color(1.0, 0.76, 0.42)
		lamp.omni_range = 8.0
		lamp.light_energy = 0.0
		add_child(lamp)
		_lamps.append(lamp)


func _decorate() -> void:
	for p: Array in [[2.0, 12.0], [34.0, 26.0], [33.0, 45.0], [2.0, 50.0], [37.0, 9.0]]:
		AngkorProps.add_sugar_palm(self, Vector3(p[0], 0, p[1]), 5.8, Vector2(0.12, 0.08), int(p[0] * 3 + p[1]))
	for p: Array in [[38.0, 41.0], [43.0, 46.0]]:
		AngkorProps.add_banana_cluster(self, Vector3(p[0], 0, p[1]), 1.0, int(p[0] + p[1]))


## Events due at the start of the act play before the player can move; a loaded game plays none again.
func _begin_story() -> void:
	if GameState.is_act_over() or segments != null:  # the night's parts start by themselves
		return
	player.frozen = true
	await get_tree().process_frame
	await runner.run_story()


func _process(delta: float) -> void:
	_keep_labels_off_the_hud()
	_process_boats(delta)
	if player == null or player.frozen or _busy or dialogue_box.active:
		return
	if GameState.act == 3 and _repair_left == 0 and int(GameState.get_flag("wall_watch")) >= 5 and player.position.x > 45.5 and player.position.z > 30.5 and player.position.z < 34.0:
		_send_off_the_embankment()
		return
	_run_triggers()


## Scenes that events ask for (data/events: "scene"): "go:<zone>" moves Kosal there with a fade, "belief" works
## out whether Khim believes him, "repair" is the night's repair.
func run_scene(id: String) -> void:
	if id.begins_with("go:"):
		var zone: String = id.substr(3)
		await _teleport_to(zones[zone]["pos"] + Vector3(0, 0, 1.0 if zone == "scaffold" else 0.0))
		return
	match id:
		"belief":
			GameState.set_flag("khim_believes", Act3Rules.khim_believes())
		"repair":
			await _scene_repair()
		_:
			push_error("Unknown scene: %s" % id)


func _scene_repair() -> void:
	_repaired.clear()
	var targets := 0
	for child in get_children():
		if child is Interactable and child.visible and ((child.action == "tap" and child.point == "hollow") or child.action == "look"):
			targets += 1
	_repair_left = targets
	hud.toast(tr("Replace the hollow stones and refit the joint. %d to mend.") % targets)
	player.frozen = false
	while _repair_left > 0:
		await get_tree().process_frame
	player.frozen = true
	await get_tree().create_timer(0.3).timeout


## The actions of Act 3's own objects: tap a stone, look at a joint, carve a section of the relief.
func run_action(thing: Node) -> Dictionary:
	if _repair_left > 0 and (thing.action == "look" or (thing.action == "tap" and thing.point == "hollow")):
		_mend(thing)
		return {"time": 0, "sleep": false}
	match thing.action:
		"stone_take":
			await _night_take_stone()
		"stone_place":
			await _night_place_stone()
		"tap":
			Sfx.play("ring" if thing.point == "hollow" else "thud")
			await dialogue_box.play("a3_tap_%s" % thing.point)
		"look":
			await dialogue_box.play("a3_look_%s" % thing.point)
		"carve":
			return await _carve()
		_:
			push_error("Unknown action: %s" % thing.action)
	return {"time": 0, "sleep": false}


## One section of the relief: the choice is data (a3_carve); the cost is a rule (Act3Rules): two phases, one if the
## crew helps. No light is left to carve by in the evening and at night (the dialogue says so).
func _carve() -> Dictionary:
	var before := int(GameState.get_flag("relief_phases"))
	var theme_before := int(GameState.get_flag("carving_theme"))
	await dialogue_box.play("a3_carve")
	if int(GameState.get_flag("relief_phases")) <= before:
		return {"time": 0, "sleep": false}
	Sfx.play("chisel")
	var relief: Array = GameState.systems.get_or_add("act3", {}).get_or_add("relief", [])
	relief.append("glory" if int(GameState.get_flag("carving_theme")) < theme_before else "people")
	_update_relief()
	return {"time": Act3Rules.take_carve_cost(), "sleep": false}


## The night's repair (day 8, options 3 and 4): the three hollow stones and the packed joint are replaced, in any
## order, with the workers beside him. No timer.
func _mend(thing: Node) -> void:
	if _repaired.has(thing.get_instance_id()):
		hud.toast(tr("Already mended."))
		return
	_repaired[thing.get_instance_id()] = true
	_repair_left -= 1
	Sfx.play("chisel")
	hud.toast(tr("Mended. %d left.") % _repair_left if _repair_left > 0 else tr("The wall is mended."))
	var fresh := _add_mesh(_box(Vector3(1.8, 1.0, 0.5)), _material(Color(0.78, 0.70, 0.52)), thing.position + Vector3(0, 0.6, 0.45))
	fresh.name = "NewStone"


## Thon's job: from day 2 to day 7 the morning is spent at the embankment (decision O1). The district moves
## Kosal there and uses the phase once the events of the morning are over.
func _on_time_changed(day: int, phase: int) -> void:
	super(day, phase)
	if phase == 0 and day >= 2 and day <= 7:
		_job_morning.call_deferred(day)


func _job_morning(day: int) -> void:
	var state: Dictionary = GameState.systems.get_or_add("act3", {})
	var done: Array = state.get_or_add("job", [])
	if done.has(day) or int(GameState.get_flag("wall_watch")) >= 5:
		return
	done.append(day)
	for i in 900:  # wait until the morning's events and conversations are over
		if GameState.day != day or GameState.phase != 0:
			return
		if player != null and not player.frozen and not _busy and not dialogue_box.active:
			break
		await get_tree().process_frame
	if GameState.day != day or GameState.phase != 0:
		return
	_busy = true
	player.frozen = true
	hud.toast(tr("Master Thon's job: the morning at the embankment."))
	await _teleport_to(zones["embankment_west"]["pos"])
	GameState.spend_phases(1)
	_busy = false
	await runner.run_story()  # whatever falls at midday


## Virendra's night watch on the embankment (data: "watchmen"): seen, Kosal is sent off with `wall_watch +1`.
func _on_watchman_made(watchman: Node3D, spec: Dictionary) -> void:
	watchman.set_meta("kind", spec.get("kind", "night"))
	watchman.spotted.connect(_on_night_seen)


func _on_night_seen() -> void:
	if player.frozen or _busy:
		return
	_busy = true
	player.frozen = true
	Sfx.play("caught")
	GameState.add_to("wall_watch", 1)
	hud.toast(tr("A guard of the works saw you at the wall. You are sent away."))
	await _teleport_to(zones["embankment_west"]["pos"] + Vector3(-4.0, 0, 0))
	_busy = false
	await runner.run_story()


## Dismissed from the embankment job, Kosal may not stand on it: the gate has shut behind him, he is put outside.
func _send_off_the_embankment() -> void:
	_busy = true
	player.frozen = true
	hud.toast(tr("You are dismissed from the embankment job."))
	await _teleport_to(zones["embankment_west"]["pos"] + Vector3(-4.0, 0, 0))
	_busy = false
	player.frozen = false


func _update_world_story_details() -> void:
	var lit := GameState.phase >= 3  # evening and night
	for lamp in _lamps:
		lamp.light_energy = 2.2 if lit else 0.0


func _water_materials() -> Array[ShaderMaterial]:
	return [canal_water, river_water]


# ---------------------------------------------------------------- Act 4, segment 3: the breach and the boats

const NIGHT_STONES_WITH_ALLIES := 3  # stones that fill the gap when the workers stand with Kosal
const NIGHT_STONES_ALONE := 1  # the pile holds one stone when he stands alone: the breach cannot be held
var _boats: Array[Node3D] = []


## Stones carried to the gap (Act 4). `systems.act4.hold` counts them; the part ends when the last one is set.
func _hold_state() -> Dictionary:
	return GameState.systems["act4"].get_or_add("hold", {"taken": 0, "placed": 0})


func _stones_needed() -> int:
	return NIGHT_STONES_WITH_ALLIES if int(GameState.get_flag("workers_trust")) >= 2 else NIGHT_STONES_ALONE


func _night_take_stone() -> void:
	var hold := _hold_state()
	if Carry.has("stone"):
		await runner.think(tr("My hands are full."))
	elif int(hold["taken"]) >= _stones_needed():
		await dialogue_box.play("a4_s3_pile_empty")
	else:
		hold["taken"] = int(hold["taken"]) + 1
		Carry.set_has("stone", true)
		Sfx.play("thud")


func _night_place_stone() -> void:
	var hold := _hold_state()
	if not Carry.has("stone"):
		return
	Carry.set_has("stone", false)
	Sfx.play("thud")
	hold["placed"] = int(hold["placed"]) + 1
	if int(hold["placed"]) >= _stones_needed():
		await dialogue_box.play("a4_s3_hold_allies" if _stones_needed() == NIGHT_STONES_WITH_ALLIES else "a4_s3_hold_alone")
		GameState.apply("choice.s3_hold = done")


## The Cham fleet on the river (a part of the night only): dark hulls with a lantern each, moving up the river;
## the lead boat is the first, with a figure at the bow when the boy guides it.
func _add_night_boats() -> void:
	var hull := StandardMaterial3D.new()
	hull.albedo_color = Color(0.10, 0.07, 0.05)
	for i in 6:
		var boat := Node3D.new()
		boat.position = Vector3(4.0 + i * 11.0, 0.05, 38.5 + (i % 3) * 3.0)
		var body := MeshInstance3D.new()
		body.mesh = _box(Vector3(5.0, 0.7, 1.4))
		body.material_override = hull
		boat.add_child(body)
		var lantern := OmniLight3D.new()
		lantern.position = Vector3(0, 1.4, 0)
		lantern.light_color = Color(1.0, 0.55, 0.2)
		lantern.omni_range = 7.0
		boat.add_child(lantern)
		if i == 5 and GameState.get_flag("told_indra_gate") != "none":
			var figure := MeshInstance3D.new()  # a young man without a helmet, pointing
			figure.mesh = _box(Vector3(0.5, 1.6, 0.5))
			figure.material_override = hull
			figure.position = Vector3(2.0, 1.1, 0)
			boat.add_child(figure)
		add_child(boat)
		_boats.append(boat)


func _process_boats(delta: float) -> void:
	for boat in _boats:
		boat.position.x += 1.2 * delta
		if boat.position.x > 78.0:
			boat.position.x = 2.0
