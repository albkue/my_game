extends Node
## M4 checks: gates set in the morning, levels respond, measurements differ from the record.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_m4_water.tscn

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_rules()
	_test_levels_and_gap()
	_test_save_roundtrip()
	_test_moat_state()
	await _test_world()
	await _test_dry_canal()
	await _test_ford()
	await _test_boat()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)
	GameState.systems["story"] = {"done": ["beat_ritual"]}  # the day 1 beat has its own test (test_act1_gates)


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
	# Escalating dry-season drought: from Day 7 supply drops from 6 to 4 units.
	GameState.day = 7
	GameState.phase = 0
	_check(Water.daily_supply() == 4, "on Day 7 deep drought drops reservoir supply to 4 units")
	_check(not Water.set_gates([2, 1, 0]), "6 units is refused on Day 7 drought")
	_check(Water.set_gates([2, 0, 0]), "4 units is allowed on Day 7 drought")


## The moat level when Act 1 ends becomes moat_state (low <= 2, normal 3-6, high >= 7) for Act 4.
func _test_moat_state() -> void:
	_check(Water.moat_state_for(2) == "low" and Water.moat_state_for(3) == "normal"
		and Water.moat_state_for(6) == "normal" and Water.moat_state_for(7) == "high", "moat thresholds: low <= 2, high >= 7")
	_fresh()
	_check(GameState.get_flag("moat_state") == "normal", "moat_state starts normal")
	GameState.end_act_now()  # gates stay half: 2 units a day, the carts take 1 from day 4
	_check(Water.level("moat") == 0 and GameState.get_flag("moat_state") == "low",
		"Moat gate at half all act: the moat ends dry and moat_state is low")
	_fresh()
	Water.set_gates([0, 1, 2])
	GameState.end_act_now()
	_check(Water.level("moat") == 10 and GameState.get_flag("moat_state") == "high",
		"Moat gate open all act: the moat ends full and moat_state is high")


func _test_levels_and_gap() -> void:
	_fresh()
	Water.set_gates([2, 1, 0])
	Water.measure("field")
	_check(Water.gap_days() == 0, "one measuring point is not enough to compare")
	Water.measure("town")
	_check(Water.gap_days() == 1, "two points with a shortfall count as a gap day")
	GameState.sleep()
	_check(Water.level("town") == 7 and Water.level("field") == 4 and Water.level("moat") == 4 and Water.last_change("moat") == -1,
		"levels after day 1: town 5+4-2=7, field 5+1-2=4, moat falls by 1 at most")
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


## A closed gate drains its canal: Rith can step down into the bed and cross; full water blocks him.
func _test_dry_canal() -> void:
	_fresh()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	var start := Vector3(5.5, 0, 9.5)  # west of the North canal (map columns 7-8), row 9

	player.position = start
	await _hold("ui_right", 60)
	_check(player.position.x < 7.0, "with water in it, the North canal blocks Rith (x = %.2f)" % player.position.x)

	_check(Water.set_gates([0, 2, 1]), "closing the North gate is allowed")
	_check(district.canal_dry[0] and not district.canal_dry[1], "a closed gate drains its canal, an open one does not")
	player.position = start
	var lowest := 0.0
	Input.action_press("ui_right")
	for i in 60:
		await get_tree().physics_frame
		lowest = minf(lowest, player.position.y)
	Input.action_release("ui_right")
	await _frames(20)
	_check(player.position.x > 9.0, "Rith crosses the dry canal bed (x = %.2f)" % player.position.x)
	_check(lowest < -0.2, "he steps down into the bed on the way (lowest y = %.2f)" % lowest)
	_check(absf(player.position.y) < 0.01, "and back up on the far bank (y = %.2f)" % player.position.y)

	_check(Water.set_gates([1, 1, 1]), "opening the gate again is allowed")
	player.position = start
	await _hold("ui_right", 60)
	_check(not district.canal_dry[0] and player.position.x < 7.0, "refilled, the canal blocks Rith again")
	district.queue_free()
	await _frames(1)


## A half-open gate leaves low water: the ford (row 10) can be waded, slowly; the rest of the canal
## and a full canal cannot.
func _test_ford() -> void:
	_fresh()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	_check(Water.gates()[0] == 1 and district.canal_low[0], "at the start the North gate is half open: low water")

	player.position = Vector3(5.5, 0, 10.5)  # west of the ford
	var deepest := 0.0
	var slowest := INF
	Input.action_press("ui_right")
	for i in 120:
		await get_tree().physics_frame
		deepest = minf(deepest, player.position.y)
		if player.position.x > 7.2 and player.position.x < 8.8:
			slowest = minf(slowest, player.velocity.length())
	Input.action_release("ui_right")
	await _frames(20)
	_check(player.position.x > 9.0, "Rith wades across the ford at low water (x = %.2f)" % player.position.x)
	_check(deepest < -0.15 and deepest > -0.3, "he stands in the water while wading (lowest y = %.2f)" % deepest)
	_check(slowest < player.SPEED * 0.6, "wading is slower than walking (speed %.2f)" % slowest)

	player.position = Vector3(5.5, 0, 9.5)  # one row north: no ford
	await _hold("ui_right", 60)
	_check(player.position.x < 7.0, "away from the ford, low water still blocks him")

	_check(Water.set_gates([2, 0, 1]), "opening the North gate fully is allowed")
	player.position = Vector3(5.5, 0, 10.5)
	await _hold("ui_right", 60)
	_check(player.position.x < 7.0, "at full water the ford is closed too (x = %.2f)" % player.position.x)
	district.queue_free()
	await _frames(1)


## Boats link the two river landings, but need water: a dry moat leaves them in the mud.
func _test_boat() -> void:
	_fresh()
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var day_before := GameState.day
	var phase_before := GameState.phase

	await _use(district, player, "Boat (west landing)")
	for i in 60:
		if not player.frozen:
			break
		await _frames(1)
	_check(player.position.distance_to(district.tile_center(Vector2i(44, 20))) < 0.05, "the boat takes Rith to the east landing")
	_check(GameState.day == day_before and GameState.phase == phase_before, "a boat trip takes no time")

	Water.state()["levels"]["moat"] = Water.DRY_LEVEL
	await _use(district, player, "Boat (east landing)")
	_check(box.active and box._runner.text.contains("too low"), "with the moat dry, the boat cannot go")
	await _press_through(box)
	_check(player.position.distance_to(district.tile_center(Vector2i(44, 20))) < 1.5, "and Rith stays at the east landing")
	district.queue_free()
	await _frames(1)


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)
	await _frames(1)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
