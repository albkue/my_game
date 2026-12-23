extends Node
## Act 4, slice 1: the rules of the night (scenes/systems/act4_rules.gd) against the tables of the vault notes
## (Storyline/Act 4 - The Night of Fire and Act 4/Night of Fire Mechanics), in three layers: table rows one by
## one, saved flag sets of Acts 1 to 3 with hand-written expectations, and properties over thousands of random
## flag sets and choices. No scenes, nothing saved. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 20000 res://tests/test_act4_rules.tscn

const Rules := preload("res://scenes/systems/act4_rules.gd")

var _failed := false
var _registry := {}


func _ready() -> void:
	await get_tree().process_frame
	_registry = JSON.parse_string(FileAccess.get_file_as_string("res://data/flags.json"))["flags"]
	_test_positions()
	_test_truth_count()
	_test_moat()
	_test_segment2()
	_test_segment3()
	_test_segment4()
	_test_fates()
	_test_exposure()
	_test_saved_sets()
	_test_game_state()
	_test_through()
	_test_properties()
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok


func _flags(of: Dictionary, c: Dictionary = {}) -> Dictionary:
	return Rules.resolve(of, c)["flags"]


func _pos(of: Dictionary, who: String) -> String:
	return Rules.start(of)["positions"][who]


# ------------------------------------------------------------------------------------- the tables, row by row

func _test_positions() -> void:
	_check(_pos({"ledger_state": "hidden"}, "rith") == "reservoir_far", "Rith: a ledger given to Virendra sends him to the far reservoir")
	_check(_pos({"virendra_suspicion": 5}, "rith") == "reservoir_far", "Rith: suspicion 5 (transferred) sends him to the far reservoir")
	_check(_pos({"ledger_state": "hidden", "rith_promoted": true}, "rith") == "reservoir_far", "Rith: signed and then transferred, the far reservoir wins (D2)")
	_check(_pos({"rith_promoted": true}, "rith") == "gate_house", "Rith: chief engineer is at the gate house")
	_check(_pos({}, "rith") == "canal", "Rith: otherwise in the canal district")
	_check(_pos({"name_state": "carried_home", "name_state_x": 0}, "bopha") == "home", "Bopha: a name carried home puts her at home")
	_check(_pos({"name_state": "delivered", "watched": 5}, "bopha") == "palace_sankara", "Bopha: a delivered name puts her with Sankara, before the shrine row")
	_check(_pos({"bopha_informant": true}, "bopha") == "palace_virendra", "Bopha: informant, summoned by Virendra")
	_check(_pos({"bopha_informant": true, "bopha_said_no": true, "watched": 3}, "bopha") == "shrine", "Bopha: she refused him, so the informant row does not apply (shrine at watched 3)")
	_check(_pos({"bopha_informant": true, "bopha_said_no": true}, "bopha") == "quarters", "Bopha: she refused him and is not watched: the dancers' quarters")
	_check(_pos({"watched": 3}, "bopha") == "shrine", "Bopha: watched 3 is the far shrine")
	_check(_pos({"watched": 2}, "bopha") == "quarters", "Bopha: watched 2 is the quarters")
	_check(_pos({"name_state": "carried_home", "bopha_informant": true}, "bopha") == "home", "Bopha: first matching row wins (home before informant)")
	_check(_pos({"wall_state": "repaired"}, "kosal") == "embankment_workers", "Kosal: repaired wall, with the workers")
	_check(_pos({"wall_state": "guarded_repaired"}, "kosal") == "embankment_workers", "Kosal: guarded and repaired, with the workers")
	_check(_pos({"wall_state": "guarded"}, "kosal") == "embankment_guards", "Kosal: guarded wall, with Khim's guards")
	_check(_pos({"wall_state": "weak", "kosal_famous": true}, "kosal") == "feast", "Kosal: famous and a weak wall: the feast")
	_check(_pos({"wall_state": "weak"}, "kosal") == "camp", "Kosal: weak wall, not famous: the camp")
	_check(_pos({"wall_state": "repaired", "kosal_famous": true}, "kosal") == "embankment_workers", "Kosal: famous but a repaired wall: still the embankment")


func _test_truth_count() -> void:
	var all := {"ledger_state": "passed", "name_state": "delivered", "wall_state": "repaired"}
	_check(Rules.start(all)["truth_count"] == 3, "truth: ledger passed and delivered, name delivered, wall repaired = 3")
	_check(Rules.start({"ledger_state": "passed", "name_state": "wasted", "wall_state": "weak"})["truth_count"] == 0, "truth: a passed ledger that never reached Sankara does not count")
	_check(Rules.start({"ledger_state": "kept", "name_state": "kept", "wall_state": "weak"})["truth_count"] == 0, "truth: kept pieces never count")
	_check(Rules.start({"name_state": "carried_home"})["truth_count"] == 1, "truth: a name carried home counts")
	_check(Rules.start({"name_state": "delivered"})["truth_count"] == 1, "truth: delivered without a passed ledger: only the name")
	_check(Rules.start({"ledger_state": "passed", "name_state": "delivered"})["truth_count"] == 2, "truth: passed ledger and delivered name = 2")
	for wall in ["guarded", "repaired", "guarded_repaired"]:
		_check(Rules.start({"wall_state": wall})["truth_count"] == 1, "truth: wall %s counts" % wall)
	_check(Rules.start({"wall_state": "weak"})["truth_count"] == 0, "truth: a weak wall does not count")
	_check(Rules.start({"ledger_state": "passed", "name_state": "delivered", "ledger_arrived": true})["pieces"]["ledger"], "truth: ledger_arrived changes nothing (D15)")
	_check(not Rules.start({"ledger_state": "kept", "ledger_arrived": true, "name_state": "delivered"})["pieces"]["ledger"], "truth: a ledger that only arrived does not count (D15)")
	_check(Rules.resolve(all, {})["severity"] == 3, "severity equals the truth count (D7)")


