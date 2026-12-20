extends Node
## Bot play-through of Act 3 (Kosal). NOT a play-tester: it cannot say whether the game is fun. It plays the real
## work-site scene with seeded random choices, starting from different things Acts 1 and 2 can leave behind, to
## find soft-locks and to show which endings a careless or a diligent player reaches.
## Headless:  Godot_console.exe --headless --path . res://tools/bot_act3.tscn -- [runs]
## Prints one "BOT3 {json}" line per run. Uses save slot 9 and removes the play-test logs it writes.

const SLOT := 9
const MAX_STEPS := 160
const PUMP_LIMIT := 1500
## What Acts 1 and 2 can leave: flags set before Act 3 begins.
const CARRY := [
	["kosal_knows_water = true", "ledger_state = passed", "virendra_suspicion = 1", "name_state = delivered", "watched = 0"],
	["ledger_state = hidden", "virendra_suspicion = 4", "name_state = wasted", "watched = 4"],
	["ledger_state = kept", "virendra_suspicion = 0", "name_state = kept", "dara_state = witness"],
	["ledger_state = missed", "virendra_suspicion = 2", "name_state = carried_home", "watched = 2"],
	["kosal_knows_water = true", "ledger_state = passed", "virendra_suspicion = 5", "name_state = missed"],
]

var _rng := RandomNumberGenerator.new()
var _site: Node3D
var _player: CharacterBody3D
var _box: CanvasLayer
var _wrong_links := 0
var _stuck := ""
var _diligence := 1.0
var _idle := 0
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
	SaveSystem.delete_save(SLOT)
	SaveSystem.autosave_enabled = true
	GameState.reset()
	GameState.start_act(2)
	for flag: String in carry:
		GameState.apply(flag)
	if GameState.get_flag("ledger_state") != "missed":
		GameState.add_card("water_ledger")
	GameState.start_act(3)  # the carry-over rules run here
	_site = load("res://scenes/world/work_site.tscn").instantiate()
	get_tree().root.add_child(_site)
	await _frames(2)
	_player = _site.get_node("Player")
	_box = _site.get_node("DialogueBox")
	await _pump(-1)  # the opening and the scaffold play as the scene opens

	var used_today: Array = []
	var day_seen := GameState.day
	var steps := 0
	while not GameState.is_act_over() and steps < MAX_STEPS and _stuck == "":
		steps += 1
		if GameState.day != day_seen:
			day_seen = GameState.day
			used_today.clear()
		if OS.get_cmdline_user_args().has("trace"):
			print("STEP day %d %s relief=%d trust=%d watch=%d" % [GameState.day, GameState.phase_name(), GameState.get_flag("relief_phases"), GameState.get_flag("workers_trust"), GameState.get_flag("wall_watch")])
		if await _night_errand():
			continue
		var pick := _pick(used_today)
		if pick == "REST" or pick == "":
			var before := GameState.day
			var phase_before := GameState.phase
			await _act(_thing("Kosal's mat"), 0 if pick == "" else 1)
			if GameState.day == before and GameState.phase == phase_before and not GameState.is_act_over() and _stuck == "":
				GameState.sleep()
				await _story()
			continue
		used_today.append(pick)
		if pick == "Board":
			_board()
			await _story()
		else:
			await _act(_thing(pick), -1)
	await _frames(3)
	var flags: Dictionary = GameState.to_dict().get("flags", {})
	var result := {"seed": seed_no, "diligence": diligence, "carry": carry, "steps": steps, "finished_act": GameState.is_act_over(),
		"end_screen": _site.get_node("DayHud").end_panel.visible, "day": mini(GameState.day, GameState.days_in_act()), "stuck": _stuck}
	for key in ["wall_option", "wall_state", "wall_strength", "thon_state", "khim_believes", "relief_phases", "carving_theme", "workers_trust", "wall_watch",
			"kosal_famous", "prak_favour", "vichet_safe", "tally_done", "name_state"]:
		result[key] = flags.get(key)
	result["clues"] = Board.clue_count().x
	result["wrong_links"] = _wrong_links
	print("BOT3 " + JSON.stringify(result))
	_site.queue_free()
	await _frames(2)


func _thing(display_name: String) -> Node3D:
	for child in _site.get_children():
		if child.get("display_name") == display_name:
			return child
	return null


func _visible_things() -> Array:
	var things: Array = []
	for child in _site.get_children():
		if child.get("display_name") != null and child.get("action") != null and child.visible:
			things.append(child)
	return things


## The night: a curious player goes to the embankment on night 5 to see who meets Thon.
func _night_errand() -> bool:
	if GameState.phase != 4 or GameState.day != 5 or _rng.randf() > _diligence or GameState.has_card("k5_heng_pays_thon"):
		return false
	if int(GameState.get_flag("wall_watch")) >= 5:
		return false
	_player.position = _site.zones["heng_meeting"]["pos"]
	await _frames(4)
	await _pump(-1)
	return true


