extends Node3D
## Grey-box district built from a text map (data/maps/*.txt). One character = one tile = 1 m.
## Map column x is world x, map row y is world z; the ground is at y = 0.

const MAP_PATH := "res://data/maps/canal_district.txt"
const PEOPLE_PATH := "res://data/maps/canal_district_people.json"
const WATCHMEN_PATH := "res://data/maps/canal_district_watchmen.json"
const HOME_TILE := Vector2i(6, 16)  # where Rith wakes up: by his mat
const SIGHT_BLOCKERS := "#SHMV"  # walls and buildings; water does not block sight
const TITLE_SCENE := "res://scenes/ui/title.tscn"
const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const Interactable := preload("res://scenes/world/interactable.gd")
const Watchman := preload("res://scenes/world/watchman.gd")
const DialogueBox := preload("res://scenes/ui/dialogue_box.gd")
const DayHud := preload("res://scenes/ui/day_hud.gd")
const WaterPanel := preload("res://scenes/ui/water_panel.gd")
const BoardPanel := preload("res://scenes/ui/board_panel.gd")
const JournalPanel := preload("res://scenes/ui/journal_panel.gd")
const FIELD_DRY := Color(0.60, 0.48, 0.32)
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
# Map column where each gate's canal starts -> gate index (North, East, River).
const GATE_COLUMNS := {7: 0, 23: 1, 38: 2}
const CANAL_SPEED: Array[float] = [0.0, 0.7, 1.5]  # current for closed, half, open (tiles/s)
const WATER_FULL := Color(0.22, 0.45, 0.80)
const WATER_LOW := Color(0.14, 0.29, 0.50)
const BOARD_COLOR := Color(0.36, 0.23, 0.12)
const BOARD_HEIGHT: Array[float] = [1.0, 0.5, 0.12]  # share of the gate the board covers
# Light per phase (morning, midday, afternoon, evening, night): sun colour, then the sun's
# height above the horizon and compass turn in degrees (east in the morning, west in the
# evening, a high moon at night) and its strength.
const PHASE_LIGHT: Array[Color] = [
	Color(1.0, 0.90, 0.75), Color(1, 1, 1), Color(1.0, 0.90, 0.75),
	Color(1.0, 0.65, 0.50), Color(0.45, 0.55, 0.90),
]
const PHASE_SUN: Array[Vector3] = [  # (elevation, yaw, energy)
	Vector3(22, 70, 0.9), Vector3(68, 10, 1.15), Vector3(40, -50, 1.0),
	Vector3(12, -75, 0.65), Vector3(55, -20, 0.22),
]
const PHASE_AMBIENT: Array[Color] = [
	Color(0.60, 0.58, 0.62), Color(0.68, 0.68, 0.70), Color(0.64, 0.60, 0.58),
	Color(0.50, 0.42, 0.48), Color(0.16, 0.18, 0.30),
]
# Heights of solid blocks (m): walls, buildings, gates. Water sits a little below the ground.
const HEIGHT := {"#": 1.5, "S": 2.2, "H": 2.2, "M": 2.2, "V": 2.6, "G": 0.6}
const WATER_DEPTH := 0.15

# Grey-box colours from the prototype plan: water blue, walls grey, interactables yellow.
const SOLID := {
	"#": Color(0.35, 0.35, 0.38),
	"~": Color(0.22, 0.45, 0.80),
	"G": Color(0.95, 0.80, 0.20),
	"S": Color(0.55, 0.55, 0.60),
	"H": Color(0.55, 0.55, 0.60),
	"M": Color(0.55, 0.55, 0.60),
	"V": Color(0.45, 0.40, 0.55),
}
const FLOOR := {
	"=": Color(0.55, 0.40, 0.25),
	"f": Color(0.70, 0.62, 0.38),
}
const GROUND := Color(0.80, 0.74, 0.58)

var map_size := Vector2i.ZERO
var map_rows: Array[String] = []
var watchmen: Array[Node3D] = []
var player: CharacterBody3D
var dialogue_box: CanvasLayer
var hud: CanvasLayer
var light: DirectionalLight3D
var light_target: Color
var environment: Environment
var water_panel: CanvasLayer
var board_panel: CanvasLayer
var journal_panel: CanvasLayer
var field_material: StandardMaterial3D  # shared by every field block; turns brown when dry
var posts := {}  # measuring point -> its post
var canal_water: Array[ShaderMaterial] = []  # one per gate
var river_water: ShaderMaterial
var gate_boards: Array[Node3D] = []  # one per gate; scale.y is the share of the gate it covers


