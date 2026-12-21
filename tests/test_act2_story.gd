extends Node
## Act 2, slice 4: the story rules (belief on day 8, the ledger search, the dance) as pure functions against
## saved flag sets, and the events played through the real palace scene with real input: the banquet and the
## dance, the garden, the guest house, the servants' friend and day 8 in all its branches. Nothing is saved.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_act2_story.tscn

const Rules := preload("res://scenes/systems/act2_rules.gd")
const Dance := preload("res://scenes/systems/dance.gd")
const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var _failed := false
var _district: Node3D


func _ready() -> void:
	await get_tree().process_frame
	_test_belief()
	_test_ledger_search()
	_test_dance_rules()
	await _test_banquet()
	await _test_garden()
	await _test_guest_house()
	await _test_people()
	await _test_gaps()
	await _test_mat()
	await _test_day8()
	get_tree().quit(1 if _failed else 0)


## A fresh Act 2 at a given moment with some flags set ("name = value" strings); only `only` events remain.
func _start(day: int, phase: int, flags: Array, only: Array = []) -> void:
	if _district != null:
		_district.queue_free()
		await get_tree().process_frame
	GameState.reset()
	GameState.start_act(2)
	GameState.day = day
	GameState.phase = phase
	for flag: String in flags:
		if flag.begins_with("card:"):
			GameState.add_card(flag.substr(5))
		else:
			GameState.apply(flag)
	StoryDirector.skip_all(only)
	_district = load("res://scenes/world/palace_district.tscn").instantiate()
	add_child(_district)
	for i in 4:
		await get_tree().process_frame
	if only.is_empty():  # nothing is due: the start-of-act story ends by itself and frees Bopha
		for i in 20:
			if not _district.player.frozen:
				break
			await get_tree().physics_frame


func _flags_only(flags: Array) -> void:
	GameState.reset()
	GameState.start_act(2)
	for flag: String in flags:
		GameState.apply(flag)


## Step 1 of the per-act rule check: who Sankara believes. Row: flags, expected.
func _test_belief() -> void:
	var table: Array = [
		[["name_strength = strong"], true],
		[["name_strength = strong", "prologue_reported_indra = true", "sankara_trust = -2"], true],
		[["name_strength = weak"], false],
		[["name_strength = weak", "kanha_ally = true"], false],
		[["name_strength = weak", "kanha_ally = true", "ledger_state = passed"], true],
		[["kanha_ally = true", "ledger_state = kept", "ledger_arrived = true"], true],
		[["kanha_ally = true", "ledger_state = kept"], false],
		[["kanha_ally = true", "bopha_said_no = true"], true],
		[["bopha_said_no = true"], false],
		[["ledger_state = passed", "bopha_said_no = true"], false],
		[["kanha_ally = true", "ledger_state = passed", "sankara_trust = -1"], false],
		[["kanha_ally = true", "ledger_state = passed", "sankara_trust = 0", "bopha_informant = true"], false],
		[["kanha_ally = true", "ledger_state = passed", "sankara_trust = 1", "bopha_informant = true"], true],
		[["kanha_ally = true", "bopha_said_no = true", "sankara_trust = -1", "sankara_trust += 1"], true],
	]
	for row: Array in table:
		_flags_only(row[0])
		_check(Rules.sankara_believes() == row[1], "belief %s: %s" % [row[0], row[1]])
	_flags_only([])
	_check(not Rules.route_open(), "no way to Sankara without Kanha, Neary or the public route")
	for flag in ["kanha_ally = true", "neary_ally = true", "public_route = true"]:
		_flags_only([flag])
		_check(Rules.route_open(), "%s opens a way to Sankara" % flag)


## The ledger search at the end of the act: each hiding place against each level of `watched`.
func _test_ledger_search() -> void:
	for place: String in ["bopha_mat", "kanha_shrine", "costume"]:
		var at: int = Rules.FOUND_AT[place]
		for watched in range(0, 6):
			_flags_only(["ledger_state = passed", "ledger_hidden_with = %s" % place, "watched = %d" % watched])
			var found := Rules.search_for_ledger()
			_check(found == (watched >= at) and (GameState.get_flag("ledger_hidden_with") == "lost") == found,
				"ledger under %s at watched %d is %s" % [place, watched, "found" if found else "safe"])
	_check(Rules.FOUND_AT == {"bopha_mat": 2, "kanha_shrine": 3, "costume": 3}, "the mat is found at 2, the shrine and the costume at 3")
	_flags_only(["ledger_state = passed", "ledger_hidden_with = sankara", "watched = 5"])
	_check(not Rules.search_for_ledger() and GameState.get_flag("ledger_hidden_with") == "sankara", "a ledger delivered to Sankara is never searched for")
	_flags_only(["ledger_state = kept", "ledger_hidden_with = bopha_mat", "watched = 5"])
	_check(not Rules.search_for_ledger(), "only a passed ledger is searched for")


