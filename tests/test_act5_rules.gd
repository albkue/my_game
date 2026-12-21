extends Node
## 3-layer rule test suite for Act 5 ("Ashes") pure rule files (no scenes, no save slots mutated).
## Layer 1: Every row of Ashes Mechanics.md §2a-2c, D1-D12, contradiction 9 ledger dedup.
## Layer 2: 12 representative saved flag sets from Acts 0-4.
## Layer 3: Property loop over 2000 random valid flag/state combinations.

const StartRules := preload("res://scenes/systems/act5_start_rules.gd")
const EndRules := preload("res://scenes/systems/act5_end_rules.gd")

var _passed := 0
var _failed := 0


func _ready() -> void:
	_layer1_start_table()
	_layer1_exposure_and_fights()
	_layer1_endings()
	_layer2_saved_flag_sets()
	_layer3_properties()
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)


func _layer1_start_table() -> void:
	# camp_size thresholds: 0-1 small, 2-4 medium, 5+ large
	_check(StartRules.camp_size_for(0, 0) == "small", "camp_size 0+0 is small")
	_check(StartRules.camp_size_for(1, 0) == "small", "camp_size 1+0 is small")
	_check(StartRules.camp_size_for(1, 1) == "medium", "camp_size 1+1 is medium")
	_check(StartRules.camp_size_for(2, 2) == "medium", "camp_size 2+2 is medium")
	_check(StartRules.camp_size_for(2, 3) == "large", "camp_size 2+3 is large")
	_check(StartRules.camp_size_for(4, 3) == "large", "camp_size 4+3 is large")

	# D1 & D6: start stats by camp_size and moat_night water bonus
	var s_small := StartRules.start({"refugees": 0, "truth_count": 0, "moat_night": "low"})
	_check(s_small["camp_size"] == "small", "small start camp_size")
	_check(s_small["food_start"] == 3 and s_small["shelter_start"] == 3 and s_small["trust_start"] == 3, "small starts at 3")
	_check(s_small["water_start"] == 2, "low moat gives -1 starting water (3 -> 2)")

	var s_med := StartRules.start({"refugees": 2, "truth_count": 1, "moat_night": "normal"})
	_check(s_med["camp_size"] == "medium" and s_med["water_start"] == 4, "medium normal moat starts at 4")

	var s_large := StartRules.start({"refugees": 3, "truth_count": 2, "moat_night": "high"})
	_check(s_large["camp_size"] == "large" and s_large["water_start"] == 6, "large high moat gives +1 water (5 -> 6)")

	# Leader priority: Sankara > Mae Srey > Rith > Bopha > Pheap
	_check(StartRules.start({"sankara_alive": true, "mae_srey_alive": true})["leader"] == "Sankara", "leader Sankara first")
	_check(StartRules.start({"sankara_alive": false, "mae_srey_alive": true, "rith_alive": true})["leader"] == "Mae Srey", "leader Mae Srey second")
	_check(StartRules.start({"sankara_alive": false, "mae_srey_alive": false, "rith_alive": true, "bopha_alive": true})["leader"] == "Rith", "leader Rith third")
	_check(StartRules.start({"sankara_alive": false, "mae_srey_alive": false, "rith_alive": false, "bopha_alive": true})["leader"] == "Bopha", "leader Bopha fourth")
	_check(StartRules.start({"sankara_alive": false, "mae_srey_alive": false, "rith_alive": false, "bopha_alive": false})["leader"] == "Pheap", "leader Pheap fallback")

	# Rith, Bopha, Kosal, Mae Srey dead checks
	var all_dead := StartRules.start({
		"rith_alive": false, "bopha_alive": false, "kosal_alive": false, "mae_srey_alive": false,
		"sankara_alive": false, "thon_alive": false, "ta_som_alive": false, "dara_alive": false, "khim_alive": false,
		"kanha_alive": false, "ledger_hidden_with": "bopha_mat", "dara_state": "missing", "wall_strength": "none",
	})
	_check(all_dead["deaths_to_explain"].size() == 8, "all 8 named deaths queued for Day 2")
	_check(all_dead["rith_body_at_gate"] == true, "dead Rith triggers water-gate body scene")
	_check(all_dead["mae_srey_house_mark"] == false, "dead Mae Srey triggers silent knife scene")
	_check(all_dead["proof_routes"]["ledger_bopha"] == false, "dead Bopha + dead Kanha hides ledger (contradiction 8)")
	_check(all_dead["proof_routes"]["dara_copies"] == false, "dead Dara + missing hides copies (D5)")
	_check(all_dead["proof_routes"]["breach_stone"] == false, "dead Kosal + none wall_strength hides breach stone")

	# Contradiction 8: Kanha alive reveals Bopha's hiding place even when Bopha died
	var kanha_saves := StartRules.start({"bopha_alive": false, "kanha_alive": true, "ledger_hidden_with": "costume"})
	_check(kanha_saves["proof_routes"]["ledger_bopha"] == true, "Kanha alive unlocks Bopha hiding-place ledger")

	# D5: Dara witness unlocks copies even if Dara died
	var dara_witness := StartRules.start({"dara_alive": false, "dara_state": "witness"})
	_check(dara_witness["proof_routes"]["dara_copies"] == true, "Dara witness unlocks copies even when dead (D5)")

	# D3, D4, Day 5 Virendra mode, rith_complicit confession
	var perks := StartRules.start({"workers_saved": true, "palace_warned": true, "virendra_exposed": "accused", "rith_alive": true, "rith_complicit": true, "trust_farmers": 2})
	_check(perks["shelter_worker_bonus"] == 1, "workers_saved gives +1 shelter bonus (D3)")
	_check(perks["palace_shortcut"] == true, "palace_warned unlocks shortcut (D4)")
	_check(perks["virendra_day5_mode"] == "raid", "accused Virendra triggers Day 5 night raid")
	_check(perks["rith_confession_due"] == true, "complicit living Rith triggers Day 6 confession")
	_check(perks["companions"].any(func(c: Dictionary) -> bool: return c["id"] == "pheap"), "trust_farmers >= 2 adds Pheap food role")

	var visit := StartRules.start({"virendra_exposed": "suspected"})
	_check(visit["virendra_day5_mode"] == "visit", "suspected Virendra triggers Day 5 visit")


