extends Node
## Act 2, slice 3: court etiquette (the walk, the run key, day guards), reading a face, tone tags and the
## journal's words for `watched`. Real input actions and real buttons. Nothing is saved.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_act2_court.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")
const PausePanel := preload("res://scenes/ui/pause_panel.gd")
const COURT_TILE := Vector3(45.5, 0, 19.5)
const TEMPLE_TILE := Vector3(14.5, 0, 26.5)
const SERVANT_TILE := Vector3(45.5, 0, 42.5)

var _failed := false
var _district: Node3D


func _ready() -> void:
	await get_tree().process_frame
	_test_runner()
	_test_controls()
	await _test_palace()
	await _test_box()
	await _test_speed()
	await _test_guards()
	_test_journal()
	get_tree().quit(1 if _failed else 0)


func _fresh(act := 2) -> void:
	GameState.reset()
	GameState.start_act(act)
	StoryDirector.skip_all()


func _reading_data() -> Dictionary:
	return {"nodes": {
		"start": {"speaker": "Leakena", "text": "You had a visitor.", "read": {"inner": "She is not jealous. She is afraid.", "set": ["sankara_trust += 1"], "card": "b5_bird_token"},
			"choices": [
				{"text": "Just food.", "tag": "Pleasing", "next": "end"},
				{"text": "You notice a lot.", "tag": "Careful", "next": "end"},
				{"text": "Who do you tell?", "tag": "Honest", "needs": "read", "set": ["bopha_voice += 1"], "next": "second"}]},
		"second": {"speaker": "Leakena", "text": "Nobody.", "read": {"inner": "A flicker."}, "choices": [
			{"text": "Hm.", "next": "end"}, {"text": "I see.", "needs": "read", "next": "end"}]},
		"end": {"speaker": "Leakena", "text": "Goodbye."},
	}}


## The logic of reading, without any screen.
func _test_runner() -> void:
	_fresh()
	var r := Runner.new()
	r.start(_reading_data())
	_check(r.can_read() and r.choices.size() == 2 and r.read_text == "", "a line with a tell can be read; the hidden reply is not shown yet")
	r.read_face()
	_check(r.read_text == "She is not jealous. She is afraid." and r.choices.size() == 3 and r.choices[2]["read"] and r.choices[2]["tag"] == "Honest", "reading shows the thought and the hidden reply, marked")
	_check(GameState.get_flag("sankara_trust") == 1 and GameState.has_card("b5_bird_token"), "the reading's actions and card ran")
	_check(not r.can_read(), "the reading is spent")
	r.read_face()
	_check(GameState.get_flag("sankara_trust") == 1, "a second reading does nothing")
	r.choose(2)
	_check(GameState.get_flag("bopha_voice") == 1 and r.text == "Nobody.", "the revealed reply works like any other")
	_check(not r.can_read() and r.choices.size() == 1, "the next line has a tell but the conversation's reading is gone, so its hidden reply stays hidden")
	var plain := Runner.new()
	plain.start({"nodes": {"start": {"speaker": "A", "text": "x", "choices": [{"text": "a", "needs": "read"}, {"text": "b"}]}}})
	plain.read_face()
	_check(not plain.can_read() and plain.choices.size() == 1 and plain.read_text == "", "a line with no tell has nothing to read and shows no hidden reply")
	r.start(_reading_data())
	_check(r.can_read() and r.read_text == "", "a new conversation gives the reading back")


func _test_controls() -> void:
	var keys := {"run": KEY_SHIFT, "read_face": KEY_F}
	for action: String in keys:
		var has_key := false
		var has_pad := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and (event.physical_keycode == keys[action] or event.keycode == keys[action]):
				has_key = true
			if event is InputEventJoypadButton and event.button_index == (JOY_BUTTON_B if action == "run" else JOY_BUTTON_X):
				has_pad = true
		_check(has_key and has_pad, "%s is bound to the keyboard and the pad" % action)
	_check(Controls.glyph("read_face") != "", "the Read-face prompt has a label to show")
	_fresh(1)
	var early: CanvasLayer = PausePanel.new()
	add_child(early)
	_check(not early.rebind_buttons.has("run") and early.rebind_buttons.has("interact"), "before Act 2 the pause menu lists no court keys")
	early.queue_free()
	_fresh(2)
	var court: CanvasLayer = PausePanel.new()
	add_child(court)
	_check(court.rebind_buttons.has("run") and court.rebind_buttons.has("read_face"), "from Act 2 the pause menu can rebind Run and Read face")
	court.queue_free()


