extends Node
## M6 checks: story events fire by day, phase and flags; choices in them set flags; the ledger
## choice happens before the act ends.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_m6_events.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_director()
	_test_event_dialogues()
	await _test_world_event()
	await _test_ledger_before_act_end()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)
	GameState.systems["story"] = {"done": ["beat_ritual"]}  # the day 1 beat has its own test (test_act1_gates)


func _test_director() -> void:
	_fresh()
	_check(StoryDirector.take_next_due().is_empty(), "nothing is due on the morning of day 1")
	GameState.day = 2
	GameState.phase = 1
	_check(StoryDirector.take_next_due().is_empty(), "Pheap's complaint is not due before the afternoon")
	GameState.phase = 2
	_check(StoryDirector.take_next_due()["id"] == "pheap_complaint", "Pheap comes on the afternoon of day 2")
	_check(StoryDirector.take_next_due().is_empty(), "an event fires only once")

	_fresh()
	GameState.apply("trust_farmers = 1")  # Rith already spoke with Pheap in her field
	GameState.day = 5
	_check(StoryDirector.take_next_due()["id"] == "kosal_visit", "Pheap's event is skipped when its condition is false")
	_check(StoryDirector.take_next_due()["id"] == "virendra_visit", "late events still fire, in order (slept through day 3 and 4)")
	_check(StoryDirector.take_next_due().is_empty(), "nothing else is due on day 5")

	_fresh()
	StoryDirector.skip_all(["old_channels"])
	GameState.day = 9
	GameState.phase = 2
	_check(StoryDirector.take_next_due().is_empty(), "Ta Som's old channels need ta_som_bond >= 2")


func _test_event_dialogues() -> void:
	_fresh()
	var r := _start("dara_day7")
	_until_choices(r)
	_check(r.choices.size() == 2, "Dara: the reassuring choice is hidden without the crew's trust")
	r.choose(0)
	_check(GameState.has_card("c6_sale_order") and GameState.get_flag("dara_state") == "fled"
		and GameState.get_flag("virendra_suspicion") == 2, "threatening Dara: sale order, he flees, suspicion +2")

	_fresh()
	GameState.apply("trust_crew = 2")
	r = _start("dara_day7")
	_until_choices(r)
	_check(r.choices.size() == 3, "Dara: with the crew's trust Rith can offer a hiding place")
	r.choose(1)
	_check(GameState.get_flag("dara_state") == "witness", "reassuring Dara makes him a witness")

	# Ta Som can offer the hiding place too (design: trust_crew >= 2 or ta_som_bond >= 2).
	_fresh()
	GameState.apply("ta_som_bond = 2")
	r = _start("dara_day7")
	_until_choices(r)
	_check(r.choices.size() == 3, "Dara: Ta Som's trust also lets Rith offer a hiding place")
	r.choose(1)
	_check(GameState.get_flag("dara_state") == "witness", "reassuring Dara with Ta Som's help makes him a witness")
	_fresh()
	GameState.apply("ta_som_bond = 1")
	GameState.apply("trust_crew = 1")
	r = _start("dara_day7")
	_until_choices(r)
	_check(r.choices.size() == 2, "Dara: with too little trust from both, there is no hiding place to offer")

	_fresh()
	r = _start("virendra_day8")
	_until_choices(r)
	r.choose(0)
	_check(GameState.get_flag("rith_signed") and GameState.get_flag("rith_promoted"), "signing the record: promoted and signed")

	_fresh()
	r = _start("ledger_day10")
	while not r.finished:
		r.advance()
	_check(GameState.get_flag("ledger_state") == "missed", "without the ledger card the ledger is missed")
	GameState.add_card("water_ledger")
	r = _start("ledger_day10")
	_until_choices(r)
	r.choose(2)
	_check(GameState.get_flag("ledger_state") == "passed", "with the ledger, giving it to Bopha sets passed")


func _test_world_event() -> void:
	_fresh()
	StoryDirector.skip_all(["virendra_visit"])
	GameState.day = 4
	GameState.phase = 1
	var district := await _district()
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	await _use(district, player, "Sambath")
	await _answer(box, 3)  # "I'll ask": still uses the midday -> afternoon, Virendra arrives
	await _frames(2)
	_check(box.active and box._runner.speaker == "Lord Virendra", "on day 4 afternoon Lord Virendra arrives on his own")
	_check(player.frozen, "Rith cannot walk away during the visit")
	await _answer(box, 1)
	_check(GameState.get_flag("virendra_suspicion") == 1, "telling him about the numbers raises his suspicion")
	_check(not player.frozen and not box.active, "after the visit Rith can move again")
	district.queue_free()
	await _frames(1)


func _test_ledger_before_act_end() -> void:
	_fresh()
	StoryDirector.skip_all(["ledger_choice"])
	GameState.add_card("water_ledger")
	GameState.day = 10
	GameState.phase = 4
	var district := await _district()
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var hud: CanvasLayer = district.get_node("DayHud")
	await _use(district, player, "Rith's mat")
	await _answer(box, 1)  # sleep: the days are over
	await _frames(2)
	_check(box.active and box._runner.text.begins_with("It's all here"), "the ledger choice comes before the act ends, even if Rith sleeps")
	_check(not hud.end_panel.visible, "no end screen while the choice is open")
	await _answer(box, 2)
	_check(GameState.get_flag("ledger_state") == "kept", "keeping the ledger sets kept")
	await _answer(box, 1)  # hide it with Ta Som
	_check(hud.end_panel.visible and player.frozen, "then the act ends")
	district.queue_free()
	await _frames(1)


func _start(dialogue_id: String) -> Runner:
	var r := Runner.new()
	r.start(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % dialogue_id)))
	return r


func _until_choices(r: Runner) -> void:
	while r.choices.is_empty() and not r.finished:
		r.advance()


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


## Press through dialogue, including events that follow on their own. At the first choice pick
## `pick` (1-3); stop at the next choice after that, or when no dialogue is open any more.
func _answer(box: CanvasLayer, pick: int) -> void:
	var picked := false
	for i in 40:
		if not box.active:
			break
		if box._runner.choices.is_empty():
			_push_action("interact")
		elif not picked:
			var key := InputEventKey.new()
			key.keycode = KEY_1 + pick - 1
			key.pressed = true
			get_tree().root.push_input(key)
			picked = true
		else:
			return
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