## The dance as pure rules: what each way of looking catches.
func _test_dance_rules() -> void:
	var cases: Array = [
		["looking at nothing", [], ["A"], false],
		["right from 2.0", [[2.0, "right"]], ["A", "B"], false],
		["down from 2.0", [[2.0, "down"]], ["A", "C"], false],
		["right then down at 3.5", [[2.5, "right"], [3.5, "down"]], ["A", "C"], false],
		["right then down at 4.0 (neither gets a second)", [[2.0, "right"], [3.9, "down"]], ["A"], false],
		["flicking right, down, right in the window", [[3.1, "right"], [3.3, "down"], [3.5, "right"]], ["A"], true],
		["left only", [[2.0, "left"]], ["A"], false],
		["right too late", [[4.0, "right"]], ["A"], false],
	]
	for case: Array in cases:
		var rules := Dance.Rules.new()
		var plan: Array = case[1].duplicate()
		while not rules.done:
			while not plan.is_empty() and rules.t + 0.0001 >= plan[0][0]:
				rules.turn(plan.pop_front()[1])
			rules.step(0.05)
		_check(rules.caught == case[2] and rules.stumbled == case[3], "dance, %s: caught %s, stumbled %s (got %s, %s)" % [case[0], case[2], case[3], rules.caught, rules.stumbled])
	var both := Dance.Rules.new()
	both.turn("right")
	while both.t < 3.0:
		both.step(0.05)
	both.turn("down")  # the only turn inside the window: free
	while not both.done:
		both.step(0.05)
	_check(not (both.caught.has("B") and both.caught.has("C")), "B and C cannot both be caught: they need two seconds of a window of 1.5")


## ---- real play

func _find_dance() -> Node:
	for child in _district.get_children():
		if child.get_script() == Dance:
			return child
	return null


## The palace plays what is due as the scene opens. This presses through everything it shows until Bopha is
## free again. `picks` are the numbers of the choices to take, in order (1 when the list runs out); `looks`
## is the dance plan [[time, action]].
func _play(picks: Array = [], looks: Array = []) -> void:
	var left := picks.duplicate()
	var plan := looks.duplicate()
	var box: CanvasLayer = _district.dialogue_box
	var idle := 0
	for i in 4000:
		var dance := _find_dance()
		if dance != null:
			while not plan.is_empty() and dance.rules.t >= plan[0][0]:
				_push_action(plan.pop_front()[1])
		elif box.active:
			if box._runner.choices.is_empty():
				_push_action("interact")
			else:
				_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
		var free: bool = not _district.player.frozen or GameState.is_act_over()  # an ended act keeps Bopha still
		idle = idle + 1 if (free and not box.active and dance == null) else 0
		if idle >= 5:
			break
		await get_tree().physics_frame
	_check(idle >= 5, "the story finished playing and Bopha is free")


func _test_banquet() -> void:
	await _start(4, 3, ["bopha_voice = 2"], ["a2_banquet"])
	await _play([1, 2], [[2.0, "ui_right"]])
	var caught: Array = GameState.systems["act2"]["dance_caught"]
	_check(caught == ["A", "B"], "looking right catches the minister (%s)" % [caught])
	_check(GameState.get_flag("sankara_trust") == 1 and not GameState.get_flag("saw_leakena_watch") and GameState.get_flag("watched") == 0, "that gives trust +1, no stumble")
	_check(GameState.get_flag("public_route") and GameState.get_flag("sankara_trust") >= 1, "with a voice of 2 Bopha speaks to Sankara after the dance")
	_check(_find_dance() == null and not _district.player.frozen, "the dance is gone and Bopha can move")
	# Looking beside her, flicking about, and a quiet voice.
	await _start(4, 3, ["bopha_voice = 0"], ["a2_banquet"])
	await _play([], [[2.0, "ui_down"]])
	_check(GameState.systems["act2"]["dance_caught"] == ["A", "C"] and GameState.get_flag("saw_leakena_watch") and not GameState.get_flag("public_route"), "looking beside her catches Leakena; a quiet voice has no public route")
	await _start(4, 3, [], ["a2_banquet"])
	await _play([], [[3.1, "ui_right"], [3.3, "ui_down"], [3.5, "ui_right"]])
	_check(GameState.get_flag("watched") >= 1 and GameState.systems["act2"]["dance_caught"] == ["A"], "flicking about loses her rhythm: watched +1, only the glance seen")


