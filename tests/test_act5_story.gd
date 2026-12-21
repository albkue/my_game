extends Node
## Slices 5 & 6 story test for Act 5 ("Ashes"): plays key events through survivors_camp.tscn,
## checks end_resolve wiring from clue cards + flags to exposure_score & ending (all 4 endings),
## and verifies events/act5.json covers Days 1-10.

const Camp := preload("res://scenes/systems/act5_camp.gd")

var _camp: Node3D
var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	await _test_event_coverage()
	await _test_end_resolve_four_endings()
	await _test_end_dialogue_entries()
	if _camp != null and is_instance_valid(_camp):
		_camp.queue_free()
		await get_tree().process_frame
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)


func _mount_camp() -> void:
	if _camp != null and is_instance_valid(_camp):
		_camp.queue_free()
		await get_tree().process_frame
	_camp = load("res://scenes/world/survivors_camp.tscn").instantiate()
	get_tree().root.add_child(_camp)
	await get_tree().process_frame
	await get_tree().process_frame


func _test_event_coverage() -> void:
	var events: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/events/act5.json"))["events"]
	var days := {}
	var has_finale := false
	for ev: Dictionary in events:
		days[int(ev["day"])] = true
		if ev["id"] == "a5_d10_finale" and ev.get("ends_act", false):
			has_finale = true
	_check(days.size() == 10, "events/act5.json covers all 10 days")
	_check(has_finale, "a5_d10_finale has ends_act=true")
	_check(GameState.act_info(5).get("end_dialogue", "") == "a5_act_end", "acts.json sets end_dialogue to a5_act_end")


func _test_end_resolve_four_endings() -> void:
	# 1. Two Rivers via clue cards + warned_jayasena + token
	GameState.reset()
	GameState.start_act(5)
	GameState.set_flag("virendra_exposed", "suspected")
	GameState.set_flag("sankara_alive", true)
	GameState.set_flag("final_path", "expose")
	GameState.set_flag("warned_jayasena", true)
	GameState.set_flag("chenda_has_token", true)
	GameState.add_card("a5_ledger_copy")
	GameState.add_card("a5_virendra_plan")
	await _mount_camp()
	await _camp.run_scene("end_resolve")
	_check(int(GameState.get_flag("exposure_score")) == 4, "end_resolve computes exposure_score=4 from cards+flags")
	_check(GameState.get_flag("ending") == "two_rivers", "end_resolve resolves Two Rivers")

	# 2. Dawn (no token)
	GameState.set_flag("chenda_has_token", false)
	await _camp.run_scene("end_resolve")
	_check(GameState.get_flag("ending") == "dawn", "end_resolve resolves Dawn without token")

	# 3. Ember (Leave path)
	GameState.set_flag("final_path", "leave")
	await _camp.run_scene("end_resolve")
	_check(GameState.get_flag("ending") == "ember", "end_resolve resolves Ember on leave")

	# 4. Ashes (Kill in secret)
	GameState.set_flag("final_path", "kill")
	Camp.state()["killed_virendra"] = true
	await _camp.run_scene("end_resolve")
	_check(GameState.get_flag("ending") == "ashes", "end_resolve resolves Ashes on kill")


func _test_end_dialogue_entries() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/a5_act_end.json"))
	var runner: RefCounted = load("res://scenes/systems/dialogue_runner.gd").new()
	for expected: String in ["two_rivers", "dawn", "ember", "ashes"]:
		GameState.set_flag("ending", expected)
		runner.start(data)
		_check(not runner.finished and runner.text != "", "a5_act_end plays for ending=%s" % expected)
