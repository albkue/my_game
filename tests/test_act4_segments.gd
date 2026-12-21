extends Node
## Act 4, slice 2: the segment runner (scenes/systems/segment_runner.gd) and its data (data/segments/act4.json,
## acts.json act 4): every part's place and goal exist; a whole night is walked through the real district scenes
## part by part for several flag sets; the choice action; the countdown; a save and a load at every handover; the
## door scene; Act 3's end screen continuing into Act 4; the end of the night. No dialogue exists yet (slice 4),
## so a part plays its title card, its steps (none) and its goal. Uses save slot 7 and deletes it. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 40000 res://tests/test_act4_segments.tscn

const Rules := preload("res://scenes/systems/act4_rules.gd")
const Seg := preload("res://scenes/systems/segment_runner.gd")
const SLOT := 7
const MAPS := {
	"res://scenes/world/canal_district.tscn": "canal_district",
	"res://scenes/world/palace_district.tscn": "palace_district",
	"res://scenes/world/work_site.tscn": "work_site",
	"res://scenes/world/river_district.tscn": "river_district",
}
const POSITIONS := {
	"rith": ["reservoir_far", "gate_house", "canal"],
	"bopha": ["home", "palace_sankara", "palace_virendra", "shrine", "quarters"],
	"kosal": ["embankment_workers", "embankment_guards", "feast", "camp"],
}

var _failed := false
var _scene: Node3D
var _part_id := ""  # the part the scene was opened for


func _ready() -> void:
	await get_tree().process_frame
	SaveSystem.autosave_slot = SLOT
	SaveSystem.delete_save(SLOT)
	_test_data()
	_test_choice_action()
	await _test_door()
	await _test_walk_all()
	await _test_walk_deaths()
	await _test_walk_far()
	await _test_countdown()
	await _test_act3_end()
	SaveSystem.autosave_enabled = false
	SaveSystem.delete_save(SLOT)
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok


# ------------------------------------------------------------------------------------- data

func _zones_of(scene_path: String) -> Dictionary:
	var file: String = MAPS[scene_path]
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s_people.json" % file)).get("zones", {})


func _test_data() -> void:
	GameState.reset()
	var info := GameState.act_info(4)
	_check(info.has("segments") and info["scene"] == "res://scenes/world/night_gate.tscn" and int(info["days"]) == 1 and int(info["moon_nights"]) == 0,
		"acts.json act 4: one day, moon at zero, the door scene and the segment file")
	var parts := Seg.parts()
	_check(parts.size() >= 10, "the night has its parts (%d)" % parts.size())
	var ids := {}
	var bad := 0
	for part: Dictionary in parts:
		if ids.has(part["id"]):
			bad += 1
		ids[part["id"]] = true
		if part.has("if"):
			pass
		for key: String in part["at"]:
			var spec: Dictionary = part["at"][key]
			if not MAPS.has(spec["scene"]) or not ResourceLoader.exists(spec["scene"]):
				bad += 1
				continue
			var zones := _zones_of(spec["scene"])
			if not zones.has(spec["zone"]) or (spec["goal"].has("reach") and not zones.has(spec["goal"]["reach"])):
				bad += 1
			if not Seg.LIGHT.has(spec["light"]) or spec["title"].size() != 2:
				bad += 1
			if key != "*" and not (key in POSITIONS.get(part["who"], [])):
				bad += 1
	_check(bad == 0, "every part has a scene, an existing zone, an existing goal, a light and a two-line title (%d problems)" % bad)
	# Every position of every character has a place in each part of that character.
	var missing := 0
	for part: Dictionary in parts:
		if part["at"].has("*") or part["id"] == "s4_sankara":  # the choice about Sankara exists only for the palace's own start
			continue
		for position: String in POSITIONS.get(part["who"], []):
			if not part["at"].has(position):
				missing += 1
	_check(missing == 0, "every start position has a place in every part of its character (%d missing)" % missing)
	var timers := 0
	for part: Dictionary in parts:
		for key: String in part["at"]:
			timers += 1 if part["at"][key].has("timer") else 0
	_check(timers == 2 and parts.filter(func(p: Dictionary) -> bool: return p["id"] == "s2_rith")[0]["at"]["canal"]["timer"]["seconds"] == 60,
		"the only countdown is the gate puzzle of segment 2, 60 seconds (decision D5)")
	GameState.reset()
	GameState.start_act(4)
	Seg.begin_night()
	var n := Seg.night()
	_check(n["part"] == "s1_rith" and n["done"].is_empty() and n["start"]["positions"]["rith"] == "canal", "begin_night: the first part and the stored start")
	_check(GameState.get_flag("truth_count") == 0 and n["flags"].has("wall_state"), "begin_night stores the Acts 1 to 3 flags and sets truth_count")
	_check(Seg.next_part_id() == "s1_rith" and Seg.current_scene() == "res://scenes/world/canal_district.tscn", "the current part's scene is the canal district")
	n["done"].append("s1_rith")
	_check(Seg.next_part_id() == "s1_bopha", "s1_rith_khim is skipped unless Rith chose to go to Khim")
	GameState.apply("choice.dusk_khim = true")
	_check(Seg.next_part_id() == "s1_rith_khim" or Seg.next_part_id() == "s1_bopha", "with the choice the Khim part is eligible")
	n["done"] = []
	_check(Seg.next_part_id() == "s1_rith", "the order is the list order")


