extends Node
## Risk shown through people, and reading comfort (text speed, shapes beside colours). Neither changes a rule.
## Run: Godot --headless --path . res://tests/test_cues_access.tscn

const Access := preload("res://scenes/ui/access_settings.gd")
const BoardPanel := preload("res://scenes/ui/board_panel.gd")
const DayHud := preload("res://scenes/ui/day_hud.gd")

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _ready() -> void:
	_test_text_speed()
	await _test_shapes()
	await _test_people()
	get_tree().quit(1 if _failed > 0 else 0)


func _test_text_speed() -> void:
	var real := Access.path
	Access.path = "user://test_access.cfg"
	DirAccess.remove_absolute(Access.path)
	_check(Access.level_name() == "Normal" and Access.reveal_seconds(90) == 1.0 and Access.hold(3.0) == 3.0, "default: 90 letters a second, as before")
	Access.cycle()
	_check(Access.level_name() == "Fast" and Access.reveal_seconds(90) == 0.5, "fast types twice as quickly")
	Access.cycle()
	_check(Access.level_name() == "Instant" and Access.reveal_seconds(500) == 0.0, "instant shows the whole line at once")
	Access.cycle()
	_check(Access.level_name() == "Slow" and Access.reveal_seconds(90) == 2.0 and Access.hold(3.0) == 6.0, "slow also keeps captions and notices twice as long")
	DirAccess.remove_absolute(Access.path)
	Access.path = real


func _test_shapes() -> void:
	GameState.reset()
	GameState.start_act(1)
	for card_id in ["c1_dry_field", "i1_lost_on_the_way", "water_ledger"]:
		GameState.add_card(card_id)
	var board := BoardPanel.new()
	add_child(board)
	board.show_board()
	await get_tree().process_frame
	var marks := ["c1_dry_field", "i1_lost_on_the_way", "water_ledger"].map(func(id: String) -> String: return board._buttons[id].text.left(1))
	_check(marks == ["\u25cf", "\u25c6", "\u2605"], "clue, insight and truth each have their own shape")
	var line := TextLine.new()
	line.add_string("\u25cf\u25c6\u2605\u25cb\u25bc\u26a0", ThemeDB.fallback_font, 16)
	var missing := TextServerManager.get_primary_interface().shaped_text_get_glyphs(line.get_rid()).filter(
		func(g: Dictionary) -> bool: return not (g["font_rid"] as RID).is_valid())
	_check(missing.is_empty(), "the font can draw every marker")
	board.queue_free()


func _test_people() -> void:
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	district.popups_on = false
	add_child(district)
	await get_tree().physics_frame
	var workers := func() -> int: return district.bystanders.filter(func(f: Node3D) -> bool: return f.visible).size()
	var cues := func() -> Array: return district.watchmen.filter(func(w: Node3D) -> bool: return w.cue_only and w.visible)
	var sambath: Node3D = district.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == "Sambath")[0]
	var brain: Node = sambath.get_node("Brain")
	GameState.set_phase(4)
	_check(workers.call() == 3 and cues.call().is_empty() and not brain.is_wary(), "unsuspected: a full crew, no extra lanterns, nobody wary")
	GameState.set_flag("virendra_suspicion", 2)
	_check(workers.call() == 2 and cues.call().is_empty(), "suspicion 2: one of the crew stays away")
	GameState.set_flag("virendra_suspicion", 3)
	_check(workers.call() == 1 and cues.call().size() == 2 and brain.is_wary(), "suspicion 3: two more lanterns walk with the patrols and Sambath is wary")
	district.player.position = sambath.position + Vector3(1.2, 0, 0)
	for i in 20:
		await get_tree().process_frame
	_check("Heng was asking after you" in district.hud.caption_label.text, "he says so as Rith comes near")
	district.hud.caption_label.text = ""
	for i in 5:
		await get_tree().process_frame
	_check(district.hud.caption_label.text == "", "once a day only")
	var watcher: Node3D = cues.call()[0]
	district.player.position = watcher.global_position + watcher.facing
	watcher.target = district.player
	for i in 90:
		await get_tree().physics_frame
	_check(watcher.alert == 0.0, "a cue lantern never spots anyone")
	GameState.set_flag("virendra_suspicion", 5)
	_check(workers.call() == 0 and cues.call().size() == 3, "suspicion 5: the crew is gone and a lantern waits by Rith's house")
	_check(district.hud.risk_label.text == "", "and no number is shown")
	district.queue_free()
