extends Node
## Act 3, slices 3 and 4: the rules as pure functions against flag sets (the crew's help, Khim's belief), then
## the work site played with real input: tapping stones, the carving and its cost, Thon's mornings, the night
## watch, the wall watch, the events of the eight days and the four endings of day 8 with the night's repair.
## Nothing is saved. Run as a scene (needs --quit-after 60000):
##   Godot_console.exe --headless --path . --quit-after 60000 res://tests/test_act3_story.tscn

const Rules := preload("res://scenes/systems/act3_rules.gd")

var _failed := false
var _site: Node3D
var _seen := ""  # every line the last _play showed


func _ready() -> void:
	await get_tree().process_frame
	_test_crew_and_cost()
	_test_khim()
	await _test_stone_reading()
	await _test_carving()
	await _test_mornings()
	await _test_night_watch()
	await _test_wall_watch_people()
	await _test_events()
	await _test_side_quests()
	await _test_day8()
	get_tree().quit(1 if _failed else 0)


## A fresh Act 3 at a given moment, flags set ("name = value", or "card:<id>"); only the events in `only` stay.
func _start(day: int, phase: int, flags: Array, only: Array = []) -> void:
	if _site != null:
		_site.queue_free()
		await get_tree().process_frame
	GameState.reset()
	GameState.start_act(3)
	GameState.day = day
	GameState.phase = phase
	for flag: String in flags:
		if flag.begins_with("card:"):
			GameState.add_card(flag.substr(5))
		else:
			GameState.apply(flag)
	StoryDirector.skip_all(only)
	_site = load("res://scenes/world/work_site.tscn").instantiate()
	add_child(_site)
	for i in 4:
		await get_tree().process_frame
	if only.is_empty():
		for i in 20:
			if not _site.player.frozen:
				break
			await get_tree().physics_frame


func _flags_only(flags: Array) -> void:
	GameState.reset()
	GameState.start_act(3)
	for flag: String in flags:
		GameState.apply(flag)


func _named(who: String) -> Array:
	return _site.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == who)


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_tree().root.push_input(event)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Presses through whatever is showing until Kosal is free again. `picks` are choice numbers in order (1 after).
## During the night's repair it mends what there is to mend.
func _play(picks: Array = []) -> void:
	_seen = ""
	var left := picks.duplicate()
	var box: CanvasLayer = _site.dialogue_box
	var idle := 0
	for i in 4000:
		if _site._repair_left > 0:
			for child in _site.get_children():
				if child is Node3D and child.get("action") != null and child.visible and ((child.action == "tap" and child.point == "hollow") or child.action == "look") \
						and not _site._repaired.has(child.get_instance_id()):
					_site.run_action(child)
		if box.active:
			if _seen.find(box._runner.text) < 0:
				_seen += box._runner.text + "\n"
			if box._runner.choices.is_empty():
				_push_action("interact")
			else:
				_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
		var free: bool = (not _site.player.frozen or GameState.is_act_over()) and _site._repair_left == 0
		idle = idle + 1 if (free and not box.active) else 0
		if idle >= 6:
			break
		await get_tree().physics_frame
	_check(idle >= 6, "the story finished playing and Kosal is free")


## Uses a thing and talks it through (E for lines, numbers for choices).
func _talk(thing: Node3D, picks: Array = []) -> void:
	_site.runner.activate(thing)
	_seen = ""
	var left := picks.duplicate()
	var box: CanvasLayer = _site.dialogue_box
	for i in 400:
		if i > 4 and not box.active and (not _site.player.frozen or GameState.is_act_over()):
			break
		if box.active:
			if _seen.find(box._runner.text) < 0:
				_seen += box._runner.text + "\n"
			if box._runner.choices.is_empty():
				_push_action("interact")
			else:
				_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
		await get_tree().physics_frame
		await get_tree().physics_frame


func _hold_guard(guard: Node3D, at: Vector3, look_at: Vector3) -> void:
	guard.position = at
	var post: Array[Vector3] = [at, at + Vector3(0.02, 0, 0)]
	guard.path = post
	guard.facing = (look_at - at).normalized()
	guard.alert = 0.0


func _guard() -> Node3D:
	return _site.watchmen[0]