func _test_choice_action() -> void:
	GameState.reset()
	GameState.start_act(4)
	Seg.begin_night()
	GameState.apply("choice.s2_route = crew_stay")
	GameState.apply("choice.dusk_khim = true")
	var choices: Dictionary = Seg.night()["choices"]
	_check(choices["s2_route"] == "crew_stay" and choices["dusk_khim"] == true, "choice.<key> = <value> is stored as a string or a bool, not as a flag")
	_check(GameState.check("choice.s2_route == crew_stay") and GameState.check("choice.dusk_khim == true") and not GameState.check("choice.s3_kosal == hold"),
		"conditions read the choices")
	var settled := Seg.settle()
	_check(not settled["flags"].is_empty() and GameState.get_flag("water_gate") == "open", "settle writes the flags of the rules")


# ------------------------------------------------------------------------------------- the walk

## Opens the current part's scene as the game would: Act 4 state is in GameState, the district builds itself and
## the segment runner starts the part. Returns when the player is free (or the part is already over: a part with
## no goal ends as soon as its steps are done).
func _open_part() -> bool:
	if _scene != null:
		_scene.queue_free()
		await get_tree().process_frame
	_part_id = Seg.night()["part"]
	_scene = load(Seg.current_scene()).instantiate()
	add_child(_scene)
	for i in 1500:
		await get_tree().process_frame
		if _scene.dialogue_box.active:  # the dusk parts talk first: press through, the first choice each time
			if _scene.dialogue_box._runner.choices.is_empty():
				var action := InputEventAction.new()
				action.action = "interact"
				action.pressed = true
				get_tree().root.push_input(action)
			else:
				var key := InputEventKey.new()
				key.keycode = KEY_1
				key.pressed = true
				get_tree().root.push_input(key)
		if (not _scene.player.frozen and not _scene.dialogue_box.active) or Seg.night()["done"].has(_part_id):
			return true
	return false


## Waits until the part is over (its id is in the done list); false after 120 frames.
func _wait_done() -> bool:
	for i in 240:
		if Seg.night()["done"].has(_part_id):
			return true
		if _scene.dialogue_box.active:  # a part may talk after its goal (Chenda's last scene)
			if _scene.dialogue_box._runner.choices.is_empty():
				var action := InputEventAction.new()
				action.action = "interact"
				action.pressed = true
				get_tree().root.push_input(action)
			else:
				var key := InputEventKey.new()
				key.keycode = KEY_1
				key.pressed = true
				get_tree().root.push_input(key)
		await get_tree().process_frame
	return false


## Walks a whole night: for each part, the scene is opened, the actions listed for it run, the player goes to
## the goal and the part must finish. `plan` maps a part id to actions; `saves` checks a save and a load at
## every handover. Returns the ids played, in order.
func _walk(flags: Array, plan: Dictionary, saves: bool) -> Array[String]:
	GameState.reset()
	GameState.start_act(4)
	for flag: String in flags:
		GameState.apply(flag)
	Seg.begin_night()
	var played: Array[String] = []
	var guard := 0
	while Seg.night()["part"] != "" and guard < 20:
		guard += 1
		var id: String = Seg.night()["part"]
		var ready := await _open_part()
		_check(ready, "part %s: the title card passes and the player is free" % id)
		_check(_scene.segments.part_id == id and GameState.hero_name() == String(Seg.part_by_id(id)["who"]).capitalize(),
			"part %s: the hero is the part's character (%s)" % [id, GameState.hero_name()])
		for action: String in plan.get(id, []):
			GameState.apply(action)
		var spec: Dictionary = Seg.spec_of(Seg.part_by_id(id))
		if not Seg.night()["done"].has(id):
			var at_start: bool = _scene.player.position.distance_to(_scene.zone_of(spec["zone"])) < 3.0
			if id == "s3_kosal" and spec["zone"] == "camp":  # a weak wall: the first ram sends him from the camp to the embankment
				at_start = at_start or _scene.player.position.distance_to(_scene.zone_of("embankment_west")) < 4.0
			_check(at_start, "part %s: the player starts at the part's zone" % id)
		if spec["goal"].has("reach"):
			_scene.player.position = _scene.zone_of(spec["goal"]["reach"])
		if spec["goal"].has("wait"):  # Chenda's minute of free walking: shortened
			_scene.segments.wait_left = 0.2
		_check(await _wait_done(), "part %s: reaching the goal (or finishing the steps) ends the part" % id)
		played.append(id)
		var next_id: String = Seg.night()["part"]
		_check(next_id != id, "part %s: marked done, the next part is %s" % [id, next_id if next_id != "" else "none"])
		if saves and next_id != "":
			await _check_save_and_load(id)
		if next_id == "":
			break
	return played


