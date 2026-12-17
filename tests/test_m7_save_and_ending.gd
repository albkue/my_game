extends Node
## M7 checks: saving and loading, autosave and resume, the title screen, and the Act 1 ending.
## Uses save slots 8 and 9, never the player's slot 0, and deletes them afterwards.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_m7_save_and_ending.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")
const SLOT := 9
const BAD_SLOT := 8

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	SaveSystem.autosave_slot = SLOT
	SaveSystem.delete_save(SLOT)
	SaveSystem.delete_save(BAD_SLOT)
	_test_roundtrip()
	_test_bad_saves()
	_test_branch()
	_test_ending_lines()
	_test_dara_disappears()
	await _test_autosave_and_resume()
	await _test_act_end()
	await _test_title()
	SaveSystem.autosave_enabled = false
	SaveSystem.delete_save(SLOT)
	SaveSystem.delete_save(BAD_SLOT)
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)


func _test_roundtrip() -> void:
	_fresh()
	StoryDirector.skip_all(["kosal_visit"])
	GameState.apply("watched += 3")
	GameState.apply("ledger_state = kept")
	GameState.add_card("c1_dry_field")
	Water.set_gates([2, 1, 0])
	Water.measure("field")
	GameState.spend_phases(2)
	_check(SaveSystem.save_game(SLOT) == OK, "saving works")
	_check(not FileAccess.file_exists("user://save_%d.json.tmp" % SLOT), "no temp file is left behind")
	_fresh()
	_check(SaveSystem.load_game(SLOT) == OK, "loading works")
	_check(GameState.day == 1 and GameState.phase == 2, "the clock comes back (day 1, afternoon)")
	_check(GameState.get_flag("watched") is int and GameState.get_flag("watched") == 3, "int flags come back as ints")
	_check(GameState.get_flag("ledger_state") == "kept" and GameState.has_card("c1_dry_field"), "flags and clue cards come back")
	_check(Water.gates() == [2, 1, 0] and Water.log_entries()[0]["measured"].has("field"), "the water puzzle comes back")
	GameState.day = 3
	_check(StoryDirector.take_next_due()["id"] == "kosal_visit", "story progress comes back (only Kosal's visit left)")
	var peeked := SaveSystem.peek(SLOT)
	_check(int(peeked.get("day", 0)) == 1 and int(peeked.get("act", 0)) == 1, "peek reads a save without loading it")


func _test_bad_saves() -> void:
	_fresh()
	GameState.day = 4
	_check(SaveSystem.load_game(BAD_SLOT) == ERR_FILE_NOT_FOUND, "a missing save is reported")
	_write(BAD_SLOT, "this is not json {")
	_check(SaveSystem.load_game(BAD_SLOT) == ERR_PARSE_ERROR, "a damaged save is refused")
	_write(BAD_SLOT, JSON.stringify({"version": 99, "state": {"day": 7}}))
	_check(SaveSystem.load_game(BAD_SLOT) == ERR_INVALID_DATA, "a save from a newer version is refused")
	_check(GameState.day == 4, "a refused save leaves the game untouched")
	_check(SaveSystem.peek(BAD_SLOT).is_empty() == false, "peek still shows a newer save's summary")
	# A version 1 save (2D grey box) stored Rith's position in pixels, 32 per tile.
	var old_state := GameState.to_dict()
	old_state["systems"]["player"] = {"pos": [144.0, 464.0]}
	_write(BAD_SLOT, JSON.stringify({"version": 1, "state": old_state}))
	_check(SaveSystem.load_game(BAD_SLOT) == OK, "a version 1 save still loads")
	var pos: Array = GameState.systems["player"]["pos"]
	_check(is_equal_approx(pos[0], 4.5) and is_equal_approx(pos[1], 14.5), "its position is converted from pixels to tiles")


func _test_branch() -> void:
	_fresh()
	var data := {"nodes": {
		"start": {"text": "a", "next": "plain", "branch": [{"if": "watched >= 2", "next": "special"}]},
		"plain": {"text": "plain"},
		"special": {"text": "special"},
	}}
	var r := Runner.new()
	r.start(data)
	r.advance()
	_check(r.text == "plain", "branch: falls back to next")
	GameState.apply("watched = 2")
	r.start(data)
	r.advance()
	_check(r.text == "special", "branch: a true condition picks its line")


func _test_ending_lines() -> void:
	var expected := {
		"hidden": "I did what I was supposed to do",
		"kept": "Not yet. But soon.",
		"passed": "Be careful, little sister.",
		"missed": "Someone else will notice.",
	}
	for state in expected:
		_fresh()
		GameState.apply("ledger_state = %s" % state)
		var lines := _all_lines("act1_end")
		_check(lines[0].begins_with("Dusk at the river landing") and lines[-1].begins_with(expected[state]),
			"ending for '%s': %s" % [state, lines[-1]])


