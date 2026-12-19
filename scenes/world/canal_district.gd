extends Node3D
## Canal district (Act 1: Rith) in painterly stylized-realistic 3D built from data/maps/*.txt.
## One character = one tile = 1 m. Map column x is world x, map row y is world z, ground at y = 0.

const MAP_PATH := "res://data/maps/canal_district.txt"
const PEOPLE_PATH := "res://data/maps/canal_district_people.json"
const WATCHMEN_PATH := "res://data/maps/canal_district_watchmen.json"
const HOME_TILE := Vector2i(6, 16)  # where Rith wakes up: by his mat
const SIGHT_BLOCKERS := "#SHMV"  # walls and buildings; water does not block sight
const TITLE_SCENE := "res://scenes/ui/title.tscn"
const PLAYTEST_DIR := "user://playtest"
const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const Interactable := preload("res://scenes/world/interactable.gd")
const Watchman := preload("res://scenes/world/watchman.gd")
const Ambience := preload("res://scenes/world/ambience.gd")
const AngkorProps := preload("res://scenes/world/angkor_props.gd")
const AssetLoader := preload("res://scenes/systems/asset_loader.gd")
const DialogueBox := preload("res://scenes/ui/dialogue_box.gd")
const DayHud := preload("res://scenes/ui/day_hud.gd")
const WaterPanel := preload("res://scenes/ui/water_panel.gd")
const BoardPanel := preload("res://scenes/ui/board_panel.gd")
const JournalPanel := preload("res://scenes/ui/journal_panel.gd")
const FIELD_DRY := Color(0.68, 0.57, 0.40)  # cracked dry pale clay
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
# Map column where each gate's canal starts -> gate index (North, East, River).
const GATE_COLUMNS := {7: 0, 23: 1, 38: 2}
const CANAL_SPEED: Array[float] = [0.0, 0.7, 1.5]  # current for closed, half, open (tiles/s)
# Rich Cambodian canal/river olive-teal water (stands out clearly against warm dry earth).
const WATER_FULL := Color(0.07, 0.29, 0.31)
const WATER_LOW := Color(0.15, 0.22, 0.18)
const BOARD_COLOR := Color(0.34, 0.22, 0.12)
const BOARD_HEIGHT: Array[float] = [1.0, 0.5, 0.12]  # share of the gate the board covers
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
# Heights of solid colliders (m): walls, buildings, gates. Water sits a little below the ground.
const HEIGHT := {"#": 1.6, "S": 2.4, "H": 2.4, "M": 2.2, "V": 2.8, "G": 0.9}
const WATER_DEPTH := 0.18
## A closed gate drains its canal: the bed (this far below the ground) can then be walked.
## A half-open gate leaves low water: the fords ('o' on the map) can be waded, slowly.
const CANAL_BED_DEPTH := 0.35
const FORD_DEPTH := 0.2  # how deep Rith stands in a ford at low water
const WADE_SPEED := 0.45  # share of walking speed while wading
const FORD_STONES := Color(0.58, 0.54, 0.46)
const CANAL_BED := Color(0.42, 0.33, 0.22)  # damp canal mud

const SOLID := {
	"#": Color(0.47, 0.34, 0.26),
	"~": Color(0.20, 0.31, 0.27),
	"G": Color(0.58, 0.52, 0.41),
	"S": Color(0.55, 0.50, 0.42),
	"H": Color(0.55, 0.50, 0.42),
	"M": Color(0.55, 0.50, 0.42),
	"V": Color(0.48, 0.34, 0.26),
}
const FLOOR := {
	"=": Color(0.40, 0.28, 0.17),
	"f": Color(0.50, 0.56, 0.30),  # hydrated green-ochre rice paddy
}
const GROUND := Color(0.68, 0.58, 0.41)  # rich Cambodian dry laterite earth

