extends Node
## M4 checks: gates set in the morning, levels respond, measurements differ from the record.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_m4_water.tscn

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_rules()
	_test_levels_and_gap()
	_test_save_roundtrip()
	await _test_world()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)


func _test_rules() -> void:
	_fresh()
	_check(Water.gates() == [1, 1, 1] and Water.total(Water.gates()) == 6, "gates start half open (6 units)")
	_check(not Water.set_gates([2, 2, 2]), "12 units is more than the reservoir gives (6)")
	_check(Water.set_gates([2, 1, 0]), "open + half + closed = 6 is allowed in the morning")
	_check(Water.log_entries()[-1]["recorded"] == [4, 2, 0], "the official record lists what left the gates")
	var arrived := Water.arrivals()
	_check(arrived["town"] == 4 and arrived["field"] == 1 and arrived["moat"] == 0, "the field gets 1 unit less than released")
	GameState.spend_phases(1)
	_check(not Water.set_gates([1, 1, 1]) and Water.gates() == [2, 1, 0], "gates cannot be changed after the morning")


func _test_levels_and_gap() -> void:
	_fresh()
	Water.set_gates([2, 1, 0])
	Water.measure("field")
	_check(Water.gap_days() == 0, "one measuring point is not enough to compare")
	Water.measure("town")
	_check(Water.gap_days() == 1, "two points with a shortfall count as a gap day")
	GameState.sleep()
	_check(Water.level("town") == 7 and Water.level("field") == 4 and Water.level("moat") == 3,
		"levels after day 1: town 5+4-2=7, field 5+1-2=4, moat 5+0-2=3")
	for day in [2, 3]:
		Water.measure("field")
		Water.measure("moat")
		GameState.sleep()
	_check(Water.gap_days() == 3, "three days of comparing (what the C2 clue needs)")
	_check(GameState.day == 4, "now day 4, when the night carts start")
	Water.set_gates([0, 1, 2])
	_check(Water.arrivals()["moat"] == 3, "from day 4 the moat also gets 1 unit less than released")
	for day in 4:
		GameState.sleep()
	_check(Water.level("field") <= Water.DRY_LEVEL, "with half the East gate, Pheap's field runs dry (level %d)" % Water.level("field"))


func _test_save_roundtrip() -> void:
	_fresh()
	Water.set_gates([2, 1, 0])
	Water.measure("field")
	Water.measure("town")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	_fresh()
	GameState.from_dict(saved)
	_check(Water.gates() == [2, 1, 0] and Water.gap_days() == 1, "water state survives a save and load")
	_check(Water.arrivals()["field"] is int, "loaded numbers are whole numbers again")


func _test_world() -> void:
	_fresh()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	var panel: CanvasLayer = district.get_node("WaterPanel")
	var box: CanvasLayer = district.get_node("DialogueBox")

	await _use(district, player, "Gate wheel")
	_check(panel.active and player.frozen, "the gate wheel opens the gate panel in the morning")
	panel._rows[2][0].button_pressed = true  # River: closed
	panel._rows[0][2].button_pressed = true  # North: open
	_check(panel.selected() == [2, 1, 0] and not panel._release.disabled, "the panel shows 6 of 6 units")
	panel._rows[2][2].button_pressed = true  # River: open -> 10 units
	_check(panel._release.disabled, "Release is disabled above the supply")
	panel._rows[2][0].button_pressed = true
	panel._release.pressed.emit()
	await _frames(2)
	_check(not panel.active and Water.gates() == [2, 1, 0], "Release sets the gates")
	_check(GameState.phase_name() == "Midday", "setting the gates uses up the morning")

	await _use(district, player, "Post: field")
	_check(box.active and box._runner.text.contains("1 units"), "measuring at the field shows 1 unit")
	await _press_through(box)
	_check(GameState.phase_name() == "Midday", "measuring is free")

	await _use(district, player, "Gate wheel")
	_check(box.active and box._runner.text.contains("dawn"), "after the morning the wheel refuses")
	await _press_through(box)
	_check(not panel.active, "no gate panel after the morning")

	await _use(district, player, "Water record")
	_check(panel.active, "the water record opens the log")
	var log_text: String = panel._body.get_child(0).text
	_check(log_text.contains("record 2 · measured 1"), "the log shows the field: record 2, measured 1")
	panel._finish(false)
	await _frames(1)
	_check(not player.frozen, "closing the log frees Rith")

	GameState.systems["water"]["levels"]["field"] = 1
	Water.changed.emit()
	_check(district.field_material.albedo_color == district.FIELD_DRY, "a dry field changes colour")
	_check(district.posts["field"].name_label.text.contains("1/10"), "the field post shows its water level")
	district.queue_free()


func _use(district: Node, player: CharacterBody3D, who: String) -> void:
	for child in district.get_children():
		if child.get("display_name") == who:
			player.position = child.position + Vector3(0, 0, 0.95)
	await _frames(3)
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	get_tree().root.push_input(event)
	await _frames(2)


func _press_through(box: CanvasLayer) -> void:
	for i in 10:
		if not box.active:
			break
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = true
		get_tree().root.push_input(event)
		await _frames(1)
	await _frames(1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
