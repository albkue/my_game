extends "res://scenes/world/district_base.gd"
## Canal district (Act 1: Rith) in painterly stylized-realistic 3D built from data/maps/*.txt.
## One character = one tile = 1 m. Map column x is world x, map row y is world z, ground at y = 0.

const MAP_PATH := "res://data/maps/canal_district.txt"
const PEOPLE_PATH := "res://data/maps/canal_district_people.json"
const WATCHMEN_PATH := "res://data/maps/canal_district_watchmen.json"
const HOME_TILE := Vector2i(6, 16)  # where Rith wakes up: by his mat
const AssetLoader := preload("res://scenes/systems/asset_loader.gd")
const WaterPanel := preload("res://scenes/ui/water_panel.gd")
const FIELD_DRY := Color(0.68, 0.57, 0.40)  # cracked dry pale clay
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
# Map column where each gate's canal starts -> gate index (North, East, Moat).
const GATE_COLUMNS := {7: 0, 23: 1, 38: 2}
const CANAL_SPEED: Array[float] = [0.0, 0.7, 1.5]  # current for closed, half, open (tiles/s)
# Rich Cambodian canal/river olive-teal water (stands out clearly against warm dry earth).
const WATER_FULL := Color(0.07, 0.29, 0.31)
const WATER_LOW := Color(0.15, 0.22, 0.18)
const BOARD_COLOR := Color(0.34, 0.22, 0.12)
const BOARD_HEIGHT: Array[float] = [1.0, 0.5, 0.12]  # share of the gate the board covers
# Heights of solid colliders (m): walls, buildings, gates. Water sits a little below the ground.
const HEIGHT := {"#": 1.6, "S": 2.4, "H": 2.4, "M": 2.2, "V": 2.8, "G": 0.9}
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

var water_panel: CanvasLayer
var goal_markers: Array[MeshInstance3D] = []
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
	people_path = PEOPLE_PATH
	watchmen_path = WATCHMEN_PATH
	sight_blockers = "#SHMV"  # walls and buildings; water does not block sight
	make_runner()
	load_site_data(JSON.parse_string(FileAccess.get_file_as_string(people_path)))  # zones (Act 4 uses them)
	var labels := load_map(MAP_PATH)
	var rows := map_rows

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
	build_common(player_start)


## The canal district's own parts of the common build: the water, its panel and the goal markers.
func _on_hud_ready() -> void:
	Water.changed.connect(_on_water_changed)
	_on_water_changed()


func _add_panels() -> void:
	water_panel = WaterPanel.new()
	water_panel.name = "WaterPanel"
	add_child(water_panel)


func _on_ui_ready() -> void:
	_update_goal_markers()


func _water_materials() -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = [river_water, still_water]
	materials.append_array(canal_water)
	return materials


func _on_person_spawned(thing: Node, spec: Dictionary) -> void:
	if spec.has("to"):
		_add_canoe(thing.position)
	if thing.action == "measure":
		posts[thing.point] = thing


func _on_spotted() -> void:
	if player.frozen:
		return
	player.frozen = true
	Sfx.play("caught")
	await dialogue_box.play("caught_at_night")
	player.position = tile_center(HOME_TILE)
	player.snap_camera()
	GameState.sleep()  # the night is lost
	await runner.run_story()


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
	culvert.activated.connect(runner.activate)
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


func _update_world_story_details() -> void:
	if _cart_ruts:
		_cart_ruts.visible = GameState.day >= Water.MOAT_THEFT_FROM_DAY
	var evening_or_night := GameState.phase >= 3
	for lamp in _phase_lanterns:
		lamp.visible = evening_or_night


## The actions of this district's own system, the water puzzle. The act runner calls this for them.
func run_action(thing: Node) -> Dictionary:
	var result := {"time": 0, "sleep": false}
	match thing.action:
		"gates":
			if not Water.can_set_gates():
				await runner.think(tr("The gates are set at dawn. Tomorrow morning, then."))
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
			await runner.think(msg)
		"water_log":
			await water_panel.show_log()
		"wheel":
			await _night_wheel()
		"channel":
			await _night_channel()
		"boat":
			# A boat needs water: when the moat runs dry the landing is too shallow to row from.
			if Water.level(thing.point) <= Water.DRY_LEVEL:
				await runner.think(tr("The water at the landing is too low. The boat would sit in the mud."))
			else:
				Sfx.play("water")
				await hud.fade_out()
				player.position = tile_center(thing.destination)
				player.snap_camera()
				await hud.fade_in()
	return result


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


# ---------------------------------------------------------------- Act 4, segment 2: the water gate by night

const WHEEL_SECONDS := 3.0  # how long the use key is held to turn the wheel
var wheel_progress := 0.0  # 0 to 1 while the wheel turns (the bar on the screen)


## The main gate's wheel. A choice at the wheel (dialogue data) says how Rith meets the water: with the crew, or
## alone. Closing it by hand (staying with the crew, or trying alone) takes the use key held for three seconds; the
## route is only recorded when the wheel has turned. The outcome is Act4Rules' (scenes decide nothing).
func _night_wheel() -> void:
	var choices: Dictionary = GameState.systems.get("act4", {}).get("choices", {})
	if choices.has("s2_route") or choices.get("s2_order", "") in ["obey", "pretend"]:
		return
	var crew: bool = int(GameState.get_flag("trust_crew")) >= 2
	await dialogue_box.play("a4_s2_wheel_crew" if crew else "a4_s2_wheel_alone")
	var pick: String = choices.get("s2_pick", "")
	if pick == "crew_stay" or pick == "alone_try":
		await _hold_wheel()
		GameState.apply("choice.s2_route = %s" % pick)
		await dialogue_box.play("a4_s2_done_%s" % pick)


## Rith pulls the lower pin of the gate from the old channel: the quiet way (Ta Som's, or Sambath's).
func _night_channel() -> void:
	var choices: Dictionary = GameState.systems.get("act4", {}).get("choices", {})
	if choices.has("s2_route") or choices.get("s2_order", "") in ["obey", "pretend"]:
		return
	await dialogue_box.play("a4_s2_channels_ta_som" if int(GameState.get_flag("ta_som_bond")) >= 2 else "a4_s2_channels_sambath")


## Holds the wheel: the bar fills while the use key is held and falls back when it is not.
func _hold_wheel() -> void:
	wheel_progress = 0.0
	player.frozen = false  # the player stays at the wheel: moving away loses the turn
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(300, 18)
	var layer := CanvasLayer.new()
	layer.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.position.y -= 120.0
	add_child(layer)
	hud.toast(tr("Hold %s to turn the wheel.") % tr("the use key"))
	var at := player.position
	while wheel_progress < 1.0:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		var held := Input.is_action_pressed("interact") and player.position.distance_to(at) < 2.5
		wheel_progress = clampf(wheel_progress + (delta if held else -delta) / WHEEL_SECONDS, 0.0, 1.0)
		bar.value = wheel_progress
	layer.queue_free()
	player.frozen = true
