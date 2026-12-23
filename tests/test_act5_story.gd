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
	await _test_kill_choice()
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


## The ending follows what the player picks at Virendra, not a value set by hand.
func _test_kill_choice() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/a5_d10_confront.json"))
	for pick: Array in [[0, "ashes", "Kill him"], [1, "ember", "Put the knife away"]]:
		GameState.reset()
		GameState.start_act(5)
		GameState.set_flag("final_path", "kill")
		await _mount_camp()
		var runner: RefCounted = load("res://scenes/systems/dialogue_runner.gd").new()
		runner.start(data)
		runner.choose(pick[0])
		await _camp.run_scene("end_resolve")
		_check(GameState.get_flag("ending") == pick[1], "choosing '%s' gives %s (got %s)" % [pick[2], pick[1], GameState.get_flag("ending")])


func _test_end_dialogue_entries() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/a5_act_end.json"))
	var runner: RefCounted = load("res://scenes/systems/dialogue_runner.gd").new()
	for expected: String in ["two_rivers", "dawn", "ember", "ashes"]:
		GameState.set_flag("ending", expected)
		runner.start(data)
		_check(not runner.finished and runner.text != "", "a5_act_end plays for ending=%s" % expected)
	_test_epilogue(data, runner)

## Every ending with every mix of survivors: only the living appear, and it ends on the title.
func _test_epilogue(data: Dictionary, runner: RefCounted) -> void:
	var bad: Array[String] = []
	var runs := 0
	for ending: String in ["two_rivers", "dawn", "ember", "ashes"]:
		for mask in 64:
			GameState.set_flag("ending", ending)
			var who := {"rith_alive": mask & 1, "bopha_alive": mask & 2, "kosal_alive": mask & 4, "mae_srey_alive": mask & 8}
			for flag: String in who:
				GameState.set_flag(flag, who[flag] != 0)
			GameState.set_flag("bopha_said_no", mask & 16 != 0)
			GameState.set_flag("vichet_safe", mask & 32 != 0)
			GameState.set_flag("carving_theme", 2 if mask & 32 != 0 else -2)
			runner.start(data)
			var seen: Array[String] = []
			while not runner.finished and seen.size() < 40:
				seen.append(runner.speaker + ": " + runner.text)
				runner.advance()
			runs += 1
			var all := " | ".join(seen)
			var ok: bool = runner.finished and seen[-1].ends_with("BEFORE THE FIRE")
			ok = ok and ("Rith: " in all) == (who["rith_alive"] != 0)
			ok = ok and ("Kosal" in all) == (who["kosal_alive"] != 0)
			ok = ok and ("Bopha" in all) == (who["bopha_alive"] != 0)
			ok = ok and ("Mae Srey: " in all) == (who["mae_srey_alive"] != 0)
			ok = ok and ("mother's grave" in all) == (who["mae_srey_alive"] == 0)
			ok = ok and ("Far downstream" in all) == (ending == "two_rivers")
			if not ok:
				bad.append("%s/%d %s" % [ending, mask, all])
	_check(bad.is_empty(), "epilogue: %d mixes, only the living appear %s" % [runs, "" if bad.is_empty() else bad[0]])