func _test_palace() -> void:
	_fresh()
	_district = load("res://scenes/world/palace_district.tscn").instantiate()
	add_child(_district)
	await get_tree().process_frame
	await get_tree().process_frame
	_district.player.camera_yaw = 0.0


## The real dialogue box: the prompt, the F key, the hidden reply and the tone icons.
func _test_box() -> void:
	_fresh()
	var box: CanvasLayer = _district.dialogue_box
	_district.player.frozen = true
	box.play_data(_reading_data())
	await _frames(2)
	_check(box.active and box._read_prompt.visible and box._read_prompt.text.contains("Read face (F)"), "the box shows 'Read face (F)' on a line with a tell")
	_check(box._choice_box.get_child_count() == 2 and not box._read_text.visible, "two replies show, no reading yet")
	_check(box._choice_box.get_child(0).text.contains("🪶") and box._choice_box.get_child(0).text.contains("[Pleasing]"), "a court reply carries its tone icon and tag in Act 2")
	_push_action("read_face")
	await _frames(2)
	_check(box._read_text.visible and box._read_text.text.contains("She is not jealous"), "pressing the Read-face action shows the thought")
	_check(box._choice_box.get_child_count() == 3 and box._choice_box.get_child(2).text.contains("👁") and box._choice_box.get_child(2).text.contains("✋"), "the hidden reply appears, marked with an eye and its tone")
	_check(box._read_prompt.text == "Face read", "the prompt now says the face is read")
	_push_action("read_face")
	await _frames(2)
	_check(GameState.get_flag("sankara_trust") == 1, "pressing it again changes nothing")
	var key := InputEventKey.new()
	key.keycode = KEY_3
	key.pressed = true
	get_tree().root.push_input(key)
	await _frames(3)
	_check(GameState.get_flag("bopha_voice") == 1 and box._runner.text == "Nobody.", "choosing the revealed reply with the number key works")
	for i in 12:
		if not box.active:
			break
		if box._runner.choices.is_empty():
			_push_action("interact")
		else:
			_key(KEY_1)
		await _frames(2)
	_check(not box.active, "the conversation ends")
	# In Act 1 the same tags show as plain words (the court's icons belong to Act 2).
	GameState.start_act(1)
	box.play_data({"nodes": {"start": {"speaker": "Ta Som", "text": "Well?", "choices": [{"text": "Yes.", "tag": "Honest"}]}}})
	await _frames(2)
	var plain: String = box._choice_box.get_child(0).text
	_check(plain == "1. [Honest] Yes.", "Act 1 shows the tag as a plain word (%s)" % plain)
	_key(KEY_1)
	await _frames(3)
	_check(not box.active, "and that conversation ends too")
	GameState.start_act(2)
	_district.player.frozen = false


func _hold(actions: Array, on: bool) -> void:
	for action: String in actions:
		if on:
			Input.action_press(action)
		else:
			Input.action_release(action)


## Speed in tiles per second after settling: the walk at court, the run, and free movement elsewhere.
func _measure(at: Vector3, run: bool) -> float:
	_district.player.position = at
	_district.player.snap_camera()
	_hold(["ui_right"], true)
	_hold(["run"], run)
	for i in 25:
		await get_tree().physics_frame
	var speed: float = _district.player.velocity.length()
	_hold(["ui_right", "run"], false)
	await get_tree().physics_frame
	return speed


func _test_speed() -> void:
	_fresh()
	_district.player.frozen = false
	var walk := await _measure(COURT_TILE, false)
	_check(absf(walk - 2.6) < 0.2, "at court Bopha walks at 2.6 tiles a second (%.2f)" % walk)
	var run := await _measure(COURT_TILE, true)
	_check(absf(run - 5.0) < 0.2, "with the run key held she runs at 5.0 (%.2f)" % run)
	var temple := await _measure(TEMPLE_TILE, false)
	_check(absf(temple - 5.0) < 0.2, "in the temple she needs no run key (%.2f)" % temple)
	var servant := await _measure(SERVANT_TILE, false)
	_check(absf(servant - 5.0) < 0.2, "among the servants she moves freely (%.2f)" % servant)
	_district.player.position = COURT_TILE
	_district.player.velocity = Vector3(2.6, 0, 0)
	_check(not _district._is_running(), "a walk at court is not running")
	_district.player.velocity = Vector3(5.0, 0, 0)
	_check(_district._is_running(), "a run at court is running")
	_district.player.position = TEMPLE_TILE
	_check(not _district._is_running(), "the same speed in the temple is not running")
	_district.player.velocity = Vector3.ZERO


