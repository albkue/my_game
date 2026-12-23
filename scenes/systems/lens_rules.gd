extends RefCounted
## Contradiction Lens: pure rules over the card data (data/clues/*.json). No autoloads, no nodes.
## `check` is a Callable(condition: String) -> bool, GameState.check in the game.
##
## Card keys: "hero_id" (who found it), "shared" {hero: condition} (who was told, once the condition
## holds), "player_only" (no hero knows), "contradicts_ids" (cards or claims it disproves) and
## "margin" (the note written beside it). Claims: {id: {"by", "text", "heard_if"}}.

const HEROES: Array[String] = ["Chenda", "Rith", "Bopha", "Kosal"]


## The heroes who do not know this card. Empty for a card with no "hero_id" (untagged: no badge).
static func unknown_to(card: Dictionary, check: Callable) -> Array[String]:
	var unknown: Array[String] = []
	if not card.has("hero_id"):
		return unknown
	if card.get("player_only", false):
		unknown.assign(HEROES)
		return unknown
	var shared: Dictionary = card.get("shared", {})
	for hero in HEROES:
		if hero != card["hero_id"] and not (shared.has(hero) and check.call(shared[hero])):
			unknown.append(hero)
	return unknown


## What a held card contradicts that the player has met: ids of held cards, or of claims heard.
static func conflicts(card_id: String, cards: Dictionary, claims: Dictionary, held: Array, check: Callable) -> Array[String]:
	var found: Array[String] = []
	if not held.has(card_id):
		return found
	for other: String in cards[card_id].get("contradicts_ids", []):
		var heard: bool = claims.has(other) and check.call(claims[other]["heard_if"])
		if heard or held.has(other):
			found.append(other)
	return found