func _test_moat() -> void:
	# An open gate lowers the moat one step before the attackers cross; the moat changes only the refugees
	# (+1 high, 0 normal, -1 low, clamped to 0..4). Rows: start moat, gate, night moat, refugees.
	var rows := [
		["high", "open", "normal", 0], ["normal", "open", "low", 0], ["low", "open", "low", 0],
		["high", "closed", "high", 1], ["normal", "closed", "normal", 0], ["low", "closed", "low", 0],
	]
	for row: Array in rows:
		var of := {"moat_state": row[0]}
		var c := {"s2_route": "alone_leave"}
		if row[1] == "closed":  # the crew closes the gate
			of["trust_crew"] = 2
			c = {"s2_route": "crew_stay"}
		var flags := _flags(of, c)
		var label := "moat %s, gate %s" % [row[0], row[1]]
		_check(flags["water_gate"] == row[1], label + ": the gate is " + row[1])
		_check(flags["moat_night"] == row[2], label + ": the night moat is " + row[2])
		_check(flags["refugees"] == row[3], label + ": refugees %d" % row[3])
	# The sum is clamped once, after the moat: the far Rith's +1 and a low moat's -1 make 0.
	var far_low := _flags({"ledger_state": "hidden", "moat_state": "normal"}, {})  # open gate: normal becomes low
	_check(far_low["moat_night"] == "low" and far_low["refugees"] == 0, "refugees: the far Rith's +1 and the low moat's -1 make 0")
	var far_high := _flags({"ledger_state": "hidden", "moat_state": "high"}, {})  # open gate: high becomes normal
	_check(far_high["moat_night"] == "normal" and far_high["refugees"] == 1, "refugees: far Rith, high moat, open gate: the moat steps to normal, 1")


