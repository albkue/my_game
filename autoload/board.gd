extends Node
## Investigation board logic: card definitions and link rules from data/clues/*.json.
## Which cards Rith holds lives in GameState (cards, add_card), so it is saved with the game.
## Linking two held cards that match a rule makes a new card; wrong links do nothing.

const CLUE_FILES: Array[String] = ["res://data/clues/act1.json"]

var _cards: Dictionary = {}
var _links: Array = []


func _ready() -> void:
	for path in CLUE_FILES:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_cards.merge(data["cards"])
		_links.append_array(data["links"])


func card(card_id: String) -> Dictionary:
	assert(_cards.has(card_id), "Unknown card: %s" % card_id)
	return _cards[card_id]


## Link two held cards. Returns the card id the link made (or improved), or "" if nothing happened.
func link(a: String, b: String) -> String:
	if a == b or not GameState.has_card(a) or not GameState.has_card(b):
		return ""
	for rule in _links:
		var pair: Array = rule["cards"]
		if not (pair.has(a) and pair.has(b)):
			continue
		if rule.has("if") and not GameState.check(rule["if"]):
			continue
		var made: String = rule["makes"]
		var is_new := not GameState.has_card(made)
		var improves: bool = rule.has("set") and not _already_true(rule["set"])
		if not is_new and not improves:
			continue
		for action in rule.get("set", []):
			GameState.apply(action)
		GameState.add_card(made)
		return made
	return ""


## True if every "flag = value" action in the list is already the case.
func _already_true(actions: Array) -> bool:
	for action in actions:
		var parts: PackedStringArray = action.split(" ", false)
		if parts[1] != "=" or not GameState.check("%s == %s" % [parts[0], parts[2]]):
			return false
	return true


## How many plain clues (not insights) Rith found, out of how many exist: Vector2i(found, total).
func clue_count() -> Vector2i:
	var count := Vector2i.ZERO
	for card_id in _cards:
		if _cards[card_id]["kind"] == "clue":
			count.y += 1
			if GameState.has_card(card_id):
				count.x += 1
	return count
