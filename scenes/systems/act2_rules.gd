extends RefCounted
## The story rules of Act 2 as pure functions of the flags, no scenes (vault: Storyline/Act 2 - The Dance
## for the Envoy, "Day 8" and "What happens to the ledger"; Act 2/Court Etiquette and Face Reading, 9).
## The palace asks them at the right moment; tests feed them saved flag sets.

## Where a ledger under each hiding place is found at the end of the act: the lowest `watched` that finds it.
const FOUND_AT := {"bopha_mat": 2, "kanha_shrine": 3, "costume": 3}


## Does Bopha hold some version of the ledger? Rith's own (passed) or the one he brought after her letter.
static func has_ledger() -> bool:
	return GameState.get_flag("ledger_state") == "passed" or GameState.get_flag("ledger_arrived")


## Sankara's trust on day 8: the flag, less one if he has learned she watches him for Virendra.
static func trust() -> int:
	return int(GameState.get_flag("sankara_trust")) - (1 if GameState.get_flag("bopha_informant") else 0)


## Does Sankara believe her on day 8? A strong name is believed whoever says it. Kanha's word is enough with
## a ledger or with Bopha's own "no". Below zero trust (the family on a guard list, an informant) only a
## strong name counts: "a negative value means Sankara needs strong proof".
static func sankara_believes() -> bool:
	if GameState.get_flag("name_strength") == "strong":
		return true
	if trust() < 0 or not GameState.get_flag("kanha_ally"):
		return false
	return has_ledger() or GameState.get_flag("bopha_said_no")


## Is there a way to Sankara on day 8: Kanha's audience, Neary's servants' paths or the public route? At
## `watched` 5 Virendra's men hold the temple gate (decision O3): the paths and the public way are closed and
## only Kanha's audience is left.
static func route_open() -> bool:
	if GameState.get_flag("kanha_ally"):
		return true
	return int(GameState.get_flag("watched")) <= 4 and (GameState.get_flag("neary_ally") or GameState.get_flag("public_route"))


## Do Virendra's men find the ledger at the end of the act? Only a passed ledger that did not reach Sankara.
static func ledger_found() -> bool:
	if GameState.get_flag("ledger_state") != "passed":
		return false
	var place: String = GameState.get_flag("ledger_hidden_with")
	return FOUND_AT.has(place) and int(GameState.get_flag("watched")) >= int(FOUND_AT[place])


## End of the act: a found ledger is gone (`ledger_hidden_with = lost`). Returns true if it was found.
static func search_for_ledger() -> bool:
	if not ledger_found():
		return false
	GameState.set_flag("ledger_hidden_with", "lost")
	return true