func _guard_at(guard: Node3D, tile: Vector3) -> void:
	guard.position = tile
	var post: Array[Vector3] = [tile, tile + Vector3(0.05, 0, 0)]  # holds its post, looking east
	guard.path = post
	guard.facing = Vector3.RIGHT
	guard.alert = 0.0


## A day guard counts a dancer who runs in his sight, once a phase, and a dancer who walks not at all.
func _test_guards() -> void:
	_fresh()
	var day_guards: Array = _district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("kind") == "day")
	_check(day_guards.size() == 4 and day_guards.all(func(w: Node3D) -> bool: return w.visible and w.view_distance > 5.0), "four day guards stand in the morning, seeing farther than a lantern")
	var guard: Node3D = day_guards[0]
	for other: Node3D in day_guards.slice(1):
		other.visible = false
	_guard_at(guard, Vector3(38.5, 0, 20.5))
	_district.player.frozen = false
	GameState.set_flag("watched", 0)
	# Walking in plain sight.
	_district.player.position = Vector3(40.0, 0, 20.5)
	_hold(["ui_right"], true)
	for i in 50:
		await get_tree().physics_frame
	_hold(["ui_right"], false)
	_check(GameState.get_flag("watched") == 0, "walking past a day guard costs nothing")
	# Running in plain sight.
	_guard_at(guard, Vector3(38.5, 0, 20.5))
	_district.player.position = Vector3(40.0, 0, 20.5)
	_hold(["ui_right", "run"], true)
	for i in 50:
		await get_tree().physics_frame
	_hold(["ui_right", "run"], false)
	_check(GameState.get_flag("watched") == 1, "running past a day guard costs watched +1 (%d)" % GameState.get_flag("watched"))
	# Again in the same phase: nothing more.
	_guard_at(guard, Vector3(38.5, 0, 20.5))
	_district.player.position = Vector3(40.0, 0, 20.5)
	_hold(["ui_right", "run"], true)
	for i in 50:
		await get_tree().physics_frame
	_hold(["ui_right", "run"], false)
	_check(GameState.get_flag("watched") == 1, "a second run in the same phase costs nothing more")
	# The next phase: it counts again.
	GameState.spend_phases(1)
	_guard_at(guard, Vector3(38.5, 0, 20.5))
	_district.player.position = Vector3(40.0, 0, 20.5)
	_hold(["ui_right", "run"], true)
	for i in 50:
		await get_tree().physics_frame
	_hold(["ui_right", "run"], false)
	_check(GameState.get_flag("watched") == 2, "the next phase it counts again (%d)" % GameState.get_flag("watched"))
	# Out of his sight.
	GameState.spend_phases(1)
	_guard_at(guard, Vector3(38.5, 0, 20.5))
	guard.facing = Vector3.LEFT
	_district.player.position = Vector3(40.0, 0, 20.5)
	_hold(["ui_right", "run"], true)
	for i in 30:
		await get_tree().physics_frame
	_hold(["ui_right", "run"], false)
	_check(GameState.get_flag("watched") == 2, "a guard looking the other way sees nothing")
	# Night: the day guards are gone.
	GameState.set_phase(4)
	_check(not guard.visible, "at night the day guards are gone")
	GameState.set_phase(0)
	_check(guard.visible, "and back in the morning")


func _test_journal() -> void:
	_fresh()
	Journal.refresh(true)
	var hints := func() -> Array: return Journal.tips().map(func(t: Dictionary) -> String: return t["hint"])
	_check(hints.call().size() == 2 and not hints.call().any(func(h: String) -> bool: return h.contains("looking at you")), "at watched 0 the journal has the keys and the manners, no watching")
	for level in [[1, "Someone is looking at you."], [3, "You are being followed."], [5, "Lord Virendra's men are waiting for you."]]:
		GameState.set_flag("watched", level[0])
		var found: Array = hints.call().filter(func(h: String) -> bool: return h == level[1])
		_check(found.size() == 1 and hints.call().size() == 3, "at watched %d the journal says '%s' and only that" % [level[0], level[1]])


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	get_tree().root.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