func _test_segment2() -> void:
	var gate := {"rith_promoted": true, "rith_signed": true}
	_check(_flags(gate, {"s2_order": "obey"})["water_gate"] == "open", "S2 complicit, obey: the gate is open")
	_check(_flags(gate, {"s2_order": "obey"})["rith_complicit"], "S2 complicit, obey: rith_complicit")
	_check(_flags(gate, {"s2_order": "pretend"})["water_gate"] == "half", "S2 complicit, pretend: half open")
	_check(not _flags(gate, {"s2_order": "pretend"})["rith_complicit"], "S2 complicit, pretend: not complicit")
	_check(Rules.resolve(gate, {"s2_order": "obey"})["cards"].has("order"), "S2 complicit: the card of Virendra's order")
	var refuse_channels := gate.duplicate()
	refuse_channels["knows_old_channels"] = true
	_check(_flags(refuse_channels, {"s2_order": "refuse", "s2_route": "channels"})["water_gate"] == "closed", "S2 refuse, escape by the old channels: he closes the gate")
	var refuse_crew := gate.duplicate()
	refuse_crew["trust_crew"] = 1
	_check(_flags(refuse_crew, {"s2_order": "refuse", "s2_route": "alone_try"})["rith_alive"] == false, "S2 refuse, Sambath breaks the bar: closing it alone is still fatal")
	var locked := _flags(gate, {"s2_order": "refuse", "s2_route": "channels"})
	_check(locked["water_gate"] == "open" and locked["rith_alive"], "S2 refuse with no escape: locked in, the gate stays open, Rith lives (D6)")
	# Not complicit, in the city.
	var crew := {"trust_crew": 2}
	_check(_flags(crew, {"s2_route": "crew_stay"})["water_gate"] == "closed", "S2 city, crew: closed")
	_check(not _flags(crew, {"s2_route": "crew_stay"})["rith_warned_family"], "S2 crew, stay: the family is not warned")
	_check(_flags(crew, {"s2_route": "crew_run"})["rith_warned_family"], "S2 crew, run to the river: the family is warned")
	_check(_flags(crew, {"s2_route": "crew_run"})["water_gate"] == "half", "S2 crew, run: without him they only get it halfway")
	# Running costs the city: the half gate drains the moat a step, unlike staying or a late closing.
	var high := {"trust_crew": 2, "moat_state": "high"}
	_check(_flags(high, {"s2_route": "crew_run"})["moat_night"] == "normal" and _flags(high, {"s2_route": "crew_stay"})["moat_night"] == "high",
		"S2 crew, run: the moat drops a step; staying keeps it")
	_check(_flags(high, {"s2_route": "crew_stay", "s2_timer_ok": false})["moat_night"] == "high", "a late closing still leaves the moat as it was")
	# Whatever the moat held, running costs the camp one water at the start of Act 5.
	var start_rules := load("res://scenes/systems/act5_start_rules.gd")
	for moat: String in ["low", "normal", "high"]:
		var flags := {"trust_crew": 2, "moat_state": moat}
		var water := func(route: String) -> int:
			var after: Dictionary = _flags(flags, {"s2_route": route})
			after["truth_count"] = 2  # the same camp for both, so only the water differs
			after["refugees"] = 2
			return start_rules.start(after)["water_start"]
		_check(water.call("crew_stay") - water.call("crew_run") == 1, "S2 crew, run with a %s moat: the camp starts with one water less" % moat)
	_check(not _flags({"trust_crew": 2, "moat_state": "low"}, {"s2_route": "crew_stay"})["reservoir_drained"], "staying drains nothing")
	_check(_flags({"knows_old_channels": true}, {"s2_route": "channels"})["water_gate"] == "closed", "S2 city, old channels: closed")
	_check(not _flags({"knows_old_channels": true}, {"s2_route": "channels"})["rith_warned_family"], "S2 old channels: no time to warn the family")
	var alone := _flags({}, {"s2_route": "alone_try"})
	_check(alone["water_gate"] == "closed" and not alone["rith_alive"], "S2 alone, try: closed, and Rith dies")
	_check(Rules.resolve({}, {"s2_route": "alone_try"})["cards"].has("heng_gave_order"), "S2 alone, try: the card of Steward Heng")
	var leave := _flags({}, {"s2_route": "alone_leave"})
	_check(leave["water_gate"] == "open" and leave["rith_warned_family"] and leave["rith_alive"], "S2 alone, leave: gate open, family warned")
	_check(_flags({}, {"s2_route": "crew_stay"})["water_gate"] == "open" and Rules.resolve({}, {"s2_route": "crew_stay"})["reasons"].has("s2_bad_route"), "S2 a route that is not open is noted and treated as leaving")
	_check(Rules.routes({}).size() == 2, "S2 routes: alone only, with no crew and no channels")
	_check(Rules.routes({"trust_crew": 2, "knows_old_channels": true}).size() == 5, "S2 routes: all five when both are open")
	_check(_flags(crew, {"s2_route": "crew_stay", "s2_timer_ok": false})["water_gate"] == "half", "S2 the countdown ran out: half open (D5)")
	# Guarded gate: the kept ledger delivered to Khim at dusk, with orders.
	var kept := {"ledger_state": "kept", "ledger_hidden_with": "ta_som", "name_state": "delivered"}
	var guarded := _flags(kept, {"dusk_khim": true})
	_check(guarded["water_gate"] == "closed" and guarded["ledger_hidden_with"] == "khim", "S1/S2 Khim has orders: the gate is guarded and he holds the ledger (D16)")
	_check(Rules.resolve(kept, {"dusk_khim": true})["cards"].has("men_at_gate"), "S2 guarded: the card of Virendra's men at the gate")
	_check(_flags(kept, {"dusk_khim": false, "s2_route": "alone_leave"})["water_gate"] == "open", "S2 not taken to Khim: no guard")
	var no_orders := {"ledger_state": "kept", "ledger_hidden_with": "ta_som"}
	_check(_flags(no_orders, {"dusk_khim": true, "s2_route": "alone_leave"})["water_gate"] == "open", "S1 Khim without orders only promises to read it in the morning")
	_check(_flags(no_orders, {"dusk_khim": true})["ledger_hidden_with"] == "khim", "S1 Khim still keeps the ledger")
	var guard_wall := {"ledger_state": "kept", "ledger_hidden_with": "mae_srey", "wall_state": "guarded"}
	_check(_flags(guard_wall, {"dusk_khim": true})["water_gate"] == "closed", "S1 Kosal reported to Khim (guarded wall): orders exist")
	_check(_flags({"ledger_state": "kept", "ledger_hidden_with": "room", "name_state": "delivered"}, {"dusk_khim": true, "s2_route": "alone_leave"})["ledger_hidden_with"] == "room", "S1 a ledger under the floor board is not Khim's to take")
	_check(_flags({"ledger_state": "kept", "ledger_hidden_with": "ta_som", "virendra_suspicion": 5}, {"dusk_khim": true})["ledger_hidden_with"] == "ta_som", "S1 a transferred Rith cannot take it to Khim")
	# Transferred.
	var far := _flags({"virendra_suspicion": 5}, {})
	_check(far["water_gate"] == "open" and far["rith_alive"] and far["refugees"] >= 0, "S2 transferred: he is too late, the gate is open")


