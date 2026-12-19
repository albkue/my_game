extends "res://scenes/world/district_base.gd"
## Palace and temple grounds (Act 2: Bopha), a grey box built from data/maps/palace_district.txt.
## It builds the world; the story (events, conversations) is data, run by the ActRunner. The map is a
## fictional layout (vault: Open World/Places/Palace and Temple Grounds). Acts 4 and 5 reuse it.
## Map: , temple ground, h hall floor, . r f g v = q court ground (road, pavilion floor, garden, pond
## pavilion, bridge, minister's hall), ; servants' ground, P start. Solid: # outer wall, W walls and halls,
## Z shrine, ~ water, K guard post, B hedge, p pillar, d dais, k fire, j jar, X sealed servants' door.

const MAP_PATH := "res://data/maps/palace_district.txt"
const PEOPLE_PATH := "res://data/maps/palace_district_people.json"
const Dance := preload("res://scenes/systems/dance.gd")
const Act2Rules := preload("res://scenes/systems/act2_rules.gd")
const DANCE_LINES := {"A": "a2_dance_glance", "B": "a2_dance_sankara", "C": "a2_dance_leakena"}
const WATCHMEN_PATH := "res://data/maps/palace_district_watchmen.json"
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
## How Bopha must carry herself on a tile: court (walk, a guard may see her run), temple (free) or servant
## (free, and unwatched by day). The etiquette rules of slice 3 read this.
const WALK_SPEED := 2.6  # tiles per second at court (Bopha's own speed elsewhere is the player's SPEED, 5.0)
const DAY_VIEW_DISTANCE := 6.0  # a day guard sees farther and wider than a night lantern (vault: Court Etiquette, 1)
const DAY_VIEW_HALF_ANGLE := 0.52
const COURT := ".rfgvq="
const TEMPLE := ",h"
const SERVANT := ";"
const HEIGHT := {"#": 1.8, "W": 2.6, "Z": 1.5, "K": 2.4, "B": 0.95, "p": 2.6, "d": 0.8, "k": 0.7, "j": 0.8, "X": 2.2}
const GROUND := Color(0.64, 0.55, 0.40)
const COURT_STONE := Color(0.62, 0.58, 0.50)
const HALL_WOOD := Color(0.45, 0.32, 0.20)
const POLISHED := Color(0.55, 0.40, 0.25)
const GARDEN := Color(0.34, 0.45, 0.24)
const YARD := Color(0.42, 0.33, 0.25)
const WALL := Color(0.52, 0.45, 0.36)
const HALL_WALL := Color(0.46, 0.36, 0.26)
const SANDSTONE := Color(0.70, 0.60, 0.45)
const DOOR_WOOD := Color(0.24, 0.15, 0.08)
const GATE_FRAME := Color(0.62, 0.44, 0.24)
const HUD_MARGIN := 70.0  # pixels at the top and bottom of the screen that place names keep clear
const LAMP_PLACES: Array[Vector2] = [  # (x, y) of the lamp posts that burn from evening
	Vector2(12.5, 34.5), Vector2(14.5, 24.5), Vector2(38.5, 20.5), Vector2(48.5, 24.5), Vector2(66.5, 33.5),
	Vector2(56.5, 18.5), Vector2(53.5, 12.5), Vector2(64.5, 12.5), Vector2(45.5, 39.5), Vector2(60.5, 44.5),
]

var zones := {}  # zone id -> {"pos": Vector3, "radius": float}
var sealed := {}  # door id -> {"tile": Vector2i, "open_if": String, "body": StaticBody3D, "leaf": MeshInstance3D}
var pond_water: ShaderMaterial
var triggers: Array = []  # zone triggers from the people file: {"id", "zone", "if", "dialogue", "set"}
var _busy := false  # a trigger, a sighting or a scene is running
var _lamps: Array[OmniLight3D] = []
var _place_labels: Array[Label3D] = []


