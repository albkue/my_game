extends Node
## Checks for the gameplay upgrades: feedback, the journal, the water visuals, and night stealth.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_polish.tscn

const Watchman := preload("res://scenes/world/watchman.gd")

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_sounds()
	_test_journal_logic()
	_test_sight()
	await _test_world()
	await _test_caught_at_night()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)


func _test_sounds() -> void:
	for sound in ["blip", "choice", "clue", "goal", "day", "caught", "water"]:
		Sfx.play(sound)
	_check(true, "every sound effect can be played")


func _test_journal_logic() -> void:
	_fresh()
	Journal.refresh(true)
	_check(Journal.current_goal()["id"] == "ta_som", "first goal: learn the gates from Ta Som")
	_check(Journal.tips().size() == 4 and Journal.tips().any(func(t: Dictionary) -> bool: return t["id"] == "tip_water"),
		"four everyday tips, including how the gates change the canals")
	var added: Array[String] = []
	var done: Array[String] = []
	var on_added := func(goal: Dictionary) -> void: added.append(goal["id"])
	var on_done := func(goal: Dictionary) -> void: done.append(goal["id"])
	Journal.goal_added.connect(on_added)
	Journal.goal_done.connect(on_done)
	GameState.apply("rod_quest = asked")
	_check(done.has("ta_som") and added.has("rod") and added.has("rations"), "meeting Ta Som finishes a goal and opens two")
	GameState.add_card("c1_dry_field")
	_check(added.has("dry_field") and added.has("pheap_field"), "Pheap's complaint opens her two goals")
	GameState.add_card("water_ledger")
	_check(Journal.current_goal()["id"] == "ledger_decide", "with the ledger, deciding becomes the main goal")
	Journal.goal_added.disconnect(on_added)
	Journal.goal_done.disconnect(on_done)


func _test_sight() -> void:
	var watchman := Watchman.new()
	add_child(watchman)
	watchman.position = Vector3(3, 0, 3)  # in tiles
	watchman.facing = Vector3.RIGHT
	_check(watchman.can_see(Vector3(6, 0, 3.3)), "sees straight ahead")
	_check(watchman.can_see(Vector3(6, 1.2, 3)), "height does not matter, only the ground plane")
	_check(not watchman.can_see(Vector3(0.5, 0, 3)), "does not see behind")
	_check(not watchman.can_see(Vector3(3, 0, 6)), "does not see to the side")
	_check(not watchman.can_see(Vector3(9, 0, 3)), "does not see beyond the lantern's reach")
	watchman.blocks_sight = func(p: Vector3) -> bool: return p.x > 4.4 and p.x < 5.0
	_check(not watchman.can_see(Vector3(6, 0, 3)), "a wall in between blocks sight")
	watchman.queue_free()


