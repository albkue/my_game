extends Node
## M2 checks: flag conditions and actions, the dialogue runner, and talking to people in the world.
## Run as a scene (autoloads such as GameState are not available to -s scripts):
## Godot_console.exe --headless --path . res://tests/test_m2_dialogue.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var _failed := false


func _ready() -> void:
	_run()


func _run() -> void:
	await get_tree().process_frame
	_test_flags()
	_test_runner()
	_test_pheap_file()
	await _test_world()
	get_tree().quit(1 if _failed else 0)


func _test_flags() -> void:
	GameState.reset()
	_check(GameState.get_flag("watched") is int, "int flags start as ints")
	GameState.apply("watched += 2")
	_check(GameState.check("watched == 2") and GameState.check("watched >= 2"), "+= and >= work")
	_check(not GameState.check("watched >= 3"), ">= is false below the threshold")
	GameState.apply("watched += 9")
	_check(GameState.get_flag("watched") == 5, "counters clamp to the registry max (5)")
	GameState.apply("ledger_state = kept")
	_check(GameState.check("ledger_state == kept") and GameState.check("ledger_state != missed"), "enum = and ==")
	GameState.apply("bopha_said_no = true")
	_check(GameState.check("bopha_said_no == true"), "bool = and ==")
	GameState.apply("watched = 2")
	_check(GameState.check("watched >= 2 and bopha_said_no == true"), "conditions can be joined with 'and'")
	_check(not GameState.check("watched >= 2 and bopha_said_no == false") and not GameState.check("watched >= 3 and bopha_said_no == true"),
		"'and' needs every part to hold")
	_check(GameState.check("watched >= 3 or bopha_said_no == true") and not GameState.check("watched >= 3 or bopha_said_no == false"),
		"'or' needs one part to hold")
	_check(GameState.check("watched >= 3 or watched >= 2 and bopha_said_no == true"), "'and' binds stronger than 'or'")
	# Two Rivers (Act 5): warning Jayasena is a side action (a flag), not a path, so it can be combined
	# with the Expose or Fight path and the bird token. Dawn conditions are read as separate flags.
	GameState.reset()
	_check(GameState.get_flag("warned_jayasena") == false, "warned_jayasena starts false")
	GameState.apply("final_path = expose")
	GameState.apply("warned_jayasena = true")
	GameState.apply("chenda_has_token = true")
	_check(GameState.check("final_path == expose") and GameState.check("warned_jayasena == true")
		and GameState.check("chenda_has_token == true"), "Expose path, warned and the token can all be true at once")
	_check(not GameState._registry["final_path"]["values"].has("warn"), "'warn' is no longer a final path")
	# A passed ledger has a place after Act 2: Bopha's hiding places, with Sankara, or lost.
	for place in ["bopha_mat", "kanha_shrine", "costume", "sankara", "lost"]:
		GameState.apply("ledger_hidden_with = %s" % place)
		_check(GameState.check("ledger_hidden_with == %s" % place), "a passed ledger can be at: %s" % place)


func _test_runner() -> void:
	GameState.reset()
	var data := {
		"entries": [{"if": "watched >= 3", "node": "alarmed"}, {"node": "start"}],
		"nodes": {
			"start": {"speaker": "A", "text": "hello", "next": "pick"},
			"pick": {"speaker": "A", "text": "choose", "choices": [
				{"text": "one", "set": ["trust_crew += 1"], "next": "done"},
				{"text": "hidden", "if": "watched >= 3", "next": "done"},
				{"text": "two", "tag": "Honest", "set": ["trust_crew += 2"], "next": "done"}]},
			"done": {"text": "bye", "set": ["sisters_bond = 2"]},
			"alarmed": {"text": "alarm"},
		},
	}
	var r := Runner.new()
	r.start(data)
	_check(r.text == "hello" and not r.finished, "runner starts at 'start'")
	r.advance()
	_check(r.choices.size() == 2, "hidden choice is filtered out (2 of 3 visible)")
	r.advance()
	_check(r.text == "choose", "advance does nothing while choices are shown")
	_check(r.choices[1]["tag"] == "Honest", "choice tag is kept")
	r.choose(1)
	_check(GameState.get_flag("trust_crew") == 2, "chosen choice runs its action")
	_check(r.text == "bye" and GameState.get_flag("sisters_bond") == 2, "node action runs when the line is shown")
	r.advance()
	_check(r.finished, "dialogue ends after the last line")
	GameState.apply("watched = 3")
	r.start(data)
	_check(r.text == "alarm", "entries pick the first matching start node")


func _test_pheap_file() -> void:
	GameState.reset()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/pheap_day2.json"))
	var r := Runner.new()
	r.start(data)
	while not r.finished and r.choices.is_empty():
		r.advance()
	_check(r.choices.size() == 2, "Pheap offers 2 choices")
	r.choose(0)
	_check(GameState.get_flag("trust_farmers") == 1, "promising Pheap sets trust_farmers to 1")
	while not r.finished:
		r.advance()
	r.start(data)
	_check(r.text.begins_with("Today, you said"), "talking to Pheap again gives the follow-up line")


func _test_world() -> void:
	GameState.reset()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await get_tree().physics_frame
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var ta_som := _find(district, "Ta Som")
	var pheap := _find(district, "Pheap")

	player.position = ta_som.position + Vector3(0, 0, 1.25)
	await _frames(3)
	# The prompt updates in _process, which runs after the physics step that detects Ta Som.
	await get_tree().process_frame
	await get_tree().process_frame
	_check(player.get_node("Prompt").visible and player.nearest() == ta_som, "prompt shows near Ta Som")

	_push_action("interact")
	await _frames(1)
	_check(box.active and player.frozen, "E opens the dialogue and freezes Rith")
	_check(box._runner.text == "Reading again. Always reading.", "the opening press does not skip the first line")

	var start := player.position
	await _hold("ui_right", 20)
	_check(player.position == start, "Rith cannot walk while talking")

	for i in 20:
		if not box.active:
			break
		_push_action("interact")
		await _frames(1)
	_check(not box.active and not player.frozen, "E advances to the end and frees Rith")

	player.position = pheap.position + Vector3(-2.5, 0, 0)
	await _hold("ui_right", 90)
	_check(player.position.x < pheap.position.x - 0.625, "Pheap is solid (Rith stops at x = %.2f)" % player.position.x)
	await _frames(2)
	_push_action("interact")
	await _frames(1)
	for i in 10:
		if not box._runner.choices.is_empty():
			break
		_push_action("interact")
		await _frames(1)
	_check(box._runner.choices.size() == 2, "Pheap's choices are on screen")
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	get_tree().root.push_input(key)
	await _frames(1)
	_check(GameState.get_flag("trust_farmers") == -1, "pressing 2 picks the second choice (trust_farmers = -1)")
	district.queue_free()


func _find(district: Node, display_name: String) -> Node3D:
	for child in district.get_children():
		if child.get("display_name") == display_name:
			return child
	return null


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await get_tree().physics_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