func _ready() -> void:
	if GameState.act != 2:
		GameState.start_act(2)  # the palace is Bopha's act
	people_path = PEOPLE_PATH
	watchmen_path = WATCHMEN_PATH
	sight_blockers = "#WZKBdkjX"  # walls and halls; pillars and water do not hide anyone
	make_runner()
	load_map(MAP_PATH)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(people_path))
	for id: String in data["zones"]:
		var zone: Dictionary = data["zones"][id]
		zones[id] = {"pos": Vector3(zone["pos"][0], 0, zone["pos"][1]), "radius": float(zone["radius"])}
	triggers = data.get("triggers", [])
	for door: Dictionary in data["sealed"]:
		sealed[door["id"]] = {"tile": Vector2i(door["tile"][0], door["tile"][1]), "open_if": door["open_if"]}

	pond_water = ShaderMaterial.new()
	pond_water.shader = WATER_SHADER
	pond_water.set_shader_parameter("water_color", Color(0.09, 0.22, 0.22))
	pond_water.set_shader_parameter("flow", Vector2(0.02, 0.0))
	var earth := AngkorProps.make_textured_material("ground_earth", GROUND, 0.94, 0.04, 2.2, Vector3(0.45, 0.45, 0.45))
	var stone := AngkorProps.make_textured_material("sandstone", SANDSTONE, 0.90, 0.05, 2.5)
	var floors := {
		",": earth, "h": _material(HALL_WOOD), "q": _material(HALL_WOOD.lightened(0.1)), "f": _material(POLISHED),
		"g": _material(GARDEN), ";": _material(YARD), "v": _material(HALL_WOOD),
	}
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
	_add_buildings()
	_add_gates()
	_add_lamps()
	_decorate()
	build_common(player_start)
	_update_sealed()
	_begin_story()


## Events due at the start (day 1's opening) play before the player can move; a loaded game plays none
## again, because each event fires once.
func _begin_story() -> void:
	if GameState.is_act_over():
		return
	player.frozen = true
	await get_tree().process_frame
	await runner.run_story()


func _build_run(ch: String, rect: Rect2, earth: Material, stone: Material, floors: Dictionary) -> void:
	var run := int(rect.size.x)
	if ch != "~":
		_add_ground(rect, earth if ch in ",PZ" else (stone if ch in ".r=" else earth))
	if floors.has(ch):
		_add_floor(rect, floors[ch])
	match ch:
		"P":
			_add_floor(rect, floors["h"])
		"~":
			_add_water(rect, pond_water)
		"#":
			AngkorProps.build_wall_strip(self, rect, HEIGHT[ch])
			_add_collider(rect, HEIGHT[ch])
		"W":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(HALL_WALL), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"Z":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), stone, _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"K":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(WALL), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"B":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 0.8)), _material(GARDEN.darkened(0.25)), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"d":
			_add_collider(rect, HEIGHT[ch])
			_add_mesh(_box(Vector3(run, HEIGHT[ch], 1)), _material(Color(0.55, 0.16, 0.14)), _center(rect) + Vector3(0, HEIGHT[ch] / 2, 0))
		"=":
			AngkorProps.build_bridge(self, rect)
		"p":
			for i in run:  # a pillar fills one tile for collision; the carved shaft is slimmer
				var at := Vector3(rect.position.x + i + 0.5, 0, rect.position.y + 0.5)
				_add_collider(Rect2(at.x - 0.5, at.z - 0.5, 1, 1), HEIGHT[ch])
				var shaft := CylinderMesh.new()
				shaft.top_radius = 0.26
				shaft.bottom_radius = 0.30
				shaft.height = HEIGHT[ch]
				_add_mesh(shaft, stone, at + Vector3(0, HEIGHT[ch] / 2, 0))
		"k":
			for i in run:
				var at := Vector3(rect.position.x + i + 0.5, 0, rect.position.y + 0.5)
				_add_collider(Rect2(at.x - 0.5, at.z - 0.5, 1, 1), HEIGHT[ch])
				AngkorProps.add_cooking_fire(self, at)
		"j":
			for i in run:
				var at := Vector3(rect.position.x + i + 0.5, 0, rect.position.y + 0.5)
				_add_collider(Rect2(at.x - 0.5, at.z - 0.5, 1, 1), HEIGHT[ch])
				var jar := CylinderMesh.new()
				jar.top_radius = 0.30
				jar.bottom_radius = 0.38
				jar.height = HEIGHT[ch]
				_add_mesh(jar, _material(Color(0.42, 0.24, 0.16)), at + Vector3(0, HEIGHT[ch] / 2, 0))
		"X":
			for i in run:
				_add_sealed_door(Vector2i(int(rect.position.x) + i, int(rect.position.y)))


