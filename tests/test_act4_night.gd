extends Node
## Act 4, slice 5: the per-act rule check. Thousands of nights are played WITHOUT scenes through the segment
## runner's own functions (begin_night, next_part_id, settle) with random Acts 1 to 3 flags and random decisions,
## and every night must obey the same laws: it ends, on Chenda; no part repeats; the segments come in order;
## nobody who died has a part after the scene that shows the death; the flags written part by part end equal to the
## rules' own answer for the whole night; no flag is settled before its segment; the evidence on the board is found
## in its own segment. The scene-by-scene play of the same night is tools/bot_act4.tscn. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 40000 res://tests/test_act4_night.tscn

const Rules := preload("res://scenes/systems/act4_rules.gd")
const Seg := preload("res://scenes/systems/segment_runner.gd")
const NIGHTS := 2500
## The decisions each segment asks (the keys of Act4Rules.CHOICES by the segment that makes them).
const SEGMENT_CHOICES := {
	1: ["dusk_warn"], 2: ["s2_order", "s2_route", "s2_timer_ok"], 3: ["s3_kosal", "s3_destination", "s3_cross"],
	4: ["s4_sankara", "s4_quarters", "s4_home", "s4_cross", "s4_shrine_ok"],
}

var _failed := false
var _registry := {}