func _test_garden() -> void:
	# Following the lantern, hiding in the shadow, hearing it, leaving.
	await _start(5, 4, [], ["a2_lantern"])
	await _play([1])
	_check(GameState.get_flag("garden_state") == "open" and _district.player.position.distance_to(Vector3(57.5, 0, 15.5)) < 0.5, "following the lantern puts her in the garden")
	var guard: Node3D = _district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("kind") == "night" and w.path[0] == Vector3(53.5, 0, 13.5))[0]
	_check(guard.visible, "the garden guard walks at night")
	_district.player.position = Vector3(58.5, 0, 8.5)
	for i in 3:
		await get_tree().physics_frame
	var box: CanvasLayer = _district.dialogue_box
	_check(box.active and box._runner.speaker == "Jayasena", "in the pond pavilion she overhears the two lords")
	var guard_spot := Vector3(53.5, 0, 8.5)
	while box.active:
		_push_action("interact")
		await get_tree().physics_frame
		await get_tree().physics_frame
	_check(GameState.get_flag("garden_state") == "heard" and GameState.has_card("b3_gate_moon_governor"), "B3 is hers and the talk is heard")
	_district.player.position = Vector3(57.5, 0, 16.2)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(GameState.get_flag("garden_state") == "done" and GameState.get_flag("watched") == 0 and not GameState.get_flag("virendra_knows_face"), "leaving unseen costs nothing")
	# The shadow hides her from a guard who stands in front of her.
	await _start(5, 4, ["garden_state = open"])
	guard = _district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("kind") == "night" and w.path[0] == Vector3(53.5, 0, 13.5))[0]
	_district.player.position = Vector3(58.5, 0, 9.5)
	_hold_guard(guard, Vector3(55.0, 0, 9.5))
	_district.triggers = []  # keep the talk out of this check
	for i in 90:
		await get_tree().physics_frame
	_check(GameState.get_flag("watched") == 0 and not _district.dialogue_box.active, "nobody sees into the pavilion's shadow")
	# Seen on the way in: B3 is missed.
	_district.player.position = Vector3(58.5, 0, 12.5)
	_hold_guard(guard, Vector3(55.0, 0, 12.5))
	for i in 60:
		await get_tree().physics_frame
	_check(_district.dialogue_box.active and _district.dialogue_box._runner.speaker == "Lord Virendra", "seen in the open, Virendra turns his head")
	await _finish_dialogue()
	_check(GameState.get_flag("watched") == 2 and GameState.get_flag("virendra_knows_face") and GameState.get_flag("garden_state") == "missed" and not GameState.has_card("b3_gate_moon_governor"), "watched +2, he knows her face, B3 is missed")
	_check(_district.player.position.distance_to(Vector3(57.5, 0, 18.5)) < 0.6, "she is sent out of the garden")
	# Another night, no lantern: the guard only sends her out.
	await _start(3, 4, [])
	guard = _district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("kind") == "night" and w.path[0] == Vector3(53.5, 0, 13.5))[0]
	_district.player.position = Vector3(58.5, 0, 12.5)
	_hold_guard(guard, Vector3(55.0, 0, 12.5))
	for i in 60:
		await get_tree().physics_frame
	await _finish_dialogue()
	_check(GameState.get_flag("watched") == 1 and not GameState.get_flag("virendra_knows_face"), "on an ordinary night a sighting costs watched +1 and nothing else")
	# Staying away: the section ends with the night.
	await _start(5, 4, ["garden_state = open"])
	GameState.sleep()
	_check(GameState.get_flag("garden_state") == "missed", "an unfinished garden section is missed when the night is over")