var map_size := Vector2i.ZERO
var map_rows: Array[String] = []
var watchmen: Array[Node3D] = []
var player: CharacterBody3D
var dialogue_box: CanvasLayer
var hud: CanvasLayer
var light: DirectionalLight3D
var light_target: Color
var environment: Environment
var _sky_material: ProceduralSkyMaterial
var water_panel: CanvasLayer
var board_panel: CanvasLayer
var goal_markers: Array[MeshInstance3D] = []
var journal_panel: CanvasLayer
var ambience: Node  # background sound per time of day
var field_material: StandardMaterial3D  # shared by every field block; turns cracked clay when dry
var _rice_material: StandardMaterial3D  # MultiMesh rice tufts inside Pheap's field
var _cart_ruts: Node3D  # wet ox-cart tracks on reservoir road (visible from Day 4)
var _dry_east_hint: Node3D  # visual culvert/wax hint revealed when East canal is drained
var _phase_lanterns: Array[OmniLight3D] = []  # warm oil-lamp pools active at evening & night
var posts := {}  # measuring point -> its post
var canal_water: Array[ShaderMaterial] = []  # one per gate
var river_water: ShaderMaterial
var still_water: ShaderMaterial
var gate_boards: Array[Node3D] = []  # one per gate; scale.y is the share of the gate it covers
## Per gate: the canal's water surfaces and the invisible walls that keep Rith out of the water.
var canal_surfaces: Array[Array] = [[], [], []]
var canal_walls: Array[Array] = [[], [], []]
var ford_walls: Array[Array] = [[], [], []]  # walls on ford tiles, off at low water too
var canal_dry: Array[bool] = [false, false, false]
var canal_low: Array[bool] = [false, false, false]  # half open: fords can be waded
var _bed_material: StandardMaterial3D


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

	var ground_material := AngkorProps.make_textured_material("ground_earth", GROUND, 0.94, 0.04, 2.2, Vector3(0.45, 0.45, 0.45))
	_bed_material = AngkorProps.make_textured_material("canal_bed", CANAL_BED, 0.92, 0.08, 3.0, Vector3(0.7, 0.7, 0.7))
	# Dedicated material instance for Pheap's field using Voronoi cracked-mud PBR textures so
	# tinting albedo_color shifts between hydrated paddy and dry cracked clay (keeping M4 tests green).
	field_material = StandardMaterial3D.new()
	field_material.albedo_color = FLOOR["f"]
	field_material.roughness = 0.92
	field_material.uv1_triplanar = true
	field_material.uv1_scale = Vector3(0.42, 0.42, 0.42)
	field_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var cracked_albedo := AssetLoader.load_texture("paddy_cracked", "albedo")
	var cracked_normal := AssetLoader.load_texture("paddy_cracked", "normal")
	var cracked_rough := AssetLoader.load_texture("paddy_cracked", "roughness")
	if cracked_albedo != null:
		field_material.albedo_texture = cracked_albedo
	if cracked_normal != null:
		field_material.normal_enabled = true
		field_material.normal_texture = cracked_normal
		field_material.normal_scale = 1.35
	if cracked_rough != null:
		field_material.roughness_texture = cracked_rough
		field_material.roughness = 1.0

	for g in 3:
		canal_water.append(_water_material())
		gate_boards.append(null)
	river_water = _water_material()
	still_water = _water_material()

	# Collect bounding Rect2s of multi-row architectural blocks (S, H, M, V) and Pheap's field (f)
	# so we render one cohesive Khmer building per footprint while keeping exact tile collision.
	var building_bounds := {}  # char -> Rect2
	var field_bounds := Rect2()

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
			if ch != "~" and ch != "o":
				_add_ground(rect, ground_material)
			if ch == "o" and GATE_COLUMNS.has(x) and run == 2:  # a ford across a gate's canal
				var g: int = GATE_COLUMNS[x]
				var parts := _add_water(rect, canal_water[g])
				canal_surfaces[g].append(parts[0])
				ford_walls[g].append(parts[1])
				_add_ford_stones(rect)
			elif ch == "~":
				if GATE_COLUMNS.has(x) and run == 2:
					var g: int = GATE_COLUMNS[x]
					var parts := _add_water(rect, canal_water[g])
					canal_surfaces[g].append(parts[0])
					canal_walls[g].append(parts[1])
				else:
					_add_water(rect, river_water if y >= rows.size() - 3 else still_water)
			elif ch == "G":
				AngkorProps.build_water_gate(self, rect)
				_add_collider(rect, HEIGHT[ch])
				if GATE_COLUMNS.has(x):
					gate_boards[GATE_COLUMNS[x]] = _add_gate_board(rect)
			elif ch == "#":
				AngkorProps.build_wall_strip(self, rect, HEIGHT[ch])
				_add_collider(rect, HEIGHT[ch])
			elif ch in ["S", "H", "M", "V"]:
				_add_collider(rect, HEIGHT[ch])
				building_bounds[ch] = building_bounds[ch].merge(rect) if building_bounds.has(ch) else rect
			elif ch == "=":
				AngkorProps.build_bridge(self, rect)
			elif ch == "f":
				_add_floor(rect, field_material)
				field_bounds = field_bounds.merge(rect) if field_bounds.has_area() else rect
			elif ch == "P":
				player_start = _center(rect)
			x += run

	# Build unified 3D Khmer architecture for each landmark footprint.
	if building_bounds.has("S"):
		AngkorProps.build_gate_house(self, building_bounds["S"])
		_add_district_lantern(_center(building_bounds["S"]) + Vector3(0, 1.85, 1.4))
		if labels.has("S"):
			_add_label(labels["S"], _center(building_bounds["S"]) + Vector3(0, 3.85, 0))
	if building_bounds.has("H"):
		AngkorProps.build_stilt_house(self, building_bounds["H"])
		_add_district_lantern(_center(building_bounds["H"]) + Vector3(2.4, 1.65, 0.4))
		if labels.has("H"):
			_add_label(labels["H"], _center(building_bounds["H"]) + Vector3(0, 4.05, 0))
	if building_bounds.has("M"):
		AngkorProps.build_market(self, building_bounds["M"])
		_add_district_lantern(_center(building_bounds["M"]) + Vector3(0, 1.95, 0))
		if labels.has("M"):
			_add_label(labels["M"], _center(building_bounds["M"]) + Vector3(0, 3.65, 0))
	if building_bounds.has("V"):
		AngkorProps.build_virendra_office(self, building_bounds["V"])
		_add_district_lantern(_center(building_bounds["V"]) + Vector3(-2.6, 1.95, 0))
		if labels.has("V"):
			_add_label(labels["V"], _center(building_bounds["V"]) + Vector3(0, 4.15, 0))
	if field_bounds.has_area():
		_rice_material = AngkorProps.build_rice_paddies(self, field_bounds)
		if labels.has("f"):
			_add_label(labels["f"], _center(field_bounds) + Vector3(0, 1.2, 0))

	_decorate_district()

	player = PLAYER_SCENE.instantiate()
	player.position = player_start
	# A loaded game puts Rith back where he was at the last autosave.
	var saved_pos: Array = GameState.systems.get("player", {}).get("pos", [])
	if saved_pos.size() == 2:
		player.position = Vector3(saved_pos[0], 0, saved_pos[1])
	add_child(player)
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
	GameState.time_changed.connect(_on_time_changed)
	_update_light(true)
	_update_world_story_details()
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
	_update_goal_markers()

	# Added last so it receives input before the player (input runs in reverse tree order).
	dialogue_box = DialogueBox.new()
	dialogue_box.name = "DialogueBox"
	add_child(dialogue_box)

	hud.back_to_title.connect(_on_back_to_title)
	if GameState.is_act_over():  # a loaded game whose act has already ended
		player.frozen = true
		hud.show_act_end()


