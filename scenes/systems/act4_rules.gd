extends RefCounted
## The story rules of Act 4, "The Night of Fire", as pure functions of the Acts 1 to 3 flags and the player's
## choices during the night, no scenes (vault: Storyline/Act 4 - The Night of Fire and Act 4/Night of Fire
## Mechanics, rules R1 to R10). The segments ask them; tests feed them flag sets.
##
## `flags` is a Dictionary of flag values (any flag missing takes its default from data/flags.json), `choices` a
## Dictionary of what the player decided (a missing key means "not asked"). Both are plain data, so a test can
## build thousands of them. `from_game_state()` builds `flags` for the game.

const FLAGS_PATH := "res://data/flags.json"
const MAX_REFUGEES := 4
const MOAT_STEPS: Array[String] = ["low", "normal", "high"]
## The cards that point at Virendra (decision D9: "A boy guided the boats" points at the Cham and is left out).
const EVIDENCE: Array[String] = ["men_at_gate", "order", "heng_gave_order", "breach_prepared", "house_untouched"]
const STRONG: Array[String] = ["men_at_gate", "order"]
## The choice keys and their legal values; a test or a bot picks from here.
const CHOICES := {
	"dusk_khim": [true, false],
	"dusk_warn": ["none", "kanha", "neary"],
	"s2_order": ["obey", "refuse", "pretend"],
	"s2_route": ["crew_stay", "crew_run", "channels", "alone_try", "alone_leave"],
	"s2_timer_ok": [true, false],
	"s3_kosal": ["hold", "lead_away"],
	"s3_destination": ["river", "temple"],
	"s3_cross": ["with_rith", "stay"],
	"s4_sankara": ["back", "follow"],
	"s4_quarters": ["temple", "home"],
	"s4_home": ["stay", "back"],
	"s4_cross": ["search", "lead"],
	"s4_shrine_ok": [true, false],
}

## The segment after which each output is settled. The rules read the whole night, with the default for a choice not
## yet made; `resolve(flags, choices, through)` keeps the flags of later segments at their defaults, so a character
## does not die in the flags before the segment that shows it (a dead Bopha would lose her own segment).
const FLAG_SEGMENT := {
	"truth_count": 0, "palace_warned": 1, "ledger_hidden_with": 1, "water_gate": 2, "rith_alive": 2, "rith_complicit": 2,
	"rith_warned_family": 2, "rith_at_river": 2, "rith_note_left": 2, "reservoir_drained": 2, "moat_night": 2, "embankment": 3, "kosal_alive": 3, "workers_saved": 3,
	"thon_alive": 3, "kosal_at_river": 3, "bopha_alive": 4, "sankara_alive": 4, "bopha_to_river": 4, "mae_srey_alive": 4,
	"refugees": 4, "kanha_alive": 5, "dara_alive": 5, "khim_alive": 5, "ta_som_alive": 5, "virendra_exposed": 5,
}
## The segment in which each evidence card is found.
const CARD_SEGMENT := {"order": 2, "men_at_gate": 2, "heng_gave_order": 2, "boy_guided_boats": 3, "breach_prepared": 3, "house_untouched": 4}

static var _defaults := {}


## Every flag at its default (data/flags.json).
static func defaults() -> Dictionary:
	if _defaults.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FLAGS_PATH))
		var registry: Dictionary = parsed["flags"]
		for flag_name: String in registry:
			var initial: Variant = registry[flag_name]["default"]
			_defaults[flag_name] = int(initial) if registry[flag_name]["type"] == "int" else initial
	return _defaults


## The flags the game holds now, as a plain Dictionary.
static func from_game_state() -> Dictionary:
	var result := {}
	for flag_name: String in defaults():
		result[flag_name] = GameState.get_flag(flag_name)
	return result


static func _full(flags: Dictionary) -> Dictionary:
	var result := defaults().duplicate()
	result.merge(flags, true)
	return result


## What is known before the night begins: where each character is, the truth pieces, the moat and Khim's orders.
static func start(flags: Dictionary) -> Dictionary:
	var f := _full(flags)
	var wall: String = f["wall_state"]
	var pieces := {
		"ledger": f["ledger_state"] == "passed" and f["name_state"] == "delivered",  # R1: kept pieces never count
		"name": f["name_state"] == "delivered" or f["name_state"] == "carried_home",
		"wall": wall != "weak",
	}
	var truth := 0
	for piece: String in pieces:
		if pieces[piece]:
			truth += 1
	return {
		"positions": {"rith": _rith_position(f), "bopha": _bopha_position(f), "kosal": _kosal_position(f)},
		"pieces": pieces,
		"truth_count": truth,
		"moat_start": f["moat_state"],
		"khim_orders": f["name_state"] == "delivered" or wall == "guarded" or wall == "guarded_repaired",
	}


