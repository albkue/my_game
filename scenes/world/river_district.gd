extends "res://scenes/world/district_base.gd"
## River district (Act 0, the prologue: Chenda), a grey box built from data/maps/river_district.txt.
## It builds the world and runs the hazards and lights its data names; the Tutorial autoload runs
## the beats (data/tutorial/act0.json) and the ActRunner runs what they ask for.
## Map: . ground, = planks, ~ river, # wall, H neighbours' houses, N net shed, K guard post,
## E embankment, s steps, r reeds (wading, slow), c a low gap under the houses (crawling, slow).

const MAP_PATH := "res://data/maps/river_district.txt"
const WATER_SHADER := preload("res://scenes/world/water.gdshader")
const GROUND := Color(0.68, 0.58, 0.41)
const WATER := Color(0.10, 0.27, 0.27)
const HEIGHT := {"#": 1.6, "H": 2.4, "N": 1.6, "K": 2.4, "E": 1.4}
const WADE_SPEED := 0.45  # reeds
const CRAWL_SPEED := 0.5  # the low gap under the houses
const CAUGHT_PAUSE := 3.0  # seconds a guard waits at each corner after two catches (assist)
const PULSES := 2  # how often a pulse flashes

var zones := {}  # zone id -> {"pos": Vector3, "radius": float}
var hazards: Array = []
var river_water: ShaderMaterial
var _lights := {}  # zone id -> OmniLight3D
var _props := {}  # zone id -> Node3D
var _dog: MeshInstance3D
var _dog_hazard := {}
var _dog_time := -1.0
var _dog_hit := false


func _ready() -> void:
	if GameState.act != 0:
		GameState.start_act(0)  # the river district is Chenda's prologue
	people_path = "res://data/maps/river_district_people.json"
	watchmen_path = "res://data/maps/river_district_watchmen.json"
	sight_blockers = "#HNKEc"
	make_runner()
	load_map(MAP_PATH)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(people_path))
	for id: String in data["zones"]:
		var zone: Dictionary = data["zones"][id]
		zones[id] = {"pos": Vector3(zone["pos"][0], 0, zone["pos"][1]), "radius": float(zone["radius"])}
	hazards = data["hazards"]

	river_water = ShaderMaterial.new()
	river_water.shader = WATER_SHADER
	river_water.set_shader_parameter("water_color", WATER)
	river_water.set_shader_parameter("flow", Vector2(0.3, 0))
	var ground_material := AngkorProps.make_textured_material("ground_earth", GROUND, 0.94, 0.04, 2.2, Vector3(0.45, 0.45, 0.45))
	var stone := AngkorProps.make_textured_material("sandstone", AngkorProps.COL_SANDSTONE, 0.90, 0.05, 2.5)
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
				_add_ground(rect, ground_material)
			match ch:
				"~":
					_add_water(rect, river_water)
				"#":
					AngkorProps.build_wall_strip(self, rect, HEIGHT[ch])
					_add_collider(rect, HEIGHT[ch])
				"=":
					AngkorProps.build_bridge(self, rect)
				"s":
					_add_floor(rect, stone)
				"H":
					_add_collider(rect, HEIGHT[ch])
					for chunk in ceili(run / 5.0):  # a long terrace is several houses
						var house := Rect2(x + chunk * 5, y, mini(5, run - chunk * 5), 1)
						_add_house_slice(house)
				"N":
					_add_collider(rect, HEIGHT[ch])
					_add_mesh(_box(Vector3(run, 1.4, 1)), _material(Color(0.45, 0.35, 0.22)), _center(rect) + Vector3(0, 0.7, 0))
				"K":
					_add_collider(rect, HEIGHT[ch])
				"E":
					_add_collider(rect, HEIGHT[ch])
					_add_mesh(_box(Vector3(run, 1.4, 1)), stone, _center(rect) + Vector3(0, 0.7, 0))
				"r":
					for i in range(0, run, 2):
						AngkorProps.add_reed_clump(self, Vector3(x + i + 0.5, 0, y + 0.5), 9, 0.5, x * 7 + y * 3 + i)
				"P":
					player_start = _center(rect)
			x += run
	_add_buildings()
	_add_zone_props()
	_decorate()
	build_common(player_start)
	Tutorial.attach(player, zones)