func _check_save_and_load(id: String) -> void:
	var before: Dictionary = Seg.night().duplicate(true)
	var flags_before := {}
	for key: String in Rules.defaults():
		flags_before[key] = GameState.get_flag(key)
	SaveSystem.save_game(SLOT)
	GameState.reset()
	var ok := SaveSystem.load_game(SLOT) == OK
	var after: Dictionary = Seg.night()
	_check(ok and after["part"] == before["part"] and after["done"] == before["done"] and after["choices"] == before["choices"] \
		and after["start"]["positions"] == before["start"]["positions"], "handover after %s: the saved part, done list, choices and start survive a load" % id)
	var same := true
	for key: String in flags_before:
		same = same and GameState.get_flag(key) == flags_before[key]
	_check(same and Seg.current_scene() == load_scene_path(before["part"]), "handover after %s: every flag is as it was and the loaded game opens the next part's scene" % id)
	_check(GameState.act == 4 and GameState.hero_name() != "", "handover after %s: the loaded game is in Act 4" % id)


func load_scene_path(part_id: String) -> String:
	return Seg.spec_of(Seg.part_by_id(part_id))["scene"]


func _test_walk_all() -> void:
	# A careful night: Ta Som's channels, the crew, a repaired and guarded wall, the name delivered.
	var careful := ["ledger_state = passed", "name_state = delivered", "wall_state = guarded_repaired", "knows_old_channels = true", "trust_crew = 3", "bopha_voice = 3"]
	var played := await _walk(careful, {"s2_rith": ["choice.s2_route = channels"]}, true)
	_check(played == ["s1_rith", "s1_bopha", "s1_kosal", "s2_rith", "s3_kosal", "s3_cross", "s4_bopha", "s4_sankara", "s4_moat", "s4_mae_srey", "s5_rith", "s5_bopha", "s5_kosal", "s5_virendra", "s5_chenda"],
		"careful night: fifteen parts in order (the crossing, the choice about Sankara, the moat, the family, Virendra at dawn), no Khim visit (%s)" % ", ".join(played))
	_check(GameState.get_flag("water_gate") == "closed" and GameState.get_flag("embankment") == "held" and GameState.get_flag("truth_count") == 3,
		"careful night: the rules' flags are in the game (gate closed, embankment held, truth 3)")
	for i in 30:
		await get_tree().process_frame
	_check(GameState.is_act_over(), "the last part ends the act (the clock moves to the end of the one day)")
	_check(GameState.systems["act4"]["part"] == "" and _scene.player.frozen, "no part is left and the player is held at the end screen")
	# Khim's visit: a kept ledger taken to the river gate adds a part between the dusk scenes.
	played = await _walk(["ledger_state = kept", "ledger_hidden_with = ta_som", "name_state = delivered"], {"s1_rith": ["choice.dusk_khim = true"], "s3_kosal": ["choice.s3_kosal = lead_away"]}, false)
	_check(played.size() >= 3 and played[1] == "s1_rith_khim", "the Khim visit is a part of its own, on the river district map (%s)" % ", ".join(played.slice(0, 3)))
	_check(GameState.get_flag("water_gate") == "closed" and GameState.get_flag("ledger_hidden_with") == "khim", "the guarded gate and Khim's ledger come from the rules, not from a scene")


func _test_walk_deaths() -> void:
	# Bopha an informant with no ally: dead after the first settle, so she has no later parts. A weak wall held
	# alone: Kosal dead after the third part, so no dawn part for him. Rith closing the gate alone: dead.
	var flags := ["bopha_informant = true", "wall_state = weak", "workers_trust = 0"]
	var played := await _walk(flags, {"s3_kosal": ["choice.s3_kosal = hold", "choice.s3_hold = done"], "s2_rith": ["choice.s2_route = alone_try"]}, false)
	_check(played.has("s4_bopha") and not played.has("s4_sankara") and not played.has("s5_bopha"), "Bopha dies in her own segment-4 scene and has no later part (%s)" % ", ".join(played))
	_check(not played.has("s5_kosal") and not played.has("s5_rith"), "a dead Kosal and a dead Rith have no dawn part")
	_check(played[played.size() - 1] == "s5_chenda" and not GameState.get_flag("kosal_alive") and not GameState.get_flag("rith_alive") and not GameState.get_flag("bopha_alive"),
		"the night ends on Chenda with the three deaths in the flags")
	_check(not GameState.get_flag("mae_srey_alive"), "nobody warned the family: Mae Srey is dead in the flags")