func _hold_guard(guard: Node3D, at: Vector3) -> void:
	guard.position = at
	var post: Array[Vector3] = [at, at + Vector3(0.05, 0, 0)]
	guard.path = post
	guard.facing = Vector3.RIGHT
	guard.alert = 0.0


func _finish_dialogue() -> void:
	var box: CanvasLayer = _district.dialogue_box
	for i in 80:
		if not box.active and not _district.player.frozen:
			break
		if box.active:
			_push_action("interact")
		await get_tree().physics_frame
		await get_tree().physics_frame


func _test_guest_house() -> void:
	await _start(6, 4, ["neary_ally = true"])
	_district.player.position = _district.zones["store_room"]["pos"]
	for i in 3:
		await get_tree().physics_frame
	var box: CanvasLayer = _district.dialogue_box
	_check(box.active, "in the guest house store room at night, with Neary's help, the box is found")
	await _finish_dialogue()
	_check(GameState.has_card("b4_virendra_seal"), "B4 is hers")
	_district.player.position = Vector3(45.5, 0, 42.5)
	_district.player.position = _district.zones["store_room"]["pos"]
	for i in 6:
		await get_tree().physics_frame
	_check(not box.active, "it does not play twice")
	# The embassy guard.
	await _start(6, 4, ["neary_ally = true"])
	var guard: Node3D = _district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("kind") == "night" and w.path[0] == Vector3(54.5, 0, 40.5))[0]
	for sighting in 2:
		_district.player.position = Vector3(57.5, 0, 42.5)
		_hold_guard(guard, Vector3(54.5, 0, 42.5))
		for i in 60:
			await get_tree().physics_frame
		await _finish_dialogue()
		await get_tree().create_timer(0.1).timeout
	_check(GameState.get_flag("watched") == 2 and GameState.get_flag("guest_house_shut"), "seen twice at the guest house: watched 2, the door is shut for good")
	_check(not _district.door_open("guest_house_door"), "and the guest house door is shut again")


func _test_people() -> void:
	var by_name := func(n: String) -> Array: return _district.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == n)
	await _start(1, 2, [])
	_check(not by_name.call("Leakena")[0].visible and not by_name.call("Cham guard")[0].visible, "on day 1 neither Leakena of 'The Rival' nor the bird-token guard is there")
	await _start(3, 1, [])
	_check(by_name.call("Cham guard")[0].visible and by_name.call("Leakena")[0].visible, "on the day of the procession the guard stands on the road and Leakena can be talked to")
	GameState.sleep()
	GameState.sleep()
	GameState.sleep()
	_check(not by_name.call("Cham guard")[0].visible and by_name.call("Leakena")[0].visible, "on day 6 the guard is gone and Leakena is there")
	GameState.apply("leakena_ally = true")
	_check(not by_name.call("Leakena")[0].visible, "once she is an ally, that talk is over")
	GameState.apply("leakena_ally = false")
	GameState.sleep()
	GameState.sleep()
	_check(not by_name.call("Leakena")[0].visible, "and on day 8 it is too late for it")
	_check(not _district.door_open("corridor_door"), "the servants' corridor is shut")
	var neary: Node3D = by_name.call("Neary")[0]
	await _talk(neary, [2])  # "It was me. I knocked it over."
	_check(GameState.get_flag("neary_ally") and _district.door_open("corridor_door") and _district.door_open("guest_house_door"), "Neary as a friend opens the servants' doors")
	# The letter to Rith: only with a kept ledger.
	await _start(2, 0, ["ledger_state = kept"])
	_district.runner.activate(by_name.call("Trader")[0])
	await _finish_dialogue()
	_check(GameState.get_flag("ledger_arrived"), "a letter to Rith brings the kept ledger to the temple")
	await _start(2, 0, ["ledger_state = hidden"])
	_district.runner.activate(by_name.call("Trader")[0])
	await _finish_dialogue()
	_check(not GameState.get_flag("ledger_arrived"), "a letter home brings nothing else")
	# Ouk's door is shut until Sankara receives her.
	_check(not _district.door_open("ouk_door"), "Ouk's door is shut")