func _test_world() -> void:
	_fresh()
	StoryDirector.skip_all()
	var district := await _district()
	var hud: CanvasLayer = district.get_node("DayHud")
	_check(hud.goal_label.text.contains("Learn the gates from Ta Som"), "the current goal is on screen")
	_check(Journal.guidance, "guidance is on by default")
	Journal.guidance = false
	hud.refresh()
	district._update_goal_markers()
	_check(hud.hint_label.text == "", "guidance off: no hint line")
	_check(district.goal_markers.is_empty(), "guidance off: no goal markers")
	Journal.guidance = true
	hud.refresh()
	district._update_goal_markers()
	_check(hud.hint_label.text.contains("Ta Som waits"), "guidance on: the goal's hint is on screen")
	var ta_som: Node3D = district.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == "Ta Som")[0]
	_check(district.goal_markers.size() == 1 and district.goal_markers[0].position.x == ta_som.position.x,
		"guidance on: a marker floats over Ta Som, the first goal's target")
	Journal.guidance = false
	hud.refresh()
	district._update_goal_markers()
	_check(hud.hint_label.text == "" and district.goal_markers.is_empty(), "guidance off again: hint and markers gone")

	Water.set_gates([2, 0, 1])
	_check(district.canal_water[0].get_shader_parameter("flow").y > district.canal_water[2].get_shader_parameter("flow").y,
		"an open canal flows faster than a half-open one")
	_check(district.canal_water[1].get_shader_parameter("flow") == Vector2.ZERO, "a closed canal is still")
	_check(district.gate_boards[1].scale.y > district.gate_boards[0].scale.y, "a closed gate's board covers more than an open one")

	# Action-cost icons on interactables (free vs morning vs sleep vs night risk).
	var gate_wheel: Node = null
	var mat_obj: Node = null
	var town_post: Node = null
	var road_obj: Node = null
	for child in district.get_children():
		match child.get("display_name"):
			"Gate wheel": gate_wheel = child
			"Rith's mat": mat_obj = child
			"Post: town": town_post = child
			"Reservoir road": road_obj = child
	_check(gate_wheel != null and gate_wheel.prompt_badge().contains("Uses morning"), "Gate wheel prompt shows morning time-cost icon")
	_check(mat_obj != null and mat_obj.prompt_badge().contains("Sleep"), "Rith's mat prompt shows sleep badge")
	_check(town_post != null and town_post.prompt_badge() == "", "free measuring post has no time-cost badge")
	# The badges come from the people file, not from code: change the data and the prompt follows.
	var swapped: Dictionary = gate_wheel.badge
	gate_wheel.badge = {"kind": "risk"}
	_check(gate_wheel.prompt_badge().contains("Risk") and not gate_wheel.prompt_badge().contains("morning"),
		"the prompt badge is read from the thing's data")
	gate_wheel.badge = {"kind": "morning", "if": "day >= 99"}
	_check(gate_wheel.prompt_badge() == "", "a badge with a false condition shows nothing")
	gate_wheel.badge = swapped

	# Dry-canal secret: hidden culvert is revealed when East gate is closed and grants C4 in daylight.
	var culvert: Node = district._dry_east_hint
	_check(culvert != null and culvert.visible, "closing East gate reveals the hidden dry-canal culvert")
	var player: CharacterBody3D = district.player
	var box: CanvasLayer = district.get_node("DialogueBox")
	player.position = culvert.position + Vector3(0, 0, 0.7)
	await _frames(3)
	_push_key_action("interact")
	await _frames(2)
	for i in 12:
		if not box.active:
			break
		_push_key_action("interact")
		await _frames(1)
	await _frames(2)
	_check(GameState.has_card("c4_side_gate"), "inspecting the hidden dry-canal culvert grants the side-gate clue")
	Water.set_gates([1, 1, 1])
	_check(not culvert.visible, "refilling the East canal hides the dry-canal culvert again")

	# Board wrong-link feedback gives a helpful deduction hint (not just bare failure).
	GameState.add_card("c1_dry_field")
	GameState.add_card("c3_night_carts")
	var board: CanvasLayer = district.get_node("BoardPanel")
	board.select("c1_dry_field", true)
	board.select("c3_night_carts", true)
	board.link_selected()
	_check(board._message.text.contains("don't fit") and board._message.text.length() > 40,
		"board wrong-link feedback gives a helpful deduction thought")

	GameState.day = 4
	GameState.phase = 4
	_check(road_obj != null and road_obj.prompt_badge().contains("Risk"), "night clue spot shows suspicion risk badge at night")
	GameState.day = 1
	GameState.phase = 0

	var journal: CanvasLayer = district.get_node("JournalPanel")
	_push_key_action("journal")
	await _frames(2)
	_check(journal.active and district.player.frozen and journal.text.text.contains("To do"), "J opens the journal")
	_push_key_action("journal")
	await _frames(2)
	_check(not journal.active and not district.player.frozen, "J closes it again")

	_check(not district.watchmen[0].visible, "no watchmen in the daytime")
	var ambience: Node = district.ambience
	_check(ambience.current == "day", "morning sounds like water and birds")
	var bed: AudioStreamWAV = ambience._players[ambience._active].stream
	_check(bed != null and bed.loop_mode == AudioStreamWAV.LOOP_FORWARD and bed.data.size() > 0,
		"the background sound is a seamless loop")
	GameState.phase = 4
	GameState.time_changed.emit(GameState.day, 4)
	_check(ambience.current == "night", "at night it changes to crickets and frogs")
	GameState.phase = 0
	GameState.time_changed.emit(GameState.day, 0)
	district.queue_free()
	await _frames(1)


func _test_caught_at_night() -> void:
	_fresh()
	StoryDirector.skip_all()
	GameState.day = 4
	GameState.phase = 4
	var district := await _district()
	var player: CharacterBody3D = district.player
	var watchman: Node3D = district.watchmen[0]
	_check(watchman.visible, "watchmen are out at night")
	watchman.path.assign([watchman.position])  # stand still for the test
	watchman.facing = Vector3.RIGHT
	player.position = watchman.position + Vector3(2.5, 0, 0)
	var box: CanvasLayer = district.get_node("DialogueBox")
	for i in 60:
		await _frames(1)
		if box.active:
			break
	_check(box.active and box._runner.speaker == "Watchman", "standing in the light gets Rith caught")
	for i in 10:
		if not box.active:
			break
		_push_key_action("interact")
		await _frames(1)
	await _frames(2)
	_check(GameState.get_flag("virendra_suspicion") == 1, "being caught raises Virendra's suspicion")
	_check(GameState.day == 5 and GameState.phase == 0, "the night is lost: Rith wakes on day 5")
	_check(player.position.distance_to(district.tile_center(district.HOME_TILE)) < 0.05, "Rith is sent home")
	_check(not watchman.visible and not player.frozen, "morning: the watchmen are gone and Rith can move")
	district.queue_free()
	await _frames(1)


func _district() -> Node3D:
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	return district


func _push_key_action(action: String) -> void:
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