func _ready() -> void:
	await get_tree().process_frame
	_registry = JSON.parse_string(FileAccess.get_file_as_string("res://data/flags.json"))["flags"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	var bad := {}
	var seen := {"nights": 0, "longest": 0, "shortest": 99, "khim": 0, "weak_hold": 0, "informant": 0, "far": 0, "thon": 0, "virendra_rith": 0, "virendra_none": 0, "complete_deaths": 0}
	for n in NIGHTS:
		var report := _night(rng)
		for law: String in report["broken"]:
			bad[law] = int(bad.get(law, 0)) + 1
		seen["nights"] += 1
		seen["longest"] = maxi(seen["longest"], report["parts"].size())
		seen["shortest"] = mini(seen["shortest"], report["parts"].size())
		for key in [["khim", "s1_rith_khim"], ["thon", "s3_thon"], ["virendra_rith", "s5_virendra_rith"]]:
			seen[key[0]] += int(report["parts"].has(key[1]))
		seen["virendra_none"] += int(not report["parts"].has("s5_virendra") and not report["parts"].has("s5_virendra_kosal") and not report["parts"].has("s5_virendra_rith"))
		seen["complete_deaths"] += int(report["dead"] == 3)
	for law: String in ["ends", "ends_on_chenda", "no_repeat", "order", "segments_present", "dead_have_no_later_part", "virendra_once", "final_equals_rules",
			"gated", "cards_in_segment", "mae_srey_once"]:
		_check(not bad.has(law), "law over %d random nights: %s (%d nights broke it)" % [NIGHTS, law, int(bad.get(law, 0))])
	_check(seen["longest"] <= 22 and seen["shortest"] >= 7, "the night is between %d and %d parts" % [seen["shortest"], seen["longest"]])
	_check(seen["khim"] > 0 and seen["thon"] > 0 and seen["virendra_rith"] > 0 and seen["virendra_none"] > 0 and seen["complete_deaths"] > 0,
		"the optional parts and the extremes all occur (Khim %d, Thon %d, Rith sees Virendra %d, nobody does %d, all three dead %d)" % [seen["khim"], seen["thon"], seen["virendra_rith"], seen["virendra_none"], seen["complete_deaths"]])
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok


## Random Acts 1 to 3 flags (what the earlier acts can leave): every flag the night reads, within its legal values.
func _random_start(rng: RandomNumberGenerator) -> void:
	GameState.reset()
	GameState.start_act(4)
	for flag_name: String in _registry:
		var spec: Dictionary = _registry[flag_name]
		if spec["set_in"] in ["act4", "act5"]:
			continue
		if spec["type"] == "bool":
			GameState.set_flag(flag_name, rng.randf() < 0.4)
		elif spec["type"] == "int":
			GameState.set_flag(flag_name, rng.randi_range(int(spec["min"]), int(spec["max"])))
		elif spec["type"] == "enum":
			var values: Array = spec["values"]
			GameState.set_flag(flag_name, values[rng.randi_range(0, values.size() - 1)])


func _decide(rng: RandomNumberGenerator, segment: int) -> void:
	var choices: Dictionary = Seg.night()["choices"]
	if segment == 1:  # only a kept ledger with Ta Som or Mae Srey, and a Rith in the city, is offered Khim
		var f: Dictionary = Seg.night()["flags"]
		if Seg.night()["start"]["positions"]["rith"] != "reservoir_far" and f["ledger_state"] == "kept" and f["ledger_hidden_with"] in ["ta_som", "mae_srey"]:
			choices["dusk_khim"] = rng.randf() < 0.5
	for key: String in SEGMENT_CHOICES.get(segment, []):
		var values: Array = Rules.CHOICES[key]
		choices[key] = values[rng.randi_range(0, values.size() - 1)]
	if segment == 3 and choices.get("s3_kosal") == "hold":
		choices["s3_hold"] = "done"


## One night, scene-free. Returns {"parts": [...], "dead": n, "broken": [law ids]}.
func _night(rng: RandomNumberGenerator) -> Dictionary:
	_random_start(rng)
	Seg.begin_night()
	var n := Seg.night()
	var parts: Array[String] = []
	var broken: Array[String] = []
	var last_segment := 0
	var segment_seen := {}
	while n["part"] != "" and parts.size() < 30:
		var id: String = n["part"]
		var part := Seg.part_by_id(id)
		var segment := int(part["segment"])
		if parts.has(id):
			broken.append("no_repeat")
		if segment < last_segment:
			broken.append("order")
		if segment != last_segment:
			_decide(rng, segment)
		last_segment = segment
		segment_seen[segment] = true
		parts.append(id)
		n["done"].append(id)
		var before_cards := GameState.cards().duplicate()
		Seg.settle(segment)
		for key: String in Rules.FLAG_SEGMENT:  # nothing is settled before its segment
			if int(Rules.FLAG_SEGMENT[key]) > segment and GameState.get_flag(key) != Rules.defaults()[key] and key != "truth_count":
				broken.append("gated")
		for card_id: String in GameState.cards():
			if card_id.begins_with("a4_") and not before_cards.has(card_id) and int(Rules.CARD_SEGMENT[card_id.substr(3)]) > segment:
				broken.append("cards_in_segment")
		n["part"] = Seg.next_part_id()
	if n["part"] != "":
		broken.append("ends")
	if parts.is_empty() or parts[parts.size() - 1] != "s5_chenda" or parts.count("s5_chenda") != 1:
		broken.append("ends_on_chenda")
	for needed in [1, 2, 3, 4, 5]:
		if not segment_seen.has(needed):
			broken.append("segments_present")
	if parts.count("s4_mae_srey") != 1:
		broken.append("mae_srey_once")
	# The flags the parts left equal the rules' answer for the whole night.
	var answer: Dictionary = Rules.resolve(n["flags"], n["choices"])["flags"]
	for key: String in answer:
		if GameState.get_flag(key) != answer[key]:
			broken.append("final_equals_rules")
			break
	# The dead have no part after the scene that shows the death.
	var dead := 0
	var after_rith := parts.slice(parts.find("s2_rith") + 1)
	var after_kosal := parts.slice(parts.find("s3_kosal") + 1)
	var after_bopha := parts.slice(parts.find("s4_bopha") + 1)
	if not GameState.get_flag("rith_alive"):
		dead += 1
		for id in after_rith:
			if Seg.part_by_id(id)["who"] == "rith":
				broken.append("dead_have_no_later_part")
	if not GameState.get_flag("kosal_alive"):
		dead += 1
		for id in after_kosal:
			if Seg.part_by_id(id)["who"] == "kosal":
				broken.append("dead_have_no_later_part")
	if not GameState.get_flag("bopha_alive"):
		dead += 1
		for id in after_bopha:
			if Seg.part_by_id(id)["who"] == "bopha":
				broken.append("dead_have_no_later_part")
	# Virendra is seen once by the first of Bopha, Kosal and Rith who is alive; by nobody if all three are dead.
	var sightings := int(parts.has("s5_virendra")) + int(parts.has("s5_virendra_kosal")) + int(parts.has("s5_virendra_rith"))
	if sightings != (0 if dead == 3 else 1):
		broken.append("virendra_once")
	return {"parts": parts, "dead": dead, "broken": broken}
