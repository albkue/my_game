extends Node
## Act 0 (the prologue): the prompt policy, the choice lock, carrying, the nudge ladder, the hazards and
## three complete runs of the river district through the real scene and real input (helped, reported
## and walked away), checking beats, flags, cards, items and the start of Act 1. Nothing touches the
## player's save or settings: the settings file is a temporary one that is deleted afterwards.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_act0.tscn

const DayHud := preload("res://scenes/ui/day_hud.gd")
const DialogueBox := preload("res://scenes/ui/dialogue_box.gd")
const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const SETTINGS := "user://test_act0_settings.cfg"

var _failed := false
var _district: Node3D
var _player: CharacterBody3D
var _box: CanvasLayer
var _runner: Node
var _hud: CanvasLayer
var _effects: Array = []
var _received: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	Tutorial.settings_path = SETTINGS
	Tutorial.hints_enabled = true
	Tutorial.act0_completed = false
	_test_controls()
	_test_carry()
	_test_prompt_policy()
	await _test_hud_modes()
	await _test_choice_lock()
	await _test_nudge_ladder()
	await _test_dog()
	await _test_guard()
	await _test_pause_and_toasts()
	await _test_title()
	await _test_run("helped")
	await _test_run("reported")
	await _test_run("walked")
	await _test_continue()
	DirAccess.remove_absolute(SETTINGS)
	Tutorial.settings_path = "user://settings.cfg"
	Tutorial.skip_waits = false
	get_tree().quit(1 if _failed else 0)


func _fresh(act := 0) -> void:
	GameState.reset()
	GameState.start_act(act)
	Tutorial.hints_enabled = true
	Tutorial.skip_waits = false


# ---------------------------------------------------------------- foundations

func _test_controls() -> void:
	_check(_bound("interact", KEY_E) and _bound_pad("interact", JOY_BUTTON_A), "interact is bound to E and to the pad's A")
	_check(_bound("journal", KEY_J) and _bound_pad("journal", JOY_BUTTON_Y), "the journal is bound to J and to the pad's Y")
	Controls.last_device = "keyboard"
	_check(Controls.glyph("interact") == "E" and Controls.glyph("journal") == "J", "prompts read the keys from the InputMap")
	Controls.last_device = "pad"
	_check(Controls.glyph("interact") == "A" and Controls.glyph("journal") == "Y", "on a pad the same prompts show the pad's buttons")
	Controls.last_device = "keyboard"
	var old: InputEvent = InputMap.action_get_events("interact")[0]
	var rebound := InputEventKey.new()
	rebound.physical_keycode = KEY_F
	InputMap.action_erase_event("interact", old)
	InputMap.action_add_event("interact", rebound)
	_check(Controls.glyph("interact") == "F", "a rebound key shows as the new key")
	InputMap.action_erase_event("interact", rebound)
	InputMap.action_add_event("interact", old)
	Controls.last_device = "keyboard"


func _bound(action: String, key: Key) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == key)


func _bound_pad(action: String, button: JoyButton) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton and e.button_index == button)


func _test_carry() -> void:
	_fresh()
	var seen: Array[String] = []
	var on_received := func(item_id: String) -> void: seen.append(item_id)
	Carry.received.connect(on_received)
	_check(Carry.speed_factor() == 1.0 and not Carry.has("basket"), "nothing carried: normal speed")
	GameState.apply("has.basket = true")
	_check(Carry.held() == "basket" and is_equal_approx(Carry.speed_factor(), 0.8) and GameState.check("has.basket == true"),
		"a basket fills both hands and slows the walk to 0.8")
	GameState.apply("has.cloth = true")
	_check(Carry.has("cloth") and Carry.held() == "basket" and seen == ["cloth"], "small things go in the bag and announce when handed over")
	GameState.apply("has.basket = false")
	_check(not Carry.has("basket") and Carry.speed_factor() == 1.0 and GameState.check("has.basket == false"), "putting the basket down frees the hands")
	var saved := GameState.to_dict()
	GameState.reset()
	GameState.from_dict(saved)
	_check(Carry.has("cloth"), "what is carried is saved with the game")
	Carry.received.disconnect(on_received)


