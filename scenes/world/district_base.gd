extends Node3D
## The shared base of the district scenes (canal district, river district ...): the map text, ground and
## wall helpers, light and sky by phase, people and watchmen from data, and the parts every act has
## (the act runner, the HUD, the dialogue box, the board and the journal). A district extends this,
## sets the three data paths, builds its own world from its map, then calls `build_common`.
## Units are tiles (1 tile = 1 m); map column x is world x, map row y is world z, ground at y = 0.

const TITLE_SCENE := "res://scenes/ui/title.tscn"
const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const Interactable := preload("res://scenes/world/interactable.gd")
const Watchman := preload("res://scenes/world/watchman.gd")
const Figure := preload("res://scenes/characters/figure.gd")
const Ambience := preload("res://scenes/world/ambience.gd")
const AngkorProps := preload("res://scenes/world/angkor_props.gd")
const ActRunner := preload("res://scenes/systems/act_runner.gd")
const SegmentRunner := preload("res://scenes/systems/segment_runner.gd")
const DialogueBox := preload("res://scenes/ui/dialogue_box.gd")
const DayHud := preload("res://scenes/ui/day_hud.gd")
const BoardPanel := preload("res://scenes/ui/board_panel.gd")
const JournalPanel := preload("res://scenes/ui/journal_panel.gd")
const PausePanel := preload("res://scenes/ui/pause_panel.gd")
const GraphicsQuality := preload("res://scenes/world/graphics_quality.gd")
const WATER_DEPTH := 0.18
const DOOR_HEIGHT := 2.2
const DOOR_WOOD := Color(0.24, 0.15, 0.08)
const GATE_FRAME := Color(0.62, 0.44, 0.24)
const HUD_MARGIN := 70.0  # pixels at the top and bottom of the screen that place names keep clear
const WALL_CHARS := "#WXZKBdEHpc"  # map characters a gate can be set into
# Warm Angkor dry-season light per phase: Morning, Midday, Afternoon, Evening, Night.
const PHASE_LIGHT: Array[Color] = [
	Color(1.0, 0.87, 0.66), Color(1.0, 0.96, 0.88), Color(1.0, 0.84, 0.62),
	Color(1.0, 0.58, 0.38), Color(0.42, 0.54, 0.82),
]
const PHASE_SUN: Array[Vector3] = [  # (elevation, yaw, energy)
	Vector3(24, 65, 1.25), Vector3(64, 15, 1.45), Vector3(36, -52, 1.28),
	Vector3(13, -76, 0.85), Vector3(52, -22, 0.24),
]
const PHASE_AMBIENT: Array[Color] = [
	Color(0.50, 0.44, 0.36), Color(0.56, 0.54, 0.48), Color(0.52, 0.44, 0.36),
	Color(0.38, 0.28, 0.30), Color(0.10, 0.13, 0.22),
]
const PHASE_FOG: Array[Color] = [
	Color(0.84, 0.74, 0.56), Color(0.82, 0.78, 0.66), Color(0.82, 0.70, 0.52),
	Color(0.64, 0.42, 0.34), Color(0.07, 0.09, 0.16),
]
const PHASE_SKY_TOP: Array[Color] = [
	Color(0.46, 0.60, 0.74), Color(0.36, 0.58, 0.82), Color(0.48, 0.60, 0.74),
	Color(0.34, 0.28, 0.44), Color(0.05, 0.07, 0.14),
]

var goal_markers: Array[MeshInstance3D] = []
var people_path := ""
var watchmen_path := ""
var sight_blockers := "#"  # map characters that block a watchman's sight
var map_size := Vector2i.ZERO
var map_rows: Array[String] = []
var watchmen: Array[Node3D] = []
var bystanders: Array[Node3D] = []  # figures with no part to play; fewer of them when it is risky to be seen near
var player: CharacterBody3D
var segments: Node  # Act 4 only: the segment runner
var runner: Node  # the act runner: time, story events, act end, autosave (scenes/systems/act_runner.gd)
var dialogue_box: CanvasLayer
var hud: CanvasLayer
var light: DirectionalLight3D
var light_target: Color
var environment: Environment
var _sky_material: ProceduralSkyMaterial
var board_panel: CanvasLayer
var journal_panel: CanvasLayer
var pause_panel: CanvasLayer
var ambience: Node  # background sound per time of day
var zones := {}  # zone id -> {"pos": Vector3, "radius": float}  (people file "zones")
var sealed := {}  # door id -> {"tile": Vector2i, "open_if": String, "body": StaticBody3D, "leaf": Node3D}  ("sealed")
var triggers: Array = []  # zone triggers: {"id", "zone", "if", "dialogue", "set"}  ("triggers")
var _place_labels: Array[Label3D] = []  # place names; hidden while they would sit in the HUD's lines
var _busy := false  # a trigger, a sighting or a scene is running