## Populates the canal district with Cambodian sugar palms, banana clusters, canal reeds,
## shockingly green estate-garden trees peeking over the east wall, morning cart ruts,
## and a hidden drainage culvert visible only when the East canal is drained.
func _decorate_district() -> void:
	# Sugar palms framing the hamlet, outer banks, and estate garden (kept clear of camera sightlines over posts).
	var palms := [
		[Vector3(1.4, 0, 14.0), 6.2, Vector2(0.16, 0.08), 11],
		[Vector3(1.5, 0, 20.6), 5.6, Vector2(0.10, -0.14), 12],
		[Vector3(16.6, 0, 12.6), 6.4, Vector2(-0.14, 0.10), 13],
		[Vector3(21.2, 0, 19.8), 6.0, Vector2(-0.18, -0.06), 14],
		[Vector3(36.2, 0, 19.6), 5.8, Vector2(0.14, -0.12), 15],
		[Vector3(41.8, 0, 4.4), 6.5, Vector2(-0.12, 0.14), 16],
		[Vector3(19.6, 0, 4.4), 5.9, Vector2(0.12, 0.12), 17],
		# Lush estate garden palms rising right behind the east perimeter wall!
		[Vector3(49.2, 0, 7.5), 6.8, Vector2(-0.20, 0.05), 21],
		[Vector3(49.4, 0, 11.2), 6.2, Vector2(-0.22, -0.08), 22],
		[Vector3(49.0, 0, 15.0), 7.0, Vector2(-0.18, 0.10), 23],
	]
	for p in palms:
		AngkorProps.add_sugar_palm(self, p[0], p[1], p[2], p[3])

	# Banana clusters tucked near stilt house, market edge, and behind estate wall.
	AngkorProps.add_banana_cluster(self, Vector3(1.4, 0, 15.2), 0.95, 31)
	AngkorProps.add_banana_cluster(self, Vector3(19.6, 0, 14.8), 0.90, 32)
	AngkorProps.add_banana_cluster(self, Vector3(48.6, 0, 9.6), 1.35, 33)
	AngkorProps.add_banana_cluster(self, Vector3(48.6, 0, 13.0), 1.25, 34)

	# Reeds along canal mouths and river edges.
	for reed_pos: Vector3 in [
		Vector3(6.6, 0, 20.6), Vector3(9.4, 0, 20.6),
		Vector3(22.6, 0, 20.6), Vector3(25.4, 0, 20.6),
		Vector3(27.5, 0, 4.4), Vector3(32.5, 0, 4.4),
		Vector3(37.6, 0, 20.6), Vector3(40.4, 0, 20.6),
	]:
		AngkorProps.add_reed_clump(self, reed_pos, 9, 0.42, int(reed_pos.x * 13 + reed_pos.z))

	# Timber catwalk & bank stairs connecting Gate House to the North sluice gate (place_canal_rice_fields.png).
	AngkorProps.build_gate_catwalk(self, Vector3(8.0, 0.0, 4.5))

	# Rural Angkor living details from place_canal_rice_fields.png: water buffalo, wooden ox cart,
	# village cooking hearth with rising smoke, and lush green estate-garden canopy behind the east wall.
	AngkorProps.add_water_buffalo(self, Vector3(21.2, 0.0, 14.5), 0.65)
	AngkorProps.add_ox_cart(self, Vector3(20.6, 0.0, 10.6), -0.42)
	AngkorProps.add_cooking_fire(self, Vector3(10.6, 0.0, 16.4))
	for ty: float in [6.5, 10.2, 13.8, 17.5]:
		AngkorProps.add_lush_tree(self, Vector3(50.2, 0.0, ty), 1.15, int(ty * 17))
	for tx: float in [10.0, 20.0, 32.0, 42.0]:
		AngkorProps.add_lush_tree(self, Vector3(tx, 0.0, -3.5), 1.05, int(tx * 13))

	# Organic wild Cambodian grass tufts lining every canal bank, wall base, building, and rice bund.
	AngkorProps.scatter_district_grass(self, map_rows)

	# Wet ox-cart ruts on the reservoir road (shown from Day 4 onward when night carts start).
	_cart_ruts = AngkorProps.build_cart_ruts(self, Vector3(15.5, 0, 4.8))

	# Playable dry-canal secret: an illegal timber side-drain & crimson wax tally tucked inside the
	# East canal bed (tile 24, 7). Submerged and unreachable while water flows; closing the East gate
	# drains the canal so Rith can climb down and discover C4 in daylight without risking night watchmen!
	var culvert := Interactable.new()
	culvert.setup("Hidden culvert", "dry_culvert", false, "")
	culvert.position = Vector3(24.5, -CANAL_BED_DEPTH, 7.5)
	culvert.activated.connect(_on_activated)
	add_child(culvert)
	_dry_east_hint = culvert
	var pipe := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.36, 0.22, 0.56)
	pipe.mesh = pm
	pipe.position = Vector3(0.32, 0.14, 0.0)
	pipe.material_override = AngkorProps.mat_simple("secret_drain", Color(0.28, 0.18, 0.11), 0.9)
	culvert.add_child(pipe)
	var seal := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.11
	sm.bottom_radius = 0.11
	sm.height = 0.045
	seal.mesh = sm
	seal.position = Vector3(-0.08, 0.04, 0.08)
	seal.material_override = AngkorProps.mat_simple("virendra_crimson", AngkorProps.COL_CRIMSON, 0.45)
	culvert.add_child(seal)