func _test_prompt_policy() -> void:
	_fresh()
	Tutorial.jump_to("b1_waking")
	_check(Tutorial.is_active() and not Tutorial.glyph_allowed("interact"), "no glyph where the beat does not allow one")
	Tutorial.jump_to("b3a_basket")
	_check(Tutorial.glyph_allowed("interact") and Tutorial.prompt_text("Basket", "") == "[E] Basket", "the first pickable object shows [E] Basket")
	Tutorial.report("interacted", "Basket")
	_check(not Tutorial.glyph_allowed("interact") and Tutorial.prompt_text("Basket", "") == "Basket", "after the first use only the name is shown")
	Tutorial.offer_interact(true)
	_check(Tutorial.current_glyph() == "", "a learned key gets no card again")
	_fresh()
	Tutorial.jump_to("b3a_basket")
	Tutorial.offer_interact(true)
	_check(Tutorial.current_glyph() == "interact", "the Use card shows when the basket is in reach")
	Tutorial.offer_interact(false)
	_check(Tutorial.current_glyph() == "", "and goes when she steps away")
	Tutorial.report("interacted", "Basket")
	Tutorial.jump_to("b9a_collect")
	_check(not Tutorial.glyph_allowed("interact"), "a glyph that was used never comes back, even where a beat allows it")
	var shown: Array[String] = []
	var on_glyph := func(verb: String) -> void: shown.append(verb)
	Tutorial.glyph_changed.connect(on_glyph)
	Tutorial.request_glyph("move")
	Tutorial.request_glyph("look")
	_check(shown == ["move"] and Tutorial.current_glyph() == "move", "one glyph at a time: a second waits")
	Tutorial.mark_used("move")
	_check(shown == ["move", ""] and not Tutorial.glyph_allowed_by_ladder("move"), "the glyph goes the moment the action is done")
	Tutorial.request_glyph("look")
	_check(Tutorial.current_glyph() == "look", "then the next one may show")
	Tutorial.mark_used("look")
	Tutorial.glyph_changed.disconnect(on_glyph)
	# The hint lines under a dialogue: two lines and the first choice only.
	_fresh()
	Tutorial.jump_to("b5a_yay_mom")
	var hints: Array[String] = [Tutorial.dialogue_hint("advance"), Tutorial.dialogue_hint("advance"), Tutorial.dialogue_hint("advance"),
		Tutorial.dialogue_hint("choose"), Tutorial.dialogue_hint("choose")]
	_check(hints[0].ends_with("Enter: continue") and hints[1] != "" and hints[2] == "", "the continue hint shows for the first two lines only")
	_check(hints[3].contains("1-3") and hints[4] == "", "the choice hint shows for the first choice only")
	# No-hints mode.
	_fresh()
	Tutorial.hints_enabled = false
	Tutorial.jump_to("b3a_basket")
	_check(not Tutorial.glyph_allowed("interact") and Tutorial.dialogue_hint("advance") == "" and Tutorial.dialogue_hint("choose") == "",
		"without hints no glyph and no hint line")
	Tutorial.request_glyph("move")
	_check(Tutorial.current_glyph() == "", "the ladder's glyph step is off in no-hints mode")
	Tutorial.hints_enabled = true
	# Badges: words for three sightings, then the icon only.
	_fresh()
	var words: Array[bool] = []
	for i in 5:
		Tutorial.note_badge_sighting("sleep")
		words.append(Tutorial.badge_words("sleep"))
	_check(words == [true, true, true, false, false], "the sleep badge shows words three times, then the icon only")
	# The settings live in a file, not in the save.
	Tutorial.set_hints(false)
	Tutorial.act0_completed = true
	Tutorial.save_settings()
	Tutorial.hints_enabled = true
	Tutorial.act0_completed = false
	Tutorial.load_settings()
	_check(not Tutorial.hints_enabled and Tutorial.act0_completed, "no-hints mode and 'prologue played' survive in the settings file")
	Tutorial.hints_enabled = true
	Tutorial.act0_completed = false