## Rows are checked in order; the first that matches applies.
static func _rith_position(f: Dictionary) -> String:
	if f["ledger_state"] == "hidden" or int(f["virendra_suspicion"]) >= 5:
		return "reservoir_far"
	if f["rith_promoted"]:
		return "gate_house"
	return "canal"


static func _bopha_position(f: Dictionary) -> String:
	if f["name_state"] == "carried_home":
		return "home"
	if f["name_state"] == "delivered":
		return "palace_sankara"
	if f["bopha_informant"] and not f["bopha_said_no"]:
		return "palace_virendra"
	if int(f["watched"]) >= 3:
		return "shrine"
	return "quarters"


static func _kosal_position(f: Dictionary) -> String:
	var wall: String = f["wall_state"]
	if wall == "repaired" or wall == "guarded_repaired":
		return "embankment_workers"
	if wall == "guarded":
		return "embankment_guards"
	if f["kosal_famous"] and wall == "weak":
		return "feast"
	return "camp"


## The routes open to Rith at the gate when it has to be closed (R4); the player picks one.
static func routes(flags: Dictionary) -> Array[String]:
	var f := _full(flags)
	var result: Array[String] = []
	if int(f["trust_crew"]) >= 2:
		result.append_array(["crew_stay", "crew_run"])
	if f["knows_old_channels"]:
		result.append("channels")
	result.append_array(["alone_try", "alone_leave"])
	return result