func _ready() -> void:
	if GameState.act == 0:
		GameState.start_act(1)  # the canal district is Rith's act
	var rows: Array[String] = []
	var labels := {}
	for line in FileAccess.get_file_as_string(MAP_PATH).split("\n"):
		if line.begins_with("# ") or line.is_empty():
			continue
		if line.length() > 1 and line[1] == "=":
			labels[line[0]] = line.substr(2)
		else:
			rows.append(line)
	map_size = Vector2i(rows[0].length(), rows.size())
	map_rows = rows

	var ground_material := _material(GROUND)
	field_material = _material(FLOOR["f"])

	for g in 3:
		canal_water.append(_water_material())
		gate_boards.append(null)
	river_water = _water_material()
	var still_water := _water_material()

	var labelled := {}
	var player_start := Vector3.ZERO
	for y in rows.size():
		var row := rows[y]
		var x := 0
		while x < row.length():
			var ch := row[x]
			# Merge runs of the same character into one strip to keep the node count low.
			var run := 1
			while x + run < row.length() and row[x + run] == ch:
				run += 1
			var rect := Rect2(x, y, run, 1)  # in tiles
			if ch != "~":
				_add_ground(rect, ground_material)
			if ch == "~":
				var water := still_water
				if GATE_COLUMNS.has(x) and run == 2:
					water = canal_water[GATE_COLUMNS[x]]
				elif y >= rows.size() - 3:
					water = river_water
				_add_water(rect, water)
			elif ch == "G":
				_add_block(rect, HEIGHT[ch], _material(SOLID[ch]))
				if GATE_COLUMNS.has(x):
					gate_boards[GATE_COLUMNS[x]] = _add_gate_board(rect)
			elif SOLID.has(ch):
				_add_block(rect, HEIGHT[ch], _material(SOLID[ch]))
			elif FLOOR.has(ch):
				_add_floor(rect, field_material if ch == "f" else _material(FLOOR[ch]))
			elif ch == "P":
				player_start = _center(rect)
			if labels.has(ch) and not labelled.has(ch):
				labelled[ch] = true
				_add_label(labels[ch], _center(rect) + Vector3(0, HEIGHT.get(ch, 0.2) + 0.5, 0))
			x += run

	player = PLAYER_SCENE.instantiate()
	player.position = player_start
	# A loaded game puts Rith back where he was at the last autosave.
	var saved_pos: Array = GameState.systems.get("player", {}).get("pos", [])
	if saved_pos.size() == 2:
		player.position = Vector3(saved_pos[0], 0, saved_pos[1])
	add_child(player)
	player.set_camera_limits(Rect2(Vector2.ZERO, Vector2(map_size)))

	_spawn_people()
	_spawn_watchmen()

	_add_sky_and_sun()
	hud = DayHud.new()
	hud.name = "DayHud"
	add_child(hud)
	GameState.time_changed.connect(_on_time_changed)
	_update_light(true)
	Water.changed.connect(_on_water_changed)
	_on_water_changed()

	water_panel = WaterPanel.new()
	water_panel.name = "WaterPanel"
	add_child(water_panel)
	board_panel = BoardPanel.new()
	board_panel.name = "BoardPanel"
	add_child(board_panel)
	GameState.card_added.connect(_on_card_added)
	journal_panel = JournalPanel.new()
	journal_panel.name = "JournalPanel"
	add_child(journal_panel)
	Journal.refresh(true)  # in step with this game, without notices for what is already there
	Journal.goal_added.connect(_on_goal_added)
	Journal.goal_done.connect(_on_goal_done)
	hud.refresh()

	# Added last so it receives input before the player (input runs in reverse tree order).
	dialogue_box = DialogueBox.new()
	dialogue_box.name = "DialogueBox"
	add_child(dialogue_box)

	hud.back_to_title.connect(_on_back_to_title)
	if GameState.is_act_over():  # a loaded game whose act has already ended
		player.frozen = true
		hud.show_act_end()


func _spawn_people() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PEOPLE_PATH))
	for spec in data["people"]:
		var thing := Interactable.new()
		thing.setup(spec["name"], spec.get("dialogue", ""), spec["kind"] == "person")
		thing.action = spec.get("action", "")
		thing.point = spec.get("point", "")
		thing.position = tile_center(Vector2i(spec["tile"][0], spec["tile"][1]))
		thing.activated.connect(_on_activated)
		add_child(thing)
		if thing.action == "measure":
			posts[thing.point] = thing