func _add_district_lantern(at: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = Color(1.0, 0.72, 0.36)
	lamp.light_energy = 1.6
	lamp.omni_range = 6.5
	lamp.visible = false
	add_child(lamp)
	_phase_lanterns.append(lamp)


func _spawn_people() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PEOPLE_PATH))
	for spec in data["people"]:
		var thing := Interactable.new()
		var act: String = spec.get("action", "")
		thing.setup(spec["name"], spec.get("dialogue", ""), spec["kind"] == "person", act)
		thing.point = spec.get("point", "")
		thing.show_if = spec.get("show_if", "")
		thing.badge = spec.get("badge", {})
		thing.position = tile_center(Vector2i(spec["tile"][0], spec["tile"][1]))
		if spec.has("to"):
			thing.destination = Vector2i(spec["to"][0], spec["to"][1])
			_add_canoe(thing.position)
		thing.activated.connect(_on_activated)
		add_child(thing)
		if thing.action == "measure":
			posts[thing.point] = thing
	GameState.flag_changed.connect(_on_flag_changed)
	_update_conditional_people()


## People and objects with a "show_if" condition appear and disappear with the story state.
func _update_conditional_people() -> void:
	for child in get_children():
		if child is Interactable and child.show_if != "":
			child.set_enabled(GameState.check(child.show_if))


