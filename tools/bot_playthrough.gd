extends Node
## Bot play-through of Act 1 for M8 pre-checks. NOT a play-tester: it cannot say whether the game is
## fun. It plays the real district scene with seeded random choices to find soft-locks and to show
## which ledger outcomes and clue counts a careless / diligent player can reach.
## Headless:  Godot_console.exe --headless --path . res://tools/bot_playthrough.tscn -- [runs]
## Prints one "BOT {json}" line per run. Uses save slot 9 and removes the play-test logs it writes.

const SLOT := 9
const MAX_STEPS := 400
const PUMP_LIMIT := 300  # frames one action may take before the bot calls it stuck
const SKIP := ["Water record", "Board", "Gate wheel", "Rith's mat"]  # handled by hand
const NIGHT_ONLY := ["Reservoir road", "Reeds", "Night guard"]

var _rng := RandomNumberGenerator.new()
var _district: Node3D
var _player: CharacterBody3D
var _box: CanvasLayer
var _caught := 0
var _wrong_links := 0
var _stuck := ""


func _ready() -> void:
	await get_tree().process_frame
	var runs := 9
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			runs = int(arg)
	SaveSystem.autosave_slot = SLOT
	var logs_before: Array = _logs()
	var profiles := [1.0, 0.6, 0.3]  # diligence: chance to do each useful thing each day
	for i in runs:
		await _run(i + 1, profiles[i % profiles.size()])
	for f in _logs():
		if not logs_before.has(f):
			DirAccess.remove_absolute("user://playtest/" + f)
	SaveSystem.delete_save(SLOT)
	SaveSystem.autosave_enabled = false
	get_tree().quit(0)


func _logs() -> Array:
	return Array(DirAccess.get_files_at("user://playtest"))


func _run(seed_no: int, diligence: float) -> void:
	_rng.seed = seed_no
	_caught = 0
	_wrong_links = 0
	_stuck = ""
	SaveSystem.delete_save(SLOT)
	SaveSystem.autosave_enabled = true
	GameState.reset()
	GameState.start_act(1)
	_district = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(_district)
	await _frames(2)
	_player = _district.get_node("Player")
	_box = _district.get_node("DialogueBox")
	for w in _district.watchmen:
		w.spotted.connect(func() -> void: _caught += 1)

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
		if GameState.phase == 0 and not used_today.has("gates"):
			used_today.append("gates")
			await _gates()
			continue
		var pick := _pick(things, used_today, diligence)
		if pick == "REST":
			await _act(things["Rith's mat"], 1)  # choice 2: "Rest until nightfall"
			continue
		if pick == ""or pick == "Rith's mat":
			var before := GameState.day
			await _act(things["Rith's mat"], 0)
			if GameState.day == before and not GameState.is_act_over() and _stuck == "":
				GameState.sleep()  # the mat did not put him to bed (e.g. refused): do not loop forever
				await _story()
			continue
		used_today.append(pick)
		if pick == "Water record":
			await _act(things[pick], 0)
		elif pick == "Board":
			_board()
			await _act_data(things[pick])
		else:
			await _act(things[pick], -1)
	await _frames(3)
	var hud: CanvasLayer = _district.get_node("DayHud")
	var log_flags: Dictionary = GameState.to_dict().get("flags", {})
	var result := {
		"seed": seed_no, "diligence": diligence, "steps": steps,
		"finished_act": GameState.is_act_over(), "end_screen": hud.end_panel.visible,
		"day": mini(GameState.day, GameState.days_in_act()), "stuck": _stuck,
		"ledger_state": log_flags.get("ledger_state"), "ledger_strength": log_flags.get("ledger_strength"),
		"suspicion": log_flags.get("virendra_suspicion"), "clues": Board.clue_count().x,
		"cards": GameState.cards(), "caught": _caught, "wrong_links": _wrong_links,
		"actions": GameState.systems.get("playtest", {"actions": []})["actions"].size(),
	}
	print("BOT " + JSON.stringify(result))
	_district.queue_free()
	await _frames(2)


