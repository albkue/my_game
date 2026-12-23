extends Node
## Investigation board logic: card definitions and link rules from data/clues/*.json.
## Which cards Rith holds lives in GameState (cards, add_card), so it is saved with the game.
## Linking two held cards that match a rule makes a new card; wrong links do nothing.

const Lens := preload("res://scenes/systems/lens_rules.gd")

var _cards: Dictionary = {}
var _claims: Dictionary = {}  # what people said, which a card may contradict
var _links: Array = []
var _card_act: Dictionary = {}  # card id -> the act whose clue file defines it


## Every act's clue file (data/clues/act<N>.json) is loaded, because a card from an earlier act can
## still be on the board later (the prologue's cards in Act 1).
func _ready() -> void:
	var files := GameState.act_data_files("clues")
	for act in files:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(files[act]))
		_cards.merge(data["cards"])
		for card_id in data["cards"]:
			_card_act[card_id] = act
		_links.append_array(data["links"])
		_claims.merge(data.get("claims", {}))


func card(card_id: String) -> Dictionary:
	assert(_cards.has(card_id), "Unknown card: %s" % card_id)
	return _cards[card_id]


## The heroes who do not know a card (Contradiction Lens; rules in lens_rules.gd).
func unknown_to(card_id: String) -> Array[String]:
	return Lens.unknown_to(card(card_id), GameState.check)


## One line per thing a held card contradicts: the margin note, then what was said or which card.
func margin_notes(card_id: String) -> Array[String]:
	var notes: Array[String] = []
	for other in Lens.conflicts(card_id, _cards, _claims, GameState.cards(), GameState.check):
		var against: String = tr(_cards[other]["title"]) if _cards.has(other) else '%s: "%s"' % [tr(_claims[other]["by"]), tr(_claims[other]["text"])]
		notes.append("%s  (%s)" % [tr(card(card_id)["margin"]), against])
	return notes


## The lens is a view the player switches on; it is saved with the board.
func lens_on() -> bool:
	return _state().get("lens", false)


func set_lens(on: bool) -> void:
	_state()["lens"] = on


## Gives every card whose "award_if" condition (data/clues) now holds and that Rith does not hold yet:
## clues that arrive by themselves, such as C2 after three days of measuring less than the record says.
func award_cards() -> void:
	for card_id in _cards:
		var rule: String = _cards[card_id].get("award_if", "")
		if rule != "" and not GameState.has_card(card_id) and GameState.check(rule):
			GameState.add_card(card_id)


## Link two held cards. Returns the card id the link made (or improved), or "" if nothing happened.
func link(a: String, b: String) -> String:
	if a == b or not GameState.has_card(a) or not GameState.has_card(b):
		return ""
	for rule in _links:
		var pair: Array = rule["cards"]
		if not (pair.has(a) and pair.has(b)):
			continue
		if not _would_change(rule):
			continue
		var made: String = rule["makes"]
		for action in rule.get("set", []):
			GameState.apply(action)
		GameState.add_card(made)
		Tutorial.report("board_linked", made)
		return made
	return ""


## True if applying the rule now would add its card or improve a flag (and its "if" holds).
func _would_change(rule: Dictionary) -> bool:
	if rule.has("if") and not GameState.check(rule["if"]):
		return false
	var is_new := not GameState.has_card(rule["makes"])
	var improves: bool = rule.has("set") and not _already_true(rule["set"])
	return is_new or improves


## True if two cards Rith holds can be linked into something new.
func link_available() -> bool:
	for rule in _links:
		var pair: Array = rule["cards"]
		if GameState.has_card(pair[0]) and GameState.has_card(pair[1]) and _would_change(rule):
			return true
	return false


## Evening nudge: once a day, from the evening on, if two held cards fit and Rith has not opened
## the board today. It never says which clues or where; see ActRunner.run_story.
func nudge_due() -> bool:
	if not GameState.act_info().get("board_nudge", true) or GameState.phase < 3 or GameState.is_act_over() or not link_available():
		return false
	var state := _state()
	return int(state.get("nudged_day", 0)) != GameState.day and int(state.get("opened_day", 0)) != GameState.day


func mark_nudged() -> void:
	_state()["nudged_day"] = GameState.day


func mark_opened() -> void:
	_state()["opened_day"] = GameState.day


func _state() -> Dictionary:
	return GameState.systems.get_or_add("board", {"cards": []})  # saved with the game


## True if every "flag = value" action in the list is already the case.
func _already_true(actions: Array) -> bool:
	for action in actions:
		var parts: PackedStringArray = action.split(" ", false)
		if parts[1] != "=" or not GameState.check("%s == %s" % [parts[0], parts[2]]):
			return false
	return true


## How many plain clues (not insights) the hero found in this act, out of how many the act has:
## Vector2i(found, total). Clues of other acts are not counted.
func clue_count() -> Vector2i:
	var count := Vector2i.ZERO
	for card_id in _cards:
		if _cards[card_id]["kind"] == "clue" and _card_act[card_id] == GameState.act:
			count.y += 1
			if GameState.has_card(card_id):
				count.x += 1
	return count