func _pick(used: Array) -> String:
	if GameState.phase >= 3 and _rng.randf() < 0.6:
		return ""  # the evening and the night: the camp
	if GameState.phase >= 1 and GameState.day in [4, 5, 7] and _diligence >= 0.6 and _rng.randf() < 0.3:
		return "REST"  # wait for the scene of the evening or the night
	var options: Array = []
	for thing: Node3D in _visible_things():
		var n: String = thing.display_name
		if n == "Kosal's mat" or used.has(n + str(thing.get_instance_id())):
			continue
		options.append(thing)
	if options.is_empty() or _rng.randf() < 0.1:
		return ""
	if _rng.randf() < _diligence * 0.35 and _thing("Board") != null:
		return "Board"
	# A diligent bot carves while it can, and reads the stones.
	var scaffold := _thing("Scaffold")
	if scaffold != null and GameState.phase <= 2 and int(GameState.get_flag("relief_phases")) < 6 and _rng.randf() < 0.3 + 0.6 * _diligence:
		return "Scaffold"
	var pick: Node3D = options[_rng.randi() % options.size()]
	used.append(pick.display_name + str(pick.get_instance_id()))
	return pick.display_name if _thing(pick.display_name) == pick else _unique_name(pick)


## Several stones share a name: act on the very one picked.
func _unique_name(pick: Node3D) -> String:
	pick.set_meta("bot_pick", true)
	return "BOTPICK"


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
	if thing == null:
		for child in _site.get_children():
			if child.has_meta("bot_pick"):
				thing = child
				child.remove_meta("bot_pick")
	if thing == null:
		return
	_player.position = thing.position + Vector3(0, 0, -1.0 if thing.display_name in ["Facing stone", "Joint", "Fallen stone"] else 1.25)
	await _frames(3)
	_site.runner.activate(thing)  # a coroutine; not awaited, the bot presses the keys
	await _pump(choice)


func _story() -> void:
	_site.runner.run_story()  # a coroutine; not awaited
	await _pump(-1)


func _mend_all() -> void:
	for child in _site.get_children():
		if child.get("action") != null and child.visible and ((child.action == "tap" and child.point == "hollow") or child.action == "look") \
				and not _site._repaired.has(child.get_instance_id()):
			_site.run_action(child)


## Presses what is on screen until the player is free again; mends the wall during the night's repair.
func _pump(choice: int) -> void:
	for i in PUMP_LIMIT:
		if _site._repair_left > 0:
			_mend_all()
		if _box.active:
			if OS.get_cmdline_user_args().has("trace") and _box._current_id != _last_dialogue:
				_last_dialogue = _box._current_id
				print("TRACE seed %d day %d %s: %s" % [int(_rng.seed), GameState.day, GameState.phase_name(), _last_dialogue])
			var runner = _box._runner
			if runner.choices.is_empty():
				_press_action("interact")
			else:
				var idx: int = _rng.randi() % runner.choices.size()
				if choice >= 0 and _box._current_id == "a3_mat":  # 0: sleep if she may, else rest; 1: rest
					var wanted := "Sleep" if choice == 0 else "Rest"
					idx = runner.choices.size() - 1
					for k in runner.choices.size():
						if runner.choices[k]["text"].begins_with(wanted):
							idx = k
							break
						if choice == 0 and runner.choices[k]["text"].begins_with("Rest"):
							idx = k
				elif _box._current_id == "a3_carve" and _rng.randf() < 0.5:
					idx = _rng.randi() % 2
				elif _box._current_id == "a3_wall_choice":
					idx = _wall_pick(runner)
				elif _box._current_id == "a3_thon_confession" and _rng.randf() < _diligence:
					idx = 1  # promise help
				_press_key(KEY_1 + idx)
		var free: bool = (not _player.frozen or GameState.is_act_over()) and _site._repair_left == 0
		_idle = _idle + 1 if (free and not _box.active) else 0
		if _idle >= (90 if GameState.is_act_over() else 3):
			_idle = 0
			return
		await _frames(1)
	_stuck = "day %d %s: action never finished" % [GameState.day, GameState.phase_name()]


## A diligent bot takes the best option it is offered, a careless one the first.
func _wall_pick(runner) -> int:
	var texts: Array = runner.choices.map(func(c: Dictionary) -> String: return c["text"])
	var wanted := ["Expose and strengthen", "Strengthen in secret", "More", "Expose"] if _rng.randf() < _diligence else ["Obey", "Expose"]
	for want: String in wanted:
		for k in texts.size():
			if texts[k].begins_with(want):
				return k
	return 0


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