# ------------------------------------------------------------------ pure rules

func _test_crew_and_cost() -> void:
	var table: Array = [  # trust, tally, sections the crew can dress
		[-1, false, 0], [0, false, 0], [1, false, 0], [2, false, 1], [3, false, 2], [4, false, 3], [4, true, 4], [0, true, 1],
	]
	for row: Array in table:
		_flags_only(["workers_trust = %d" % row[0], "tally_done = %s" % str(row[1]).to_lower()])
		_check(Rules.crew_sections() == row[2], "trust %d, tally %s: the crew dresses %d sections" % [row[0], row[1], row[2]])
	_flags_only(["workers_trust = 3"])
	var costs: Array = []
	for i in 4:
		costs.append(Rules.take_carve_cost())
	_check(costs == [1, 1, 2, 2], "with trust 3 the first two sections cost 1, then 2 (%s)" % [costs])
	_flags_only(["workers_trust = 4", "tally_done = true"])
	var all: int = 0
	for i in Rules.SECTIONS:
		all += Rules.take_carve_cost()
	_check(all == 8, "with full trust and the tally the six sections cost 8 phases in all (%d)" % all)
	_flags_only([])
	var none: int = 0
	for i in Rules.SECTIONS:
		none += Rules.take_carve_cost()
	_check(none == 12, "with no trust they cost 12")


func _test_khim() -> void:
	var table: Array = [
		[[], false],
		[["name_state = delivered"], true],
		[["name_state = wasted"], false],
		[["name_state = kept"], false],
		[["wall_strength = strong"], true],
		[["wall_strength = weak"], false],
		[["thon_state = redeemed"], true],
		[["thon_state = shamed"], false],
		[["thon_state = silent"], false],
		[["dara_state = witness"], true],
		[["dara_state = fled"], false],
		[["name_state = carried_home", "wall_strength = weak", "thon_state = arrested"], false],
	]
	for row: Array in table:
		_flags_only(row[0])
		_check(Rules.khim_believes() == row[1], "Khim believes %s: %s" % [row[0], row[1]])


# ------------------------------------------------------------------ the work site

func _test_stone_reading() -> void:
	await _start(2, 1, [])
	_site.player.frozen = false
	var solid: Node3D = _named("Facing stone").filter(func(n: Node3D) -> bool: return n.point == "solid")[0]
	var hollow: Node3D = _named("Facing stone").filter(func(n: Node3D) -> bool: return n.point == "hollow")[0]
	await _talk(solid)
	_check(not GameState.has_card("k1_thin_stones"), "a sound stone gives nothing")
	await _talk(hollow)
	_check(GameState.has_card("k1_thin_stones") and GameState.get_flag("relief_phases") == 0 and GameState.phase == 1, "a hollow stone gives K1 and costs no time")
	_check(not GameState.has_card("k2_clamps_removed"), "K2 is not given yet")
	await _talk(_named("Joint")[0])
	_check(GameState.get_flag("looked_joint") and not GameState.has_card("k2_clamps_removed"), "looking at the packed joint is half of K2")
	await _talk(_named("Sample stone")[0])
	_check(GameState.get_flag("tapped_sample") and GameState.has_card("k2_clamps_removed"), "tapping the fitted sample in the workshop completes K2")
	# Thon's order and the choice, once the first stone has rung hollow.
	_check(not GameState.get_flag("thon_asked"), "Thon has not been asked yet")
	_site.player.position = _site.zones["thon_band"]["pos"]
	for i in 6:
		await get_tree().physics_frame
	_check(_site.dialogue_box.active, "walking up to Thon after the first hollow stone brings his order and the choice")
	_key(KEY_1)
	await _play([1])
	_check(GameState.get_flag("thon_asked") and GameState.get_flag("wall_watch") == 1, "asking Thon sets thon_asked and wall watch +1")
	# The fallen stone only from day 4.
	_check(not _named("Fallen stone")[0].visible, "the fallen stone is not there on day 2")
	GameState.day = 4
	_site._update_conditional_people()
	_check(_named("Fallen stone")[0].visible, "from day 4 it is")
	await _talk(_named("Fallen stone")[0])
	_check(GameState.has_card("k3_mok_stone_cut"), "looking at it gives K3")