func _spawn_watchmen() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WATCHMEN_PATH))
	for spec in data["watchmen"]:
		var watchman := Watchman.new()
		for tile in spec["path"]:
			watchman.path.append(tile_center(Vector2i(tile[0], tile[1])))
		watchman.target = player
		watchman.blocks_sight = _blocks_sight
		watchman.spotted.connect(_on_spotted)
		add_child(watchman)
		watchmen.append(watchman)
	_update_watchmen()


## Middle of a map tile, on the ground.
func tile_center(tile: Vector2i) -> Vector3:
	return Vector3(tile.x + 0.5, 0, tile.y + 0.5)


func _blocks_sight(point: Vector3) -> bool:
	var tile := Vector2i(floori(point.x), floori(point.z))
	if tile.y < 0 or tile.y >= map_rows.size() or tile.x < 0 or tile.x >= map_rows[tile.y].length():
		return true
	return SIGHT_BLOCKERS.contains(map_rows[tile.y][tile.x])


## Watchmen are out only at night.
func _update_watchmen() -> void:
	var night := GameState.phase_name() == "Night" and not GameState.is_act_over()
	for watchman in watchmen:
		watchman.visible = night


func _on_spotted() -> void:
	if player.frozen:
		return
	player.frozen = true
	Sfx.play("caught")
	await dialogue_box.play("caught_at_night")
	player.position = tile_center(HOME_TILE)
	player.snap_camera()
	GameState.sleep()  # the night is lost
	await _run_story()


func _on_activated(thing: Node) -> void:
	player.frozen = true
	var result := {"time": 0, "sleep": false}
	match thing.action:
		"":
			result = await dialogue_box.play(thing.dialogue_id)
		"gates":
			if not Water.can_set_gates():
				await _think(tr("The gates are set at dawn. Tomorrow morning, then."))
			elif await water_panel.edit_gates():
				result["time"] = 1  # setting the gates is the morning's work
				Sfx.play("water")
		"measure":
			var amount: int = Water.measure(thing.point)
			await _think(tr("I measure at the %s post: %d units of water arrived today.") % [tr(thing.point), amount])
		"water_log":
			await water_panel.show_log()
			# Comparing the log after three days of measuring turns the gap into a clue (C2).
			if Water.gap_days() >= 3:
				GameState.add_card("c2_measured_less")
		"board":
			await board_panel.show_board()
	# Time passes only after the conversation, so the act never ends mid-sentence.
	if result["sleep"]:
		GameState.sleep()
	else:
		GameState.spend_phases(result["time"])
	await _run_story()


## Play every story event that is now due (late ones included), then end the act if the days are
## over. Rith stays frozen until the last event has finished.
func _run_story() -> void:
	var event := StoryDirector.take_next_due()
	while not event.is_empty():
		await dialogue_box.play(event["dialogue"])  # events take no extra time
		if event.get("ends_act", false):
			StoryDirector.skip_all()  # nothing else happens in this act
			GameState.end_act_now()
		event = StoryDirector.take_next_due()
	if GameState.is_act_over():
		var ending := "act%d_end" % GameState.act
		if FileAccess.file_exists(DialogueBox.DIALOGUE_PATH % ending):
			await dialogue_box.play(ending)
		hud.show_act_end()  # Rith stays frozen
	else:
		player.frozen = false
	_autosave()


func _autosave() -> void:
	GameState.systems["player"] = {"pos": [player.position.x, player.position.z]}  # in tiles
	SaveSystem.autosave()


func _on_back_to_title() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)


func _think(text: String) -> void:
	await dialogue_box.play_data({"nodes": {"start": {"speaker": "Rith", "inner": true, "text": text}}})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("journal") and not player.frozen:
		get_viewport().set_input_as_handled()
		player.frozen = true
		await journal_panel.show_journal()
		player.frozen = false


func _on_goal_added(goal: Dictionary) -> void:
	Sfx.play("goal")
	hud.toast(tr("New goal: %s") % tr(goal["text"]))


func _on_goal_done(goal: Dictionary) -> void:
	hud.toast(tr("Done: %s") % tr(goal["text"]))


func _on_card_added(card_id: String) -> void:
	Sfx.play("clue")
	var card := Board.card(card_id)
	var label := tr("New clue: %s") if card["kind"] == "clue" else tr("New on the board: %s")
	hud.toast(label % tr(card["title"]))


