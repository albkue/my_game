extends Node
## Checks for the Act 1 parts added after M7: suspicion consequences (room search, transfer), where a
## kept ledger is hidden, and the side quests (Pheap's field, the measuring rod, over the wall).
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_act1_extras.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_water_condition()
	_test_room_search()
	_test_hiding_place()
	_test_pheap_field()
	_test_measuring_rod()
	_test_over_the_wall()
	_test_old_channels_crew()
	await _test_transfer()
	await _test_suspicion_cues()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)


func _test_water_condition() -> void:
	_fresh()
	Water.state()["levels"]["field"] = 8
	_check(GameState.check("water.field >= 8") and not GameState.check("water.moat >= 8"), "conditions can read water levels")


## The room is searched the night suspicion reaches 3 and Rith finds it the next morning, on any day.
func _test_room_search() -> void:
	_fresh()
	StoryDirector.skip_all(["room_search"])
	GameState.apply("virendra_suspicion = 2")
	GameState.day = 4
	GameState.phase = 2
	_check(StoryDirector.take_next_due().is_empty(), "suspicion 2: no search")
	GameState.apply("virendra_suspicion = 3")
	_check(StoryDirector.take_next_due().is_empty(), "suspicion 3 in the afternoon: the search waits for the night")
	GameState.phase = 4
	_check(StoryDirector.take_next_due().is_empty(), "still not on the same day, even at night")
	_check(GameState.to_dict()["systems"]["story"]["armed"]["room_search"] == 4, "the day the search was armed is saved with the game")
	GameState.sleep()
	var event := StoryDirector.take_next_due()
	_check(not event.is_empty() and event["id"] == "room_search", "the next morning Rith finds his room searched (day 5, not day 9)")
	_check(StoryDirector.take_next_due().is_empty(), "the search happens once")


func _test_hiding_place() -> void:
	var cases := [[0, 0, "ta_som"], [1, 0, "mae_srey"], [2, 0, "room"], [2, 3, "lost"]]
	for case in cases:
		_fresh()
		GameState.add_card("water_ledger")
		GameState.apply("virendra_suspicion = %d" % case[1])
		var r := _start("ledger_day10")
		_until_choices(r)
		r.choose(1)  # keep it
		r.choose(case[0])  # where
		_finish(r)
		_check(GameState.get_flag("ledger_hidden_with") == case[2],
			"kept ledger, place %d, suspicion %d -> %s" % [case[0], case[1], GameState.get_flag("ledger_hidden_with")])


func _test_pheap_field() -> void:
	_fresh()
	var r := _start("pheap_day2")
	_until_choices(r)
	r.choose(0)
	_finish(r)
	_check(GameState.get_flag("trust_farmers") == 1, "Pheap: promised (trust 1)")
	r = _start("pheap_day2")
	_check(r.text.begins_with("Today, you said"), "with a dry field she is still waiting")
	Water.state()["levels"]["field"] = 8
	r = _start("pheap_day2")
	_finish(r)
	_check(GameState.get_flag("pheap_field_done") and GameState.get_flag("trust_farmers") == 3, "a wet field finishes the quest: trust +2")
	r = _start("pheap_day2")
	_finish(r)
	_check(GameState.get_flag("trust_farmers") == 3 and r.finished, "the reward is given only once")


func _test_measuring_rod() -> void:
	_fresh()
	_finish(_start("ta_som_day1"))
	_check(GameState.get_flag("rod_quest") == "asked", "after the lesson Ta Som asks about his rod")
	var r := _start("trader")
	_until_choices(r)
	r.choose(0)
	_finish(r)
	_check(GameState.get_flag("rod_quest") == "found", "the market trader sells it back")
	_finish(_start("ta_som_day1"))
	_check(GameState.get_flag("rod_quest") == "returned" and GameState.get_flag("ta_som_bond") == 2, "Ta Som gets it back: bond 2")
	StoryDirector.skip_all(["old_channels"])
	GameState.day = 9
	GameState.phase = 2
	var event := StoryDirector.take_next_due()
	_check(not event.is_empty() and event["id"] == "old_channels", "with bond 2 Ta Som shows the old channels on day 9")
	_finish(_start("ta_som_day9"))
	_check(GameState.get_flag("knows_old_channels"), "Rith now knows the old channels")