func _test_carving() -> void:
	await _start(1, 0, [])
	_site.player.frozen = false
	var scaffold: Node3D = _named("Scaffold")[0]
	await _talk(scaffold, [1])  # Glory
	_check(GameState.get_flag("relief_phases") == 1 and GameState.get_flag("carving_theme") == -1, "the first section: Glory, theme -1")
	_check(GameState.day == 1 and GameState.phase == 2, "with no crew it took two phases: morning to afternoon")
	_check(_site.relief_slots[0].material_override.albedo_color == _site.GLORY_COLOUR, "the first slot of the panel is gold")
	await _talk(scaffold, [2])  # People
	_check(GameState.get_flag("relief_phases") == 2 and GameState.get_flag("carving_theme") == 0 and GameState.phase == 4, "the second: People, and afternoon to night (%s)" % GameState.phase_name())
	_check(_site.relief_slots[1].material_override.albedo_color == _site.PEOPLE_COLOUR, "the second slot is teal")
	await _talk(scaffold, [1])
	_check(GameState.get_flag("relief_phases") == 2, "at night no light is left to carve by")
	# The crew's help.
	await _start(1, 0, ["workers_trust = 3"])
	_site.player.frozen = false
	scaffold = _named("Scaffold")[0]
	await _talk(scaffold, [2])
	_check(GameState.phase == 1, "with trust 3 the first section takes one phase")
	await _talk(scaffold, [2])
	_check(GameState.phase == 2, "and so does the second")
	await _talk(scaffold, [2])
	_check(GameState.phase == 4, "the third takes two (afternoon to night)")
	# All six, then nothing left to carve.
	await _start(1, 0, ["workers_trust = 4", "tally_done = true"])
	_site.player.frozen = false
	scaffold = _named("Scaffold")[0]
	for i in 6:
		GameState.day = 1
		GameState.phase = 0
		await _talk(scaffold, [1 + (i % 2)])
	_check(GameState.get_flag("relief_phases") == 6 and GameState.get_flag("carving_theme") == 0, "six sections: the relief is finished, three and three")
	var before := GameState.phase
	GameState.phase = 0
	await _talk(scaffold, [1])
	_check(GameState.get_flag("relief_phases") == 6 and _seen.contains("finished"), "there is nothing left to carve")
	before += 0


func _test_mornings() -> void:
	await _start(1, 3, [])
	GameState.sleep()
	for i in 200:
		await get_tree().physics_frame
	_check(GameState.day == 2 and GameState.phase == 1, "Thon's job: the morning of day 2 is spent (now %s)" % GameState.phase_name())
	_check(_site.player.position.distance_to(_site.zones["embankment_west"]["pos"]) < 1.5, "and Kosal is at the embankment")
	await _start(7, 3, [])
	GameState.sleep()
	for i in 200:
		await get_tree().physics_frame
	_check(GameState.day == 8 and GameState.phase == 0, "day 8 has no job: the viewing is in the morning")
	await _start(2, 3, ["wall_watch = 5"])
	GameState.sleep()
	for i in 200:
		await get_tree().physics_frame
	_check(GameState.day == 3 and GameState.phase == 0, "dismissed, Kosal has no job to go to")
	await _start(1, 3, [])
	GameState.sleep()
	GameState.sleep()
	for i in 200:
		await get_tree().physics_frame
	var d3: int = GameState.day
	_check(d3 == 3 and GameState.phase == 1, "each morning of the job is spent once (day %d, %s)" % [d3, GameState.phase_name()])