## The whole night. Returns {"flags": the Act 4 flags it writes, "cards": ids, "fates": {name: {alive, cause}},
## "severity": 0 to 3, "start": start(), "reasons": rule ids that fired}.
static func resolve(flags: Dictionary, choices: Dictionary, through := 5) -> Dictionary:
	var f := _full(flags)
	var st := start(f)
	var pos: Dictionary = st["positions"]
	var out := {
		"truth_count": st["truth_count"], "water_gate": "open", "embankment": "held", "rith_alive": true,
		"bopha_alive": true, "kosal_alive": true, "rith_complicit": false, "rith_warned_family": false,
		"sankara_alive": false, "palace_warned": false, "workers_saved": false, "ledger_hidden_with": f["ledger_hidden_with"],
	}
	var cards: Array[String] = []
	var reasons: Array[String] = []
	var refugees := 0
	var rith_free := true  # false when Heng's men lock Rith in the gate house

	# Segment 1: a kept ledger taken to Captain Khim; a kept name sent to the palace by an ally.
	var khim_has_ledger: bool = pos["rith"] != "reservoir_far" and f["ledger_state"] == "kept" \
		and (f["ledger_hidden_with"] == "ta_som" or f["ledger_hidden_with"] == "mae_srey") and choices.get("dusk_khim", false)
	if khim_has_ledger:
		out["ledger_hidden_with"] = "khim"
		reasons.append("s1_khim")
	var warn: String = choices.get("dusk_warn", "none")
	if f["name_state"] == "kept" and ((warn == "kanha" and f["kanha_ally"]) or (warn == "neary" and f["neary_ally"])):
		out["palace_warned"] = true
		refugees += 1
		reasons.append("s1_warned")

	# Segment 2: the signal (R4).
	if pos["rith"] == "reservoir_far":
		refugees += 1  # he arrives on the reservoir road as people flee
		reasons.append("s2_far")
	elif pos["rith"] == "gate_house" and f["rith_signed"]:
		cards.append("order")
		var order: String = choices.get("s2_order", "obey")
		if order == "obey":
			out["water_gate"] = "open"
			out["rith_complicit"] = true
			reasons.append("s2_obey")
		elif order == "pretend":
			out["water_gate"] = "half"
			reasons.append("s2_pretend")
		else:
			reasons.append("s2_refuse")
			if f["knows_old_channels"] or int(f["trust_crew"]) >= 1:
				_close_gate(f, choices, out, cards, reasons)
			else:
				rith_free = false  # locked in until dawn; the gate stays open
				reasons.append("s2_locked")
	elif choices.get("dusk_khim", false) and khim_has_ledger and st["khim_orders"]:
		out["water_gate"] = "closed"
		cards.append("men_at_gate")
		reasons.append("s2_guarded")
	else:
		_close_gate(f, choices, out, cards, reasons)
	var rith_at_river: bool = out["rith_alive"] and rith_free

	# The moat (R2): an open gate lowers it one step before segment 4. So does the gate Rith ran from: the price of
	# going to the family (a late closing or a jammed gate still holds the water back).
	var moat_index := MOAT_STEPS.find(st["moat_start"])
	if out["water_gate"] == "open" or reasons.has("s2_crew_run"):
		moat_index = maxi(moat_index - 1, 0)
	var moat_night: String = MOAT_STEPS[moat_index]
	out["moat_night"] = moat_night
	# A moat already dry cannot drop, so there the half gate is paid from the reservoir: less water at the camp.
	out["reservoir_drained"] = reasons.has("s2_crew_run") and st["moat_start"] == "low"

	# Segment 3: the boats (R5).
	var wall: String = f["wall_state"]
	if wall != "weak":
		out["embankment"] = "held"
		out["workers_saved"] = true
		reasons.append("s3_held")
	elif pos["kosal"] == "feast":
		out["embankment"] = "breached"
		out["workers_saved"] = int(f["workers_trust"]) >= 2  # draft: they get out by themselves if they trust him
		reasons.append("s3_feast")
	else:  # a weak wall: from the camp Kosal runs to the embankment when the first ram falls (D1)
		var stand: String = choices.get("s3_kosal", "lead_away")
		var allies: bool = int(f["workers_trust"]) >= 2
		if stand == "hold" and allies:
			out["embankment"] = "breached_late"
			out["workers_saved"] = true
			reasons.append("s3_hold_allies")
		elif stand == "hold":
			out["embankment"] = "breached"
			out["kosal_alive"] = false
			reasons.append("s3_hold_alone")
		else:
			out["embankment"] = "breached"
			out["workers_saved"] = true
			reasons.append("s3_lead_away")
	var thon_alive: bool = not (f["thon_state"] == "redeemed" and (wall == "weak" or wall == "guarded"))
	var told: String = f["told_indra_gate"]
	if told == "full" or told == "vague":
		cards.append("boy_guided_boats")
	if out["embankment"] != "held" and f["wall_strength"] != "none" and (out["kosal_alive"] or out["workers_saved"]):
		cards.append("breach_prepared")
	# The crossing: Kosal and Rith meet at the burning landing; going with Rith counts as warning the family.
	var led_to_river: bool = wall == "weak" and pos["kosal"] != "feast" and choices.get("s3_kosal", "lead_away") == "lead_away" \
		and choices.get("s3_destination", "river") == "river"
	var kosal_at_river: bool = out["kosal_alive"] and (choices.get("s3_cross", "stay") == "with_rith" or led_to_river)
	if out["rith_alive"] and out["kosal_alive"] and rith_at_river:
		reasons.append("s3_cross")
		if choices.get("s3_cross", "stay") == "with_rith":
			out["rith_warned_family"] = true

	# Segment 4: the fire (R6).
	var bopha_pos: String = pos["bopha"]
	var bopha_to_river := false
	match bopha_pos:
		"palace_sankara":
			if choices.get("s4_sankara", "follow") == "back" and int(f["bopha_voice"]) >= 2:
				out["sankara_alive"] = true
				reasons.append("s4_sankara_saved")
			else:
				reasons.append("s4_sankara_lost")
		"palace_virendra":
			if f["neary_ally"] or f["leakena_ally"] or f["kanha_ally"]:
				cards.append("house_untouched")
				reasons.append("s4_informant_escape")
			else:
				out["bopha_alive"] = false
				reasons.append("s4_informant_dead")
		"shrine":
			if int(f["watched"]) >= 5 and not f["leakena_ally"] and not choices.get("s4_shrine_ok", true):
				out["bopha_alive"] = false
				reasons.append("s4_shrine_dead")
		"quarters":
			bopha_to_river = choices.get("s4_quarters", "temple") == "home"
		"home":
			bopha_to_river = true
			if choices.get("s4_home", "stay") == "back":
				refugees += 1
				reasons.append("s4_home_back")
	if bopha_pos == "palace_sankara" or bopha_pos == "palace_virendra":
		bopha_to_river = false
	if out["bopha_alive"] and bopha_to_river and (rith_at_river or kosal_at_river):
		reasons.append("s4_cross")
		if choices.get("s4_cross", "search") == "lead":
			refugees += 1
	if not out["sankara_alive"] and out["ledger_hidden_with"] == "sankara":
		out["ledger_hidden_with"] = "lost"  # the ledger dies with him
		reasons.append("s4_ledger_lost")

	# Refugees (R3): the sources, then the moat once, then the clamp.
	if moat_night == "high":
		refugees += 1
	elif moat_night == "low":
		refugees -= 1
	out["refugees"] = clampi(refugees, 0, MAX_REFUGEES)

	# The named fates that no scene sets (R9).
	out["bopha_to_river"] = out["bopha_alive"] and bopha_to_river  # she runs for the river district: the crossing in the smoke
	out["kosal_at_river"] = kosal_at_river
	out["rith_at_river"] = rith_at_river  # Rith is free and alive in the river district: the crossings can happen
	# Killed, sent away or locked in: the account he left with Mae Srey speaks for him in Act 5.
	out["rith_note_left"] = not out["rith_alive"] or pos["rith"] == "reservoir_far" or not rith_free
	out["mae_srey_alive"] = f["name_state"] == "carried_home" or out["rith_warned_family"] or out["embankment"] == "breached_late"
	out["thon_alive"] = thon_alive
	out["khim_alive"] = wall == "guarded" or wall == "guarded_repaired"
	out["dara_alive"] = f["dara_state"] != "missing"
	out["kanha_alive"] = f["kanha_ally"]
	out["ta_som_alive"] = not (f["knows_old_channels"] and out["rith_alive"] and pos["rith"] != "reservoir_far")

	# Virendra's exposure (R10).
	var exposed := "none"
	var strong := false
	var evidence := false
	for card: String in cards:
		strong = strong or STRONG.has(card)
		evidence = evidence or EVIDENCE.has(card)
	if int(st["truth_count"]) == 3 or (out["sankara_alive"] and strong):
		exposed = "accused"
	elif int(st["truth_count"]) == 2 or evidence:
		exposed = "suspected"
	out["virendra_exposed"] = exposed

	if through < 5:  # the night is only settled as far as it has been played
		var lost: bool = out["ledger_hidden_with"] == "lost" and through < 4
		for key: String in FLAG_SEGMENT:
			if int(FLAG_SEGMENT[key]) > through:
				out[key] = defaults()[key]
		if lost:
			out["ledger_hidden_with"] = f["ledger_hidden_with"]  # it is lost with Sankara in segment 4, not before
		cards = cards.filter(func(card_id: String) -> bool: return int(CARD_SEGMENT[card_id]) <= through)
	var fates := {}
	for who: String in ["rith", "bopha", "kosal", "mae_srey", "thon", "sankara", "ta_som", "dara", "khim", "kanha"]:
		fates[who] = out["%s_alive" % who]
	fates["mok"] = out["kosal_alive"] or int(f["workers_trust"]) >= 2
	fates["vichet"] = f["vichet_safe"]
	return {"flags": out, "cards": cards, "fates": fates, "severity": st["truth_count"], "start": st, "reasons": reasons}


## The gate is open and Rith must close it: the player's route (R4). A route that is not open is treated as
## "leave the gate" and noted. A late closing (the countdown ran out) leaves the gate half open.
static func _close_gate(f: Dictionary, choices: Dictionary, out: Dictionary, cards: Array[String], reasons: Array[String]) -> void:
	var route: String = choices.get("s2_route", "alone_leave")
	if not routes(f).has(route):
		reasons.append("s2_bad_route")
		route = "alone_leave"
	reasons.append("s2_" + route)
	if route == "alone_leave":
		out["rith_warned_family"] = true
		return
	out["water_gate"] = "closed" if choices.get("s2_timer_ok", true) else "half"
	if route == "alone_try":
		out["rith_alive"] = false
		cards.append("heng_gave_order")  # his body is found with the card
	elif route == "crew_stay" or route == "crew_run":
		cards.append("heng_gave_order")  # draft: the crew's testimony
		if route == "crew_run":
			out["water_gate"] = "half"  # one pair of hands short, however quick the crew are
			out["rith_warned_family"] = true