func _test_segment3() -> void:
	for wall in ["repaired", "guarded", "guarded_repaired"]:
		var flags := _flags({"wall_state": wall}, {})
		_check(flags["embankment"] == "held" and flags["kosal_alive"] and flags["workers_saved"], "S3 %s: the embankment holds" % wall)
	var weak := {"wall_state": "weak"}
	var hold_allies := _flags({"wall_state": "weak", "workers_trust": 2}, {"s3_kosal": "hold"})
	_check(hold_allies["embankment"] == "breached_late" and hold_allies["kosal_alive"], "S3 weak, hold with allies: breached late, Kosal lives")
	_check(hold_allies["mae_srey_alive"], "S3 holding the breach saves Mae Srey")
	var hold_alone := _flags(weak, {"s3_kosal": "hold"})
	_check(hold_alone["embankment"] == "breached" and not hold_alone["kosal_alive"], "S3 weak, hold alone: Kosal dies")
	_check(not _flags({"wall_state": "weak", "workers_trust": 1}, {"s3_kosal": "hold"})["kosal_alive"], "S3 one ally is not enough")
	var lead := _flags(weak, {"s3_kosal": "lead_away"})
	_check(lead["embankment"] == "breached" and lead["kosal_alive"] and lead["workers_saved"], "S3 weak, lead away: breached, workers saved")
	var feast := _flags({"wall_state": "weak", "kosal_famous": true}, {"s3_kosal": "hold"})
	_check(feast["embankment"] == "breached" and feast["kosal_alive"], "S3 at the feast he arrives after the breach and lives")
	_check(not feast["workers_saved"], "S3 feast without the workers' trust: not saved (draft)")
	_check(_flags({"wall_state": "weak", "kosal_famous": true, "workers_trust": 2}, {})["workers_saved"], "S3 feast with the workers' trust: they got out (draft)")
	# Thon (D3): dies only where a section can fall.
	for wall in ["weak", "guarded"]:
		_check(not _flags({"wall_state": wall, "thon_state": "redeemed"}, {"s3_kosal": "lead_away"})["thon_alive"], "S3 redeemed Thon dies when the wall is %s" % wall)
	for wall in ["repaired", "guarded_repaired"]:
		_check(_flags({"wall_state": wall, "thon_state": "redeemed"}, {})["thon_alive"], "S3 redeemed Thon lives when the wall is %s" % wall)
	_check(_flags({"wall_state": "weak", "thon_state": "shamed"}, {"s3_kosal": "lead_away"})["thon_alive"], "S3 Thon who was not redeemed is not at risk")
	# Cards.
	_check(Rules.resolve({"told_indra_gate": "full"}, {})["cards"].has("boy_guided_boats"), "S3 Indra on the lead boat (full): the card")
	_check(Rules.resolve({"told_indra_gate": "vague"}, {})["cards"].has("boy_guided_boats"), "S3 Indra on the lead boat (vague): the card")
	_check(not Rules.resolve({"told_indra_gate": "none"}, {})["cards"].has("boy_guided_boats"), "S3 no Indra: no card")
	var broken := {"wall_state": "weak", "wall_strength": "strong"}
	_check(Rules.resolve(broken, {"s3_kosal": "lead_away"})["cards"].has("breach_prepared"), "S3 a broken wall with proof: 'The breach was prepared' (D9)")
	_check(not Rules.resolve({"wall_state": "weak"}, {"s3_kosal": "lead_away"})["cards"].has("breach_prepared"), "S3 a broken wall without proof: no card")
	_check(not Rules.resolve({"wall_state": "repaired", "wall_strength": "strong"}, {})["cards"].has("breach_prepared"), "S3 a wall that holds: no card")
	# The crossing sets rith_warned_family.
	var crossing := {"trust_crew": 2, "wall_state": "repaired"}
	_check(_flags(crossing, {"s2_route": "crew_stay", "s3_cross": "with_rith"})["rith_warned_family"], "S3 crossing: going with Rith warns the family")
	_check(not _flags(crossing, {"s2_route": "crew_stay", "s3_cross": "stay"})["rith_warned_family"], "S3 crossing: staying does not")
	_check(not _flags({"wall_state": "repaired"}, {"s2_route": "alone_try", "s3_cross": "with_rith"})["rith_warned_family"], "S3 crossing: a dead Rith cannot meet Kosal")