## Reads a map text file: sets map_rows and map_size, returns the one-letter labels of its legend.
func load_map(path: String) -> Dictionary:
	var rows: Array[String] = []
	var labels := {}
	for line in FileAccess.get_file_as_string(path).replace("\r\n", "\n").replace("\r", "\n").split("\n"):
		if line.begins_with("# ") or line.is_empty():
			continue
		if line.length() > 1 and line[1] == "=":
			labels[line[0]] = line.substr(2)
		else:
			rows.append(line)
	map_size = Vector2i(rows[0].length(), rows.size())
	map_rows = rows
	return labels


## Does a thing of the district's data (a person, a watchman, a trigger, a sealed door) belong to this act? Its
## "acts" list says; without one it belongs to the acts 0 to 3. Act 4 revisits the maps, so nothing of the earlier
## acts stands there unless the data asks for it ("acts": [4], or [2, 4] for what both acts use).
static func in_act(spec: Dictionary) -> bool:
	for number: Variant in spec.get("acts", [0, 1, 2, 3]):
		if int(number) == GameState.act:  # JSON numbers are floats
			return true
	return false


## Creates the act runner. Call it first in `_ready`, before any Interactable exists.
func make_runner() -> void:
	runner = ActRunner.new()
	runner.name = "ActRunner"
	runner.world = self
	add_child(runner)


## Where the player starts: the saved position of a loaded game, else the map's start.
func _start_position(map_start: Vector3) -> Vector3:
	var saved_pos: Array = GameState.systems.get("player", {}).get("pos", [])
	return Vector3(saved_pos[0], 0, saved_pos[1]) if saved_pos.size() == 2 else map_start


## Everything every act has, built once the district's own world exists. The hooks let a district add
## its own parts in the right order: `_on_hud_ready` (after the HUD and light), `_add_panels` (its own
## panels), `_on_ui_ready` (after the journal).
func build_common(map_start: Vector3) -> void:
	player = PLAYER_SCENE.instantiate()
	player.hero = GameState.hero_name()
	player.position = _start_position(map_start)
	add_child(player)
	runner.player = player
	player.set_camera_limits(Rect2(Vector2.ZERO, Vector2(map_size)))
	player.ground_at = ground_at

	_spawn_people()
	_spawn_watchmen()

	_add_sky_and_sun()
	AngkorProps.build_angkor_horizon(self, map_size)

	ambience = Ambience.new()
	ambience.name = "Ambience"
	add_child(ambience)
	hud = DayHud.new()
	hud.name = "DayHud"
	add_child(hud)
	runner.hud = hud
	GameState.time_changed.connect(_on_time_changed)
	_update_light(true)
	_update_world_story_details()
	_on_hud_ready()

	_add_panels()
	board_panel = BoardPanel.new()
	board_panel.name = "BoardPanel"
	add_child(board_panel)
	runner.board_panel = board_panel
	GameState.card_added.connect(_on_card_added)
	journal_panel = JournalPanel.new()
	journal_panel.name = "JournalPanel"
	add_child(journal_panel)
	runner.journal_panel = journal_panel
	Journal.refresh(true)  # in step with this game, without notices for what is already there
	Journal.goal_added.connect(_on_goal_added)
	Journal.goal_done.connect(_on_goal_done)
	hud.refresh()
	_on_ui_ready()
	_update_goal_markers()
	get_tree().process_frame.connect(_point_goal_arrow)  # not _process: the districts override it

	# Added last so it receives input before the player (input runs in reverse tree order).
	dialogue_box = DialogueBox.new()
	dialogue_box.name = "DialogueBox"
	add_child(dialogue_box)
	runner.dialogue_box = dialogue_box
	pause_panel = PausePanel.new()
	pause_panel.name = "PausePanel"
	add_child(pause_panel)
	pause_panel.quit_to_title.connect(_on_back_to_title)
	runner.pause_panel = pause_panel
	runner.connect_systems()

	hud.back_to_title.connect(_on_back_to_title)
	hud.continue_pressed.connect(runner.begin_next_act)
	if GameState.act_info().has("segments"):  # Act 4: parts instead of days (scenes/systems/segment_runner.gd)
		segments = SegmentRunner.new()
		segments.name = "SegmentRunner"
		segments.runner = runner
		segments.world = self
		add_child(segments)
		segments.start.call_deferred()
	if GameState.is_act_over():  # a loaded game whose act has already ended
		player.frozen = true
		hud.show_act_end()


