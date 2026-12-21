extends Node
## Bot play-through of Act 2 (Bopha). NOT a play-tester: it cannot say whether the game is fun. It plays the
## real palace scene with seeded random choices, starting from different things Act 1 can leave behind, to find
## soft-locks and to show which endings a careless or a diligent player reaches.
## Headless:  Godot_console.exe --headless --path . res://tools/bot_act2.tscn -- [runs]
## Prints one "BOT2 {json}" line per run. Uses save slot 9 and removes the play-test logs it writes.

const SLOT := 9
const MAX_STEPS := 120
const PUMP_LIMIT := 1500  # frames one action may take (a dance alone is 360)
## What Act 1 can leave: flags set before Act 2 begins.
const CARRY := [
	["ledger_state = passed", "ledger_strength = strong", "virendra_suspicion = 1"],
	["ledger_state = passed", "ledger_strength = weak", "virendra_suspicion = 3"],
	["ledger_state = kept", "virendra_suspicion = 0", "bopha_knows_water = true"],
	["ledger_state = hidden", "virendra_suspicion = 4", "prologue_reported_indra = true"],
	["ledger_state = missed", "virendra_suspicion = 2", "chenda_has_token = true"],
]
const Dance := preload("res://scenes/systems/dance.gd")

var _rng := RandomNumberGenerator.new()
var _district: Node3D
var _player: CharacterBody3D
var _box: CanvasLayer
var _wrong_links := 0
var _stuck := ""
var _diligence := 1.0
var _looks: Array = []  # the current dance plan [[time, action]]
var _planned := false  # this dance has its plan
var _idle := 0  # frames in a row with nothing to press
var _last_dialogue := ""


func _ready() -> void:
	await get_tree().process_frame
	var runs := 10
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			runs = int(arg)
	SaveSystem.autosave_slot = SLOT
	var logs_before: Array = Array(DirAccess.get_files_at("user://playtest"))
	var profiles := [1.0, 0.6, 0.3]
	for i in runs:
		await _run(i + 1, profiles[i % profiles.size()], CARRY[i % CARRY.size()])
	for f in DirAccess.get_files_at("user://playtest"):
		if not logs_before.has(f):
			DirAccess.remove_absolute("user://playtest/" + f)
	SaveSystem.delete_save(SLOT)
	SaveSystem.autosave_enabled = false
	get_tree().quit(0)


func _run(seed_no: int, diligence: float, carry: Array) -> void:
	_rng.seed = seed_no
	_diligence = diligence
	_wrong_links = 0
	_stuck = ""
	_looks = []
	SaveSystem.delete_save(SLOT)
	SaveSystem.autosave_enabled = true
	GameState.reset()
	GameState.start_act(1)
	for flag: String in carry:
		GameState.apply(flag)
	if GameState.get_flag("ledger_state") != "missed":
		GameState.add_card("water_ledger")
	GameState.start_act(2)  # the carry-over rules run here
	_district = load("res://scenes/world/palace_district.tscn").instantiate()
	get_tree().root.add_child(_district)
	await _frames(2)
	_player = _district.get_node("Player")
	_box = _district.get_node("DialogueBox")
	await _pump(-1)  # the opening and the rehearsal play as the scene opens

	var things: Dictionary = {}
	for child in _district.get_children():
		if child.get("display_name") != null and child.get("action") != null:
			things[child.display_name] = child
	var used_today: Array = []
	var day_seen := GameState.day
	var steps := 0
	while not GameState.is_act_over() and steps < MAX_STEPS and _stuck == "":
		steps += 1
		if GameState.day != day_seen:
			day_seen = GameState.day
			used_today.clear()
		if OS.get_cmdline_user_args().has("trace"):
			print("STEP day %d %s garden=%s watched=%d" % [GameState.day, GameState.phase_name(), GameState.get_flag("garden_state"), GameState.get_flag("watched")])
		if await _night_errand():
			continue
		var pick := _pick(things, used_today)
		if pick == "REST" or pick == "":
			var before := GameState.day
			var phase_before := GameState.phase
			await _act(things["Bopha's mat"], 0 if pick == "" else 1)
			if GameState.day == before and GameState.phase == phase_before and not GameState.is_act_over() and _stuck == "":
				GameState.sleep()
				await _story()
			continue
		used_today.append(pick)
		if pick == "Board":
			_board()
			await _story()
		else:
			await _act(things[pick], -1)
	await _frames(3)
	var flags: Dictionary = GameState.to_dict().get("flags", {})
	var result := {"seed": seed_no, "diligence": diligence, "carry": carry, "steps": steps, "finished_act": GameState.is_act_over(),
		"end_screen": _district.get_node("DayHud").end_panel.visible, "day": mini(GameState.day, GameState.days_in_act()), "stuck": _stuck}
	for key in ["name_state", "name_strength", "watched", "bopha_voice", "ledger_hidden_with", "public_route", "kanha_ally", "neary_ally", "leakena_ally",
			"garden_state", "bopha_said_no", "bopha_informant", "sankara_trust", "sankara_believes", "card_boy_was_cham"]:
		result[key] = flags.get(key)
	result["dance"] = GameState.systems.get("act2", {}).get("dance_caught", [])
	result["clues"] = Board.clue_count().x
	result["wrong_links"] = _wrong_links
	print("BOT2 " + JSON.stringify(result))
	_district.queue_free()
	await _frames(2)