func _test_hud_modes() -> void:
	_fresh(0)
	var hud := DayHud.new()
	add_child(hud)
	await get_tree().process_frame
	_check(not hud.controls_label.visible and not hud.time_label.visible and hud.goal_label.text == "" and hud.risk_label.text == "",
		"Act 0 draws no controls line, no day line, no goal and no meter")
	hud.queue_free()
	_fresh(1)
	hud = DayHud.new()
	add_child(hud)
	await get_tree().process_frame
	_check(hud.controls_label.visible and hud.time_label.visible and hud.controls_label.text.contains("E talk/use"), "Act 1 keeps its controls line and day line")
	hud.set_glyph("move")
	_check(hud.glyph_box.visible and hud.glyph_box.get_child(0).get_child(0).get_child_count() == 6, "the walk card is a WASD cross (four keys, two gaps)")
	Controls.last_device = "pad"
	hud.set_glyph("move")
	_check(hud.glyph_box.get_child(0).get_child(0).get_child_count() == 1, "on a pad it is one stick")
	Controls.last_device = "keyboard"
	hud.set_glyph("")
	_check(not hud.glyph_box.visible, "and it can be hidden")
	hud.queue_free()


func _test_choice_lock() -> void:
	_fresh(0)
	var box := DialogueBox.new()
	add_child(box)
	await get_tree().process_frame
	var data := {"nodes": {"start": {"speaker": "Haggler", "text": "Half a measure for three.", "choices": [
		{"text": "A full measure.", "next": "a"}, {"text": "Fine. Half.", "next": "b"}]}, "a": {"text": "a"}, "b": {"text": "b"}}}
	box.play_data(data)
	await get_tree().process_frame
	_check(box._choice_box.get_child_count() == 2 and get_viewport().gui_get_focus_owner() == null, "a choice list appears with nothing focused")
	_key(KEY_1)
	await get_tree().process_frame
	_check(box._runner.choices.size() == 2 and box._runner.text == "Half a measure for three.", "a number key in the first half second picks nothing")
	box._choice_box.get_child(0).pressed.emit()
	await get_tree().process_frame
	_check(box._runner.choices.size() == 2, "nor does a press on a choice button")
	_action("ui_accept")
	await get_tree().process_frame
	_check(box._runner.choices.size() == 2, "nor does Enter")
	await get_tree().create_timer(0.6).timeout
	_action("ui_down")
	await get_tree().process_frame
	_check(get_viewport().gui_get_focus_owner() == box._choice_box.get_child(0), "after the lock Down puts the focus on the first choice")
	_key(KEY_2)
	await get_tree().process_frame
	_check(box._runner.text == "b", "then a number key counts")
	await get_tree().process_frame
	box.play_data(data)
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	box._choice_box.get_child(0).pressed.emit()  # a click on the button
	await get_tree().process_frame
	_check(box._runner.text == "a", "after the lock a click on the button counts")
	_fresh(1)  # the other acts have no lock
	box.play_data(data)
	await get_tree().process_frame
	_key(KEY_2)
	await get_tree().process_frame
	_check(box._runner.text == "b", "in Act 1 a choice can be picked at once")
	box.queue_free()


# ---------------------------------------------------------------- the nudge ladder

