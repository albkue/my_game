extends RefCounted
## The story rules of Act 3 as pure functions of the flags, no scenes (vault: Storyline/Act 3 - The Crack and
## Act 3/Stone Reading and Carving). The work site asks them at the right moment; tests feed them flag sets.

const SECTIONS := 6
const SECTION_COST := 2  # phases a section of the relief takes ...
const CREW_COST := 1  # ... or this many when the crew helps
const MAX_CREW_SECTIONS := 3


## How many sections the crew can dress for him: one for each point of `workers_trust` above 1 (at most three),
## and one more once "The Tally Stick" is done.
static func crew_sections() -> int:
	var trust := clampi(int(GameState.get_flag("workers_trust")) - 1, 0, MAX_CREW_SECTIONS)
	return trust + (1 if GameState.get_flag("tally_done") else 0)


static func crew_used() -> int:
	return int(GameState.systems.get("act3", {}).get("crew_used", 0))


## What the next section of the relief will cost, without spending anything.
static func carve_cost() -> int:
	return CREW_COST if crew_used() < crew_sections() else SECTION_COST


## What the next section costs, and spends the crew's help if it was used.
static func take_carve_cost() -> int:
	var cost := carve_cost()
	if cost == CREW_COST:
		GameState.systems.get_or_add("act3", {})["crew_used"] = crew_used() + 1
	return cost


## Does Captain Khim believe an apprentice against a lord's household? Any one of the four is enough (story note,
## day 8): orders from Sankara (Bopha told him), a strong weak-wall proof, Thon's own testimony, Dara as a witness.
static func khim_believes() -> bool:
	return GameState.get_flag("name_state") == "delivered" or GameState.get_flag("wall_strength") == "strong" \
		or GameState.get_flag("thon_state") == "redeemed" or GameState.get_flag("dara_state") == "witness"