## Each run of H on one row is a slice of a house; the stilt house is built once per footprint.
var _houses := {}  # footprint key -> Rect2


func _add_house_slice(rect: Rect2) -> void:
	var top := int(rect.position.y)  # the first row of this block of H
	while top > 0 and map_rows[top - 1][int(rect.position.x)] == "H":
		top -= 1
	var key := "%d:%d" % [int(rect.position.x), top]
	_houses[key] = _houses[key].merge(rect) if _houses.has(key) else rect


func _add_buildings() -> void:
	for rect: Rect2 in _houses.values():
		AngkorProps.build_stilt_house(self, rect)
	# The guard post and its boat rope.
	for y in map_rows.size():
		var first := map_rows[y].find("K")
		if first >= 0 and (y == 0 or map_rows[y - 1][first] != "K"):
			var last := map_rows[y].rfind("K")
			var rows_down := 0
			while y + rows_down + 1 < map_rows.size() and map_rows[y + rows_down + 1][first] == "K":
				rows_down += 1
			AngkorProps.build_gate_house(self, Rect2(first, y, last - first + 1, rows_down + 1))


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## Lamps and props at named zones: a light the tutorial can pulse, the heron, the gate lamp.
func _add_zone_props() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(people_path))
	for id: String in data["zones"]:
		var spec: Dictionary = data["zones"][id]
		var at: Vector3 = zones[id]["pos"]
		if spec.get("light", false):
			var lamp := OmniLight3D.new()
			lamp.position = at + Vector3(0, 1.8, 0)
			lamp.light_color = Color(1.0, 0.78, 0.45)
			lamp.light_energy = 0.0
			lamp.omni_range = 5.0
			add_child(lamp)
			_lights[id] = lamp
		match spec.get("prop", ""):
			"heron":
				var bird := MeshInstance3D.new()
				var body := CapsuleMesh.new()
				body.radius = 0.12
				body.height = 0.9
				bird.mesh = body
				bird.material_override = _material(Color(0.85, 0.86, 0.88))
				bird.position = at + Vector3(0, 0.5, 0)
				add_child(bird)
				_props[id] = bird
			"lamp":
				var pole := MeshInstance3D.new()
				pole.mesh = _box(Vector3(0.12, 3.0, 0.12))
				pole.material_override = _material(Color(0.36, 0.25, 0.15))
				pole.position = at + Vector3(0, 1.5, 0)
				add_child(pole)
				_props[id] = pole


func _decorate() -> void:
	for p: Array in [[1.5, 15.0], [20.0, 17.5], [28.0, 19.0], [60.0, 5.0], [60.0, 9.0], [46.0, 5.0]]:
		AngkorProps.add_sugar_palm(self, Vector3(p[0], 0, p[1]), 5.8, Vector2(0.12, 0.08), int(p[0] * 3 + p[1]))
	AngkorProps.add_cooking_fire(self, Vector3(13.0, 0.0, 9.5))  # the first colour in the scene is orange


# ---------------------------------------------------------------- start, ground, light

## A loaded game starts at the start of its beat (the beat's "restart" zone), never mid-patrol.
func _start_position(map_start: Vector3) -> Vector3:
	var zone := Tutorial.restart_zone()
	if zone != "" and zones.has(zone):
		return zones[zone]["pos"]
	return map_start


func ground_at(point: Vector3) -> Vector2:
	var tile := Vector2i(floori(point.x), floori(point.z))
	if tile.y < 0 or tile.y >= map_rows.size() or tile.x < 0 or tile.x >= map_rows[tile.y].length():
		return Vector2(0, 1)
	match map_rows[tile.y][tile.x]:
		"r":
			return Vector2(-0.12, WADE_SPEED)
		"c":
			return Vector2(0, CRAWL_SPEED)
	return Vector2(0, 1)