## A sealed door's collider (its look is built per gate by `_add_gates`).
func _add_sealed_door(tile: Vector2i) -> void:
	for id: String in sealed:
		if sealed[id]["tile"] == tile:
			sealed[id]["body"] = _add_collider(Rect2(tile.x, tile.y, 1, 1), HEIGHT["X"])
			return
	push_error("Map has an X at %s that data/maps/palace_district_people.json does not list as sealed" % tile)


## One gate of timber for each run of sealed tiles: a plank leaf, two posts and a lintel, set in its wall.
## Every door of a run shares the gate, so it shows and hides as one.
func _add_gates() -> void:
	var done := {}
	for id: String in sealed:
		if done.has(id):
			continue
		var tile: Vector2i = sealed[id]["tile"]
		var along_x := _wall_at(tile + Vector2i(-1, 0)) and _wall_at(tile + Vector2i(1, 0))  # the wall runs east-west
		var step := Vector2i(1, 0) if along_x else Vector2i(0, 1)
		var ids: Array[String] = []
		for other: String in sealed:
			var offset: Vector2i = sealed[other]["tile"] - tile
			if (along_x and offset.y == 0) or (not along_x and offset.x == 0):
				ids.append(other)
		# The run that contains this tile: walk out along the wall while the next tile is also a sealed door.
		var first := tile
		while sealed.values().any(func(d: Dictionary) -> bool: return d["tile"] == first - step):
			first -= step
		var length := 1
		while sealed.values().any(func(d: Dictionary) -> bool: return d["tile"] == first + step * length):
			length += 1
		var centre := Vector3(first.x + 0.5, 0, first.y + 0.5) + Vector3(step.x, 0, step.y) * (length - 1) * 0.5
		var gate := _build_gate(centre, float(length), along_x)
		for other: String in ids:
			var offset: Vector2i = sealed[other]["tile"] - first
			if offset.x * step.x + offset.y * step.y in range(length):
				sealed[other]["leaf"] = gate
				done[other] = true


func _wall_at(tile: Vector2i) -> bool:
	return tile.y >= 0 and tile.y < map_rows.size() and tile.x >= 0 and tile.x < map_rows[tile.y].length() and "#WXZKBd".contains(map_rows[tile.y][tile.x])


func _build_gate(centre: Vector3, length: float, along_x: bool) -> Node3D:
	var root := Node3D.new()
	root.position = centre
	root.rotation.y = 0.0 if along_x else PI / 2.0
	add_child(root)
	var wood := _material(DOOR_WOOD)
	var frame := _material(GATE_FRAME)
	var leaf := MeshInstance3D.new()
	leaf.mesh = _box(Vector3(length - 0.1, 1.6, 0.28))
	leaf.material_override = wood
	leaf.position.y = 0.8
	root.add_child(leaf)
	for i in int(length) - 1:  # a seam between the leaves of a wide gate
		var seam := MeshInstance3D.new()
		seam.mesh = _box(Vector3(0.06, 1.6, 0.32))
		seam.material_override = frame
		seam.position = Vector3(-length / 2.0 + 1.0 + i, 0.8, 0)
		root.add_child(seam)
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		post.mesh = _box(Vector3(0.34, 2.0, 0.6))
		post.material_override = frame
		post.position = Vector3(side * (length / 2.0 - 0.05), 1.0, 0)
		root.add_child(post)
	var lintel := MeshInstance3D.new()
	lintel.mesh = _box(Vector3(length + 0.3, 0.25, 0.7))
	lintel.material_override = frame
	lintel.position.y = 1.95
	root.add_child(lintel)
	return root


## Opens or closes each servants' door by its condition (data: "sealed").
func _update_sealed() -> void:
	for id: String in sealed:
		var door: Dictionary = sealed[id]
		var open: bool = GameState.check(door["open_if"])
		door["open"] = open
		for shape in door["body"].get_children():
			if shape is CollisionShape3D:
				shape.set_deferred("disabled", open)
		door["leaf"].visible = not open