func _test_nudge_ladder() -> void:
	_fresh(0)
	_effects.clear()
	var player: CharacterBody3D = PLAYER_SCENE.instantiate()
	add_child(player)
	Tutorial.attach(player, {"door": {"pos": Vector3(11.5, 0, 8), "radius": 1.6}})
	Tutorial.jump_to("b2a_move")
	Tutorial.effect_requested.connect(_record_effect)
	await get_tree().process_frame
	Tutorial._t_idle = 10.0
	await get_tree().process_frame
	_check(_effects.is_empty(), "nothing before the player is stuck")
	player.set_physics_process(false)
	Tutorial._t_idle = 21.0
	await get_tree().process_frame
	_check(_effects.size() == 1 and _effects[0].has("think"), "L1 after 20 s idle: Chenda's thought")
	Tutorial._t_idle = 41.0
	await get_tree().process_frame
	_check(_effects.size() == 3 and _effects[1].has("pulse") and _effects[2].has("caption"), "L2 after 40 s: the door pulses and Mae Srey calls")
	_check(Tutorial.current_glyph() == "move", "the walk card shows as soon as the player has control")
	Tutorial._t_idle = 61.0
	await get_tree().process_frame
	_check(Tutorial.current_glyph() == "move", "L3 after 60 s: the move glyph")
	Tutorial.hints_enabled = true
	Tutorial._t_idle = 125.0
	await get_tree().process_frame
	await get_tree().process_frame
	_check(Tutorial.beat_id() == "b2b_door" and Tutorial.log_block()["beats"][-2]["assisted"] == true, "L4 after 120 s: Mae Srey helps and the beat is marked assisted")
	_check(Tutorial.current_glyph() == "", "the glyph is gone with the beat, and the ladder starts again")
	# Success resets the ladder: walking 2 m in b2a completes it at once.
	Tutorial.jump_to("b2a_move")
	for i in 4:
		player.position += Vector3(1.0, 0, 0)
		await get_tree().process_frame
	_check(Tutorial.beat_id() == "b2b_door", "walking two metres is the first success")
	# L3 off with no hints.
	Tutorial.hints_enabled = false
	Tutorial.jump_to("b2a_move")
	_effects.clear()
	player.set_physics_process(false)
	Tutorial._t_idle = 61.0
	await get_tree().process_frame
	_check(Tutorial.current_glyph() == "" and _effects.size() >= 3, "no-hints mode skips the glyph but keeps L1 and L2")
	Tutorial.hints_enabled = true
	Tutorial.effect_requested.disconnect(_record_effect)
	player.queue_free()
	Tutorial.player = null
	await get_tree().process_frame


func _record_effect(effect: Dictionary) -> void:
	_effects.append(effect)


# ---------------------------------------------------------------- the dog and the guard

func _test_dog() -> void:
	for hit in [false, true]:
		await _start_district("b3b_carry", 0)
		GameState.apply("has.basket = true")
		_player.position = Vector3(22.0, 0, 7.5)  # inside the dog's trigger
		var guard := 0
		while _district._dog_time < 0.0 and guard < 20:
			await get_tree().physics_frame
			guard += 1
		_check(_district._dog_time >= 0.0, "walking by the third house sends the dog across the walkway")
		for i in 200:
			if _district._dog == null:
				break
			if hit and _district._dog != null:
				_player.position = _district._dog.position  # run straight into the dog
			await get_tree().physics_frame
		await get_tree().physics_frame
		if hit:
			_check(Carry.has("fish_loose") and Carry.held() == "basket", "walking into the dog drops a fish; the basket stays in her hands")
			await _use("Fish")
			_check(not Carry.has("fish_loose") and Carry.held() == "basket", "she picks it up with the same key and puts it back")
		else:
			_check(not Carry.has("fish_loose"), "waiting lets the dog pass: not one fish lost")
		_check(GameState.systems["act0"]["once"].has("dog"), "the dog comes once")
		_district.queue_free()
		await get_tree().process_frame


func _test_guard() -> void:
	await _start_district("b9b_cross", 4)
	GameState.apply("has.rice = true")
	GameState.apply("has.cloth = true")
	var bag_before: Array = Carry.state()["bag"].duplicate()
	var flags_before: Dictionary = GameState.to_dict()["flags"].duplicate()
	_check(_district.watchmen.size() == 1 and _district.watchmen[0].visible, "at night one guard walks the walkway with a lantern")
	_district._on_spotted()
	await get_tree().process_frame
	_check(_box.active and _box._runner.text.begins_with("Chenda? Past dark"), "the guard says: Chenda? Past dark. Home.")
	await _press_through()
	_check(_player.position.distance_to(_district.zone_of("home")) < 0.1 and Carry.state()["bag"] == bag_before, "she is walked home and keeps what she carries")
	_check(GameState.to_dict()["flags"] == flags_before and Tutorial.beat_id() == "b9b_cross", "no flag changes and the beat stays")
	_check(_district.watchmen[0].pause_seconds == 1.0, "after one catch the guard is as before")
	_district._on_spotted()
	await get_tree().process_frame
	await _press_through()
	_check(_district.watchmen[0].pause_seconds == _district.CAUGHT_PAUSE, "after two catches the guard pauses longer at each corner")
	_district.queue_free()
	await get_tree().process_frame


