extends Node
## Slice 4 tests for Act 5 ("Ashes"): camp logic (D1, D3, D6), one-decision-per-day lock,
## CampPanel UI confirm/cancel, under-house cutaway (D10), zero-death capture loop, and save/load
## round-trip on free save slot 6.

const Camp := preload("res://scenes/systems/act5_camp.gd")
const SLOT := 6

var _camp: Node3D
var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	SaveSystem.delete_save(SLOT)

	_test_camp_logic()
	await _test_camp_panel_ui()
	_test_cutaway_and_capture()
	_test_save_load_slot6()

	SaveSystem.delete_save(SLOT)
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)


func _test_camp_logic() -> void:
	GameState.reset()
	GameState.start_act(5)
	GameState.set_flag("refugees", 2)
	GameState.set_flag("truth_count", 1)
	GameState.set_flag("moat_night", "high")
	GameState.set_flag("workers_saved", true)
	GameState.set_flag("kosal_alive", true)
	GameState.set_flag("rith_alive", true)
	GameState.set_flag("mae_srey_alive", true)
	GameState.set_flag("bopha_alive", false)
	GameState.set_flag("sankara_alive", false)
	GameState.set_flag("trust_farmers", 2)

	var s := Camp.state()
	_check(GameState.get_flag("camp_size") == "medium", "camp initializes camp_size=medium")
	_check(int(s["food"]) == 4 and int(s["shelter"]) == 4 and int(s["trust"]) == 4, "medium starts at 4")
	_check(int(s["water"]) == 5, "high moat adds +1 starting water (4 -> 5, D6)")
	_check(not Camp.can_assign_today(), "cannot assign on Day 1 (tutorial starts Day 2)")

	GameState.sleep()  # Day 2
	_check(Camp.can_assign_today(), "can assign on Day 2")
	var res := Camp.apply_day(["kosal", "rith"])
	_check(res["applied"] == true, "Day 2 camp tasks applied")
	_check(int(s["shelter"]) == 6, "Kosal + workers_saved gives +2 shelter (4 -> 6, D3)")
	_check(int(s["water"]) == 6, "Rith gives +1 water (5 -> 6)")
	_check(int(s["food"]) == 3, "unassigned food decays by -1 (4 -> 3)")
	_check(not Camp.can_assign_today(), "one decision per day: locked after confirm")
	_check(Camp.apply_day(["kosal"])["applied"] == false, "second apply same day rejected")

	# Low trust & food/water consequences (D1)
	GameState.sleep()  # Day 3
	s["trust"] = 2
	s["food"] = 2
	Camp.apply_day([])
	_check(s["illness"] == true, "low food sets illness flag (D1)")
	_check(int(s["refugees_left"]) == 1, "low trust removes anonymous refugees (D1)")


func _test_camp_panel_ui() -> void:
	GameState.sleep()  # Day 4
	_camp = load("res://scenes/world/survivors_camp.tscn").instantiate()
	get_tree().root.add_child(_camp)
	await get_tree().process_frame
	await get_tree().process_frame

	var panel: CanvasLayer = _camp.camp_panel
	_check(panel != null, "survivors_camp builds CampPanel")
	var before_water := int(Camp.state()["water"])
	panel.edit_camp()
	await get_tree().process_frame
	_check(panel.active == true, "CampPanel opens cleanly")
	panel._confirm.pressed.emit()
	await get_tree().process_frame
	_check(panel.active == false, "CampPanel closes on confirm")
	_check(int(Camp.state()["water"]) > before_water, "confirming CampPanel applies companion tasks")

	# QA-05 regression: on Day 5, the Camp table interactable reopens CampPanel and applies one assignment.
	GameState.sleep()  # Day 5
	var table: Node3D = null
	for child in _camp.get_children():
		if child.get("action") == "camp":
			table = child
			break
	_check(table != null, "Day 5: Camp table interactable exists on map")
	if table != null:
		_check(Camp.can_assign_today(), "Day 5: can assign before opening Camp table")
		_camp.runner.activate(table)
		await get_tree().process_frame
		_check(panel.active == true, "Day 5: activating Camp table opens CampPanel")
		panel._confirm.pressed.emit()
		await get_tree().process_frame
		_check(not Camp.can_assign_today(), "Day 5: confirming Camp table locks today's assignment")


func _test_cutaway_and_capture() -> void:
	var roof := Node3D.new()
	add_child(roof)
	var rows: Array[String] = [".c."]
	_check(Camp.update_cutaway(rows, Vector3(0.5, 0, 0.5), [roof]) == false and roof.visible == true, "roof visible outside crawl tile")
	_check(Camp.update_cutaway(rows, Vector3(1.5, 0, 0.5), [roof]) == true and roof.visible == false, "roof hidden on 'c' crawl tile (D10)")
	roof.queue_free()

	var day_before := GameState.day
	var caps := Camp.record_capture()
	_check(caps == 1 and GameState.day == day_before + 1, "capture records count and advances 1 day without death")


func _test_save_load_slot6() -> void:
	Camp.state()["proof_ledger"] = true
	Camp.state()["food"] = 7
	_check(SaveSystem.save_game(SLOT) == OK, "saved Act 5 camp state to slot 6")
	GameState.reset()
	_check(SaveSystem.load_game(SLOT) == OK, "loaded Act 5 camp state from slot 6")
	_check(GameState.act == 5 and int(Camp.state()["food"]) == 7 and Camp.state()["proof_ledger"] == true, "round-trip preserved act 5 camp data")
	if _camp != null and is_instance_valid(_camp):
		_camp.queue_free()
		await get_tree().process_frame
