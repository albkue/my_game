extends Node
## M3 checks: phases advance, choices that matter use up a phase, sleeping, and the act ending.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_m3_day_cycle.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var _failed := false
var _ended_act := -1


func _ready() -> void:
	await get_tree().process_frame
	GameState.act_ended.connect(func(act: int) -> void: _ended_act = act)
	_test_clock()
	_test_dialogue_time()
	await _test_world()
	get_tree().quit(1 if _failed else 0)


func _test_clock() -> void:
	GameState.reset()
	GameState.start_act(1)
	_check(GameState.day == 1 and GameState.phase_name() == "Morning", "act 1 starts on day 1, morning")
	_check(GameState.days_in_act() == 10, "act 1 has 10 days")
	GameState.spend_phases(1)
	_check(GameState.phase_name() == "Midday", "one phase: morning -> midday")
	GameState.spend_phases(4)
	_check(GameState.day == 2 and GameState.phase == 0, "past night rolls over to the next morning")
	GameState.spend_phases(7)
	_check(GameState.day == 3 and GameState.phase_name() == "Afternoon", "7 phases: day 2 morning -> day 3 afternoon")
	GameState.sleep()
	_check(GameState.day == 4 and GameState.phase == 0, "sleeping skips to the next morning")

	_ended_act = -1
	GameState.day = 10
	GameState.phase = 4
	GameState.spend_phases(1)
	_check(GameState.is_act_over() and _ended_act == 1, "the night of day 10 ends act 1")
	GameState.spend_phases(3)
	GameState.sleep()
	_check(GameState.day == 11, "time stops once the act is over")


func _test_dialogue_time() -> void:
	GameState.reset()
	var r := Runner.new()
	r.start(_load("pheap_day2"))
	while r.choices.is_empty():
		r.advance()
	r.choose(0)
	_check(r.time_spent == 1 and not r.sleeps, "Pheap's choice uses one phase")
	r.start(_load("mae_srey_day5"))
	while not r.finished:
		r.advance()
	_check(r.time_spent == 0, "small talk with Mae Srey is free")
	r.start(_load("rith_mat"))
	r.choose(0)
	_check(r.sleeps, "'Sleep until morning' asks to sleep")
	r.start(_load("rith_mat"))
	r.choose(1)
	_check(not r.sleeps and r.time_spent == 0, "'Not yet' costs nothing")
	# From Midday the mat also offers to rest until nightfall, so Night can be reached (night clues).
	for left in [[1, 3], [2, 2], [3, 1]]:
		GameState.phase = left[0]
		r.start(_load("rith_mat"))
		r.choose(1)
		_check(r.time_spent == left[1] and not r.sleeps, "phase %d: 'Rest until nightfall' uses %d phase(s)" % [left[0], left[1]])
		GameState.spend_phases(r.time_spent)
		_check(GameState.phase_name() == "Night" and GameState.day == 1, "phase %d: rest ends at night, same day" % left[0])
	GameState.phase = 0
	r.start(_load("rith_mat"))
	_check(r.choices.size() == 2, "in the morning there is no rest option (the gates come first)")


func _test_world() -> void:
	GameState.reset()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var hud: CanvasLayer = district.get_node("DayHud")
	_check(GameState.act == 1 and hud.time_label.text.contains("Day 1 of 10 · Morning"), "HUD shows act 1, day 1, morning")

	await _talk(district, player, box, "Pheap", 1)
	_check(GameState.phase_name() == "Midday", "choosing with Pheap moves time to midday")
	_check(hud.time_label.text.contains("Midday"), "HUD follows the clock")

	await _talk(district, player, box, "Mae Srey", 0)
	_check(GameState.phase_name() == "Midday", "talking to Mae Srey does not use time")

	await _talk(district, player, box, "Rith's mat", 1)
	_check(GameState.day == 2 and GameState.phase == 0, "sleeping on the mat starts day 2")
	_check(district.light_target == district.PHASE_LIGHT[0], "lighting moves to the morning")

	StoryDirector.skip_all()  # this check is about the clock, not the story
	GameState.day = 10
	GameState.phase = 4
	district._update_light()
	await _talk(district, player, box, "Sambath", 1)
	_check(GameState.is_act_over() and player.frozen, "a choice on the last night ends the act and stops Rith")
	_check(hud.end_panel.visible, "the end-of-act screen is shown")
	district.queue_free()


## Walk up to someone, open the dialogue, press through it, picking choice `pick` (1-3) if asked.
func _talk(district: Node, player: CharacterBody3D, box: CanvasLayer, who: String, pick: int) -> void:
	var target: Node3D = null
	for child in district.get_children():
		if child.get("display_name") == who:
			target = child
	player.position = target.position + Vector3(0, 0, 1.25)
	await _frames(3)
	_push_action("interact")
	await _frames(1)
	for i in 30:
		if not box.active:
			break
		if box._runner.choices.is_empty():
			_push_action("interact")
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_1 + pick - 1
			key.pressed = true
			get_tree().root.push_input(key)
		await _frames(1)
	await _frames(1)


func _load(dialogue_id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % dialogue_id))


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