func _test_segment4() -> void:
	var with_sankara := {"name_state": "delivered", "bopha_voice": 2}
	_check(_flags(with_sankara, {"s4_sankara": "back"})["sankara_alive"], "S4 Sankara: back for him with voice 2: he lives")
	_check(not _flags({"name_state": "delivered", "bopha_voice": 1}, {"s4_sankara": "back"})["sankara_alive"], "S4 Sankara: voice 1 is not enough")
	_check(not _flags(with_sankara, {"s4_sankara": "follow"})["sankara_alive"], "S4 Sankara: following the dancers, he dies")
	_check(not _flags({"watched": 1}, {})["sankara_alive"], "S4 Sankara: Bopha not at the palace, he dies (fates table)")
	var ledger := {"name_state": "delivered", "ledger_state": "passed", "ledger_hidden_with": "sankara", "bopha_voice": 3}
	_check(_flags(ledger, {"s4_sankara": "follow"})["ledger_hidden_with"] == "lost", "S4 Sankara dies holding the ledger: it is lost")
	_check(_flags(ledger, {"s4_sankara": "back"})["ledger_hidden_with"] == "sankara", "S4 Sankara lives: he keeps the ledger")
	_check(_flags({"ledger_hidden_with": "ta_som", "name_state": "delivered"}, {"s4_sankara": "follow"})["ledger_hidden_with"] == "ta_som", "S4 a ledger elsewhere is not lost with Sankara")
	# The informant.
	var informant := {"bopha_informant": true}
	_check(not _flags(informant, {})["bopha_alive"], "S4 informant with no ally: Bopha dies")
	for ally in ["neary_ally", "leakena_ally", "kanha_ally"]:
		var of := informant.duplicate()
		of[ally] = true
		_check(_flags(of, {})["bopha_alive"], "S4 informant with %s: she escapes" % ally)
		_check(Rules.resolve(of, {})["cards"].has("house_untouched"), "S4 informant with %s: 'Virendra's house untouched'" % ally)
	_check(not Rules.resolve(informant, {})["cards"].has("house_untouched"), "S4 informant who dies sees no card")
	# The shrine.
	_check(not _flags({"watched": 5}, {"s4_shrine_ok": false})["bopha_alive"], "S4 shrine at watched 5, caught: she dies")
	_check(_flags({"watched": 5}, {"s4_shrine_ok": true})["bopha_alive"], "S4 shrine at watched 5, unseen: she lives")
	_check(_flags({"watched": 5, "leakena_ally": true}, {"s4_shrine_ok": false})["bopha_alive"], "S4 shrine at watched 5 with Leakena: she lives")
	_check(_flags({"watched": 4}, {"s4_shrine_ok": false})["bopha_alive"], "S4 shrine at watched 4, caught: never fatal (D8)")
	# The warning at dusk.
	_check(_flags({"name_state": "kept", "kanha_ally": true}, {"dusk_warn": "kanha"})["palace_warned"], "S1 a kept name told to Kanha: palace_warned")
	_check(_flags({"name_state": "kept", "neary_ally": true}, {"dusk_warn": "neary"})["palace_warned"], "S1 a kept name told to Neary: palace_warned")
	_check(not _flags({"name_state": "kept"}, {"dusk_warn": "kanha"})["palace_warned"], "S1 no ally, no warning")
	_check(not _flags({"name_state": "wasted", "kanha_ally": true}, {"dusk_warn": "kanha"})["palace_warned"], "S1 only a kept name can be passed on")
	_check(_flags({"name_state": "kept", "kanha_ally": true, "moat_state": "high"}, {"dusk_warn": "kanha", "s2_route": "alone_leave"})["refugees"] == 1, "S1 palace_warned adds a refugee group (high moat, open gate: normal, 0)")
	# Refugee sources.
	var home := {"name_state": "carried_home", "moat_state": "high"}
	_check(_flags(home, {"s4_home": "back", "s2_route": "alone_leave"})["refugees"] == 1, "S4 home, back for the neighbours: +1")
	var cross := {"name_state": "carried_home", "moat_state": "high", "trust_crew": 2, "wall_state": "repaired"}
	_check(_flags(cross, {"s2_route": "crew_stay", "s4_cross": "lead"})["refugees"] == 2, "S4 crossing, lead the neighbours out: +1 (and the high moat +1)")
	_check(_flags(cross, {"s2_route": "crew_stay", "s4_cross": "search"})["refugees"] == 1, "S4 crossing, search for Chenda: no refugee group")


func _test_fates() -> void:
	_check(not _flags({"wall_state": "weak"}, {})["khim_alive"], "fate: Khim dies at the river gate if the wall was not guarded")
	_check(_flags({"wall_state": "guarded"}, {})["khim_alive"], "fate: Khim lives if guarded")
	_check(_flags({"wall_state": "guarded_repaired"}, {})["khim_alive"], "fate: Khim lives if guarded and repaired")
	_check(not _flags({"wall_state": "repaired"}, {})["khim_alive"], "fate: Khim dies if the wall was only repaired")
	_check(not _flags({"dara_state": "missing"}, {})["dara_alive"], "fate: Dara dies if Virendra removed him (D4)")
	for state in ["silent", "fled", "witness"]:
		_check(_flags({"dara_state": state}, {})["dara_alive"], "fate: Dara lives with dara_state %s" % state)
	_check(_flags({"kanha_ally": true}, {})["kanha_alive"] and not _flags({}, {})["kanha_alive"], "fate: Kanha lives only with kanha_ally")
	var channels := {"knows_old_channels": true}
	_check(not _flags(channels, {"s2_route": "channels"})["ta_som_alive"], "fate: the channels are used at dawn: Ta Som dies")
	_check(not _flags({"knows_old_channels": true, "ta_som_bond": 0, "trust_crew": 3}, {"s2_route": "crew_stay"})["ta_som_alive"], "fate: the Sambath route also costs Ta Som (decision 4)")
	_check(_flags({}, {})["ta_som_alive"], "fate: Ta Som lives when the channels are unknown")
	_check(_flags({"knows_old_channels": true, "ledger_state": "hidden"}, {})["ta_som_alive"], "fate: a transferred Rith never reaches the channels (D2)")
	_check(_flags({"knows_old_channels": true}, {"s2_route": "alone_try"})["ta_som_alive"], "fate: a dead Rith does not use the channels")
	_check(_flags({"name_state": "carried_home"}, {})["mae_srey_alive"], "fate: Mae Srey lives if the name was carried home")
	_check(_flags({"trust_crew": 2}, {"s2_route": "crew_run"})["mae_srey_alive"], "fate: Mae Srey lives if Rith warned the family")
	_check(not _flags({}, {"s2_route": "alone_try"})["mae_srey_alive"], "fate: Mae Srey dies if nobody warned the family (Rith died at the gate)")
	_check(_flags({}, {"s2_route": "alone_leave"})["mae_srey_alive"], "fate: Mae Srey lives if Rith ran home instead of closing the gate")
	var fates: Dictionary = Rules.resolve({"workers_trust": 2, "vichet_safe": true}, {})["fates"]
	_check(fates["mok"] and fates["vichet"], "fate: Mok lives with workers_trust 2; Vichet lives if vichet_safe (derived, not stored)")


