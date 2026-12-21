extends Node
## M5 checks: clues are found in the world, appear on the board, and link into the Water ledger.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_m5_board.tscn

const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_conditions()
	_test_links()
	_test_card_from_dialogue()
	_test_nudge_state()
	_test_award_rule()
	await _test_world()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()  # these checks jump the clock; story events are tested in M6


func _test_conditions() -> void:
	_fresh()
	GameState.day = 4
	GameState.phase = 4
	_check(GameState.check("day >= 4") and not GameState.check("day < 4"), "conditions can read the day")
	_check(GameState.check("phase == Night") and not GameState.check("phase != Night"), "conditions can read the phase")
	_check(GameState.check("card.c3_night_carts == false"), "a card not yet found reads false")
	GameState.add_card("c3_night_carts")
	_check(GameState.check("card.c3_night_carts == true"), "a found card reads true")


func _test_links() -> void:
	_fresh()
	GameState.add_card("c1_dry_field")
	_check(Board.link("c1_dry_field", "c2_measured_less") == "", "cards Rith doesn't hold cannot be linked")
	GameState.add_card("c2_measured_less")
	GameState.add_card("c3_night_carts")
	_check(Board.link("c1_dry_field", "c3_night_carts") == "", "a wrong pair makes nothing")
	_check(Board.link("c2_measured_less", "c1_dry_field") == "i1_lost_on_the_way", "dry field + measured less = water lost on the way (either order)")
	_check(Board.link("c1_dry_field", "c2_measured_less") == "", "linking the same pair again makes nothing new")
	GameState.add_card("c4_side_gate")
	Board.link("c3_night_carts", "c4_side_gate")
	_check(Board.link("i1_lost_on_the_way", "i2_taken_at_night") == "i4_stolen_on_purpose", "the two insights show it is stolen on purpose")
	_check(GameState.get_flag("ledger_strength") == "none", "no ledger yet")

	GameState.add_card("c5_orders_from_above")
	GameState.add_card("c7_green_gardens")
	Board.link("c5_orders_from_above", "c7_green_gardens")
	_check(Board.link("i4_stolen_on_purpose", "i3_someone_powerful") == "water_ledger", "without the sale order: a weak ledger")
	_check(GameState.has_card("water_ledger") and GameState.get_flag("ledger_strength") == "weak", "ledger_strength = weak")
	GameState.add_card("c6_sale_order")
	_check(Board.link("i4_stolen_on_purpose", "c6_sale_order") == "water_ledger", "the sale order later makes it strong")
	_check(GameState.get_flag("ledger_strength") == "strong", "ledger_strength = strong")
	_check(Board.link("i4_stolen_on_purpose", "i3_someone_powerful") == "", "the weak link cannot downgrade a strong ledger")
	_check(GameState.get_flag("ledger_strength") == "strong", "still strong")


## Evening nudge rules (Board.nudge_due): needs a linkable pair, evening or later, and a board not yet opened today.
func _test_nudge_state() -> void:
	_fresh()
	GameState.add_card("c1_dry_field")
	GameState.phase = 3
	_check(not Board.link_available() and not Board.nudge_due(), "one card: nothing to link, no nudge")
	GameState.add_card("c3_night_carts")
	_check(not Board.link_available(), "two cards that do not fit: nothing to link")
	GameState.add_card("c2_measured_less")
	_check(Board.link_available(), "C1 and C2 can be linked")
	GameState.phase = 2
	_check(not Board.nudge_due(), "no nudge in the afternoon")
	GameState.phase = 3
	_check(Board.nudge_due(), "nudge in the evening when a pair fits")
	Board.mark_opened()
	_check(not Board.nudge_due(), "no nudge once the board was opened today")
	GameState.day = 2
	_check(Board.nudge_due(), "the next day it is due again")
	Board.mark_nudged()
	_check(not Board.nudge_due(), "no second nudge on the same day")
	GameState.day = 3
	GameState.phase = 4
	_check(Board.nudge_due(), "still due at night on a later day")
	_check(GameState.to_dict()["systems"]["board"]["nudged_day"] == 2, "the nudge day is saved with the game")
	Board.link("c1_dry_field", "c2_measured_less")
	_check(not Board.link_available() and not Board.nudge_due(), "after linking, nothing is left to nudge about")


