extends RefCounted
## Pure exposure-score, fight-resolution, and ending rules for Act 5 ("Ashes"), with no scenes
## (vault: Act 5/Ashes Mechanics, sections 2b, 2c, 6; decisions D1-D12).
##
## `flags` holds Acts 0-5 registered flags; `state` holds Act 5 internal state from
## GameState.systems["act5"] (D12): proof_ledger, proof_dara, proof_order, proof_breach,
## has_plan, rith_testifying, heng_captured, sankara_held, killed_virendra, shelter,
## outcome_won, rith_locked_in.

const Act5StartRules := preload("res://scenes/systems/act5_start_rules.gd")

const MIN_EXPOSURE := -1
const MAX_EXPOSURE := 12
const EXPOSURE_THRESHOLD := 4
const DAY5_SHELTER_THRESHOLD := 5


static func _full(flags: Dictionary) -> Dictionary:
	var result := Act5StartRules.defaults().duplicate()
	result.merge(flags, true)
	return result


## Day 6 sealed-order mission availability (D2): complicit OR refused and locked in.
static func sealed_order_available(flags: Dictionary, state: Dictionary) -> bool:
	var f := _full(flags)
	return bool(f["rith_complicit"]) or bool(state.get("rith_locked_in", false))


## Day 5 night raid fight rule (D11): deterministic and visible to the player.
static func day5_fight_won(flags: Dictionary, state: Dictionary) -> bool:
	var f := _full(flags)
	var size := str(flags["camp_size"]) if flags.has("camp_size") else Act5StartRules.camp_size_for(int(f["refugees"]), int(f["truth_count"]))
	return size != "small" or int(state.get("shelter", 0)) >= DAY5_SHELTER_THRESHOLD


## Day 10 Fight path unlock & deterministic win rule (D11).
static func day10_fight_unlocked(flags: Dictionary) -> bool:
	var f := _full(flags)
	var size := str(flags["camp_size"]) if flags.has("camp_size") else Act5StartRules.camp_size_for(int(f["refugees"]), int(f["truth_count"]))
	return size == "large" and bool(f["workers_saved"]) and (bool(f["kosal_alive"]) or bool(f["khim_alive"]))


## True if any believable voice speaks at the square (counted ONCE, Act 5 - Ashes:172).
static func has_believable_voice(flags: Dictionary, state: Dictionary) -> bool:
	var f := _full(flags)
	var sankara_free: bool = bool(f["sankara_alive"]) and not bool(state.get("sankara_held", false))
	var bopha_voice_ok: bool = bool(f["bopha_alive"]) and bool(f["bopha_said_no"])
	var rith_ok: bool = bool(f["rith_alive"]) and bool(state.get("rith_testifying", false))
	return sankara_free or bopha_voice_ok or rith_ok


## Computes the exposure score (contradiction 9: ledger counted ONCE; D8: untouched house is 0).
static func exposure_score(flags: Dictionary, state: Dictionary) -> Dictionary:
	var f := _full(flags)
	var score := 0
	var breakdown: Array[String] = []

	var exposed := str(f["virendra_exposed"])
	if exposed == "accused":
		score += 2
		breakdown.append("virendra_exposed:accused(+2)")
	elif exposed == "suspected":
		score += 1
		breakdown.append("virendra_exposed:suspected(+1)")

	# Ledger counts ONCE however many routes lead to it (contradiction 9).
	var ledger_routes := bool(state.get("proof_ledger", false)) \
		or bool(state.get("proof_ledger_ta_som", false)) \
		or bool(state.get("proof_ledger_mae_srey", false)) \
		or bool(state.get("proof_ledger_sankara", false)) \
		or bool(state.get("proof_ledger_bopha", false)) \
		or bool(state.get("proof_ledger_khim", false))
	if ledger_routes:
		score += 1
		breakdown.append("proof_ledger(+1)")

	if bool(state.get("proof_dara", false)):
		score += 1
		breakdown.append("proof_dara(+1)")
	if bool(state.get("proof_order", false)):
		score += 1
		breakdown.append("proof_order(+1)")
	if bool(state.get("proof_breach", false)):
		score += 1
		breakdown.append("proof_breach(+1)")
	if bool(state.get("has_plan", false)):
		score += 1
		breakdown.append("virendras_plan(+1)")
	if has_believable_voice(f, state):
		score += 1
		breakdown.append("believable_voice(+1)")
	if bool(state.get("heng_captured", false)):
		score += 1
		breakdown.append("heng_captured(+1)")
	if bool(f["chenda_confessed"]):
		score += 1
		breakdown.append("chenda_confessed(+1)")
	if bool(f["camp_under_virendra"]):
		score -= 1
		breakdown.append("camp_under_virendra(-1)")

	score = clampi(score, MIN_EXPOSURE, MAX_EXPOSURE)
	return {"score": score, "succeeds": score >= EXPOSURE_THRESHOLD, "breakdown": breakdown}


## Resolves the Act 5 ending in priority order (two_rivers > dawn > ashes > ember).
static func resolve_ending(flags: Dictionary, state: Dictionary) -> Dictionary:
	var f := _full(flags)
	var exp := exposure_score(f, state)
	var score: int = exp["score"]
	var succeeds: bool = exp["succeeds"]
	var path := str(f["final_path"])
	var won: bool = bool(state.get("outcome_won", path != "expose" or succeeds))
	if path == "fight" and not state.has("outcome_won"):
		won = day10_fight_unlocked(flags)
	var killed_virendra: bool = bool(state.get("killed_virendra", path == "kill"))
	var warned: bool = bool(f["warned_jayasena"])
	var has_token: bool = bool(f["chenda_has_token"])

	var ending := "ember"
	var reason := "default"

	if path in ["expose", "fight"] and won and succeeds:
		if warned and has_token:
			ending = "two_rivers"
			reason = "dawn_plus_warned_and_token"
		else:
			ending = "dawn"
			reason = "exposure_succeeded"
	elif path == "kill":
		if killed_virendra:
			ending = "ashes"
			reason = "killed_virendra_in_secret"
		else:
			ending = "ember"
			reason = "spared_virendra_escaped"
	elif path == "leave":
		ending = "ember"
		reason = "left_through_channels"
	elif not won:
		ending = "ashes"
		reason = "camp_scattered"
	elif str(f["indra_state"]) == "killed" and not succeeds:
		ending = "ashes"
		reason = "indra_killed_low_exposure"
	elif path == "fight" and won and not succeeds:
		ending = "ember"
		reason = "won_fight_low_exposure"

	return {
		"ending": ending,
		"reason": reason,
		"exposure_score": score,
		"exposure_succeeds": succeeds,
		"cham_blames_survivors": (ending == "ashes" and path == "kill" and killed_virendra and not warned),
		"cham_pursues_camp": (path == "leave" and not warned),
		"breakdown": exp["breakdown"],
	}