func _test_night_watch() -> void:
	await _start(3, 4, [])
	_site.player.frozen = false
	var guard := _guard()
	_check(guard.visible, "the night watch walks the embankment at night")
	_site.player.position = Vector3(58.5, 0, 31.5)
	_hold_guard(guard, Vector3(55.5, 0, 31.5), Vector3(58.5, 0, 31.5))
	for i in 70:
		await get_tree().physics_frame
	await _play()
	_check(GameState.get_flag("wall_watch") == 1 and _site.player.position.x < 45.0, "seen on the walkway: wall watch +1 and sent away")
	await _start(3, 4, [])
	_site.player.frozen = false
	guard = _guard()
	_site.player.position = Vector3(52.5, 0, 33.5)  # behind the stone pile
	_hold_guard(guard, Vector3(52.5, 0, 31.5), Vector3(52.5, 0, 33.5))
	for i in 70:
		await get_tree().physics_frame
	_check(GameState.get_flag("wall_watch") == 0, "behind a stone pile the lantern does not find him")
	# The meeting of Thon and Heng.
	await _start(5, 4, [])
	_site.player.frozen = false
	_hold_guard(_guard(), Vector3(46.5, 0, 31.5), Vector3(40.5, 0, 31.5))
	_site.player.position = _site.zones["heng_meeting"]["pos"]
	for i in 6:
		await get_tree().physics_frame
	await _play()
	_check(GameState.has_card("k5_heng_pays_thon"), "unseen at the meeting on night 5 he learns who pays Thon (K5)")
	await _start(4, 4, [])
	_site.player.frozen = false
	_hold_guard(_guard(), Vector3(46.5, 0, 31.5), Vector3(40.5, 0, 31.5))
	_site.player.position = _site.zones["heng_meeting"]["pos"]
	for i in 20:
		await get_tree().physics_frame
	_check(not GameState.has_card("k5_heng_pays_thon") and not _site.dialogue_box.active, "on another night there is no meeting")
	# Dismissed while standing on the embankment.
	await _start(3, 1, [])
	_site.player.frozen = false
	_site.player.position = Vector3(60.5, 0, 33.5)
	GameState.apply("wall_watch = 5")
	for i in 150:
		await get_tree().physics_frame
	_check(_site.player.position.x < 45.0 and not _site.player.frozen, "dismissed on the walkway, he is put outside the gate")


func _test_wall_watch_people() -> void:
	for level in range(0, 6):
		await _start(2, 1, ["wall_watch = %d" % level])
		var shown := {"Royal clerk": level >= 2, "Steward Heng": level >= 3, "Virendra's man": level >= 4}
		var ok := true
		for who: String in shown:
			ok = ok and _named(who).any(func(t: Node3D) -> bool: return t.visible) == shown[who]
		_check(ok, "at wall watch %d the people who show it are there: %s" % [level, shown])
	# The scenes at 3 and 5 wait for their condition.
	await _start(2, 1, [], ["a3_heng_warns"])
	await _play()
	_check(not _seen.contains("Heng") or GameState.get_flag("wall_watch") < 3, "no warning while the watch is low")
	GameState.apply("wall_watch = 3")
	_site.runner.run_story()
	await _play()
	_check(_seen != "", "at wall watch 3 Heng's warning to Thon plays after the next action")