## The night: a curious player follows the lantern into the pavilion's shadow and, with Neary's help, visits the
## guest house. Returns true if it did something.
func _night_errand() -> bool:
	if GameState.phase != 4 or _rng.randf() > _diligence:
		return false
	var spot := Vector3.ZERO
	if GameState.get_flag("garden_state") == "open":
		spot = _district.zones["pond_pavilion"]["pos"]
	elif GameState.get_flag("neary_ally") and not GameState.has_card("b4_virendra_seal") and not GameState.get_flag("guest_house_shut"):
		spot = _district.zones["store_room"]["pos"]
	else:
		return false
	_player.position = spot
	await _frames(4)
	await _pump(-1)
	if GameState.get_flag("garden_state") == "heard":
		_player.position = _district.zones["garden_gate"]["pos"] + Vector3(0, 0, -0.5)
		await _frames(4)
	return true


func _pick(things: Dictionary, used: Array) -> String:
	if GameState.phase >= 4 and _rng.randf() < 0.6:
		return ""
	if GameState.phase >= 1 and GameState.phase < 4 and GameState.day in [4, 5, 7] and _diligence >= 0.6 and _rng.randf() < 0.4:
		return "REST"  # wait for the evening's or the night's scene
	var options: Array = []
	for n: String in things:
		if n == "Bopha's mat" or used.has(n) or not things[n].visible:
			continue
		options.append(n)
	if options.is_empty() or _rng.randf() < 0.15:
		return ""
	if options.has("Board") and _rng.randf() < _diligence * 0.5:
		return "Board"
	return options[_rng.randi() % options.size()]


func _board() -> void:
	var held: Array = GameState.cards().duplicate()
	var progress := true
	while progress:
		progress = false
		held.shuffle()
		for a: String in held:
			for b: String in held:
				if a != b and Board.link(a, b) != "":
					progress = true
				elif a < b and Board.link(a, b) == "":
					_wrong_links += 1
		held = GameState.cards().duplicate()


func _act(thing: Node3D, choice: int) -> void:
	_player.position = thing.position + Vector3(0, 0, 1.25)
	await _frames(3)
	_district.runner.activate(thing)  # a coroutine; not awaited, the bot presses the keys
	await _pump(choice)


func _story() -> void:
	_district.runner.run_story()  # a coroutine; not awaited
	await _pump(-1)


func _dance() -> Node:
	for child in _district.get_children():
		if child.get_script() == Dance:
			return child
	return null


## Presses what is on screen until the player is free again: lines, choices and the dance's gaze keys.
func _pump(choice: int) -> void:
	for i in PUMP_LIMIT:
		var dance := _dance()
		if dance != null:
			if not _planned:  # a plan for this dance: a careless bot flicks about, a careful one picks one look
				_planned = true
				var gaze: String = ["ui_right", "ui_down"][_rng.randi() % 2]
				_looks = [[1.5 + _rng.randf() * 1.5, gaze]]
				if _diligence < 0.5 and _rng.randf() < 0.5:
					_looks += [[3.2, "ui_down"], [3.5, "ui_right"]]
			while not _looks.is_empty() and dance.rules.t >= _looks[0][0]:
				_press_action(_looks.pop_front()[1])
		elif _box.active:
			_planned = false
			_looks = []
			if OS.get_cmdline_user_args().has("trace") and _box._current_id != _last_dialogue:
				_last_dialogue = _box._current_id
				print("TRACE seed %d day %d %s: %s" % [int(_rng.seed), GameState.day, GameState.phase_name(), _last_dialogue])
			var runner = _box._runner
			if runner.choices.is_empty():
				_press_action("interact")
			else:
				# The fixed choice is for the mat only; everything else is the bot's own pick. A diligent bot follows the
				# lantern and tells Sankara when it can.
				var idx: int = _rng.randi() % runner.choices.size()
				if choice >= 0 and _box._current_id == "a2_mat":  # 0: sleep if she may, else rest; 1: rest (not at night)
					var wanted := "Sleep" if choice == 0 else "Rest"
					idx = runner.choices.size() - 1  # "Not yet."
					for k in runner.choices.size():
						if runner.choices[k]["text"].begins_with(wanted) or (choice == 0 and idx == runner.choices.size() - 1 and runner.choices[k]["text"].begins_with("Rest")):
							idx = k
							if wanted == "Sleep" and runner.choices[k]["text"].begins_with("Sleep"):
								break
				elif _box._current_id == "a2_garden_lantern" and _rng.randf() < _diligence:
					idx = 0
				elif _box._current_id == "a2_day8" and runner.choices[0]["text"].begins_with("Tell") and _rng.randf() < _diligence:
					idx = 0
				if runner.can_read() and _rng.randf() < _diligence:
					_press_action("read_face")  # a diligent bot reads every face it can
				else:
					_press_key(KEY_1 + idx)
		# Free again, or the act is over: wait out fades and the next line before calling it done.
		var free: bool = not _player.frozen or GameState.is_act_over()
		_idle = _idle + 1 if (free and not _box.active and dance == null) else 0
		if _idle >= (90 if GameState.is_act_over() else 3):
			_idle = 0
			return
		await _frames(1)
	_stuck = "day %d %s: action never finished" % [GameState.day, GameState.phase_name()]


func _press_action(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	get_tree().root.push_input(e)


func _press_key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	get_tree().root.push_input(e)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