## C2 is given by the "award_if" rule of its card, so the threshold lives in data.
func _test_award_rule() -> void:
	_fresh()
	var rule: String = Board.card("c2_measured_less")["award_if"]
	Board.card("c2_measured_less")["award_if"] = "water.gap_days >= 1"
	Water.measure("town")
	_check(not GameState.has_card("c2_measured_less"), "one point is not a gap day, whatever the rule")
	Water.measure("field")
	_check(GameState.has_card("c2_measured_less"), "with the rule set to 1 gap day, one day of measuring gives C2")
	Board.card("c2_measured_less")["award_if"] = rule
	_check(GameState.check("water.gap_days >= 1") and not GameState.check("water.gap_days >= 2"),
		"conditions can read water.gap_days")


func _test_card_from_dialogue() -> void:
	_fresh()
	var r := Runner.new()
	r.start(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/pheap_day2.json")))
	while r.choices.is_empty():
		r.advance()
	_check(GameState.has_card("c1_dry_field"), "Pheap's complaint gives the dry field clue")


func _test_world() -> void:
	_fresh()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	var board: CanvasLayer = district.get_node("BoardPanel")
	var hud: CanvasLayer = district.get_node("DayHud")

	await _use(district, player, "Reservoir road")
	await _press_through(box)
	_check(not GameState.has_card("c3_night_carts"), "no night carts on day 1")

	GameState.day = 4
	GameState.phase = 4
	await _use(district, player, "Reservoir road")
	await _press_through(box)
	_check(GameState.has_card("c3_night_carts"), "on the night of day 4 Rith sees the carts")
	_check(GameState.day == 5 and GameState.phase == 0, "watching the road uses the night")
	var notices: Array[String] = [hud.toast_label.text]
	notices.append_array(hud._toasts)  # notices queue up; a new journal goal may come first
	_check(notices.any(func(t: String) -> bool: return t.contains("Night carts")), "a notice shows the new clue")

	for day in 3:
		_check(not GameState.has_card("c2_measured_less"), "before measuring on day %d of 3, C2 is not held yet" % (day + 1))
		Water.measure("town")
		Water.measure("field")
		GameState.sleep()
	_check(GameState.has_card("c2_measured_less"), "the third measured gap day gives C2 by itself, without opening the water record")
	# The rule is data (award_if in data/clues/act1.json), not code: change it and the award follows.
	_check(Board.card("c2_measured_less")["award_if"] == "water.gap_days >= 3", "C2's rule is 'award_if' in the clue file")

	GameState.add_card("c1_dry_field")
	# Evening nudge in the real scene: C1 and C2 fit, it is evening, the board was not opened today.
	GameState.phase = 3
	district.runner.run_story()  # a coroutine; the thought is a dialogue, so press through it
	await _frames(2)
	_check(box.active and box._text.text.contains("fit together"), "the evening nudge appears as a thought")
	await _press_through(box)
	_check(not player.frozen and GameState.systems["board"]["nudged_day"] == GameState.day, "the nudge frees Rith and is recorded for today")
	district.runner.run_story()
	await _frames(2)
	_check(not box.active, "the nudge does not come twice on the same day")
	await _use(district, player, "Board")
	_check(board.active and board._grid.get_child_count() == 3, "the board shows Rith's 3 cards")
	# Press the real buttons, so the toggled signal wiring is covered too.
	board._buttons["c1_dry_field"].button_pressed = true
	board._buttons["c2_measured_less"].button_pressed = true
	_check(not board._link.disabled, "Link is enabled with two cards picked by pressing their buttons")
	_check(board.link_selected() == "i1_lost_on_the_way", "linking on the board makes the insight")
	await _frames(1)
	_check(board._grid.get_child_count() == 4 and board._message.text.contains("lost"), "the new card appears with a message")
	board.select("c1_dry_field", true)
	board.select("c3_night_carts", true)
	_check(board.link_selected() == "" and board._message.text.contains("don't fit"), "a wrong pair says it doesn't fit")
	board._close()
	await _frames(1)
	_check(not player.frozen, "closing the board frees Rith")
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
	for i in 15:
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