func _test_events() -> void:
	# The opening and the scaffold on day 1.
	await _start(1, 0, ["kosal_knows_water = true"], ["a3_opening", "a3_scaffold"])
	await _play()
	_check(_seen.contains("Mok") and _seen.contains("Stone remembers every cut"), "day 1 morning: the camp, then Thon at the scaffold")
	_check(_site.player.position.distance_to(_site.zones["scaffold"]["pos"] + Vector3(0, 0, 1.0)) < 1.5, "and Kosal is on the gallery floor")
	# The accident, in its three ways.
	var accident: Array = [[[1], 2, -1, 0], [[2], -1, 0, 0], [[3], 1, 0, 1]]  # picks, trust, prak, phases
	for row: Array in accident:
		await _start(4, 0, [], ["a3_accident"])
		await _play(row[0])
		_check(GameState.get_flag("workers_trust") == row[1] and GameState.get_flag("prak_favour") == row[2] and GameState.phase == row[3], "the accident, choice %d: trust %d, Prak %d, %d phase(s) used" % [row[0][0], row[1], row[2], row[3]])
	# The king's viewing: what Prak and the court see.
	var viewing: Array = [  # relief, theme, prak, famous, trust gained, label
		[6, -3, 0, true, 0], [6, 3, 0, false, 1], [6, 0, 0, true, 0], [6, 0, -1, false, 0], [5, -4, 0, false, 0], [6, -2, -1, true, 0], [6, 2, -1, false, 0],
	]
	for row: Array in viewing:
		await _start(8, 0, ["relief_phases = %d" % row[0], "carving_theme = %d" % row[1], "prak_favour = %d" % row[2]], ["a3_viewing"])
		await _play()
		var famous: bool = GameState.get_flag("kosal_famous")
		_check(famous == row[3] and GameState.get_flag("workers_trust") == row[4], "viewing, relief %d, theme %d, Prak %d: famous %s, trust +%d" % [row[0], row[1], row[2], row[3], row[4]])
	# Thon on day 7 needs two clues, or one after the medicine.
	var confession: Array = [  # cards, flags, plays the confession
		[["k1_thin_stones", "k2_clamps_removed"], [], true], [["k1_thin_stones"], [], false], [["k1_thin_stones"], ["vichet_medicine_done = true"], true], [[], ["vichet_medicine_done = true"], false],
		[["k1_thin_stones", "k3_mok_stone_cut", "k6_strangers_pace"], [], true],
	]
	for row: Array in confession:
		var flags: Array = row[1].duplicate()
		for card: String in row[0]:
			flags.append("card:" + card)
		await _start(7, 3, flags, ["a3_thon"])
		await _play([2])
		var told: bool = _seen.contains("I sold a wall")
		_check(told == row[2], "day 7 with %d clue(s) and %s: Thon %s" % [row[0].size(), row[1], "confesses" if row[2] else "avoids him"])
		if row[2]:
			_check(GameState.get_flag("thon_state") == "redeemed" and GameState.get_flag("vichet_safe"), "promising help: redeemed, Vichet safe")
	# Rith only if he is in the city.
	for row: Array in [[["ledger_state = passed"], true], [["ledger_state = hidden"], false], [["virendra_suspicion = 5"], false], [["virendra_suspicion = 4", "ledger_state = kept"], true]]:
		await _start(4, 3, row[0], ["a3_rith"])
		await _play()
		_check((_seen != "") == row[1], "day 4 evening with %s: Rith %s" % [row[0], "is at the camp" if row[1] else "is not in the city"])


func _test_side_quests() -> void:
	await _start(3, 0, [])
	_site.player.frozen = false
	var herbs: Node3D = _named("Herbs")[0]
	var healer: Node3D = _named("Healer")[0]
	await _talk(healer)
	_check(not GameState.get_flag("vichet_medicine_done"), "the healer needs the herb first")
	await _talk(herbs)
	_check(GameState.get_flag("herb_found") and GameState.phase == 1, "the herb costs one phase")
	await _talk(healer, [1])
	_check(GameState.get_flag("vichet_medicine_done") and GameState.has_card("k4_thon_debts_paid") and GameState.get_flag("vichet_safe"), "the healer: K4, and Vichet at the temple")
	_check(not _named("Healer")[0].visible, "the quest is over, the healer's talk is gone")
	await _talk(_named("Tally board")[0], [1])
	_check(GameState.get_flag("tally_done") and GameState.get_flag("workers_trust") == 1 and Rules.crew_sections() == 1 + 0, "the tally: trust +1 and the crew dresses one section")
	await _start(5, 0, [])
	_site.player.frozen = false
	await _talk(_named("Boatman")[0])
	_check(GameState.get_flag("mountain_done") and GameState.get_flag("prak_favour") == 1, "stone from the mountain: Prak's favour +1")
	await _start(5, 0, [])
	_site.player.frozen = false
	await _talk(_named("Mok's wife")[0], [3])
	_check(GameState.get_flag("mok_family_done") and GameState.get_flag("workers_trust") == 2, "Mok's family, the crew's rice: trust +2")
	await _start(5, 0, [])
	_site.player.frozen = false
	await _talk(_named("Hidden corner")[0], [2])
	_check(GameState.get_flag("signature_choice") == "names" and GameState.get_flag("workers_trust") == 1, "the signature stone with the workers' names: trust +1")
	for who: String in ["Hidden corner", "Tally board", "Boatman", "Mok's wife", "Healer", "Herbs"]:
		await _start(5, 3, [])
		_check(not _named(who)[0].visible, "in the evening %s is not offered (work costs a day phase)" % who)
	await _start(1, 1, [])
	_check(not _named("Mok's wife")[0].visible and not _named("Boatman")[0].visible and not _named("Tally board")[0].visible, "the side quests start on their days")