func door_open(id: String) -> bool:
	return bool(sealed[id].get("open", false))


func _on_flag_changed(_a: Variant = null, _b: Variant = null) -> void:
	super(_a, _b)
	if not sealed.is_empty() and sealed.values().all(func(d: Dictionary) -> bool: return d.has("body")):
		_update_sealed()


## An open servants' door no longer hides anyone.
func _blocks_sight(point: Vector3) -> bool:
	var tile := Vector2i(floori(point.x), floori(point.z))
	for id: String in sealed:
		if sealed[id]["tile"] == tile and bool(sealed[id].get("open", false)):
			return false
	return super(point)


## "court", "temple" or "servant": the manner the ground asks of Bopha ("" for walls and water).
func manner_at(point: Vector3) -> String:
	var tile := Vector2i(floori(point.x), floori(point.z))
	if tile.y < 0 or tile.y >= map_rows.size() or tile.x < 0 or tile.x >= map_rows[tile.y].length():
		return ""
	var ch := map_rows[tile.y][tile.x]
	if ch == "P":
		ch = "h"
	if COURT.contains(ch):
		return "court"
	if TEMPLE.contains(ch):
		return "temple"
	if SERVANT.contains(ch):
		return "servant"
	return ""


## At court Bopha walks: the ground slows her to WALK_SPEED unless she holds the run key. Elsewhere she moves freely.
func ground_at(point: Vector3) -> Vector2:
	if manner_at(point) == "court" and not Input.is_action_pressed("run"):
		return Vector2(0, WALK_SPEED / player.SPEED)
	return Vector2(0, 1)


## Running at court: faster than the walk, on court ground. Guards care about this and nothing else by day.
func _is_running() -> bool:
	return player != null and manner_at(player.position) == "court" and player.velocity.length() > WALK_SPEED + 0.5


func _on_watchman_made(watchman: Node3D, spec: Dictionary) -> void:
	watchman.set_meta("kind", spec.get("kind", "night"))
	if spec.get("kind", "night") == "day":
		watchman.view_distance = DAY_VIEW_DISTANCE
		watchman.view_half_angle = DAY_VIEW_HALF_ANGLE
		watchman.watch_when = _is_running
		watchman.spotted.connect(_on_day_guard_seen)
	else:
		watchman.watch_when = _sees_night_target.bind(spec.get("place", ""))
		watchman.spotted.connect(_on_night_seen.bind(spec.get("place", "")))


## A day guard saw her run: watched +1, once in each phase, so one long sprint does not cost the meter.
func _on_day_guard_seen() -> void:
	var state: Dictionary = GameState.systems.get_or_add("act2", {})
	var slot := [GameState.day, GameState.phase]
	if state.get("run_seen", []) == slot:
		return
	state["run_seen"] = slot
	GameState.add_to("watched", 1)
	Sfx.play("caught")
	hud.toast(tr("A guard saw you run. A dancer does not run."))


## A night lantern sees whoever is in its light, except in the pond pavilion's shadow; the guest house
## guard only matters near his door.
func _sees_night_target(place: String) -> bool:
	if player == null or _busy or player.frozen:
		return false
	var ch := _tile_char(player.position)
	if place == "garden":
		return ch != "v"
	return place != "guest_house" or player.position.distance_to(zones["guest_house_door"]["pos"]) < 9.0


func _tile_char(point: Vector3) -> String:
	var tile := Vector2i(floori(point.x), floori(point.z))
	if tile.y < 0 or tile.y >= map_rows.size() or tile.x < 0 or tile.x >= map_rows[tile.y].length():
		return ""
	return map_rows[tile.y][tile.x]


## A night guard saw her (vault: Court Etiquette, 6 and 7).
func _on_night_seen(place: String) -> void:
	if player.frozen or _busy:
		return
	_busy = true
	player.frozen = true
	Sfx.play("caught")
	if place == "garden":
		await _garden_seen()
	else:
		await _guest_house_seen()
	_busy = false
	await _cover_for_her()
	await runner.run_story()  # frees the player