func _test_exposure() -> void:
	_check(_flags({"ledger_state": "passed", "name_state": "delivered", "wall_state": "repaired"}, {})["virendra_exposed"] == "accused", "exposure: truth 3 is accused")
	var strong := {"name_state": "delivered", "bopha_voice": 2, "ledger_state": "kept", "ledger_hidden_with": "ta_som"}
	_check(_flags(strong, {"dusk_khim": true, "s4_sankara": "back"})["virendra_exposed"] == "accused", "exposure: Sankara lives and a strong card exists: accused")
	_check(_flags(strong, {"dusk_khim": true, "s4_sankara": "follow"})["virendra_exposed"] == "suspected", "exposure: a strong card but Sankara dead: suspected")
	_check(_flags({"name_state": "delivered", "ledger_state": "passed"}, {})["virendra_exposed"] == "suspected", "exposure: truth 2 is suspected")
	_check(_flags({}, {"s2_route": "alone_try"})["virendra_exposed"] == "suspected", "exposure: Heng's card alone is suspected")
	_check(_flags({}, {"s2_route": "alone_leave"})["virendra_exposed"] == "none", "exposure: nothing is none (reachable)")
	_check(_flags({"told_indra_gate": "full"}, {"s2_route": "alone_leave"})["virendra_exposed"] == "none", "exposure: 'A boy guided the boats' is no evidence against Virendra (D9)")


# ------------------------------------------------------------------------------------- saved flag sets

func _test_saved_sets() -> void:
	# A careful run: everything delivered, the wall guarded and repaired, the crew and Ta Som on his side.
	var careful := {
		"ledger_state": "passed", "ledger_strength": "strong", "ledger_hidden_with": "sankara", "name_state": "delivered", "name_strength": "strong",
		"wall_state": "guarded_repaired", "wall_strength": "strong", "thon_state": "redeemed", "workers_trust": 4, "trust_crew": 3,
		"knows_old_channels": true, "ta_som_bond": 3, "bopha_voice": 3, "neary_ally": true, "kanha_ally": true, "moat_state": "high", "dara_state": "witness",
		"vichet_safe": true, "told_indra_gate": "none",
	}
	var c := {"s2_route": "channels", "s3_cross": "with_rith", "s4_sankara": "back", "s4_cross": "lead"}
	var r := Rules.resolve(careful, c)
	var f: Dictionary = r["flags"]
	_check(r["start"]["truth_count"] == 3 and r["severity"] == 3, "careful run: truth 3")
	_check(f["water_gate"] == "closed" and f["moat_night"] == "high" and f["embankment"] == "held", "careful run: gate closed, moat high, embankment held")
	_check(f["rith_alive"] and f["bopha_alive"] and f["kosal_alive"] and f["thon_alive"] and f["sankara_alive"] and f["khim_alive"], "careful run: Rith, Bopha, Kosal, Thon, Sankara and Khim live")
	_check(not f["ta_som_alive"], "careful run: only Ta Som is lost, by his own choice at the channels")
	_check(f["virendra_exposed"] == "accused" and f["mae_srey_alive"] and f["ledger_hidden_with"] == "sankara", "careful run: Virendra accused, Mae Srey and the ledger safe")
	_check(f["refugees"] == 1, "careful run: refugees come from the high moat (+1); Bopha is at the palace and meets no one")
	# A careless run: nothing done, the ledger given to Virendra, a weak wall.
	var careless := {"ledger_state": "hidden", "name_state": "missed", "wall_state": "weak", "dara_state": "missing", "moat_state": "low", "rith_promoted": true, "rith_signed": true}
	r = Rules.resolve(careless, {"s3_kosal": "hold"})
	f = r["flags"]
	_check(r["start"]["truth_count"] == 0 and r["start"]["positions"]["rith"] == "reservoir_far", "careless run: truth 0, Rith at the far reservoir")
	_check(f["water_gate"] == "open" and f["moat_night"] == "low" and not f["kosal_alive"] and not f["mae_srey_alive"], "careless run: the gate opens, the moat is low, Kosal dies holding the breach, Mae Srey dies")
	_check(f["virendra_exposed"] == "none" and f["refugees"] == 0 and not f["dara_alive"], "careless run: Virendra is a hero, no refugees, Dara gone")
	# A transferred run by suspicion 5, ledger kept and carried away.
	r = Rules.resolve({"virendra_suspicion": 5, "ledger_state": "kept", "ledger_hidden_with": "none", "knows_old_channels": true}, {"dusk_khim": true})
	f = r["flags"]
	_check(f["rith_alive"] and f["ta_som_alive"] and f["ledger_hidden_with"] == "none" and f["water_gate"] == "open", "transferred run: alive, Ta Som lives, nobody took the ledger to Khim")
	# A complicit run: chief engineer who signed.
	r = Rules.resolve({"rith_promoted": true, "rith_signed": true, "name_state": "carried_home", "wall_state": "repaired"}, {"s2_order": "obey"})
	f = r["flags"]
	_check(f["rith_complicit"] and f["water_gate"] == "open" and r["cards"].has("order"), "complicit run: obeying opens the gate and gives the card")
	_check(f["mae_srey_alive"] and r["start"]["truth_count"] == 2, "complicit run: the name was carried home and the wall repaired: truth 2, Mae Srey lives")
	# A mixed run: Bopha informant without allies, a kept ledger with Khim.
	r = Rules.resolve({"bopha_informant": true, "ledger_state": "kept", "ledger_hidden_with": "mae_srey", "wall_state": "guarded", "name_state": "kept"}, {"dusk_khim": true, "s2_route": "alone_leave"})
	f = r["flags"]
	_check(not f["bopha_alive"] and f["water_gate"] == "closed" and f["ledger_hidden_with"] == "khim" and f["khim_alive"], "mixed run: Bopha dies, Khim's guard holds the gate and keeps the ledger")