## Esc opens the pause menu (resume, hints on/off, rebinding); the first received item is announced once;
## the play-test log carries the tutorial block.
func _test_pause_and_toasts() -> void:
	await _start_district("b5a_yay_mom", 1)
	_check(_hud.toast_label.text == "", "no toast yet")
	GameState.apply("has.ornament = true")
	GameState.apply("has.rice = true")
	_check(_hud.toast_label.text == "Received: hair ornament", "the first item handed over is announced")
	_hud.toast_label.text = ""
	GameState.apply("has.cloth = true")
	_check(_hud.toast_label.text == "", "the next ones are not")
	var path: String = _runner.write_playtest_log()
	var log: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	DirAccess.remove_absolute(path)
	_check(path.contains("act0_") and log["tutorial"]["hints_mode"] == "on" and log["tutorial"]["beats"].size() >= 1 and log["tutorial"].has("prompts_shown"),
		"the play-test log is act0_<time>.json with a tutorial block")
	Controls.config_path = "user://test_act0_controls.cfg"
	var pause: CanvasLayer = _district.pause_panel
	_action("ui_cancel")
	await get_tree().process_frame
	_check(pause.active and _player.frozen, "Esc opens the pause menu and holds the player")
	pause.hints_button.pressed.emit()
	_check(not Tutorial.hints_enabled and pause.hints_button.text == "Hints: off", "the Hints button switches hints off")
	pause.hints_button.pressed.emit()
	_check(Tutorial.hints_enabled, "and on again")
	pause.rebind_buttons["interact"].pressed.emit()
	_check(pause.rebind_buttons["interact"].text.contains("press a key"), "a rebind button waits for a key")
	_key(KEY_F)
	await get_tree().process_frame
	_check(Controls.glyph("interact") == "F" and pause.rebind_buttons["interact"].text.ends_with("F") and not _bound_pad_missing(), "the next key becomes the interact key; the pad button stays")
	Controls.rebind("interact", KEY_E)
	pause.resume_button.pressed.emit()
	_check(not pause.active and not _player.frozen, "Resume frees the player")
	_action("ui_cancel")
	await get_tree().process_frame
	_action("ui_cancel")
	await get_tree().process_frame
	_check(not pause.active and not _player.frozen, "Esc again closes it")
	DirAccess.remove_absolute(Controls.config_path)
	Controls.config_path = "user://controls.cfg"
	_district.queue_free()
	await get_tree().process_frame


func _bound_pad_missing() -> bool:
	return not _bound_pad("interact", JOY_BUTTON_A)