## Second way to learn the old channels: Sambath, if the crew trusts Rith (trust_crew >= 3) and Ta Som did not.
func _test_old_channels_crew() -> void:
	_fresh()
	StoryDirector.skip_all(["old_channels", "old_channels_crew"])
	GameState.apply("trust_crew = 2")
	GameState.day = 9
	GameState.phase = 2
	_check(StoryDirector.take_next_due().is_empty(), "crew trust 2 and no bond with Ta Som: nobody shows the channels")
	_fresh()
	StoryDirector.skip_all(["old_channels", "old_channels_crew"])
	GameState.apply("trust_crew = 3")
	GameState.day = 9
	GameState.phase = 2
	var event := StoryDirector.take_next_due()
	_check(not event.is_empty() and event["id"] == "old_channels_crew", "crew trust 3: Sambath shows Rith the channels")
	_finish(_start(event["dialogue"]))
	_check(GameState.get_flag("knows_old_channels"), "Rith knows the old channels through the crew")
	_fresh()
	StoryDirector.skip_all(["old_channels", "old_channels_crew"])
	GameState.apply("trust_crew = 3")
	GameState.apply("ta_som_bond = 2")
	GameState.day = 9
	GameState.phase = 2
	event = StoryDirector.take_next_due()
	_check(event["id"] == "old_channels", "with both, Ta Som shows him first")
	_finish(_start(event["dialogue"]))
	_check(StoryDirector.take_next_due().is_empty(), "and Sambath has nothing left to show")


func _test_over_the_wall() -> void:
	_fresh()
	GameState.day = 5
	_finish(_start("estate_wall"))
	_check(not GameState.has_card("c7_green_gardens"), "without Chenda there is no way over the wall")
	var r := _start("chenda_market")
	var lines := _finish(r)
	_check(GameState.get_flag("wall_invited") and not lines.has("Nothing. A fisherman I met. He left."), "Chenda shows Rith the tree")
	r = _start("estate_wall")
	_finish(r)
	_check(GameState.has_card("c7_green_gardens") and GameState.get_flag("chenda_rith_bond") == 1 and r.time_spent == 1,
		"over the wall with Chenda: green gardens clue, bond +1, one phase")

	# The climb costs +1 suspicion only if Virendra's people are already watching (suspicion >= 2).
	for suspicion in [1, 2]:
		_fresh()
		GameState.day = 5
		GameState.phase = 1
		GameState.apply("wall_invited = true")
		GameState.apply("virendra_suspicion = %d" % suspicion)
		_finish(_start("estate_wall"))
		_check(GameState.has_card("c7_green_gardens") and GameState.get_flag("virendra_suspicion") == (3 if suspicion == 2 else 1),
			"over the wall at suspicion %d: suspicion becomes %d" % [suspicion, 3 if suspicion == 2 else 1])

	_fresh()
	GameState.day = 5
	GameState.apply("prologue_helped_indra = true")
	lines = _finish(_start("chenda_market"))
	_check(lines.has("Nothing. A fisherman I met. He left."), "if Chenda helped Indra, she watches the guards")