# Hooks for the districts.
func _on_hud_ready() -> void:
	pass


func _add_panels() -> void:
	pass


func _on_ui_ready() -> void:
	pass


func _update_world_story_details() -> void:
	pass


## Gold arrow at the edge of the screen, pointing to the nearest goal marker while none is in view.
var goal_arrow: Polygon2D


## A goal with a "popup" explains itself once, in a box the player closes, when nothing else is going on.
var popups_on := DisplayServer.get_name() != "headless"  # headless tests drive the game without it


func _show_goal_popup() -> void:
	var goal := Journal.current_goal()
	if not popups_on or not goal.has("popup") or player == null or player.frozen or dialogue_box.active:
		return
	var seen: Dictionary = GameState.systems.get_or_add("popups", {})
	if seen.has(goal["id"]):
		return
	seen[goal["id"]] = true
	player.frozen = true
	await runner.think(tr(goal["popup"]))
	player.frozen = false


func _point_goal_arrow() -> void:
	if goal_arrow == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		goal_arrow = Polygon2D.new()
		goal_arrow.polygon = PackedVector2Array([Vector2(22, 0), Vector2(-14, -16), Vector2(-14, 16)])
		goal_arrow.color = Color(1.0, 0.8, 0.25)
		layer.add_child(goal_arrow)
	goal_arrow.visible = false
	_show_goal_popup()
	var camera := get_viewport().get_camera_3d()
	if camera == null or player == null or player.frozen or goal_markers.is_empty():
		return
	var screen := get_viewport().get_visible_rect()
	var best: MeshInstance3D = null
	for marker in goal_markers:
		var at := marker.global_position
		if not camera.is_position_behind(at) and screen.has_point(camera.unproject_position(at)):
			return  # already in view
		if best == null or at.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
			best = marker
	# Direction in the camera's own space, so it stays right for targets behind the camera.
	var local := camera.global_transform.affine_inverse() * best.global_position
	var direction := Vector2(local.x, -local.y).normalized()
	var half := screen.size / 2 - Vector2(60, 90)
	var reach := minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
	goal_arrow.position = screen.size / 2 + direction * reach
	goal_arrow.rotation = direction.angle()
	goal_arrow.visible = true


## A bobbing gold cone, seen through walls, over every person or object the current goal names
## in its "target" list (data/journal), so players always know where to go next.
func _update_goal_markers() -> void:
	for marker in goal_markers:
		marker.queue_free()
	goal_markers.clear()
	if not Journal.guidance:
		return
	var targets: Array = Journal.current_goal().get("target", [])
	for child in get_children():
		if not targets.has(child.get("display_name")):
			continue
		var cone := CylinderMesh.new()  # point down
		cone.top_radius = 0.32
		cone.bottom_radius = 0.0
		cone.height = 0.6
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.8, 0.25)
		glow.no_depth_test = true
		glow.render_priority = 1
		var marker := MeshInstance3D.new()
		marker.mesh = cone
		marker.material_override = glow
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.position = child.position + Vector3(0, 3.3, 0)
		add_child(marker)
		var bob := marker.create_tween().set_loops()
		bob.tween_property(marker, "position:y", 3.6, 0.6).set_trans(Tween.TRANS_SINE)
		bob.tween_property(marker, "position:y", 3.3, 0.6).set_trans(Tween.TRANS_SINE)
		goal_markers.append(marker)