## A dancer she helped (Sreypov, "The Broken Anklet") covers for her once: one point of a night sighting is
## taken back (decision O8).
func _cover_for_her() -> void:
	var state: Dictionary = GameState.systems.get_or_add("act2", {})
	if GameState.get_flag("anklet_state") in ["given", "repaired"] and not state.get("cover_used", false) and GameState.get_flag("watched") > 0:
		state["cover_used"] = true
		GameState.add_to("watched", -1)
		hud.toast(tr("Sreypov told the guards she saw you in your quarters."))


## In the garden: while the talk is on (or before it), Virendra turns his head: watched +2 (in the dialogue)
## and he knows her face. Before she heard it, B3 is missed. On another night the guard only sends her out.
func _garden_seen() -> void:
	var state: String = GameState.get_flag("garden_state")
	if state == "open" or state == "heard":
		await dialogue_box.play("a2_garden_seen")
		GameState.set_flag("virendra_knows_face", true)
		GameState.set_flag("garden_state", "done" if state == "heard" else "missed")
	else:
		GameState.add_to("watched", 1)
		hud.toast(tr("A guard saw you in the garden. You are sent out."))
	await _teleport_to(Vector3(57.5, 0, 18.5))


## At the guest house: watched +1, the visit fails; after a second time the door stays shut (B4 lost).
func _guest_house_seen() -> void:
	GameState.add_to("watched", 1)
	var state: Dictionary = GameState.systems.get_or_add("act2", {})
	state["guest_seen"] = int(state.get("guest_seen", 0)) + 1
	if int(state["guest_seen"]) >= 2:
		GameState.set_flag("guest_house_shut", true)
	hud.toast(tr("An embassy guard saw you. You are sent back to the kitchens."))
	await _teleport_to(zones["kitchen_door"]["pos"] + Vector3(0.5, 0, 0))


func _teleport_to(at: Vector3) -> void:
	await hud.fade_out()
	player.position = at
	player.snap_camera()
	await hud.fade_in()


## Scenes that events ask for (data/events: "scene"; the checker lists the ids).
func run_scene(id: String) -> void:
	match id:
		"dance":
			await _scene_dance()
		"to_garden":
			await _teleport_to(Vector3(57.5, 0, 15.5))
		"belief":
			GameState.set_flag("sankara_believes", Act2Rules.sankara_believes())
		"audience":
			await _teleport_to(zones["sankara_hall"]["pos"])
		"to_far_shrine":
			await _teleport_to(zones["far_shrine"]["pos"])
		"end_search":
			if Act2Rules.search_for_ledger():
				hud.toast(tr("Lord Virendra's men found the ledger."))
		_:
			push_error("Unknown scene: %s" % id)


## The banquet dance: the look prompts, then what Bopha saw.
func _scene_dance() -> void:
	var dance := Dance.new()
	add_child(dance)
	dance.begin()
	var result: Dictionary = await dance.finished
	dance.queue_free()
	GameState.systems.get_or_add("act2", {})["dance_caught"] = result["caught"]
	if result["caught"].has("B"):
		GameState.apply("sankara_trust += 1")
	if result["caught"].has("C"):
		GameState.apply("saw_leakena_watch = true")
	if result["stumbled"]:
		GameState.add_to("watched", 1)
		hud.toast(tr("You lost your rhythm."))
	for moment: String in result["caught"]:
		await dialogue_box.play(DANCE_LINES[moment])


## Zone triggers: entering a zone while the condition holds plays the dialogue and runs the actions.
func _process(_delta: float) -> void:
	_keep_labels_off_the_hud()
	if player == null or player.frozen or _busy or dialogue_box.active:
		return
	if int(GameState.get_flag("watched")) >= 5 and player.position.x > 28.5:
		_confine()  # Virendra's men turn her back at the gate: she belongs to the temple side now
		return
	for trigger: Dictionary in triggers:
		var zone: Dictionary = zones[trigger["zone"]]
		var flat := Vector2(player.position.x - zone["pos"].x, player.position.z - zone["pos"].z)
		if flat.length() <= float(zone["radius"]) and (not trigger.has("if") or GameState.check(trigger["if"])):
			_fire_trigger(trigger)
			return


## A place name is hidden while it would sit in the HUD's lines at the top or bottom of the screen.
func _keep_labels_off_the_hud() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var height := get_viewport().get_visible_rect().size.y
	for label in _place_labels:
		var at := camera.unproject_position(label.global_position)
		label.visible = at.y > HUD_MARGIN and at.y < height - HUD_MARGIN


