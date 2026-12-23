extends RefCounted
## Pure start-state rules for Act 5 ("Ashes"), with no scenes (vault: Act 5/Ashes Mechanics, section 2a).
## Inputs are plain Dictionaries of Acts 0-4 flags so tests can enumerate hundreds of flag sets cleanly.

const FLAGS_PATH := "res://data/flags.json"
const MIN_STAT := 0
const MAX_STAT := 10
const START_BY_SIZE := {"small": 3, "medium": 4, "large": 5}
const MOAT_WATER_BONUS := {"low": -1, "normal": 0, "high": 1}

static var _defaults := {}


## Every registered flag at its default (data/flags.json).
static func defaults() -> Dictionary:
	if _defaults.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FLAGS_PATH))
		var registry: Dictionary = parsed["flags"]
		for flag_name: String in registry:
			var initial: Variant = registry[flag_name]["default"]
			_defaults[flag_name] = int(initial) if registry[flag_name]["type"] == "int" else initial
	return _defaults


## Current flags from GameState as a plain Dictionary.
static func from_game_state() -> Dictionary:
	var result := {}
	for flag_name: String in defaults():
		result[flag_name] = GameState.get_flag(flag_name)
	return result


static func _full(flags: Dictionary) -> Dictionary:
	var result := defaults().duplicate()
	result.merge(flags, true)
	return result


## Computes the camp size category from refugees (0-4) + truth_count (0-3).
static func camp_size_for(refugees: int, truth_count: int) -> String:
	var total := refugees + truth_count
	if total <= 1:
		return "small"
	if total <= 4:
		return "medium"
	return "large"


## First surviving leader in story order: Sankara, Mae Srey, Rith, Bopha, else Pheap.
static func leader_for(f: Dictionary) -> String:
	if f["sankara_alive"]:
		return "Sankara"
	if f["mae_srey_alive"]:
		return "Mae Srey"
	if f["rith_alive"]:
		return "Rith"
	if f["bopha_alive"]:
		return "Bopha"
	return "Pheap"


## Full Act 5 start state derived from Acts 0-4 flags (D1-D7, D12).
static func start(flags: Dictionary) -> Dictionary:
	var f := _full(flags)
	var size := camp_size_for(int(f["refugees"]), int(f["truth_count"]))
	var base_stat: int = START_BY_SIZE[size]
	var water_bonus: int = MOAT_WATER_BONUS.get(str(f["moat_night"]), 0)
	if f["reservoir_drained"]:  # the gate ran half open all night with the moat already dry
		water_bonus -= 1

	var companions: Array[Dictionary] = []
	if f["rith_alive"]:
		companions.append({"id": "rith", "name": "Rith", "role": "water"})
	if f["bopha_alive"]:
		companions.append({"id": "bopha", "name": "Bopha", "role": "trust"})
	if f["kosal_alive"]:
		companions.append({"id": "kosal", "name": "Kosal", "role": "shelter"})
	if f["mae_srey_alive"]:
		companions.append({"id": "mae_srey", "name": "Mae Srey", "role": "food"})
	if f["sankara_alive"]:
		companions.append({"id": "sankara", "name": "Sankara", "role": "court"})
	if int(f["trust_farmers"]) >= 2:
		companions.append({"id": "pheap", "name": "Pheap", "role": "food"})

	var deaths_to_explain: Array[String] = []
	for key: String in ["rith", "bopha", "kosal", "mae_srey", "thon", "ta_som", "dara", "khim"]:
		if not f["%s_alive" % key]:
			deaths_to_explain.append(key)

	var ledger_place: String = str(f["ledger_hidden_with"])
	var bopha_ledger_accessible: bool = (
		ledger_place in ["bopha_mat", "kanha_shrine", "costume"]
		and (f["bopha_alive"] or f["kanha_alive"])
	)
	var proof_routes := {
		"ledger_ta_som": ledger_place == "ta_som",
		"ledger_mae_srey": ledger_place == "mae_srey",
		"ledger_sankara": ledger_place == "sankara" and f["sankara_alive"],
		"ledger_bopha": bopha_ledger_accessible,
		"ledger_khim": ledger_place == "khim",
		"dara_copies": f["dara_state"] == "witness" or f["dara_alive"],  # D5
		"sealed_order": f["rith_complicit"],  # D2: rith_locked_in checked via systems["act5"] when available
		"breach_stone": f["wall_strength"] == "strong" or f["kosal_alive"],
	}

	return {
		"camp_size": size,
		"leader": leader_for(f),
		"companions": companions,
		"food_start": clampi(base_stat, MIN_STAT, MAX_STAT),
		"water_start": clampi(base_stat + water_bonus, MIN_STAT, MAX_STAT),  # D6
		"shelter_start": clampi(base_stat, MIN_STAT, MAX_STAT),
		"trust_start": clampi(base_stat, MIN_STAT, MAX_STAT),
		"shelter_worker_bonus": 1 if f["workers_saved"] else 0,  # D3
		"palace_shortcut": bool(f["palace_warned"]),  # D4
		"virendra_day5_mode": "raid" if f["virendra_exposed"] == "accused" else "visit",
		"rith_confession_due": bool(f["rith_alive"] and f["rith_complicit"]),
		"deaths_to_explain": deaths_to_explain,
		"proof_routes": proof_routes,
		"mae_srey_house_mark": bool(f["mae_srey_alive"]),
		"rith_body_at_gate": not bool(f["rith_alive"]),
	}