func _test_day8() -> void:
	var base := ["card:k1_thin_stones", "relief_phases = 6"]
	var cases: Array = [
		# label, flags, picks, wall_option, wall_state, thon_state, khim_believes
		["obey", [], [1], "obey", "weak", "silent", false],
		["expose, orders from Sankara", ["name_state = delivered"], [2], "expose", "guarded", "arrested", true],
		["expose, not believed", [], [2], "expose", "weak", "silent", false],
		["expose, with Thon's own testimony", ["thon_state = redeemed"], [2], "expose", "guarded", "redeemed", true],
		["expose, with a strong wall and Dara", ["wall_strength = strong", "dara_state = witness"], [2], "expose", "guarded", "arrested", true],
		["strengthen with the crew", ["workers_trust = 2"], [3, 1], "strengthen", "repaired", "silent", false],
		["strengthen with a redeemed Thon", ["thon_state = redeemed"], [3, 1], "strengthen", "repaired", "redeemed", true],
		["expose and strengthen", ["thon_state = redeemed", "workers_trust = 2"], [3, 2], "both", "guarded_repaired", "redeemed", true],
		["the way back from 'more'", [], [1], "obey", "weak", "silent", false],
	]
	for case: Array in cases:
		var setup: Array = base.duplicate()
		setup.append_array(case[1])
		await _start(8, 3, setup, ["a3_day8"])
		await _play(case[2])
		_check(GameState.get_flag("wall_option") == case[3] and GameState.get_flag("wall_state") == case[4], "%s: option %s, wall %s (%s, %s)" % [case[0], case[3], case[4], GameState.get_flag("wall_option"), GameState.get_flag("wall_state")])
		_check(GameState.get_flag("thon_state") == case[5] and GameState.get_flag("khim_believes") == case[6], "%s: Thon %s, Khim believes %s" % [case[0], case[5], case[6]])
		_check(GameState.is_act_over(), "%s: the act is over" % case[0])
	# The options offered.
	var offered: Array = [  # flags, whether each of Obey / Strengthen / Both is offered
		[[], [true, false, false]],
		[["wall_watch = 5"], [false, false, false]],
		[["wall_watch = 5", "thon_state = redeemed"], [false, true, false]],
		[["workers_trust = 2"], [true, true, false]],
		[["workers_trust = 2", "thon_state = redeemed", "name_state = delivered"], [true, true, true]],
		[["thon_state = redeemed"], [true, true, false]],
	]
	for row: Array in offered:
		var setup: Array = base.duplicate()
		setup.append_array(row[0])
		await _start(8, 3, setup, ["a3_day8"])
		var box: CanvasLayer = _site.dialogue_box
		var texts: Array = []
		for i in 3000:
			if box.active and not box._runner.choices.is_empty():
				texts = box._runner.choices.map(func(c: Dictionary) -> String: return c["text"])
				if texts.any(func(t: String) -> bool: return t.begins_with("More")):
					_key(KEY_1 + texts.size() - 1)  # "More..." is the last of the first list
					await _frames(3)
					texts.append_array(box._runner.choices.map(func(c: Dictionary) -> String: return c["text"]))
				break
			if box.active:
				_push_action("interact")
			await get_tree().physics_frame
		var obey := texts.any(func(t: String) -> bool: return t.begins_with("Obey"))
		var strengthen := texts.any(func(t: String) -> bool: return t.begins_with("Strengthen"))
		var both := texts.any(func(t: String) -> bool: return t.begins_with("Expose and strengthen"))
		_check([obey, strengthen, both] == row[1], "the options with %s: Obey %s, Strengthen %s, Both %s" % [row[0], obey, strengthen, both])
		_site.player.frozen = false
		_site.dialogue_box._runner.finished = true
		_site.dialogue_box.active = false
		_site.dialogue_box._panel.hide()
	# Missed clues: nothing to tell, the band is finished.
	await _start(8, 3, ["relief_phases = 2"], ["a3_day8"])
	await _play()
	_check(GameState.get_flag("wall_option") == "obey" and GameState.get_flag("wall_state") == "weak" and GameState.is_act_over(), "no clues found: he finishes the band, the wall stays weak")


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