func _confine() -> void:
	_busy = true
	player.frozen = true
	hud.toast(tr("Lord Virendra's men turn you back. You may not leave the temple."))
	await _teleport_to(zones["temple_east_gate"]["pos"] + Vector3(-1.0, 0, 0))
	_busy = false
	player.frozen = false


func _fire_trigger(trigger: Dictionary) -> void:
	_busy = true
	player.frozen = true
	if trigger.has("dialogue"):
		await dialogue_box.play(trigger["dialogue"])
	for action: String in trigger.get("set", []):
		GameState.apply(action)
	_busy = false
	await runner.run_story()


## The garden section lasts one night: left unfinished, it is missed.
func _on_time_changed(day: int, phase: int) -> void:
	super(day, phase)
	if GameState.get_flag("garden_state") in ["open", "heard"] and not (day == 5 and phase == 4):
		GameState.set_flag("garden_state", "missed" if GameState.get_flag("garden_state") == "open" else "done")


## Day guards stand from morning to evening, night patrols only at night.
func _update_watchmen() -> void:
	var night := GameState.phase_name() == "Night"
	for watchman in watchmen:
		var by_day: bool = watchman.get_meta("kind", "night") == "day"
		watchman.visible = (not night if by_day else night) and not GameState.is_act_over()


func zone_of(id: String) -> Vector3:
	return zones[id]["pos"]


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## The royal hall's roof and the lamp posts; the other halls stay open to the camera.
func _add_buildings() -> void:
	var roof := _material(Color(0.36, 0.26, 0.20))
	_add_mesh(_box(Vector3(12.4, 0.5, 16.4)), roof, Vector3(39.0, 2.85, 9.0))  # the royal hall
	_place_labels.append(_add_label("Royal hall", Vector3(39.0, 4.2, 9.0)))
	_place_labels.append(_add_label("Dancers' quarters", Vector3(12.5, 3.4, 40.5)))
	_place_labels.append(_add_label("Minister's hall", Vector3(38.5, 3.4, 27.5)))
	_place_labels.append(_add_label("Banquet pavilion", Vector3(57.5, 3.4, 28.5)))
	_place_labels.append(_add_label("Kitchens", Vector3(45.5, 3.0, 42.5)))
	_place_labels.append(_add_label("Guest house", Vector3(63.5, 3.4, 43.5)))
	_place_labels.append(_add_label("Pond pavilion", Vector3(58.5, 3.4, 8.0)))


func _add_lamps() -> void:
	var pole_material := _material(Color(0.30, 0.20, 0.12))
	for place in LAMP_PLACES:
		var pole := _add_mesh(_box(Vector3(0.12, 2.2, 0.12)), pole_material, Vector3(place.x, 1.1, place.y))
		pole.name = "LampPost"
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(place.x, 2.3, place.y)
		lamp.light_color = Color(1.0, 0.76, 0.42)
		lamp.omni_range = 7.0
		lamp.light_energy = 0.0
		add_child(lamp)
		_lamps.append(lamp)


func _decorate() -> void:
	for p: Array in [[3.0, 12.0], [24.0, 14.0], [3.0, 30.0], [25.0, 32.0], [20.0, 47.0], [60.0, 14.0]]:
		AngkorProps.add_sugar_palm(self, Vector3(p[0], 0, p[1]), 5.8, Vector2(0.12, 0.08), int(p[0] * 3 + p[1]))
	AngkorProps.add_lush_tree(self, Vector3(24.0, 0, 28.0), 1.1, 14)  # the old tree of the courtyard
	for p: Array in [[50.0, 8.0], [66.0, 8.0], [48.0, 15.0]]:
		AngkorProps.add_lush_tree(self, Vector3(p[0], 0, p[1]), 0.9, int(p[0] + p[1]))


# ---------------------------------------------------------------- light and the world's story state

func _update_world_story_details() -> void:
	var lit := GameState.phase >= 3  # evening and night
	for lamp in _lamps:
		lamp.light_energy = 2.2 if lit else 0.0


func _water_materials() -> Array[ShaderMaterial]:
	return [pond_water]