func _layer1_exposure_and_fights() -> void:
	# Contradiction 9: multiple ledger routes count ONCE (disable default sankara_alive to isolate ledger)
	var multi_ledger := EndRules.exposure_score({"sankara_alive": false}, {
		"proof_ledger": true,
		"proof_ledger_ta_som": true,
		"proof_ledger_mae_srey": true,
		"proof_ledger_sankara": true,
		"proof_ledger_bopha": true,
	})
	_check(multi_ledger["score"] == 1, "ledger counted ONCE even with multiple route flags (contradiction 9)")

	# Believable voice counts ONCE even if Sankara + Bopha + Rith all qualify
	var voice := EndRules.exposure_score(
		{"sankara_alive": true, "bopha_alive": true, "bopha_said_no": true, "rith_alive": true},
		{"sankara_held": false, "rith_testifying": true}
	)
	_check(voice["score"] == 1, "believable voice counted ONCE across Sankara/Bopha/Rith")

	# Held Sankara alone does NOT count as believable voice
	var held_sankara := EndRules.exposure_score({"sankara_alive": true, "bopha_alive": false, "rith_alive": false}, {"sankara_held": true})
	_check(held_sankara["score"] == 0, "held Sankara is not a free believable voice")

	# D8: untouched house does not add exposure points (disable default sankara_alive to isolate)
	var untouched := EndRules.exposure_score({"virendra_exposed": "none", "sankara_alive": false}, {"house_untouched": true})
	_check(untouched["score"] == 0, "house_untouched adds 0 exposure (D8)")

	# Full stack + camp_under_virendra penalty
	var maxed := EndRules.exposure_score(
		{"virendra_exposed": "accused", "sankara_alive": true, "chenda_confessed": true, "camp_under_virendra": true},
		{"proof_ledger": true, "proof_dara": true, "proof_order": true, "proof_breach": true, "has_plan": true, "heng_captured": true}
	)
	# 2 + 1 + 1 + 1 + 1 + 1 + 1 + 1 + 1 - 1 = 9
	_check(maxed["score"] == 9 and maxed["succeeds"] == true, "full exposure minus camp_under_virendra = 9")

	# Minimum floor -1
	var floored := EndRules.exposure_score({"virendra_exposed": "none", "sankara_alive": false, "bopha_alive": false, "rith_alive": false, "camp_under_virendra": true}, {})
	_check(floored["score"] == -1 and floored["succeeds"] == false, "minimum exposure score is -1")

	# D2: sealed order available for rith_complicit OR rith_locked_in
	_check(EndRules.sealed_order_available({"rith_complicit": true}, {}) == true, "sealed order on rith_complicit (D2)")
	_check(EndRules.sealed_order_available({"rith_complicit": false}, {"rith_locked_in": true}) == true, "sealed order on rith_locked_in (D2)")
	_check(EndRules.sealed_order_available({"rith_complicit": false}, {"rith_locked_in": false}) == false, "no sealed order otherwise (D2)")

	# D11: Day 5 & Day 10 deterministic fight rules
	_check(EndRules.day5_fight_won({"camp_size": "medium"}, {"shelter": 0}) == true, "Day 5 fight won on medium camp (D11)")
	_check(EndRules.day5_fight_won({"camp_size": "small"}, {"shelter": 5}) == true, "Day 5 fight won on shelter >= 5 (D11)")
	_check(EndRules.day5_fight_won({"camp_size": "small"}, {"shelter": 4}) == false, "Day 5 fight lost on small camp + shelter 4 (D11)")
	_check(EndRules.day10_fight_unlocked({"camp_size": "large", "workers_saved": true, "kosal_alive": true, "khim_alive": false}) == true, "Day 10 fight unlocked with Kosal (D11)")
	_check(EndRules.day10_fight_unlocked({"camp_size": "large", "workers_saved": true, "kosal_alive": false, "khim_alive": true}) == true, "Day 10 fight unlocked with Khim (D11)")
	_check(EndRules.day10_fight_unlocked({"camp_size": "large", "workers_saved": false, "kosal_alive": true}) == false, "Day 10 fight locked without workers_saved")