func _test_game_state() -> void:
	GameState.reset()
	GameState.set_flag("name_state", "carried_home")
	GameState.set_flag("wall_state", "repaired")
	var from_game: Dictionary = Rules.from_game_state()
	_check(from_game["name_state"] == "carried_home" and from_game.size() == Rules.defaults().size(), "from_game_state carries every registered flag")
	_check(Rules.start(from_game)["truth_count"] == 2, "start() works on the game's own flags")
	GameState.reset()


# ------------------------------------------------------------------------------------- the night as far as it was played

func _test_through() -> void:
	var informant := {"bopha_informant": true}
	_check(Rules.resolve(informant, {}, 3)["flags"]["bopha_alive"] == true, "through segment 3: Bopha is still alive (her scene has not been played)")
	_check(Rules.resolve(informant, {}, 4)["flags"]["bopha_alive"] == false, "through segment 4: she is dead")
	var weak := {"wall_state": "weak", "workers_trust": 0}
	_check(Rules.resolve(weak, {"s3_kosal": "hold"}, 2)["flags"]["kosal_alive"] == true and Rules.resolve(weak, {"s3_kosal": "hold"}, 3)["flags"]["kosal_alive"] == false, "Kosal dies only once segment 3 is over")
	_check(Rules.resolve({"moat_state": "normal"}, {"s2_route": "alone_leave"}, 1)["flags"]["moat_night"] == "normal" and Rules.resolve({"moat_state": "normal"}, {"s2_route": "alone_leave"}, 2)["flags"]["moat_night"] == "low", "the night moat keeps its default until segment 2 is over")
	_check(Rules.resolve({"name_state": "delivered", "ledger_state": "passed", "ledger_hidden_with": "sankara"}, {"s4_sankara": "follow"}, 3)["flags"]["ledger_hidden_with"] == "sankara", "the ledger is lost with Sankara only in segment 4")
	_check(Rules.resolve({"name_state": "delivered", "ledger_state": "passed", "ledger_hidden_with": "sankara"}, {"s4_sankara": "follow"}, 4)["flags"]["ledger_hidden_with"] == "lost", "the ledger is lost with Sankara after segment 4")
	_check(Rules.resolve({"told_indra_gate": "full"}, {}, 2)["cards"].is_empty() and Rules.resolve({"told_indra_gate": "full"}, {}, 3)["cards"].has("boy_guided_boats"), "a card is found in its own segment, not before")
	_check(Rules.resolve({}, {"s2_route": "alone_try"}, 1)["flags"]["rith_alive"] == true and Rules.resolve({}, {"s2_route": "alone_try"}, 2)["flags"]["rith_alive"] == false, "Rith dies in segment 2")
	_check(Rules.resolve({"knows_old_channels": true}, {"s2_route": "channels"}, 4)["flags"]["ta_som_alive"] == true and Rules.resolve({"knows_old_channels": true}, {"s2_route": "channels"})["flags"]["ta_som_alive"] == false, "Ta Som dies at dawn only")
	_check(Rules.resolve({"ledger_state": "passed", "name_state": "delivered", "wall_state": "repaired"}, {})["flags"]["virendra_exposed"] == "accused" and Rules.resolve({"ledger_state": "passed", "name_state": "delivered", "wall_state": "repaired"}, {}, 4)["flags"]["virendra_exposed"] == "none", "Virendra is exposed at dawn only")


# ------------------------------------------------------------------------------------- properties