## What a district's own systems do on the ground: (height of the ground, speed factor).
func ground_at(_point: Vector3) -> Vector2:
	return Vector2(0, 1)


## The water surfaces that take the sky's tint with the time of day.
func _water_materials() -> Array[ShaderMaterial]:
	return []


## What being seen by a watchman means is decided by each district.
func _on_spotted() -> void:
	pass


func _on_goal_added(goal: Dictionary) -> void:
	Sfx.play("goal")
	hud.toast(tr("New goal: %s") % tr(goal["text"]))
	_update_goal_markers()


func _on_goal_done(goal: Dictionary) -> void:
	hud.toast(tr("Done: %s") % tr(goal["text"]))
	_update_goal_markers()


func _on_time_changed(_day: int, _phase: int) -> void:
	_update_conditional_people()  # a person may appear by the day or the phase (show_if on "day", "phase")
	_update_light()
	_update_watchmen()
	_update_world_story_details()
	_update_goal_markers()


## People and objects from the people file. `_on_person_spawned` lets a district use the extra fields.
func _spawn_people() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(people_path))
	for spec in data["people"]:
		if not in_act(spec):
			continue
		var thing := Interactable.new()
		thing.setup(spec["name"], spec.get("dialogue", ""), spec["kind"] == "person", spec.get("action", ""))
		thing.id = spec.get("id", spec["name"])
		thing.carry_ok = spec.get("carry_ok", false)
		thing.wander = float(spec.get("wander", 0.0))
		thing.routine = spec.get("routine", {})
		thing.point = spec.get("point", "")
		thing.show_if = spec.get("show_if", "")
		thing.wary_if = spec.get("wary_if", "")
		thing.wary_line = spec.get("wary_line", "")
		thing.badge = spec.get("badge", {})
		thing.position = tile_center(Vector2i(spec["tile"][0], spec["tile"][1]))
		if spec.has("to"):
			thing.destination = Vector2i(spec["to"][0], spec["to"][1])
		thing.activated.connect(runner.activate)
		add_child(thing)
		_on_person_spawned(thing, spec)
	for spec: Dictionary in data.get("bystanders", []).filter(in_act):
		var figure := Figure.new()
		figure.setup(spec.get("look", "Labourer"))
		figure.position = tile_center(Vector2i(spec["tile"][0], spec["tile"][1]))
		figure.rotation.y = float(spec.get("turn", 0.0))
		figure.set_meta("show_if", spec.get("show_if", ""))
		add_child(figure)
		bystanders.append(figure)
	GameState.flag_changed.connect(_on_flag_changed)
	Tutorial.beat_changed.connect(_on_flag_changed)
	Carry.changed.connect(_on_flag_changed)
	_update_conditional_people()


func _on_person_spawned(_thing: Node, _spec: Dictionary) -> void:
	pass


## Hook: a district may set up a watchman from its spec in the watchmen file (its own kinds of guard).
func _on_watchman_made(_watchman: Node3D, _spec: Dictionary) -> void:
	pass


func _spawn_watchmen() -> void:
	if watchmen_path == "":
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(watchmen_path))
	for spec in data["watchmen"]:
		if not in_act(spec):
			continue
		var watchman := Watchman.new()
		for tile in spec["path"]:
			watchman.path.append(tile_center(Vector2i(tile[0], tile[1])))
		watchman.target = player
		watchman.blocks_sight = _blocks_sight
		watchman.spotted.connect(_on_spotted)
		watchman.set_meta("from_day", int(spec.get("from_day", 1)))  # a patrol that joins later in the act
		watchman.set_meta("show_if", spec.get("show_if", ""))
		watchman.cue_only = spec.get("cue", false)
		_on_watchman_made(watchman, spec)
		add_child(watchman)
		watchmen.append(watchman)
	_update_watchmen()