func _layer1_endings() -> void:
	# Two Rivers (highest priority)
	var tr_res := EndRules.resolve_ending(
		{"final_path": "expose", "virendra_exposed": "accused", "sankara_alive": true, "chenda_confessed": true, "warned_jayasena": true, "chenda_has_token": true},
		{"proof_ledger": true}
	)
	_check(tr_res["ending"] == "two_rivers", "Two Rivers on expose + 4+ + warned + token")

	# Dawn (missing token blocks Two Rivers)
	var dawn_res := EndRules.resolve_ending(
		{"final_path": "expose", "virendra_exposed": "accused", "sankara_alive": true, "chenda_confessed": true, "warned_jayasena": true, "chenda_has_token": false},
		{"proof_ledger": true}
	)
	_check(dawn_res["ending"] == "dawn", "Dawn when token missing even if warned_jayasena")

	# Kill + killed_virendra = Ashes; contradiction 7 changes cham_blames_survivors
	var kill_unwarned := EndRules.resolve_ending({"final_path": "kill", "warned_jayasena": false}, {"killed_virendra": true})
	_check(kill_unwarned["ending"] == "ashes" and kill_unwarned["cham_blames_survivors"] == true, "Kill unwarned -> Ashes, Cham blames survivors")
	var kill_warned := EndRules.resolve_ending({"final_path": "kill", "warned_jayasena": true}, {"killed_virendra": true})
	_check(kill_warned["ending"] == "ashes" and kill_warned["cham_blames_survivors"] == false, "Kill warned -> Ashes, Cham does NOT blame survivors (contradiction 7)")

	# Kill spared -> Ember
	var kill_spared := EndRules.resolve_ending({"final_path": "kill"}, {"killed_virendra": false})
	_check(kill_spared["ending"] == "ember", "Spared Virendra -> Ember")

	# Leave + contradiction 7 pursuit flag
	var leave_unwarned := EndRules.resolve_ending({"final_path": "leave", "warned_jayasena": false}, {})
	_check(leave_unwarned["ending"] == "ember" and leave_unwarned["cham_pursues_camp"] == true, "Leave unwarned -> Ember, Cham pursues")
	var leave_warned := EndRules.resolve_ending({"final_path": "leave", "warned_jayasena": true}, {})
	_check(leave_warned["ending"] == "ember" and leave_warned["cham_pursues_camp"] == false, "Leave warned -> Ember, no pursuit (contradiction 7)")

	# Failed expose -> Ashes
	var fail_exp := EndRules.resolve_ending({"final_path": "expose", "virendra_exposed": "none", "sankara_alive": false, "bopha_alive": false}, {})
	_check(fail_exp["ending"] == "ashes", "Failed expose -> Ashes")

	# Won fight with low exposure -> Ember
	var fight_low := EndRules.resolve_ending(
		{"final_path": "fight", "camp_size": "large", "workers_saved": true, "kosal_alive": true, "virendra_exposed": "none", "sankara_alive": false, "bopha_alive": false},
		{"outcome_won": true}
	)
	_check(fight_low["ending"] == "ember", "Won fight with low exposure -> Ember")