func _water_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter("water_color", WATER_FULL)
	return material


## A wooden board across the canal mouth, just south of the gate; it rises from the water as the
## gate closes. Scaling the returned pivot's y sets how much of the gate it covers.
func _add_gate_board(rect: Rect2) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(rect.position.x + rect.size.x / 2, -WATER_DEPTH, rect.end.y + 0.08)
	add_child(pivot)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(rect.size.x, 1.0, 0.16)
	var board := MeshInstance3D.new()
	board.mesh = mesh
	board.material_override = _material(BOARD_COLOR)
	board.position.y = 0.5
	pivot.add_child(board)
	return pivot


## Canals show their gate: still and dark when closed, flowing faster the wider it is open.
func _show_water_flow() -> void:
	var gates := Water.gates()
	for g in gates.size():
		canal_water[g].set_shader_parameter("flow", Vector2(0, CANAL_SPEED[gates[g]]))
		canal_water[g].set_shader_parameter("water_color", WATER_LOW if gates[g] == 0 else WATER_FULL)
		if gate_boards[g]:
			gate_boards[g].scale.y = BOARD_HEIGHT[gates[g]]
	river_water.set_shader_parameter("flow", Vector2(Water.total(gates) * 0.16, 0))


func _on_water_changed() -> void:
	_show_water_flow()
	for point in posts:
		posts[point].name_label.text = "%s · %s %d/%d" % [
			posts[point].display_name, tr("water"), Water.level(point), Water.MAX_LEVEL]
	var dry := Water.level("field") <= Water.DRY_LEVEL
	field_material.albedo_color = FIELD_DRY if dry else FLOOR["f"]


func _on_time_changed(_day: int, _phase: int) -> void:
	_update_light()
	_update_watchmen()


## The sun (or moon) moves and changes colour with the time of day; `instant` for the first frame
## and loaded games, otherwise it eases over a second.
func _update_light(instant := false) -> void:
	light_target = PHASE_LIGHT[GameState.phase]
	var sun := PHASE_SUN[GameState.phase]
	var turn := Vector3(deg_to_rad(-sun.x), deg_to_rad(sun.y), 0)
	var ambient := PHASE_AMBIENT[GameState.phase]
	if instant:
		light.light_color = light_target
		light.light_energy = sun.z
		light.rotation = turn
		environment.ambient_light_color = ambient
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(light, "light_color", light_target, 1.2)
	tween.tween_property(light, "light_energy", sun.z, 1.2)
	tween.tween_property(light, "rotation", turn, 1.2)
	tween.tween_property(environment, "ambient_light_color", ambient, 1.2)


func _add_sky_and_sun() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.10, 0.09, 0.08)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	light = DirectionalLight3D.new()
	light.shadow_enabled = true
	add_child(light)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _center(rect: Rect2) -> Vector3:
	var c := rect.get_center()
	return Vector3(c.x, 0, c.y)


func _add_mesh(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at
	add_child(visual)
	return visual


func _add_collider(rect: Rect2, height: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(rect.size.x, height, rect.size.y)
	shape.shape = box
	body.position = _center(rect) + Vector3(0, height / 2, 0)
	body.add_child(shape)
	add_child(body)


## A solid block standing on the ground (walls, buildings, gates).
func _add_block(rect: Rect2, height: float, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(rect.size.x, height, rect.size.y)
	_add_mesh(mesh, material, _center(rect) + Vector3(0, height / 2, 0))
	_add_collider(rect, height)


## Walkable ground with its own colour (bridges, fields): a thin slab on the ground.
func _add_floor(rect: Rect2, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(rect.size.x, 0.04, rect.size.y)
	_add_mesh(mesh, material, _center(rect) + Vector3(0, 0.02, 0))


## Ground: a slab whose top is at y = 0. Water tiles have none, so the water sits sunk between
## the slabs' sides like a cut canal.
func _add_ground(rect: Rect2, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(rect.size.x, 0.4, rect.size.y)
	_add_mesh(mesh, material, _center(rect) + Vector3(0, -0.2, 0))


## Water: a surface a little below the ground, with an invisible wall so Rith cannot walk in.
func _add_water(rect: Rect2, material: Material) -> void:
	var surface := PlaneMesh.new()
	surface.size = rect.size
	_add_mesh(surface, material, _center(rect) + Vector3(0, -WATER_DEPTH, 0))
	_add_collider(rect, 1.2)


func _add_label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.01
	label.font_size = 28
	label.outline_size = 8
	add_child(label)