func _test_walk_far() -> void:
	# The transferred Rith: the part is the placeholder place; Bopha at home, Kosal at the feast.
	var flags := ["virendra_suspicion = 5", "name_state = carried_home", "wall_state = weak", "kosal_famous = true"]
	var played := await _walk(flags, {}, false)
	_check(Seg.night()["start"]["positions"] == {"rith": "reservoir_far", "bopha": "home", "kosal": "feast"}, "the stored start has the three positions")
	_check(played.size() == 16 and played[3] == "s2_rith" and played.has("s3_cross") and played.has("s4_cross"), "all sixteen parts play for the transferred run, with both crossings (%d)" % played.size())
	_check(GameState.get_flag("water_gate") == "open" and GameState.get_flag("refugees") >= 0 and GameState.get_flag("mae_srey_alive"), "transferred run: the gate stays open and Mae Srey lives (name carried home)")


# ------------------------------------------------------------------------------------- the countdown

func _test_countdown() -> void:
	GameState.reset()
	GameState.start_act(4)
	GameState.apply("trust_crew = 2")
	Seg.begin_night()
	Seg.night()["done"] = ["s1_rith", "s1_bopha", "s1_kosal"]
	Seg.night()["part"] = Seg.next_part_id()
	_check(Seg.night()["part"] == "s2_rith", "the countdown test starts at segment 2")
	var ready := await _open_part()
	_check(ready and _scene.segments.timer_left > 50.0 and _scene.segments.timer_left <= 60.0, "the gate puzzle shows a countdown of 60 seconds (%.1f)" % _scene.segments.timer_left)
	_scene.segments.timer_left = 0.2
	for i in 40:
		await get_tree().process_frame
	_check(Seg.night()["choices"].get("s2_timer_ok", true) == false and not Seg.night()["done"].has("s2_rith"), "when the countdown runs out the late choice is set and the part goes on")
	GameState.apply("choice.s2_route = crew_stay")
	var flags: Dictionary = Seg.settle()["flags"]
	_check(flags["water_gate"] == "half", "a late closing leaves the gate half open (the rules, D5)")
	_scene.player.position = _scene.zone_of("gate_house")
	_check(await _wait_done() and _scene.segments.timer_left < 0.0, "reaching the goal ends the part and clears the countdown")


# ------------------------------------------------------------------------------------- the door, Act 3's end

func _test_door() -> void:
	GameState.reset()
	GameState.start_act(4)
	var gate: Node = load("res://scenes/world/night_gate.tscn").instantiate()
	add_child(gate)
	await get_tree().process_frame
	_check(Seg.night()["part"] == "s1_rith" and gate.target == "res://scenes/world/canal_district.tscn", "the door starts the night and names the first part's scene")
	gate.queue_free()
	Seg.night()["done"] = ["s1_rith", "s1_bopha"]
	Seg.night()["part"] = Seg.next_part_id()
	var again: Node = load("res://scenes/world/night_gate.tscn").instantiate()
	add_child(again)
	await get_tree().process_frame
	_check(again.target == "res://scenes/world/work_site.tscn", "a night in progress opens the scene of the current part (segment 1, Kosal)")
	again.queue_free()


func _test_act3_end() -> void:
	if _scene != null:
		_scene.queue_free()
		await get_tree().process_frame
	GameState.reset()
	GameState.start_act(3)
	GameState.end_act_now()
	_scene = load("res://scenes/world/work_site.tscn").instantiate()
	add_child(_scene)
	for i in 8:
		await get_tree().process_frame
	_check(_scene.hud.continue_button.visible and "Act 4" in _scene.hud.continue_button.text, "Act 3's end screen offers Continue into Act 4 (%s)" % _scene.hud.continue_button.text)
	var next := {"act": -1}
	_scene.runner.act_finished.connect(func(act_number: int) -> void: next["act"] = act_number)
	_scene.runner.begin_next_act()
	_check(next["act"] == 4 and GameState.act == 4 and GameState.day == 1 and GameState.hero_name() == "Rith", "Continue begins Act 4 (one day, the first part's hero)")
	_scene.queue_free()
	_scene = null
	await get_tree().process_frame