func _random_flags(rng: RandomNumberGenerator) -> Dictionary:
	var of := {}
	for flag_name: String in Rules.defaults():
		var spec: Dictionary = _registry[flag_name]
		if spec["type"] == "bool":
			of[flag_name] = rng.randf() < 0.4
		elif spec["type"] == "int":
			of[flag_name] = rng.randi_range(int(spec["min"]), int(spec["max"]))
		elif spec["type"] == "enum":
			var values: Array = spec["values"]
			of[flag_name] = values[rng.randi_range(0, values.size() - 1)]
	return of


func _random_choices(rng: RandomNumberGenerator) -> Dictionary:
	var c := {}
	for key: String in Rules.CHOICES:
		var values: Array = Rules.CHOICES[key]
		c[key] = values[rng.randi_range(0, values.size() - 1)]
	return c


func _test_properties() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	var runs := 4000
	var bad := {"truth": 0, "refugees": 0, "moat": 0, "registry": 0, "positions": 0, "ledger": 0, "dead_kosal": 0, "mae": 0, "determinism": 0, "start_pieces": 0, "rith": 0}
	var seen := {"accused": 0, "suspected": 0, "none": 0, "dead_rith": 0, "dead_bopha": 0, "dead_kosal": 0, "guarded": 0}
	for i in runs:
		var of := _random_flags(rng)
		var c := _random_choices(rng)
		var r: Dictionary = Rules.resolve(of, c)
		var f: Dictionary = r["flags"]
		var st: Dictionary = r["start"]
		var pieces: Dictionary = st["pieces"]
		var count := int(pieces["ledger"]) + int(pieces["name"]) + int(pieces["wall"])
		if st["truth_count"] != count or count < 0 or count > 3 or f["truth_count"] != count:
			bad["truth"] += 1
		if f["refugees"] < 0 or f["refugees"] > 4:
			bad["refugees"] += 1
		# Changing only the moat changes only the moat and the refugees (and, if Rith ran from the gate, whether
		# the reservoir paid for it instead).
		var other: Dictionary = of.duplicate()
		other["moat_state"] = ["low", "normal", "high"][rng.randi_range(0, 2)]
		var f2: Dictionary = Rules.resolve(other, c)["flags"]
		for key: String in f:
			if key != "moat_night" and key != "refugees" and not (key == "reservoir_drained" and c.get("s2_route") == "crew_run") and f[key] != f2[key]:
				bad["moat"] += 1
		# Every output is a registered flag with a legal value.
		for key: String in f:
			if not _registry.has(key):
				bad["registry"] += 1
				continue
			var spec: Dictionary = _registry[key]
			if spec.has("values") and not (f[key] in spec["values"]):
				bad["registry"] += 1
			if spec.has("min") and (f[key] < spec["min"] or f[key] > spec["max"]):
				bad["registry"] += 1
		# One position per character.
		var positions: Dictionary = st["positions"]
		if positions.size() != 3 or not (positions["rith"] in ["reservoir_far", "gate_house", "canal"]) \
				or not (positions["bopha"] in ["home", "palace_sankara", "palace_virendra", "shrine", "quarters"]) \
				or not (positions["kosal"] in ["embankment_workers", "embankment_guards", "feast", "camp"]):
			bad["positions"] += 1
		# The ledger is lost exactly when Sankara died holding it.
		var held_by_sankara: bool = of["ledger_hidden_with"] == "sankara"
		var khim_took: bool = f["ledger_hidden_with"] == "khim"
		if held_by_sankara and not khim_took:
			if f["sankara_alive"] != (f["ledger_hidden_with"] == "sankara") or (not f["sankara_alive"] and f["ledger_hidden_with"] != "lost"):
				bad["ledger"] += 1
		# Kosal dies only holding a weak breach without allies.
		if not f["kosal_alive"] and not (of["wall_state"] == "weak" and int(of["workers_trust"]) < 2 and c["s3_kosal"] == "hold" and of["wall_state"] == "weak"):
			bad["dead_kosal"] += 1
		# Mae Srey dies only when nobody warned the family.
		if not f["mae_srey_alive"] and (of["name_state"] == "carried_home" or f["rith_warned_family"] or f["embankment"] == "breached_late"):
			bad["mae"] += 1
		# Rith dies only closing the gate alone.
		if not f["rith_alive"] and not r["reasons"].has("s2_alone_try"):
			bad["rith"] += 1
		# Same inputs, same outputs.
		if Rules.resolve(of, c)["flags"] != f:
			bad["determinism"] += 1
		seen[f["virendra_exposed"]] += 1
		seen["dead_rith"] += int(not f["rith_alive"])
		seen["dead_bopha"] += int(not f["bopha_alive"])
		seen["dead_kosal"] += int(not f["kosal_alive"])
		seen["guarded"] += int(r["cards"].has("men_at_gate"))
	for key: String in bad:
		_check(bad[key] == 0, "property over %d random runs: %s (%d violations)" % [runs, key, bad[key]])
	for key: String in seen:
		_check(seen[key] > 0, "reachable over %d random runs: %s (%d)" % [runs, key, seen[key]])
	print("INFO exposure counts ", seen)