## Begin, Begin without hints, and the skip card for a player who has played the prologue.
func _test_title() -> void:
	_fresh(1)
	var requested: Array[String] = []
	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	title.auto_change = false
	title.scene_requested.connect(func(path: String) -> void: requested.append(path))
	add_child(title)
	await get_tree().process_frame
	_check(title.new_button.text == "Begin" and title.nohints_button.text == "Begin without hints", "the title offers Begin and Begin without hints")
	title.nohints_button.pressed.emit()
	_check(not Tutorial.hints_enabled and GameState.act == 0 and requested == ["res://scenes/world/river_district.tscn"],
		"Begin without hints starts the prologue with hints off")
	title.new_button.pressed.emit()
	_check(Tutorial.hints_enabled, "Begin turns hints on")
	Tutorial.act0_completed = true
	title.new_button.pressed.emit()
	await get_tree().process_frame
	_check(title.skip_panel != null and requested.size() == 2, "after a played prologue Begin offers the skip card instead of starting it")
	var buttons: Array = title.skip_panel.get_child(0).get_children()
	_check(buttons.size() == 5 and buttons[1].text == "Replay prologue", "the card offers a replay and three outcomes")
	buttons[2].pressed.emit()  # Skip: Chenda helped the boy
	_check(GameState.act == 1 and GameState.get_flag("prologue_helped_indra") and GameState.get_flag("chenda_has_token")
		and GameState.get_flag("told_indra_gate") == "vague" and requested[-1] == title.DISTRICT_SCENE, "skipping as 'helped' sets the flags and the token and starts Act 1")
	buttons[3].pressed.emit()
	_check(GameState.get_flag("prologue_reported_indra") and not GameState.get_flag("prologue_helped_indra"), "'reported' sets only that flag")
	buttons[4].pressed.emit()
	_check(not GameState.get_flag("prologue_reported_indra") and not GameState.get_flag("chenda_has_token"), "'walked away' sets none")
	buttons[1].pressed.emit()
	_check(GameState.act == 0 and requested[-1] == "res://scenes/world/river_district.tscn", "Replay starts the prologue again")
	title.queue_free()
	SaveSystem.autosave_enabled = false
	Tutorial.act0_completed = false
	Tutorial.hints_enabled = true
	await get_tree().process_frame


# ---------------------------------------------------------------- whole runs

