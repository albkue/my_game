extends Node
## Act 2, slice 2: how Act 1 hands over to Act 2. The carry-over rules (data/acts.json "on_start") against
## saved flag sets from Act 1, the Continue button on Act 1's end screen, and Bopha's opening scene.
## Nothing is saved. Run as a scene: Godot_console.exe --headless --path . res://tests/test_act2_start.tscn

var _failed := false
var _next := -1


func _ready() -> void:
	await get_tree().process_frame
	_test_carry_over()
	await _test_end_screen_button()
	await _test_opening()
	get_tree().quit(1 if _failed else 0)


## Flag sets Act 1 can leave: each row is (ledger_state, virendra_suspicion, prologue_reported_indra, watched, sankara_trust).
func _test_carry_over() -> void:
	var table: Array = [
		["passed", 0, false, 0, 0],
		["passed", 2, false, 0, 0],
		["passed", 3, false, 1, 0],
		["kept", 3, false, 1, 0],
		["kept", 1, false, 0, 0],
		["hidden", 0, false, 1, 0],
		["missed", 4, false, 1, 0],
		["missed", 0, false, 0, 0],
		["passed", 0, true, 0, -1],
		["hidden", 5, true, 1, -1],
	]
	for row: Array in table:
		GameState.reset()
		GameState.start_act(1)
		GameState.apply("ledger_state = %s" % row[0])
		GameState.apply("virendra_suspicion = %d" % row[1])
		GameState.apply("prologue_reported_indra = %s" % str(row[2]).to_lower())
		GameState.start_act(2)
		_check(GameState.act == 2 and GameState.day == 1 and GameState.phase == 0, "Act 2 begins at day 1, morning")
		_check(GameState.get_flag("watched") == row[3] and GameState.get_flag("sankara_trust") == row[4],
			"Act 1 left %s, suspicion %d, reported %s: watched %d, trust %d" % [row[0], row[1], row[2], GameState.get_flag("watched"), GameState.get_flag("sankara_trust")])
	# A game loaded from a save does not run the rules again.
	GameState.reset()
	GameState.start_act(1)
	GameState.apply("ledger_state = hidden")
	GameState.start_act(2)
	var saved := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(saved)
	_check(GameState.get_flag("watched") == 1 and GameState.act == 2, "loading a save keeps watched at 1, it is not added again")


func _on_act_finished(next_act: int) -> void:
	_next = next_act


func _test_end_screen_button() -> void:
	GameState.reset()
	GameState.start_act(1)
	GameState.apply("ledger_state = hidden")
	GameState.apply("virendra_suspicion = 2")
	StoryDirector.skip_all()
	GameState.end_act_now()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	add_child(district)
	await get_tree().process_frame
	var hud: CanvasLayer = district.hud
	hud.show_act_end()
	_check(hud.continue_button.visible and hud.continue_button.text.contains("Act 2") and hud.continue_button.text.contains("The Dance for the Envoy"), "Act 1's end screen offers to continue into Act 2")
	_check(not hud._end_label.text.contains("not built yet"), "the end screen no longer says Act 2 is not built")
	district.runner.act_finished.connect(_on_act_finished)
	hud.continue_button.pressed.emit()
	await get_tree().process_frame
	_check(_next == 2 and GameState.act == 2 and GameState.day == 1 and GameState.get_flag("watched") == 1, "the button begins Act 2 with the carry-over applied (watched 1 for a ledger given to Virendra)")
	_check(GameState.hero_name() == "Bopha", "and the hero is Bopha")
	district.queue_free()
	await get_tree().process_frame
	# Act 2's end screen offers Act 3 (Kosal) and carries what Act 2 left: here Virendra's suspicion from Act 1.
	GameState.reset()
	GameState.start_act(1)
	GameState.apply("virendra_suspicion = 4")
	GameState.start_act(2)
	StoryDirector.skip_all()
	GameState.end_act_now()
	var palace: Node3D = load("res://scenes/world/palace_district.tscn").instantiate()
	add_child(palace)
	await get_tree().process_frame
	_check(palace.hud.continue_button.visible and palace.hud.continue_button.text.contains("Act 3") and palace.hud.continue_button.text.contains("The Crack"), "Act 2's end screen offers to continue into Act 3")
	_check(not palace.hud._end_label.text.contains("not built yet"), "and no longer says Act 3 is not built")
	_next = -1
	palace.runner.act_finished.connect(_on_act_finished)
	palace.hud.continue_button.pressed.emit()
	await get_tree().process_frame
	_check(_next == 3 and GameState.act == 3 and GameState.day == 1 and GameState.hero_name() == "Kosal", "the button begins Act 3 with Kosal")
	_check(GameState.get_flag("wall_watch") == 1, "Act 1's suspicion of 4 carries through Act 2 into a wall watch of 1")
	palace.queue_free()
	await get_tree().process_frame


## What Bopha knows on the first morning depends on what Rith did with the ledger.
func _test_opening() -> void:
	var cases: Array = [
		["passed", false, "Rith gave me the whole city's water"],
		["kept", false, "Eat something."],
		["hidden", false, "Don't ask questions at the temple"],
		["missed", true, "Rith said someone is stealing the water"],
		["missed", false, ""],
	]
	for case: Array in cases:
		GameState.reset()
		GameState.start_act(1)
		GameState.apply("ledger_state = %s" % case[0])
		GameState.apply("bopha_knows_water = %s" % str(case[1]).to_lower())
		GameState.start_act(2)
		var palace: Node3D = load("res://scenes/world/palace_district.tscn").instantiate()
		add_child(palace)
		for i in 6:
			await get_tree().process_frame
		var box: CanvasLayer = palace.dialogue_box
		var label := "%s, knows the water %s" % [case[0], case[1]]
		# Day 1's morning: the opening (when there is something to say), then the rehearsal.
		_check(box.active and palace.player.frozen, "%s: the morning's scenes play and hold Bopha" % label)
		var seen := ""
		for i in 80:
			if not box.active:
				break
			seen += box._runner.text + "\n"
			if box._runner.choices.is_empty():
				_push_action("interact")
			else:
				var key := InputEventKey.new()
				key.keycode = KEY_1
				key.pressed = true
				get_tree().root.push_input(key)
			await get_tree().physics_frame
			await get_tree().physics_frame
		if case[2] == "":
			_check(not seen.contains("Rith") and seen.contains("Again. From the turn."), "%s: no opening scene, only the rehearsal" % label)
		else:
			_check(seen.contains(case[2]) and seen.find(case[2]) < seen.find("Again. From the turn."), "%s: it tells her '%s' before the rehearsal" % [label, case[2]])
		await get_tree().physics_frame
		await get_tree().physics_frame
		_check(not box.active and not palace.player.frozen and StoryDirector.take_next_due().is_empty(), "%s: then Bopha is free and the events do not repeat" % label)
		palace.queue_free()
		await get_tree().process_frame


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
