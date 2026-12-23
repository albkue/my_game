extends Node
## Rith's account in Act 5: he testifies if he is there, the leaf he left with Mae Srey speaks if he
## was killed, sent away or locked in on the night.
## Run: Godot --headless --path . res://tests/test_act5_testimony.tscn

const Rules := preload("res://scenes/systems/act4_rules.gd")
const EndRules := preload("res://scenes/systems/act5_end_rules.gd")
const Camp := preload("res://scenes/systems/act5_camp.gd")
const Runner := preload("res://scenes/systems/dialogue_runner.gd")
const PAY := "Not until the water forgives me."
const LEAF := "leaf"

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _ready() -> void:
	_test_night_rule()
	await _test_present()
	_test_absent()
	get_tree().quit(1 if _failed > 0 else 0)


## Everything a dialogue says, picking `picks` at its choices.
func _say(id: String, picks: Array = []) -> String:
	var runner := Runner.new()
	runner.start(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % id)))
	var said: Array[String] = []
	var left := picks.duplicate()
	while not runner.finished and said.size() < 40:
		said.append(runner.speaker + ": " + runner.text)
		if runner.choices.is_empty():
			runner.advance()
		else:
			runner.choose(left.pop_front())
	return " | ".join(said)


func _test_night_rule() -> void:
	var note := func(flags: Dictionary, choices: Dictionary) -> bool: return Rules.resolve(flags, choices)["flags"]["rith_note_left"]
	_check(not note.call({"trust_crew": 3}, {"s2_route": "crew_stay"}), "Rith at the gate with the crew: no leaf needed")
	_check(note.call({"trust_crew": 0}, {"s2_route": "alone_try"}), "killed at the wheel: the leaf speaks")
	_check(note.call({"ledger_state": "hidden"}, {}), "sent away: the leaf speaks")
	_check(note.call({"rith_promoted": true, "rith_signed": true, "trust_crew": 0}, {"s2_order": "refuse"}), "locked in the gate house: the leaf speaks")
	_check(not Rules.resolve({"ledger_state": "hidden"}, {}, 1)["flags"]["rith_note_left"], "not before segment 2 has been played")


## Rith is at the camp: he is asked, testifies, is heard at the square and says so months later.
func _test_present() -> void:
	GameState.reset()
	GameState.start_act(5)
	GameState.set_flag("rith_complicit", true)
	GameState.set_flag("final_path", "expose")
	_check(not ("Ask him" in _say("a5_d10_confront")) and not ("I turned the wheel" in _say("a5_d10_confront")), "before he is asked he says nothing")
	_say("a5_d6_proof", [0, 2])  # the ledger mission, then "Ask him to testify."
	_check(GameState.get_flag("rith_testifying") == true, "asking him records that he will testify")
	_check("I turned the wheel. On his order." in _say("a5_d10_confront"), "he speaks at the square")
	var camp: Node3D = load("res://scenes/world/survivors_camp.tscn").instantiate()
	add_child(camp)
	await get_tree().process_frame
	await camp.run_scene("end_resolve")
	_check(Camp.state()["rith_testifying"] and "believable_voice(+1)" in Camp.state()["last_ending"]["breakdown"], "and counts as a believable voice")
	camp.queue_free()
	GameState.set_flag("ending", "dawn")
	var epilogue := _say("a5_act_end")
	_check("They pay you yet?" in epilogue and PAY in epilogue and not (LEAF in epilogue), "the two epilogue lines play, and no leaf")
	_check("Kosal" in epilogue and "Mae Srey: " in epilogue and epilogue.ends_with("BEFORE THE FIRE"), "the rest of the epilogue follows")


## Rith is gone: no testimony, the leaf is found, read and remembered.
func _test_absent() -> void:
	for house in ["alive", "dead"]:
		GameState.reset()
		GameState.start_act(5)
		GameState.set_flag("rith_alive", false)
		GameState.set_flag("rith_note_left", true)
		_check(LEAF in _say("a5_d1_house_%s" % house), "day 1: the leaf is in the house (%s)" % house)
	GameState.set_flag("final_path", "expose")
	var square := _say("a5_d10_confront")
	_check("reads it to the square" in square and not ("Rith: " in square), "his leaf is read at the square")
	_check(not ("believable_voice(+1)" in EndRules.exposure_score({"rith_alive": false, "sankara_alive": false}, {})["breakdown"]), "the leaf adds no score")
	for ending in ["two_rivers", "dawn", "ember", "ashes"]:
		GameState.set_flag("ending", ending)
		var epilogue := _say("a5_act_end")
		_check(LEAF in epilogue and not ("Rith: " in epilogue) and not (PAY in epilogue) and epilogue.ends_with("BEFORE THE FIRE"), "epilogue (%s): the leaf, not Rith" % ending)
	GameState.set_flag("rith_note_left", false)
	_check("reads it to the square" in _say("a5_d10_confront"), "a save from before the flag still gets the leaf if Rith died")
	GameState.set_flag("rith_alive", true)
	_check(not (LEAF in _say("a5_d10_confront")) and not (LEAF in _say("a5_act_end")), "Rith present and silent: no leaf, no testimony")