func _layer2_saved_flag_sets() -> void:
	var sets: Array[Dictionary] = [
		{"name": "careful_two_rivers", "flags": {"refugees": 4, "truth_count": 3, "virendra_exposed": "accused", "sankara_alive": true, "bopha_alive": true, "rith_alive": true, "kosal_alive": true, "mae_srey_alive": true, "workers_saved": true, "palace_warned": true, "warned_jayasena": true, "chenda_has_token": true, "final_path": "expose", "moat_night": "high"}, "state": {"proof_ledger": true, "proof_dara": true, "has_plan": true}, "expect_ending": "two_rivers", "expect_size": "large"},
		{"name": "careful_no_token_dawn", "flags": {"refugees": 3, "truth_count": 3, "virendra_exposed": "accused", "sankara_alive": true, "warned_jayasena": true, "chenda_has_token": false, "final_path": "expose"}, "state": {"proof_ledger": true}, "expect_ending": "dawn", "expect_size": "large"},
		{"name": "careless_expose_fail", "flags": {"refugees": 0, "truth_count": 0, "virendra_exposed": "none", "sankara_alive": false, "bopha_alive": false, "rith_alive": false, "final_path": "expose"}, "state": {}, "expect_ending": "ashes", "expect_size": "small"},
		{"name": "transferred_rith_leave", "flags": {"refugees": 2, "truth_count": 1, "rith_alive": true, "final_path": "leave", "warned_jayasena": true}, "state": {}, "expect_ending": "ember", "expect_size": "medium"},
		{"name": "complicit_rith_testifies_dawn", "flags": {"refugees": 1, "truth_count": 1, "rith_alive": true, "rith_complicit": true, "sankara_alive": false, "bopha_alive": false, "virendra_exposed": "suspected", "final_path": "expose"}, "state": {"rith_testifying": true, "proof_order": true, "proof_dara": true}, "expect_ending": "dawn", "expect_size": "medium"},
		{"name": "all_three_dead_min_dawn", "flags": {"refugees": 0, "truth_count": 0, "rith_alive": false, "bopha_alive": false, "kosal_alive": false, "sankara_alive": false, "chenda_confessed": true, "virendra_exposed": "none", "final_path": "expose"}, "state": {"proof_ledger": true, "proof_dara": true, "has_plan": true, "heng_captured": true}, "expect_ending": "dawn", "expect_size": "small"},
		{"name": "bad_act4_fight_dawn", "flags": {"refugees": 3, "truth_count": 2, "workers_saved": true, "kosal_alive": true, "virendra_exposed": "suspected", "sankara_alive": true, "final_path": "fight"}, "state": {"proof_breach": true, "has_plan": true}, "expect_ending": "dawn", "expect_size": "large"},
		{"name": "fight_lost_ashes", "flags": {"refugees": 1, "truth_count": 0, "workers_saved": false, "kosal_alive": false, "khim_alive": false, "final_path": "fight"}, "state": {"outcome_won": false}, "expect_ending": "ashes", "expect_size": "small"},
		{"name": "indra_killed_low_exp_ashes", "flags": {"refugees": 2, "truth_count": 0, "indra_state": "killed", "final_path": "fight", "workers_saved": true, "kosal_alive": true, "sankara_alive": false, "bopha_alive": false}, "state": {"outcome_won": true}, "expect_ending": "ashes", "expect_size": "medium"},
		{"name": "kill_secret_warned", "flags": {"refugees": 1, "truth_count": 1, "warned_jayasena": true, "final_path": "kill"}, "state": {"killed_virendra": true}, "expect_ending": "ashes", "expect_size": "medium"},
		{"name": "kill_spared_ember", "flags": {"refugees": 1, "truth_count": 1, "final_path": "kill"}, "state": {"killed_virendra": false}, "expect_ending": "ember", "expect_size": "medium"},
		{"name": "merchant_traded_token_blocks_two_rivers", "flags": {"refugees": 4, "truth_count": 3, "virendra_exposed": "accused", "sankara_alive": true, "warned_jayasena": true, "chenda_has_token": false, "final_path": "expose"}, "state": {"has_plan": true}, "expect_ending": "dawn", "expect_size": "large"},
	]
	for item: Dictionary in sets:
		var st := StartRules.start(item["flags"])
		var res := EndRules.resolve_ending(item["flags"], item["state"])
		_check(st["camp_size"] == item["expect_size"], "set %s camp_size=%s" % [item["name"], item["expect_size"]])
		_check(res["ending"] == item["expect_ending"], "set %s ending=%s (got %s)" % [item["name"], item["expect_ending"], res["ending"]])