## The gaps that were filled: the gossip (B2), the reading tutorials, the anklet, the watchers, the east gate.
func _test_gaps() -> void:
	var named := func(n: String) -> Array: return _district.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == n)
	# B2 from the embassy cook, and the board chain to the name.
	await _start(2, 1, [])
	_check(not named.call("Embassy cook")[0].visible, "the embassy cook is not in the kitchens before day 3")
	await _start(3, 1, [])
	_check(named.call("Embassy cook")[0].visible, "from day 3 he is")
	_district.runner.activate(named.call("Embassy cook")[0])
	await _finish_dialogue()
	_check(GameState.has_card("b2_many_soldiers"), "his gossip gives B2")
	GameState.add_card("b1_river_gate")
	GameState.add_card("b3_gate_moon_governor")
	_check(Board.link("b1_river_gate", "b2_many_soldiers") == "i5_not_peace" and Board.link("i5_not_peace", "b3_gate_moon_governor") == "t2_overheard_name" and GameState.get_flag("name_strength") == "weak", "B1 + B2 + B3 now reach the overheard name on the board")
	# The day 1 rehearsal: Kanha, the two reading tutorials, Kanha again; reading changes no flag.
	await _start(1, 0, [], ["a2_rehearsal"])
	var seen := ""
	var read_pressed := 0
	for i in 400:
		var box: CanvasLayer = _district.dialogue_box
		if box.active:
			if seen.find(box._runner.text) < 0:
				seen += box._runner.text + "\n"
			if box._runner.can_read() and read_pressed < 2:
				_push_action("read_face")
				read_pressed += 1
			elif box._runner.choices.is_empty():
				_push_action("interact")
			else:
				_key(KEY_3 if box._runner.choices.size() == 3 else KEY_1)  # the honest reply the reading unlocked
		elif not _district.player.frozen:
			break
		await get_tree().physics_frame
	_check(seen.contains("Again. From the turn.") and seen.contains("Please don't. She will send me out") and seen.contains("Please don't tell Lady Kanha") and seen.contains("A dancer's face is a lamp"), "the rehearsal plays Kanha, the ankle, the late dancer, Kanha")
	_check(read_pressed == 2 and GameState.get_flag("bopha_voice") == 0 and GameState.get_flag("watched") == 0, "reading and replying honestly in the tutorials changes no flag")
	# The anklet.
	await _start(2, 1, [])
	var sreypov: Node3D = named.call("Sreypov")[0]
	_check(sreypov.visible and not named.call("Temple workshop")[0].visible, "Sreypov waits with her broken bells; the workshop is not yet a place to go")
	await _talk(sreypov, [2])  # I will find a way to mend them
	_check(GameState.get_flag("anklet_state") == "asked" and named.call("Temple workshop")[0].visible, "promising a repair opens the workshop")
	var phase_before := GameState.phase
	await _talk(named.call("Temple workshop")[0], [1])
	_check(GameState.get_flag("anklet_state") == "repaired" and GameState.phase == phase_before + 1, "the craftsman mends them in one phase")
	_check(not named.call("Sreypov")[0].visible or GameState.get_flag("anklet_state") != "none", "the quest is done")
	await _start(2, 1, [])
	await _talk(named.call("Sreypov")[0], [1])  # give her own bells
	_check(GameState.get_flag("anklet_state") == "given", "giving her own bells")
	var dance := Dance.new()
	_district.add_child(dance)
	dance.begin()
	_check(is_equal_approx(dance.rules.catch_seconds, 1.2), "wearing worn bells she needs 1.2 seconds to catch a look instead of 1.0")
	dance.queue_free()
	await _start(6, 4, ["anklet_state = given", "neary_ally = true"])
	var cover_guard: Node3D = _district.watchmen.filter(func(w: Node3D) -> bool: return w.get_meta("kind") == "night" and w.path[0] == Vector3(54.5, 0, 40.5))[0]
	for sighting in 2:
		_district.player.position = Vector3(57.5, 0, 42.5)
		_hold_guard(cover_guard, Vector3(54.5, 0, 42.5))
		for i in 60:
			await get_tree().physics_frame
		await _finish_dialogue()
		await get_tree().create_timer(0.1).timeout
		_check(GameState.get_flag("watched") == (0 if sighting == 0 else 1), "sighting %d with Sreypov's cover: watched %d" % [sighting + 1, 0 if sighting == 0 else 1])
	# Watched shown through people.
	for level in range(0, 6):
		await _start(2, 1, ["watched = %d" % level])
		var shown := {"Servant": level >= 1, "Guard": level >= 2, "Leakena": level >= 3, "Crimson guard": level >= 5}
		var ok := true
		for who: String in shown:
			var things: Array = named.call(who)
			ok = ok and things.any(func(t: Node3D) -> bool: return t.visible and t.dialogue_id.begins_with("a2_watcher")) == shown[who]
		_check(ok, "at watched %d the people who show it are there: %s" % [level, shown])
	# The east gate and the way to Sankara at watched 5.
	await _start(2, 1, ["watched = 4", "neary_ally = true"])
	_check(_district.door_open("east_gate_0") and _district.door_open("east_gate_1"), "the temple gate is open at watched 4")
	_district.player.position = Vector3(40.5, 0, 19.5)  # on the royal road, palace side
	GameState.apply("watched = 5")
	await get_tree().physics_frame
	_check(not _district.door_open("east_gate_0") and not _district.door_open("east_gate_2"), "at watched 5 Virendra's men shut the temple gate")
	for i in 120:
		if _district.player.position.x < 28.5 and not _district.player.frozen:
			break
		await get_tree().physics_frame
	_check(_district.player.position.x < 28.5, "and she is turned back to the temple side (x %.1f)" % _district.player.position.x)
	_flags_only(["watched = 5", "neary_ally = true", "public_route = true"])
	_check(not Rules.route_open(), "at watched 5 Neary's paths and the public way are closed")
	_flags_only(["watched = 5", "kanha_ally = true"])
	_check(Rules.route_open(), "only Kanha's audience is left")
	await _start(8, 2, ["watched = 5", "neary_ally = true", "public_route = true", "card:b3_gate_moon_governor"], ["a2_day8"])
	_check(_district.dialogue_box.active and _district.dialogue_box._runner.choices.size() == 2 and _district.dialogue_box._runner.choices[0]["text"] == "Stay silent", "on day 8 at watched 5 without Kanha 'Tell Minister Sankara' is not offered")
	await _finish_dialogue_choosing(1)
	# The far shrine on day 7 at watched 3, and the lead-in of the audience by route.
	await _start(7, 3, ["watched = 3", "kanha_ally = false"], ["a2_kanha"])
	for i in 6:
		await get_tree().physics_frame
	await get_tree().create_timer(0.8).timeout
	_check(_district.player.position.distance_to(_district.zones["far_shrine"]["pos"]) < 1.0, "at watched 3 Kanha's visit is at the distant shrine")
	await _finish_dialogue_choosing(1)
	for case: Array in [[["kanha_ally = true"], "Lady Kanha leads Bopha"], [["neary_ally = true"], "Neary's path ends"], [["public_route = true"], "One sentence at the banquet"]]:
		_flags_only(case[0])
		var run := Runner.new()
		run.start(JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/a2_audience_lead.json")))
		_check(run.text.begins_with(case[1]), "the audience lead-in for %s: %s" % [case[0], run.text.left(30)])


## Uses a person or thing and talks it through: lines with E, choices by the numbers in `picks` (1 when they run out).
func _talk(thing: Node3D, picks: Array = []) -> void:
	_district.runner.activate(thing)
	var left := picks.duplicate()
	var box: CanvasLayer = _district.dialogue_box
	for i in 300:
		if i > 4 and not box.active and (not _district.player.frozen or GameState.is_act_over()):
			break
		if box.active:
			if box._runner.choices.is_empty():
				_push_action("interact")
			else:
				_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
		await get_tree().physics_frame
		await get_tree().physics_frame


func _finish_dialogue_choosing(pick: int) -> void:
	var box: CanvasLayer = _district.dialogue_box
	for i in 200:
		if not box.active and not _district.player.frozen:
			break
		if box.active:
			if box._runner.choices.is_empty():
				_push_action("interact")
			else:
				_key(KEY_1 + pick - 1)
		await get_tree().physics_frame
		await get_tree().physics_frame


## The mat: on the days of a set piece she cannot sleep through it (it would play the next morning).
func _test_mat() -> void:
	var cases: Array = [[4, 1, false], [4, 3, true], [5, 3, false], [5, 4, true], [7, 2, false], [7, 3, true], [2, 1, true], [6, 3, true], [3, 0, true]]
	for case: Array in cases:
		await _start(case[0], case[1], [], [])
		var mat: Node3D = _district.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == "Bopha's mat")[0]
		_district.runner.activate(mat)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var texts: Array = _district.dialogue_box._runner.choices.map(func(c: Dictionary) -> String: return c["text"])
		_check(texts.has("Rest a while.") == (GameState.phase != 4), "day %d, %s: resting a while is offered except at night" % [case[0], GameState.phase_name()])
		_check(texts.has("Sleep until morning.") == case[2], "day %d, %s: the mat %s sleeping until morning" % [case[0], GameState.phase_name(), "offers" if case[2] else "does not offer"])
		_key(KEY_9)  # no such choice: nothing
		while _district.dialogue_box.active:
			_key(KEY_1 + _district.dialogue_box._runner.choices.size() - 1)  # "Not yet."
			await get_tree().physics_frame
			await get_tree().physics_frame
		await _finish_dialogue()