func _on_flag_changed(_flag_name: String, _value: Variant) -> void:
	_update_conditional_people()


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


func _update_world_story_details() -> void:
	if _cart_ruts:
		_cart_ruts.visible = GameState.day >= Water.MOAT_THEFT_FROM_DAY
	var evening_or_night := GameState.phase >= 3
	for lamp in _phase_lanterns:
		lamp.visible = evening_or_night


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
	# Play-test record of what the player did and when; saved with the game, so it spans sessions.
	GameState.systems.get_or_add("playtest", {"actions": []})["actions"].append(
		{"day": GameState.day, "phase": GameState.phase_name(), "used": thing.display_name})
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
			var gate_idx := Water.POINTS.find(thing.point)
			var recorded: int = Water.FLOW[Water.gates()[gate_idx]]
			var msg := tr("I measure at the %s post: %d units of water arrived today.") % [tr(thing.point), amount]
			if amount < recorded:
				msg += " " + tr("The record says %d — %d unit is missing.") % [recorded, recorded - amount]
			await _think(msg)
		"water_log":
			await water_panel.show_log()
		"board":
			Board.mark_opened()
			await board_panel.show_board()
		"boat":
			# A boat needs water: when the moat runs dry the landing is too shallow to row from.
			if Water.level(thing.point) <= Water.DRY_LEVEL:
				await _think(tr("The water at the landing is too low. The boat would sit in the mud."))
			else:
				Sfx.play("water")
				await hud.fade_out()
				player.position = tile_center(thing.destination)
				player.snap_camera()
				await hud.fade_in()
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
		if SaveSystem.autosave_enabled:  # a real game, not a test or a tool
			hud.add_end_note(tr("Play-test log saved to: %s") % ProjectSettings.globalize_path(_write_playtest_log()))
	else:
		if Board.nudge_due():
			Board.mark_nudged()
			await _think(tr("Some of what I have found might fit together. The board is where I work that out."))
		player.frozen = false
	_autosave()


## Writes the finished run (outcome, flags, clues, water, what the player did) as JSON to
## user://playtest/, one file per run, for the M8 play-test. Returns the file's path.
func _write_playtest_log() -> String:
	DirAccess.make_dir_recursive_absolute(PLAYTEST_DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := PLAYTEST_DIR.path_join("act%d_%s.json" % [GameState.act, stamp])
	var log := {
		"finished": Time.get_datetime_string_from_system(),
		"clues_found": Board.clue_count().x,
		"water_log": Water.log_entries(),
		"state": GameState.to_dict(),
	}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(log, "  "))
	return path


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
	_update_goal_markers()


func _on_goal_done(goal: Dictionary) -> void:
	hud.toast(tr("Done: %s") % tr(goal["text"]))
	_update_goal_markers()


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


## A wooden sluice board across the canal mouth, just south of the gate; it rises from the water as
## the gate closes. Scaling the returned pivot's y sets how much of the gate it covers.
func _add_gate_board(rect: Rect2) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(rect.position.x + rect.size.x / 2, -WATER_DEPTH, rect.end.y + 0.08)
	add_child(pivot)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(rect.size.x - 0.16, 1.05, 0.16)
	var board := MeshInstance3D.new()
	board.mesh = mesh
	board.material_override = AngkorProps.make_textured_material("gate_board_wood", BOARD_COLOR, 0.88, 0.08, 2.0)
	board.position.y = 0.525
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