func _test_run(branch: String) -> void:
	await _start_district("", 0, true)
	var tag := "[%s] " % branch
	await _wait_beat("b2a_move")
	_check(Tutorial.beat_id() == "b2a_move" and _player.position.distance_to(_district.zone_of("home")) < 3.0, tag + "after the quiet waking she can move, in the house")
	for i in 4:
		_player.position += Vector3(1.0, 0, 0)
		await get_tree().process_frame
	await _wait_beat("b2b_door")
	_player.position = _district.zone_of("door")
	await _wait_beat("b3a_basket")
	await _use("Basket")
	await _wait_beat("b3b_carry")
	_check(Carry.held() == "basket", tag + "the basket is in her hands")
	var speed_before := Carry.speed_factor()
	_player.position = _district.zone_of("landing_arrive")
	await _wait_beat("b4a_putdown")
	_check(is_equal_approx(speed_before, 0.8), tag + "carrying slows her")
	_player.position = Vector3(40, 0, 23)
	_player.camera_yaw = PI  # turn the view to the steps
	for i in 90:  # the camera eases round; how many frames that takes depends on the machine's load
		if GameState.has_card("a0_third_step"):
			break
		await _frames(1)
	_check(GameState.has_card("a0_third_step"), tag + "looking at the steps gives the card")
	await _use("Stall mat")
	await _wait_beat("b5a_yay_mom")
	_check(Carry.held() == "" and GameState.phase_name() == "Midday", tag + "the basket is down, and it is midday")
	await _use("Yay Mom")
	await _wait_beat("b5b_haggler")
	_check(Carry.has("salt"), tag + "Yay Mom hands over salt")
	await _use("Haggler", [2 if branch == "helped" else 1, 2 if branch == "helped" else 1])
	await _wait_beat("b5c_rith")
	_check((branch == "helped") == (GameState.get_flag("chenda_anger") == 1), tag + "only the snap choice raises anger")
	await _use("Rith", [3])
	await _wait_beat("b5d_servant")
	_check(GameState.get_flag("chenda_rith_bond") == 1, tag + "Rith's answer sets the bond")
	await _use("Estate servant")
	await _wait_beat("b6a_bopha")
	await _settle()
	_check(GameState.has_card("a0_estate_paid") and _received.has("cloth") and _received.find("cloth") > _received.find("salt"),
		tag + "the estate card, and the cloth handed over after the salt")
	_check(_player.position.distance_to(_district.zone_of("home")) < 3.5 and GameState.phase_name() == "Afternoon" and not Carry.has("cloth"),
		tag + "she is home in the afternoon and the cloth is put away")
	await _use("Bopha", [1])
	await _wait_beat("b7a_bundle")
	_check(GameState.get_flag("sisters_bond") == 1 and Carry.has("ornament"), tag + "the honest choice raises the bond and Bopha leaves the ornament")
	await _use("Mae Srey")
	await _wait_beat("b7b_errand")
	_check(Carry.held() == "bundle", tag + "Mae Srey hands over the bundle")
	_player.position = _district.zone_of("embankment")
	await _frames(3)
	await _press_through()  # "Temple carvers, here?"
	_player.position = _district.zone_of("khim_post")
	await _wait_beat("b7c_khim")
	await _use("Captain Khim", [3])
	await _wait_beat("b8a_reeds")
	_check(Carry.held() == "" and GameState.phase_name() == "Evening", tag + "the bundle is delivered; it is dusk")
	_player.position = _district.zone_of("reeds_edge")
	await _frames(3)
	await _press_through()
	await _wait_beat("b8b_indra")
	await _use("Indra", [{"helped": 1, "reported": 2, "walked": 3}[branch]])
	var helped: bool = branch == "helped"
	_check(GameState.get_flag("prologue_helped_indra") == helped and GameState.get_flag("prologue_reported_indra") == (branch == "reported"),
		tag + "the choice in the reeds sets the flags")
	await _settle()
	if helped:
		await _wait_beat("b9a_collect")
		_check(GameState.phase_name() == "Night" and _player.position.distance_to(_district.zone_of("home")) < 3.5, tag + "night at home")
		_check(not Carry.has("rice"), tag + "the haggler paid no rice, so the pot at home is lit")
		await _use("Rice pot")
		await _use("Water jar")
		await _use("Folded cloth")
		await _frames(3)
		await _press_through()  # "If Ma finds out ..."
		await _wait_beat("b9b_cross")
		_player.position = _district.zone_of("shed")
		await _wait_beat("b9c_shed")
		await _use("Indra", [1, 1])
		await _wait_beat("b10a_sleep")
		_check(GameState.get_flag("told_indra_gate") == "full" and GameState.get_flag("chenda_has_token") and Carry.has("bird") and not Carry.has("rice"),
			tag + "the net shed: the answer, the token, the gifts handed over")
	else:
		await _wait_beat("b10a_sleep")
		_check(not GameState.get_flag("chenda_has_token") and Carry.has("ornament"), tag + "no token without helping")
	await _use("Sleeping mat", [1])
	await _wait_beat("b10b_morning")
	await _settle()
	await _press_through()
	await _wait_beat("b10c_leave")
	await _settle()
	_check(GameState.day == 2 and GameState.phase_name() == "Morning", tag + "she slept until morning")
	var boy := "a0_empty_reeds" if branch == "walked" else "a0_boy_reeds"
	_check(GameState.has_card(boy) and GameState.has_card("a0_third_step") and GameState.has_card("a0_estate_paid"), tag + "the board holds three cards")
	_check(Board.link("a0_boy_reeds" if branch != "walked" else "a0_empty_reeds", "a0_third_step") == "", tag + "the boy does not link to the steps: a safe wrong link")
	_check(Board.link("a0_third_step", "a0_estate_paid") == "a0_river_low", tag + "the steps and the estate make 'The river is low'")
	_check(Tutorial.current_glyph() == "journal" or Tutorial.has_shown("journal"), tag + "the J glyph appears once beside the first card")
	var finished := [-1]
	_runner.act_finished.connect(func(next_act: int) -> void: finished[0] = next_act)
	_player.position = _district.zone_of("door")
	for i in 60:
		if finished[0] >= 0:
			break
		await get_tree().create_timer(0.1).timeout
	_check(finished[0] == 1 and GameState.act == 1 and GameState.day == 1, tag + "leaving the house ends Act 0 and starts Act 1")
	_check(Tutorial.act0_completed and Carry.held() == "" and not Carry.has("bird"), tag + "the prologue is marked played; the hands and the bag are empty")
	_check(GameState.has_card("a0_river_low") and GameState.get_flag("chenda_rith_bond") == 1, tag + "the cards and flags go on to Act 1")
	var block: Dictionary = Tutorial.log_block()
	var assisted := 0
	for entry: Dictionary in block["beats"]:
		assisted += 1 if entry["assisted"] else 0
	_check(block["beats"].size() >= 18 and assisted == 0 and block["l3_total"] == 0, tag + "the log has every beat, none assisted, no ladder glyph needed")
	_district.queue_free()
	await get_tree().process_frame
	Tutorial.act0_completed = false