func _test_transfer() -> void:
	_fresh()
	StoryDirector.skip_all(["transfer", "ledger_choice"])
	GameState.add_card("water_ledger")
	GameState.apply("virendra_suspicion = 4")
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var hud: CanvasLayer = district.get_node("DayHud")
	for child in district.get_children():
		if child.get("display_name") == "Sambath":
			player.position = child.position + Vector3(0, 0, 1.25)
	await _frames(3)
	_push_action("interact")
	await _frames(2)
	var speakers := await _answer(box, 2)  # argue with the clerks: suspicion 5
	_check(GameState.get_flag("virendra_suspicion") == 5 and not speakers.has("Steward Heng") and not GameState.is_act_over(),
		"suspicion 5: no transfer at once, Rith keeps the rest of the day and the night")
	GameState.sleep()
	district.runner.run_story()  # a coroutine; the order is a dialogue, so press through it
	await _frames(2)
	speakers = await _answer(box, 1)
	_check(speakers.has("Steward Heng"), "at the next dawn Steward Heng brings a transfer order")
	_check(GameState.is_act_over() and GameState.day == GameState.days_in_act() + 1, "the act ends early: on day 1 the clock jumps past day 10")
	_check(GameState.get_flag("ledger_state") == "kept" and GameState.get_flag("ledger_hidden_with") == "none",
		"Rith takes the ledger with him")
	_check(hud.end_panel.visible and hud._end_label.text.contains("sent away"), "the end screen says he was sent away")
	_check(not speakers.has("Lord Virendra"), "the day 10 ledger choice never comes")
	district.queue_free()
	await _frames(1)


## Suspicion shows through people: Heng from 2, a clerk from 3, a cold Heng and a cold Virendra at 4.
func _test_suspicion_cues() -> void:
	_fresh()
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var heng := _thing(district, "Steward Heng")
	var clerk := _thing(district, "Clerk")
	_check(not heng.visible and not clerk.visible, "suspicion 0: neither Heng nor the clerk is there")
	_check(heng.collision_layer == 0, "a person who is not there is not solid either")
	GameState.apply("virendra_suspicion = 1")
	_check(not heng.visible, "suspicion 1: still no Heng")
	GameState.apply("virendra_suspicion = 2")
	_check(heng.visible and heng.collision_layer == 1 and not clerk.visible, "suspicion 2: Heng stands in the yard, no clerk yet")
	_check(_finish(_start("heng_watching"))[0].contains("passing by"), "at 2 Heng says he is only passing by")
	GameState.apply("virendra_suspicion = 3")
	_check(clerk.visible, "suspicion 3: a clerk keeps watch near Rith's house")
	_check(_finish(_start("heng_watching"))[0].contains("A clerk will check"), "at 3 Heng warns of another check")
	GameState.apply("virendra_suspicion = 4")
	_check(_finish(_start("heng_watching"))[0].contains("no longer asks"), "at 4 Heng is cold")
	_check(_start("virendra_day8").text.contains("No tea today"), "at 4 Virendra greets Rith without tea on day 8")
	GameState.apply("virendra_suspicion = 3")
	_check(_start("virendra_day8").text.contains("Tea?"), "below 4 Virendra offers tea")
	district.queue_free()
	await _frames(1)


func _thing(district: Node, who: String) -> Node:
	for child in district.get_children():
		if child.get("display_name") == who:
			return child
	return null


## Press through dialogue (including what follows on its own); pick `pick` at the first choice.
## Returns every speaker seen.
func _answer(box: CanvasLayer, pick: int) -> Array:
	var speakers := []
	var picked := false
	for i in 60:
		if not box.active:
			break
		if not speakers.has(box._runner.speaker):
			speakers.append(box._runner.speaker)
		if box._runner.choices.is_empty() or picked:
			_push_action("interact")
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_1 + pick - 1
			key.pressed = true
			get_tree().root.push_input(key)
			picked = true
		await _frames(1)
	return speakers


func _start(dialogue_id: String) -> Runner:
	var r := Runner.new()
	r.start(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % dialogue_id)))
	return r


func _until_choices(r: Runner) -> void:
	while r.choices.is_empty() and not r.finished:
		r.advance()


## Advance to the end (no choices expected); returns the lines shown.
func _finish(r: Runner) -> Array[String]:
	var lines: Array[String] = []
	while not r.finished and r.choices.is_empty():
		lines.append(r.text)
		r.advance()
	return lines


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