## Each canal follows its gate. Closed: dry, the bed can be walked anywhere. Half open: low
## water, only the fords can be waded. Open: full, nothing can be crossed but the bridges.
func _update_canals() -> void:
	var gates := Water.gates()
	for g in gates.size():
		var dry: bool = gates[g] == 0
		canal_dry[g] = dry
		canal_low[g] = gates[g] == 1
		for surface: MeshInstance3D in canal_surfaces[g]:
			surface.material_override = _bed_material if dry else canal_water[g]
			surface.position.y = -CANAL_BED_DEPTH if dry else -WATER_DEPTH
		# ponytail: gates only change at the gate wheel, never with Rith in a canal; push him
		# out first if gates ever change elsewhere.
		for wall: StaticBody3D in canal_walls[g]:
			wall.collision_layer = 0 if dry else 1
		for wall: StaticBody3D in ford_walls[g]:
			wall.collision_layer = 0 if dry or canal_low[g] else 1
	if _dry_east_hint:
		_dry_east_hint.visible = canal_dry[1]
		if _dry_east_hint.has_method("set_enabled"):
			_dry_east_hint.set_enabled(canal_dry[1])


## The ground at a world position: (height, speed factor). A dry canal bed is lower; a ford at
## low water is lower and slow. Everywhere else: (0, 1).
func ground_at(point: Vector3) -> Vector2:
	var tile := Vector2i(floori(point.x), floori(point.z))
	if tile.y < 0 or tile.y >= map_rows.size() or tile.x < 0 or tile.x >= map_rows[tile.y].length():
		return Vector2(0, 1)
	var ch := map_rows[tile.y][tile.x]
	for column: int in GATE_COLUMNS:
		if tile.x != column and tile.x != column + 1:
			continue
		var g: int = GATE_COLUMNS[column]
		if (ch == "~" or ch == "o") and canal_dry[g]:
			return Vector2(-CANAL_BED_DEPTH, 1)
		if ch == "o" and canal_low[g]:
			return Vector2(-FORD_DEPTH, WADE_SPEED)
	return Vector2(0, 1)


func _on_water_changed() -> void:
	_update_canals()
	_show_water_flow()
	for point in posts:
		posts[point].name_label.text = "%s · %s %d/%d" % [
			posts[point].display_name, tr("water"), Water.level(point), Water.MAX_LEVEL]
	var dry := Water.level("field") <= Water.DRY_LEVEL
	field_material.albedo_color = FIELD_DRY if dry else FLOOR["f"]
	if _rice_material:
		_rice_material.albedo_color = AngkorProps.COL_RICE_DRY if dry else AngkorProps.COL_RICE_GREEN


func _on_time_changed(_day: int, _phase: int) -> void:
	_update_light()
	_update_watchmen()
	_update_world_story_details()


## The sun (or moon), sky, fog, and water reflection shift colour smoothly with the time of day.
func _update_light(instant := false) -> void:
	var phase := GameState.phase
	light_target = PHASE_LIGHT[phase]
	var sun := PHASE_SUN[phase]
	var turn := Vector3(deg_to_rad(-sun.x), deg_to_rad(sun.y), 0)
	var ambient := PHASE_AMBIENT[phase]
	var fog_col := PHASE_FOG[phase]
	var sky_top := PHASE_SKY_TOP[phase]

	for wmat in canal_water:
		wmat.set_shader_parameter("sky_tint", fog_col)
	river_water.set_shader_parameter("sky_tint", fog_col)
	still_water.set_shader_parameter("sky_tint", fog_col)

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

	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	light = DirectionalLight3D.new()
	light.shadow_enabled = true
	light.shadow_blur = 1.6
	light.directional_shadow_max_distance = 75.0
	add_child(light)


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


## A tapered Khmer wooden dugout canoe moored on the river just south of a landing.
func _add_canoe(landing: Vector3) -> void:
	AngkorProps.build_canoe(self, landing + Vector3(0.5, -WATER_DEPTH + 0.04, 1.1))


## Flat weathered sandstone stepping stones across a ford, so the player sees where wading works.
func _add_ford_stones(rect: Rect2) -> void:
	var material := AngkorProps.make_textured_material("ford_stones", FORD_STONES, 0.90, 0.08, 2.5)
	for i in 3:
		var stone := CylinderMesh.new()
		stone.top_radius = 0.23
		stone.bottom_radius = 0.28
		stone.height = 0.14
		stone.radial_segments = 7
		var x := rect.position.x + 0.35 + i * (rect.size.x - 0.7) / 2.0
		_add_mesh(stone, material, Vector3(x, -WATER_DEPTH + 0.01, rect.get_center().y))


func _add_label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0075
	label.font_size = 24
	label.outline_size = 7
	label.modulate = Color(0.98, 0.93, 0.80, 0.86)
	add_child(label)