func _layer3_properties() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	var valid_endings := ["ashes", "ember", "dawn", "two_rivers"]
	var valid_sizes := ["small", "medium", "large"]
	var ok_all := true
	var saw_two_rivers := false
	var saw_dawn := false
	var saw_ember := false
	var saw_ashes := false

	for i in 2000:
		var flags := {
			"refugees": rng.randi_range(0, 4),
			"truth_count": rng.randi_range(0, 3),
			"moat_night": ["low", "normal", "high"][rng.randi_range(0, 2)],
			"virendra_exposed": ["none", "suspected", "accused"][rng.randi_range(0, 2)],
			"rith_alive": rng.randf() < 0.7,
			"bopha_alive": rng.randf() < 0.7,
			"kosal_alive": rng.randf() < 0.7,
			"mae_srey_alive": rng.randf() < 0.7,
			"sankara_alive": rng.randf() < 0.5,
			"kanha_alive": rng.randf() < 0.5,
			"dara_alive": rng.randf() < 0.5,
			"khim_alive": rng.randf() < 0.5,
			"workers_saved": rng.randf() < 0.5,
			"bopha_said_no": rng.randf() < 0.5,
			"chenda_confessed": rng.randf() < 0.5,
			"camp_under_virendra": rng.randf() < 0.3,
			"warned_jayasena": rng.randf() < 0.4,
			"chenda_has_token": rng.randf() < 0.6,
			"indra_state": ["not_found", "killed", "saved", "used"][rng.randi_range(0, 3)],
			"final_path": ["expose", "fight", "kill", "leave"][rng.randi_range(0, 3)],
		}
		var state := {
			"proof_ledger": rng.randf() < 0.5,
			"proof_dara": rng.randf() < 0.5,
			"proof_order": rng.randf() < 0.5,
			"proof_breach": rng.randf() < 0.5,
			"has_plan": rng.randf() < 0.5,
			"heng_captured": rng.randf() < 0.3,
			"sankara_held": rng.randf() < 0.2,
			"rith_testifying": rng.randf() < 0.3,
			"killed_virendra": rng.randf() < 0.5,
		}
		var st := StartRules.start(flags)
		var res := EndRules.resolve_ending(flags, state)
		if not valid_sizes.has(st["camp_size"]):
			ok_all = false
		if not valid_endings.has(res["ending"]):
			ok_all = false
		if int(res["exposure_score"]) < EndRules.MIN_EXPOSURE or int(res["exposure_score"]) > EndRules.MAX_EXPOSURE:
			ok_all = false
		if res["ending"] == "two_rivers" and not (flags["warned_jayasena"] and flags["chenda_has_token"] and int(res["exposure_score"]) >= 4):
			ok_all = false
		match res["ending"]:
			"two_rivers": saw_two_rivers = true
			"dawn": saw_dawn = true
			"ember": saw_ember = true
			"ashes": saw_ashes = true

	_check(ok_all, "all 2000 random flag sets satisfy invariants")
	_check(saw_two_rivers and saw_dawn and saw_ember and saw_ashes, "all 4 endings reachable in property loop")
