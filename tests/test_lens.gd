extends Node
## Contradiction Lens: the pure rules, the tags in the real clue files, old saves and the board overlay.
## Run: Godot --headless --path . res://tests/test_lens.tscn

const Lens := preload("res://scenes/systems/lens_rules.gd")
const Runner := preload("res://scenes/systems/dialogue_runner.gd")
const BoardPanel := preload("res://scenes/ui/board_panel.gd")

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		_failed += 1


func _ready() -> void:
	_test_rules()
	_test_data()
	_test_dialogue_marks_claims()
	_test_old_save()
	await _test_board()
	get_tree().quit(1 if _failed > 0 else 0)


func _test_rules() -> void:
	var no := func(_c: String) -> bool: return false
	var yes := func(_c: String) -> bool: return true
	var card := {"hero_id": "Rith", "shared": {"Bopha": "x == true"}}
	_check(Lens.unknown_to(card, no) == ["Chenda", "Bopha", "Kosal"], "only the finder knows")
	_check(Lens.unknown_to(card, yes) == ["Chenda", "Kosal"], "a hero who was told knows")
	_check(Lens.unknown_to({"hero_id": "Kosal", "player_only": true}, yes).size() == 4, "player-only: no hero knows")
	_check(Lens.unknown_to({}, yes).is_empty(), "an untagged card has no badge")
	var cards := {"a": {"contradicts_ids": ["said", "b"]}, "b": {}}
	var claims := {"said": {"heard_if": "h == true"}}
	_check(Lens.conflicts("a", cards, claims, ["a"], no).is_empty(), "no conflict with a claim nobody heard")
	_check(Lens.conflicts("a", cards, claims, ["a"], yes) == ["said"], "a heard claim conflicts")
	_check(Lens.conflicts("a", cards, claims, ["a", "b"], no) == ["b"], "two held cards conflict")
	_check(Lens.conflicts("a", cards, claims, [], yes).is_empty(), "a card not held shows nothing")


func _test_data() -> void:
	var untagged: Array[String] = []
	for act in 4:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/clues/act%d.json" % act))
		for card_id in data["cards"]:
			if not Board.card(card_id).has("hero_id"):
				untagged.append(card_id)
	_check(untagged.is_empty(), "every card of acts 0-3 has a hero_id %s" % [untagged])
	GameState.reset()
	GameState.start_act(1)
	GameState.add_card("water_ledger")
	_check(Board.unknown_to("water_ledger").has("Bopha"), "Bopha does not know a kept ledger")
	GameState.apply("ledger_state = passed")
	_check(not Board.unknown_to("water_ledger").has("Bopha"), "Bopha knows it once it is passed to her")


## The claim flags come from the lines themselves.
func _test_dialogue_marks_claims() -> void:
	GameState.reset()
	for pair: Array in [["virendra_day4", "numbers2", "heard_virendra_numbers"], ["a3_embankment_arrival", "t1", "heard_thon_repair"]]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/%s.json" % pair[0]))
		data.erase("entries")
		data["nodes"]["start"] = {"speaker": "", "text": ".", "next": pair[1]}
		var runner := Runner.new()
		runner.start(data)
		runner.advance()
		_check(GameState.get_flag(pair[2]) == true, "hearing %s sets %s" % [pair[0], pair[2]])


## A save from before the lens: no lens key, no heard flags.
func _test_old_save() -> void:
	GameState.reset()
	GameState.start_act(1)
	GameState.add_card("c2_measured_less")
	var saved := GameState.to_dict()
	saved["flags"].erase("heard_virendra_numbers")
	saved["flags"].erase("heard_thon_repair")
	GameState.reset()
	GameState.from_dict(saved)
	_check(GameState.has_card("c2_measured_less") and not Board.lens_on(), "an old save loads with the lens off")
	_check(Board.margin_notes("c2_measured_less").is_empty(), "and shows no note for a claim it never recorded")


func _test_board() -> void:
	GameState.reset()
	GameState.start_act(1)
	GameState.add_card("c2_measured_less")
	GameState.apply("heard_virendra_numbers = true")
	var board := BoardPanel.new()
	add_child(board)
	board.show_board()
	await get_tree().process_frame
	var button: Button = board._buttons["c2_measured_less"]
	_check(board._lens.visible and not "Unknown to" in button.text, "lens off: the card is as before")
	board._lens.button_pressed = true
	button = board._buttons["c2_measured_less"]
	_check("Unknown to Chenda, Bopha, Kosal" in button.text and "\u270e" in button.text, "lens on: who does not know, and a margin mark")
	board.select("c2_measured_less", true)
	_check("Lord Virendra: \"" in board._detail.text, "the margin note quotes what was said")
	GameState.start_act(4)
	board._refresh()
	_check(not board._lens.visible and not "Unknown to" in board._buttons["c2_measured_less"].text, "no lens outside acts 1-3")
	board.queue_free()