## People and objects with a "show_if" condition appear and disappear with the story state.
func _update_conditional_people() -> void:
	for child in get_children():
		if child is Interactable and child.show_if != "":
			child.set_enabled(GameState.check(child.show_if))
	for figure in bystanders:
		var rule: String = figure.get_meta("show_if")
		figure.visible = rule == "" or GameState.check(rule)


func _on_flag_changed(_a: Variant = null, _b: Variant = null) -> void:
	_update_conditional_people()
	_update_watchmen()
	if not sealed.is_empty() and sealed.values().all(func(d: Dictionary) -> bool: return d.has("body")):
		_update_sealed()


## Reads the zones, sealed doors and zone triggers of a district's people file. Call it before the world is built.
func load_site_data(data: Dictionary) -> void:
	for id: String in data.get("zones", {}):
		var zone: Dictionary = data["zones"][id]
		zones[id] = {"pos": Vector3(zone["pos"][0], 0, zone["pos"][1]), "radius": float(zone["radius"])}
	triggers = data.get("triggers", []).filter(in_act)
	for door: Dictionary in data.get("sealed", []):
		if not in_act(door):  # a door of another act stays open (its tile is still built, so the map is whole)
			door = door.duplicate()
			door["open_if"] = "act >= 0"
		sealed[door["id"]] = {"tile": Vector2i(door["tile"][0], door["tile"][1]), "open_if": door["open_if"]}


## Zone triggers: entering a zone while its condition holds plays the dialogue and runs the actions. Returns
## true if one fired.
func _run_triggers() -> bool:
	for trigger: Dictionary in triggers:
		var zone: Dictionary = zones[trigger["zone"]]
		var flat := Vector2(player.position.x - zone["pos"].x, player.position.z - zone["pos"].z)
		if flat.length() <= float(zone["radius"]) and (not trigger.has("if") or GameState.check(trigger["if"])):
			_fire_trigger(trigger)
			return true
	return false


## A sealed door's collider (its look is built per gate by `_add_gates`).
func _add_sealed_door(tile: Vector2i) -> void:
	for id: String in sealed:
		if sealed[id]["tile"] == tile:
			sealed[id]["body"] = _add_collider(Rect2(tile.x, tile.y, 1, 1), DOOR_HEIGHT)
			return
	push_error("Map has an X at %s that the district's people file (data/maps/*_people.json) does not list as sealed" % tile)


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
	return tile.y >= 0 and tile.y < map_rows.size() and tile.x >= 0 and tile.x < map_rows[tile.y].length() and WALL_CHARS.contains(map_rows[tile.y][tile.x])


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


func zone_of(id: String) -> Vector3:
	return zones[id]["pos"]


func _teleport_to(at: Vector3) -> void:
	await hud.fade_out()
	player.position = at
	player.snap_camera()
	await hud.fade_in()


func _fire_trigger(trigger: Dictionary) -> void:
	_busy = true
	player.frozen = true
	if trigger.has("dialogue"):
		await dialogue_box.play(trigger["dialogue"])
	for action: String in trigger.get("set", []):
		GameState.apply(action)
	_busy = false
	await runner.run_story()


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## A place name is hidden while it would sit in the HUD's lines at the top or bottom of the screen.
func _keep_labels_off_the_hud() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var height := get_viewport().get_visible_rect().size.y
	for label in _place_labels:
		var at := camera.unproject_position(label.global_position)
		label.visible = at.y > HUD_MARGIN and at.y < height - HUD_MARGIN


## Middle of a map tile, on the ground.
func tile_center(tile: Vector2i) -> Vector3:
	return Vector3(tile.x + 0.5, 0, tile.y + 0.5)


func _blocks_sight(point: Vector3) -> bool:
	var tile := Vector2i(floori(point.x), floori(point.z))
	for id: String in sealed:  # an open door hides nothing
		if sealed[id]["tile"] == tile and bool(sealed[id].get("open", false)):
			return false
	if tile.y < 0 or tile.y >= map_rows.size() or tile.x < 0 or tile.x >= map_rows[tile.y].length():
		return true
	return sight_blockers.contains(map_rows[tile.y][tile.x])