## Weighted pick of something to do now; "" means go to bed.
func _pick(things: Dictionary, used: Array, diligence: float) -> String:
	# A curious player goes to the night spots once the journal points there (diligence >= 0.6).
	var spots := _night_spots_left(things).filter(func(n: String) -> bool: return not used.has(n))
	if GameState.day >= 4 and diligence >= 0.6 and not spots.is_empty() and GameState.phase >= 1:
		if GameState.phase == 4:
			return spots[0]
		return "REST"  # rest on the mat until nightfall, as the journal says
	if GameState.phase >= 4 and _rng.randf() < 0.5:
		return ""
	var options: Array = []
	for n: String in things:
		if SKIP.has(n) or used.has(n) or n.begins_with("Boat") or not things[n].visible:
			continue  # a hidden thing (a person who shows up at some suspicion) is not there yet
		if NIGHT_ONLY.has(n) and (GameState.phase < 4 or GameState.day < 4):
			continue
		options.append(n)
	for n in ["Water record", "Board"]:
		if not used.has(n) and _rng.randf() < diligence * 0.4:
			options.append(n)
	if options.is_empty() or _rng.randf() < 0.15:
		return ""
	# Diligent bots measure first: it is free and the plan hinges on it.
	for n in options:
		if n.begins_with("Post") and _rng.randf() < diligence:
			return n
	return options[_rng.randi() % options.size()]


## Night spots whose clue card Rith does not hold yet.
func _night_spots_left(things: Dictionary) -> Array:
	var cards := {"Reservoir road": "c3_night_carts", "Reeds": "c4_side_gate", "Night guard": "c5_orders_from_above"}
	var left: Array = []
	for n: String in cards:
		if things.has(n) and not GameState.has_card(cards[n]):
			left.append(n)
	return left


func _gates() -> void:
	var picks := [[1, 1, 1], [2, 1, 0], [0, 2, 1], [1, 2, 0], [1, 0, 2], [2, 0, 1], [0, 1, 1], [1, 1, 0]]
	var repeated := _rng.randf() < 0.5 and Water.repeat_gates()
	for i in (0 if repeated else 12):
		if Water.set_gates(picks[_rng.randi() % picks.size()]):
			break
	GameState.systems.get_or_add("playtest", {"actions": []})["actions"].append(
		{"day": GameState.day, "phase": GameState.phase_name(), "used": "Gate wheel"})
	GameState.spend_phases(1)  # setting the gates uses the morning
	await _story()


## Try every pair of held cards in random order, as a player poking at the board would.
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


## choice: dialogue choice index (-1 = random).
func _act(thing: Node3D, choice: int) -> void:
	_player.position = thing.position + Vector3(0, 0, 1.25)
	if OS.get_cmdline_user_args().has("trace"):
		print("TRACE seed %d day %d %s: %s" % [int(_rng.seed), GameState.day, GameState.phase_name(), thing.display_name])
	await _frames(3)
	if thing.action == "water_log":
		GameState.systems.get_or_add("playtest", {"actions": []})["actions"].append(
			{"day": GameState.day, "phase": GameState.phase_name(), "used": thing.display_name})
		await _story()
		return
	_district.runner.activate(thing)  # a coroutine; not awaited, the bot presses the keys
	await _pump(choice)


## Board and the like: log the use and let the story run, without opening the panel.
func _act_data(thing: Node3D) -> void:
	GameState.systems.get_or_add("playtest", {"actions": []})["actions"].append(
		{"day": GameState.day, "phase": GameState.phase_name(), "used": thing.display_name})
	await _story()


## Run due events and the evening nudge; the nudge is a dialogue, so the bot presses the keys.
func _story() -> void:
	_district.runner.run_story()  # a coroutine; not awaited
	await _pump(-1)


func _pump(choice: int) -> void:
	for i in PUMP_LIMIT:
		if _box.active:
			var runner = _box._runner
			if runner.choices.is_empty():
				_press_action("interact")
			else:
				var idx: int = choice if choice >= 0 and choice < runner.choices.size() else _rng.randi() % runner.choices.size()
				_press_key(KEY_1 + idx)
		elif not _player.frozen or GameState.is_act_over():
			if GameState.is_act_over():
				await _frames(3)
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