func _water_materials() -> Array[ShaderMaterial]:
	return [river_water]


func zone_of(id: String) -> Vector3:
	return zones[id]["pos"]


# ---------------------------------------------------------------- the dog, pulses, guard

func _process(delta: float) -> void:
	if player == null:
		return
	_run_hazards(delta)
	for id: String in _lights:
		_lights[id].light_energy = move_toward(_lights[id].light_energy, 0.0, delta * 2.0)


## A hazard crosses the path when the player enters its zone while its "when" holds. Whether it hit
## and what follows are data (hazards in the people file).
func _run_hazards(delta: float) -> void:
	for hazard: Dictionary in hazards:
		var once: Array = GameState.systems.get_or_add("act0", {"beat": "", "t": 0.0, "log": [], "once": []})["once"]
		if _dog_time < 0.0:
			if once.has(hazard["id"]) or not GameState.check(hazard["when"]) or player.frozen:
				continue
			var zone: Dictionary = zones[hazard["trigger"]]
			if Vector2(player.position.x - zone["pos"].x, player.position.z - zone["pos"].z).length() > float(zone["radius"]):
				continue
			once.append(hazard["id"])
			_start_dog(hazard)
		_step_dog(delta)
		return


func _start_dog(hazard: Dictionary) -> void:
	_dog_hazard = hazard
	_dog_time = 0.0
	_dog_hit = false
	if _dog == null:
		_dog = MeshInstance3D.new()
		_dog.mesh = _box(Vector3(0.9, 0.5, 0.35))
		_dog.material_override = _material(Color(0.55, 0.40, 0.25))
		add_child(_dog)


func _step_dog(delta: float) -> void:
	if _dog_time < 0.0:
		return
	_dog_time += delta
	var from := Vector3(_dog_hazard["from"][0], 0.25, _dog_hazard["from"][1])
	var to := Vector3(_dog_hazard["to"][0], 0.25, _dog_hazard["to"][1])
	var t := clampf(_dog_time / float(_dog_hazard["seconds"]), 0.0, 1.0)
	_dog.position = from.lerp(to, t)
	_dog.rotation.y = atan2(to.x - from.x, to.z - from.z)
	if not _dog_hit and Vector2(player.position.x - _dog.position.x, player.position.z - _dog.position.z).length() < float(_dog_hazard["radius"]):
		_dog_hit = true
		Tutorial.run_effects([_dog_hazard["hit"]])
	if t >= 1.0:
		if not _dog_hit:
			Tutorial.run_effects([_dog_hazard["miss"]])
		_dog.queue_free()
		_dog = null
		_dog_time = -1.0


## Flash a person, an object or a lit place so the player's eye finds it (nudge L2).
func pulse(id: String) -> void:
	for child in get_children():
		if child is Interactable and child.id == id and child.visible:
			var flash := create_tween().set_loops(PULSES)
			flash.tween_callback(child.set_highlight.bind(true))
			flash.tween_interval(0.5)
			flash.tween_callback(child.set_highlight.bind(false))
			flash.tween_interval(0.3)
	if _lights.has(id):
		_lights[id].light_energy = 3.0
	if id == "heron" and _props.has(id):  # the heron lifts off
		var bird: Node3D = _props[id]
		var rise := create_tween()
		rise.tween_property(bird, "position:y", 6.0, 1.6)
		rise.tween_callback(bird.hide)


## Being seen by the guard costs seconds, never a flag (vault: Act 0 Beats, Beat 9).
func _on_spotted() -> void:
	if player.frozen:
		return
	player.frozen = true
	Sfx.play("caught")
	var s: Dictionary = GameState.systems.get_or_add("act0", {"beat": "", "t": 0.0, "log": [], "once": []})
	s["spotted"] = int(s.get("spotted", 0)) + 1
	if int(s["spotted"]) >= 2:
		for watchman in watchmen:
			watchman.pause_seconds = CAUGHT_PAUSE
	await dialogue_box.play("a0_caught")
	player.position = zones["home"]["pos"]
	player.snap_camera()
	await runner.run_story()