## Day 8 in each of its branches: flags in, the choices taken, the flags the act writes.
func _test_day8() -> void:
	var cases: Array = [
		# label, flags, picks, name_state, ledger_hidden_with, watched, believed
		["strong name, ledger passed, told Sankara", ["name_strength = strong", "ledger_state = passed", "ledger_hidden_with = bopha_mat", "kanha_ally = true", "watched = 1"], [1], "delivered", "sankara", 1, true],
		["strong name, no ledger", ["name_strength = strong", "neary_ally = true", "watched = 0"], [1], "delivered", "none", 0, true],
		["weak name, not believed: +2 makes the costume found", ["name_strength = weak", "public_route = true", "ledger_state = passed", "ledger_hidden_with = costume", "watched = 1"], [1], "wasted", "lost", 3, false],
		["weak name, not believed, costume stays safe", ["name_strength = weak", "public_route = true", "ledger_state = passed", "ledger_hidden_with = costume", "watched = 0"], [1], "wasted", "costume", 2, false],
		["weak name, mat, not believed and found", ["name_strength = weak", "public_route = true", "ledger_state = passed", "ledger_hidden_with = bopha_mat", "watched = 0"], [1], "wasted", "lost", 2, false],
		["kanha and said no: believed", ["name_strength = weak", "kanha_ally = true", "bopha_said_no = true", "watched = 2"], [1], "delivered", "none", 2, true],
		["stay silent", ["name_strength = strong", "ledger_state = passed", "ledger_hidden_with = kanha_shrine", "watched = 3", "kanha_ally = true"], [2], "kept", "lost", 3, false],
		["stay silent, quiet life", ["name_strength = weak", "ledger_state = passed", "ledger_hidden_with = kanha_shrine", "watched = 1", "kanha_ally = true"], [2], "kept", "kanha_shrine", 1, false],
		["run home", ["name_strength = weak", "ledger_state = passed", "ledger_hidden_with = costume", "watched = 0", "kanha_ally = true"], [3], "carried_home", "costume", 0, false],
		["run home after saying no", ["bopha_said_no = true", "kanha_ally = true", "watched = 2"], [3], "carried_home", "none", 2, false],
		["no route: silent is the first choice", ["watched = 0"], [1], "kept", "none", 0, false],
		["no route: run home is the second", ["watched = 0"], [2], "carried_home", "none", 0, false],
	]
	for case: Array in cases:
		var setup: Array = case[1].duplicate()
		setup.append("card:b3_gate_moon_governor")  # she heard the garden
		await _start(8, 2, setup, ["a2_day8"])
		await _play(case[2])
		_check(GameState.get_flag("name_state") == case[3], "%s: name_state %s (%s)" % [case[0], case[3], GameState.get_flag("name_state")])
		_check(GameState.get_flag("ledger_hidden_with") == case[4], "%s: ledger %s (%s)" % [case[0], case[4], GameState.get_flag("ledger_hidden_with")])
		_check(GameState.get_flag("watched") == case[5] and GameState.get_flag("sankara_believes") == case[6], "%s: watched %d, believed %s" % [case[0], case[5], case[6]])
		_check(GameState.is_act_over(), "%s: the act is over" % case[0])
	# B3 missed: nothing to tell.
	await _start(8, 2, ["kanha_ally = true"], ["a2_day8"])
	await _play([2])
	_check(GameState.get_flag("name_state") == "missed", "B3 missed: name_state missed")
	await _start(8, 2, ["kanha_ally = true"], ["a2_day8"])
	await _play([1])
	_check(GameState.get_flag("name_state") == "missed", "B3 missed: the other answer too")


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	get_tree().root.push_input(event)


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