func _test_dara_disappears() -> void:
	for dara in ["witness", "fled"]:
		_fresh()
		GameState.add_card("water_ledger")
		GameState.apply("dara_state = %s" % dara)
		var r := Runner.new()
		r.start(_load("ledger_day10"))
		while r.choices.is_empty():
			r.advance()
		r.choose(0)
		while not r.finished:
			r.advance()
		var after: String = GameState.get_flag("dara_state")
		_check(after == ("missing" if dara == "witness" else "fled"),
			"giving the ledger to Virendra: Dara the %s is now %s" % [dara, after])


func _test_autosave_and_resume() -> void:
	SaveSystem.autosave_enabled = true
	GameState.reset()
	var district := await _district()
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	await _use(district, player, "Mae Srey")
	await _press_through(box)
	_check(SaveSystem.has_save(SLOT), "talking to someone autosaves")
	var where := player.position
	district.queue_free()
	await _frames(1)

	GameState.reset()
	_check(SaveSystem.load_game(SLOT) == OK, "the autosave loads")
	district = await _district()
	_check(district.get_node("Player").position.distance_to(where) < 0.05, "Rith is back where he stood")
	_check(district.get_node("DayHud").time_label.text.contains("Day 1 of 10"), "the day display matches the save")
	district.queue_free()
	await _frames(1)


func _test_act_end() -> void:
	_fresh()
	StoryDirector.skip_all()
	GameState.add_card("water_ledger")
	GameState.apply("ledger_strength = strong")
	GameState.apply("ledger_state = passed")
	GameState.apply("virendra_suspicion = 2")
	GameState.day = 10
	GameState.phase = 4
	var district := await _district()
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var hud: CanvasLayer = district.get_node("DayHud")
	var logs_before: Array = Array(DirAccess.get_files_at("user://playtest"))
	await _use(district, player, "Rith's mat")
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	get_tree().root.push_input(key)  # sleep: the days are over
	await _frames(2)
	_check(box.active and box._runner.text.begins_with("Dusk at the river landing"), "the act ends with Rith at the moat")
	await _press_through(box)
	var summary: String = hud._end_label.text
	_check(hud.end_panel.visible and player.frozen, "then the end screen, and Rith stays still")
	_check(summary.contains("to Bopha") and summary.contains("(strong)"), "the summary names the ledger outcome")
	_check(summary.contains("suspicion: 2 of 5") and summary.contains("Clues found: 0 of 7"), "the summary counts suspicion and clues")
	# Only the log this test wrote is read and removed; real play-test logs stay untouched.
	var logs: Array = Array(DirAccess.get_files_at("user://playtest")).filter(func(f: String) -> bool: return not logs_before.has(f))
	_check(summary.contains("Play-test log saved to:") and logs.size() == 1, "a real game saves a play-test log at the end of the act")
	if logs.size() == 1:
		var log: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://playtest/" + logs[0]))
		var actions: Array = log["state"]["systems"]["playtest"]["actions"]
		_check(log["state"]["flags"]["ledger_state"] == "passed" and actions[-1]["used"] == "Rith's mat",
			"the log holds the outcome and what Rith did last")
		DirAccess.remove_absolute("user://playtest/" + logs[0])
	district.queue_free()
	await _frames(1)

	GameState.reset()
	SaveSystem.load_game(SLOT)
	district = await _district()
	_check(district.get_node("DayHud").end_panel.visible and district.get_node("Player").frozen,
		"loading a finished act shows the end screen straight away")
	district.queue_free()
	await _frames(1)


func _test_title() -> void:
	SaveSystem.delete_save(SLOT)
	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	get_tree().root.add_child(title)
	await _frames(1)
	_check(title.continue_button.disabled, "no save: Continue is disabled")
	title.queue_free()
	await _frames(1)
	_fresh()
	GameState.day = 4
	SaveSystem.save_game(SLOT)
	title = load("res://scenes/ui/title.tscn").instantiate()
	get_tree().root.add_child(title)
	await _frames(1)
	_check(not title.continue_button.disabled and title.continue_button.text.contains("day 4"), "with a save: Continue shows the day")
	title.queue_free()
	await _frames(1)


func _all_lines(dialogue_id: String) -> Array[String]:
	var lines: Array[String] = []
	var r := Runner.new()
	r.start(_load(dialogue_id))
	while not r.finished:
		lines.append(r.text)
		r.advance()
	return lines


func _load(dialogue_id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % dialogue_id))


func _write(slot: int, text: String) -> void:
	var file := FileAccess.open(SaveSystem.SAVE_PATH % slot, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _district() -> Node3D:
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	return district


func _use(district: Node, player: CharacterBody3D, who: String) -> void:
	for child in district.get_children():
		if child.get("display_name") == who:
			player.position = child.position + Vector3(0, 0, 1.25)
	await _frames(3)
	_push_action("interact")
	await _frames(2)


func _press_through(box: CanvasLayer) -> void:
	for i in 20:
		if not box.active:
			break
		_push_action("interact")
		await _frames(1)
	await _frames(1)


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
