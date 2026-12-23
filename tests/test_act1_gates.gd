extends Node
## Act 1: "Same gates as yesterday", the three escalation beats and the second patrol.
## Run: Godot --headless --path . res://tests/test_act1_gates.tscn

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _fresh(day := 1) -> void:
	GameState.reset()
	GameState.start_act(1)
	GameState.day = day


func _ready() -> void:
	_test_rule()
	_test_beats()
	await _test_district()
	get_tree().quit(1 if _failed > 0 else 0)


func _test_rule() -> void:
	_fresh()
	_check(not Water.can_repeat_gates(), "day 1: there is no yesterday")
	Water.set_gates([2, 1, 0])
	GameState.sleep()
	_check(Water.repeat_gates() and Water.gates() == [2, 1, 0], "day 2: yesterday's gates are released again")
	_check(Water.log_entries()[-1]["day"] == 2 and Water.log_entries()[-1]["recorded"] == [4, 2, 0], "and go into today's record")
	GameState.spend_phases(1)
	_check(not Water.repeat_gates(), "not after the morning")
	_fresh(6)
	Water.set_gates([1, 1, 1])
	GameState.sleep()
	_check(GameState.day == 7 and not Water.can_repeat_gates(), "drought: 6 units is over day 7's supply of 4")
	_check(Water.gates() == [1, 1, 0], "skipping the wheel gives no extra water: the moat shuts first on a tie")
	GameState.sleep()
	_check(Water.log_entries()[-1]["recorded"] == [2, 2, 0], "and day 7 is recorded and settled with 4 units")
	_check(Water.can_repeat_gates(), "the next morning the lowered setting can be repeated")
	_fresh(6)
	Water.set_gates([0, 1, 2])
	GameState.sleep()
	_check(Water.gates() == [0, 0, 2], "the smallest opening shuts, the widest keeps its water")
	_fresh()
	Water.set_gates([1, 1, 1])
	var town := Water.level("town")
	GameState.end_act_now()
	_check(Water.total(Water.gates()) == 4 and Water.level("town") == town, "a jump over the drought is capped too")
	_check(Water.log_entries().all(func(e: Dictionary) -> bool: return e["recorded"].reduce(func(a: int, b: int) -> int: return a + b, 0) <= Water.daily_supply(int(e["day"]))),
		"no day in the record is over its supply")
	Water.state()["gates"] = [9, 0, 0]
	GameState.day = 3
	_check(not Water.can_repeat_gates(), "a damaged setting is refused")


func _due(wanted: String) -> bool:
	var found := false
	var event := StoryDirector.take_next_due()
	while not event.is_empty():
		found = found or event["id"] == wanted
		event = StoryDirector.take_next_due()
	return found


func _test_beats() -> void:
	_fresh()
	_check(not _due("beat_ritual"), "beat 1 waits for midday")
	GameState.phase = 1
	_check(_due("beat_ritual"), "beat 1 plays on day 1")
	_fresh(3)
	Water.state()["levels"]["field"] = 3
	_check(not _due("beat_low_water"), "beat 2 not before day 4")
	GameState.day = 4
	Water.state()["gates"] = [2, 0, 1]
	_check(not _due("beat_low_water"), "beat 2 not while the field gate is shut")
	Water.state()["gates"] = [1, 1, 1]
	_check(_due("beat_low_water"), "beat 2: water sent, field still low")
	_fresh(8)
	_check(_due("beat_watched"), "beat 3 plays on day 8")


func _test_district() -> void:
	_fresh(2)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	district.popups_on = false
	add_child(district)
	await get_tree().physics_frame
	var panel: CanvasLayer = district.water_panel
	var wheel := Node.new()
	wheel.set_script(load("res://tests/fake_thing.gd"))
	var done := {}
	var run := func() -> void: done["result"] = await district.run_action(wheel)
	run.call()
	await get_tree().process_frame
	_check(panel.active and not panel._repeat.disabled, "the gate panel offers yesterday's gates")
	panel._repeat.pressed.emit()
	await get_tree().process_frame
	_check(not panel.active and done.get("result", {}).get("time") == 1, "repeating costs the morning, like a release")
	var extra: Array = district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("from_day") == 8)
	GameState.day = 7
	GameState.set_phase(4)
	_check(extra.size() == 1 and not extra[0].visible, "day 7 night: the second patrol is not out yet")
	GameState.day = 8
	GameState.set_phase(4)
	_check(extra[0].visible, "day 8 night: it is")
	_fresh(6)
	StoryDirector.skip_all()
	Water.set_gates([1, 1, 1])
	var cuts: Array = []
	var on_cut := func(names: Array) -> void: cuts.append_array(names)
	Water.gates_cut.connect(on_cut)
	GameState.sleep()
	Water.gates_cut.disconnect(on_cut)
	_check(cuts == ["Moat"] and Water.gates_cut.is_connected(district._on_gates_cut), "the district is told which gate was lowered")
	district.queue_free()
	wheel.free()