## Continue returns to the start of the beat, carrying what was carried.
func _test_continue() -> void:
	await _start_district("b7b_errand", 2)
	GameState.apply("has.bundle = true")
	_player.position = _district.zone_of("khim_post")
	var saved := GameState.to_dict()
	_district.queue_free()
	await get_tree().process_frame
	GameState.reset()
	GameState.from_dict(saved)
	_district = load("res://scenes/world/river_district.tscn").instantiate()
	add_child(_district)
	await _frames(3)
	_check(_district.player.position.distance_to(_district.zone_of("door")) < 0.1 and Carry.held() == "bundle" and Tutorial.beat_id() == "b7b_errand",
		"a loaded game restarts the beat at its start, bundle in hand")
	_district.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- helpers

func _start_district(beat: String, phase: int, from_start := false) -> void:
	_fresh(0)
	_received.clear()
	if not Carry.received.is_connected(_on_received):
		Carry.received.connect(_on_received)
	Tutorial.skip_waits = from_start  # the opening wait is skipped; nudges stay off in these runs
	_district = load("res://scenes/world/river_district.tscn").instantiate()
	add_child(_district)
	await _frames(3)
	_player = _district.player
	_box = _district.dialogue_box
	_runner = _district.runner
	_hud = _district.hud
	if not from_start:
		Tutorial.jump_to(beat)
		GameState.set_phase(phase)
		await _frames(2)
		_player.frozen = false


## Waits until the beat has begun (or is already past) and nothing is queued or open.
func _on_received(item_id: String) -> void:
	_received.append(item_id)


func _wait_beat(id: String) -> void:
	for i in 150:
		if Tutorial.beat_index() >= Tutorial.index_of(id) and not _runner._busy and _runner._queue.is_empty() and not _box.active:
			await _frames(1)
			return
		await _frames(2)
	_check(false, "reached beat %s (stuck at %s)" % [id, Tutorial.beat_id()])


## Waits until the runner has nothing queued and no dialogue is open (fades and thoughts take a moment).
func _settle() -> void:
	for i in 200:
		if _runner._queue.is_empty() and not _runner._busy and not _box.active and not _player.frozen:
			await _frames(2)
			if _runner._queue.is_empty() and not _runner._busy and not _box.active:
				return
		elif _box.active:
			return
		await _frames(2)


func _visible(who: String) -> Node3D:
	for child in _district.get_children():
		if child.get("display_name") == who and child.visible:
			return child
	return null


## Walk up to a person or object, press interact, and press through whatever opens (picks = the
## numbers of the choices, in order).
func _use(who: String, picks: Array = []) -> void:
	await _settle()
	var target := _visible(who)
	if target == null:
		_check(false, "%s is there to be used" % who)
		return
	_player.position = target.position + _free_side(target)
	await _frames(3)
	_action("interact")
	await _frames(2)
	await _press_through(picks)
	await _settle()


## A step of one metre from the thing to a tile that can be walked on.
func _free_side(target: Node3D) -> Vector3:
	for offset: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var tile := Vector2i(floori(target.position.x + offset.x), floori(target.position.z + offset.z))
		if "=.sP".contains(_district.map_rows[tile.y][tile.x]):
			return offset
	return Vector3(0, 0, 1)


func _press_through(picks: Array = []) -> void:
	var left := picks.duplicate()
	for i in 120:
		if _box.active:
			if _box._runner.choices.is_empty():
				_action("interact")
			else:
				while _box._locked():
					await get_tree().process_frame
				_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
			await _frames(1)
		else:
			await _frames(2)
			if not _box.active:
				return


func _action(action: String) -> void:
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