## Watchmen are out only at night.
func _update_watchmen() -> void:
	var night := GameState.phase_name() == "Night" and not GameState.is_act_over()
	for watchman in watchmen:
		var rule: String = watchman.get_meta("show_if", "")
		watchman.visible = night and GameState.day >= int(watchman.get_meta("from_day", 1)) and (rule == "" or GameState.check(rule))


func _on_back_to_title() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE)


func _on_card_added(card_id: String) -> void:
	Sfx.play("clue")
	var card := Board.card(card_id)
	var label := tr("New clue: %s") if card["kind"] == "clue" else tr("New on the board: %s")
	hud.toast(label % tr(card["title"]))


## The sun (or moon), sky, fog, and water reflection shift colour smoothly with the time of day.
func _update_light(instant := false) -> void:
	var phase := GameState.phase
	light_target = PHASE_LIGHT[phase]
	var sun := PHASE_SUN[phase]
	var turn := Vector3(deg_to_rad(-sun.x), deg_to_rad(sun.y), 0)
	var ambient := PHASE_AMBIENT[phase]
	var fog_col := PHASE_FOG[phase]
	var sky_top := PHASE_SKY_TOP[phase]

	for wmat in _water_materials():
		wmat.set_shader_parameter("sky_tint", fog_col)

	if instant:
		light.light_color = light_target
		light.light_energy = sun.z
		light.rotation = turn
		environment.ambient_light_color = ambient
		environment.fog_light_color = fog_col
		_sky_material.sky_horizon_color = fog_col
		_sky_material.ground_horizon_color = fog_col
		_sky_material.sky_top_color = sky_top
		return
	var tween := create_tween().set_parallel()
	tween.tween_property(light, "light_color", light_target, 1.2)
	tween.tween_property(light, "light_energy", sun.z, 1.2)
	tween.tween_property(light, "rotation", turn, 1.2)
	tween.tween_property(environment, "ambient_light_color", ambient, 1.2)
	tween.tween_property(environment, "fog_light_color", fog_col, 1.2)
	tween.tween_property(_sky_material, "sky_horizon_color", fog_col, 1.2)
	tween.tween_property(_sky_material, "ground_horizon_color", fog_col, 1.2)
	tween.tween_property(_sky_material, "sky_top_color", sky_top, 1.2)


func _add_sky_and_sun() -> void:
	_sky_material = ProceduralSkyMaterial.new()
	_sky_material.sky_top_color = PHASE_SKY_TOP[0]
	_sky_material.sky_horizon_color = PHASE_FOG[0]
	_sky_material.ground_bottom_color = Color(0.28, 0.24, 0.18)
	_sky_material.ground_horizon_color = PHASE_FOG[0]
	var sky := Sky.new()
	sky.sky_material = _sky_material

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = 0.45
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.96
	environment.ssao_enabled = true
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.5
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_bloom = 0.14
	environment.fog_enabled = true
	environment.fog_light_color = PHASE_FOG[0]
	environment.fog_density = 0.0038
	environment.fog_sky_affect = 0.35
	GraphicsQuality.apply(environment)
	add_to_group("graphics_listeners")

	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	light = DirectionalLight3D.new()
	light.shadow_enabled = true
	light.shadow_blur = 1.6
	light.directional_shadow_max_distance = 75.0
	add_child(light)


## Called by the pause menu when the graphics level changes.
func apply_graphics() -> void:
	GraphicsQuality.apply(environment)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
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


func _add_collider(rect: Rect2, height: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(rect.size.x, height, rect.size.y)
	shape.shape = box
	body.position = _center(rect) + Vector3(0, height / 2, 0)
	body.add_child(shape)
	add_child(body)
	return body


## Walkable ground with its own colour (fields): a thin textured slab on the ground.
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
## Returns [surface, wall] so canals can drain.
func _add_water(rect: Rect2, material: Material) -> Array:
	var plane := PlaneMesh.new()
	plane.size = rect.size
	var surface := _add_mesh(plane, material, _center(rect) + Vector3(0, -WATER_DEPTH, 0))
	return [surface, _add_collider(rect, 1.2)]


func _add_label(text: String, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0075
	label.font_size = 24
	label.outline_size = 7
	label.modulate = Color(0.98, 0.93, 0.80, 0.86)
	add_child(label)
	return label
