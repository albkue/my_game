extends Node
## Checks the act refactor (vault: Project Review, section D): the act runner is a reusable node, each
## act lists its systems, data paths come from the act number, and the HUD reads the act's risk meter,
## moon dial and end summary from data/acts.json. Nothing is saved.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_refactor.tscn

const DayHud := preload("res://scenes/ui/day_hud.gd")
const ActRunner := preload("res://scenes/systems/act_runner.gd")

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	_test_systems_per_act()
	_test_data_paths()
	await _test_runner()
	await _test_hud_from_data()
	get_tree().quit(1 if _failed else 0)


func _fresh(act := 1) -> void:
	GameState.reset()
	GameState.start_act(act)


## Step 2: Water settles only in the acts that list it in data/acts.json.
func _test_systems_per_act() -> void:
	_fresh(1)
	_check(GameState.act_has_system("water"), "Act 1 lists the water system")
	var field_before := Water.level("field")
	GameState.sleep()
	_check(Water.level("field") == field_before - 1, "in Act 1 a night settles the water (the side gate takes 1)")
	_fresh(2)
	_check(not GameState.act_has_system("water"), "Act 2 does not list water")
	var levels: Dictionary = Water.state()["levels"].duplicate()
	GameState.sleep()
	GameState.sleep()
	_check(Water.state()["levels"] == levels and int(Water.state()["last_day"]) == 1, "in Act 2 the water neither settles nor moves its clock")
	_check(GameState.hero_name() == "Bopha", "the act names who the player is")


## Step 3: every data file path is built from the act number.
func _test_data_paths() -> void:
	_fresh(1)  # Act 1's day 1 has no event due; Act 2's has (its opening)
	_check(GameState.act_data_path("events", 3) == "res://data/events/act3.json", "a data path is built from the act number")
	for kind in ["events", "clues", "journal"]:
		var files := GameState.act_data_files(kind)
		_check(files.has(1) and FileAccess.file_exists(files[1]), "Act 1 has its %s file, found by number" % kind)
	_check(Board.card("c1_dry_field")["kind"] == "clue" and StoryDirector.take_next_due().is_empty(), "the autoloads load the files by act number")
	_check(GameState.act_info(1)["scene"] == "res://scenes/world/canal_district.tscn", "the scene that plays Act 1 is in acts.json")


## Steps 1 and 5: the act runner is its own node; a clue's award_if is checked after every action.
func _test_runner() -> void:
	_fresh(1)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	add_child(district)
	await get_tree().process_frame
	var runner: Node = district.get_node("ActRunner")
	_check(runner.get_script() == ActRunner and district.runner == runner, "the district builds a reusable ActRunner node")
	_check(runner.player == district.player and runner.hud == district.hud and runner.dialogue_box == district.dialogue_box
		and runner.board_panel == district.board_panel and runner.journal_panel == district.journal_panel and runner.world == district,
		"the district hands the runner its player, panels and itself")
	var unwired := 0
	for child in district.get_children():
		if child.has_signal("activated"):
			var connected: bool = child.activated.get_connections().any(func(c: Dictionary) -> bool: return c["callable"].get_object() == runner)
			unwired += 0 if connected else 1
	_check(unwired == 0, "everything the player can use reports to the runner")
	# A card with a rule on a plain flag (not water) is given by the runner after an action.
	var rule: String = Board.card("c1_dry_field").get("award_if", "")
	Board.card("c1_dry_field")["award_if"] = "trust_farmers >= 1"
	GameState.apply("trust_farmers += 1")
	_check(not GameState.has_card("c1_dry_field"), "the rule alone gives nothing until an action ends")
	await runner.run_story()
	_check(GameState.has_card("c1_dry_field"), "after an action the runner gives a card whose award_if now holds")
	if rule == "":
		Board.card("c1_dry_field").erase("award_if")
	else:
		Board.card("c1_dry_field")["award_if"] = rule
	_check(not district.player.frozen, "the runner frees the player when nothing is due")
	district.queue_free()
	await get_tree().process_frame


## Steps 6 and 7 and the moon dial: the HUD only renders what acts.json says.
func _test_hud_from_data() -> void:
	_fresh(1)
	var hud := DayHud.new()
	add_child(hud)
	await get_tree().process_frame
	var info := GameState.act_info(1)
	var old_summary: Array = info["summary"]
	info["summary"] = [
		{"text": "Hello {virendra_suspicion} of {max:virendra_suspicion}."},
		{"text": "Strong ({ledger_strength}).", "append": true, "if": "ledger_state == kept"},
		{"text": "Never shown.", "if": "ledger_state == hidden"},
		{"text": "Clues {clues_found}/{clues_total}, moat {water:moat}"},
	]
	GameState.apply("virendra_suspicion = 3")
	GameState.apply("ledger_state = kept")
	GameState.apply("ledger_strength = strong")
	hud.show_act_end()
	var text: String = hud._end_label.text
	_check(text.contains("Hello 3 of 5. Strong (strong).") and not text.contains("Never shown"), "the end summary is the act's list: conditions, append, placeholders")
	_check(text.contains("Clues 0/7, moat 5"), "the summary fills in clue counts and water levels")
	info["summary"] = old_summary
	var meter: Dictionary = info["risk_meter"]
	_check(hud.risk_label.text == "", "Act 1 shows no meter on screen (suspicion is shown through people)")
	meter["show"] = true
	hud.refresh()
	_check(hud.risk_label.text == "Lord Virendra's suspicion: 3 / 5", "a shown meter reads its flag from acts.json")
	var old_flag: String = meter["flag"]
	var old_label: String = meter["label"]
	meter["flag"] = "watched"
	meter["label"] = "Watched"
	hud.refresh()
	_check(hud.risk_label.text == "Watched: 0 / 5", "another act's meter is only a different flag in the data")
	meter["flag"] = old_flag
	meter["label"] = old_label
	meter["show"] = false
	# The moon dial: one dial for the whole story (vault: Gameplay Improvements).
	GameState.act = 1
	GameState.day = 1
	_check(hud._moon_label().contains("29 nights"), "Act 1 day 1: 29 nights to the new moon")
	GameState.day = 10
	_check(hud._moon_label().contains("20 nights") and not hud._moon_label().contains("eve"), "Act 1 day 10: 20 nights, no 'New moon eve'")
	GameState.act = 2
	GameState.day = 1
	_check(hud._moon_label().contains("8 nights"), "Act 2 day 1: 8 nights")
	GameState.day = 8
	_check(hud._moon_label().begins_with("New moon eve"), "Act 2 day 8 is the eve of the new moon")
	GameState.act = 4
	GameState.day = 1
	_check(hud._moon_label() == "New moon", "Act 4 is the new moon itself")
	GameState.act = 0
	_check(hud._moon_label() == "", "the prologue has no moon dial")
	hud.queue_free()


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
