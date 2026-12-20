extends Node
## Act 3, slice 1: the work-site map, the act's data (acts.json, clues, journal, events), the embankment gate
## and the mat. Nothing is saved. Run as a scene: Godot_console.exe --headless --path . res://tests/test_act3_map.tscn

const ActRunner := preload("res://scenes/systems/act_runner.gd")
const SOLID := "#WpZHEKB~kXc"

var _failed := false
var _site: Node3D


func _ready() -> void:
	await get_tree().process_frame
	_test_acts_entry()
	_test_board()
	_test_journal()
	await _test_site()
	await _test_gate()
	await _test_mat()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(3)
	StoryDirector.skip_all()


func _test_acts_entry() -> void:
	_fresh()
	var info := GameState.act_info(3)
	_check(info["scene"] == "res://scenes/world/work_site.tscn" and ResourceLoader.exists(info["scene"]), "Act 3 names its scene")
	_check(GameState.hero_name() == "Kosal" and GameState.days_in_act() == 8 and int(info["moon_nights"]) == 8, "Act 3 is Kosal's, eight days")
	_check(info["risk_meter"]["flag"] == "wall_watch" and info["risk_meter"]["show"] == false, "the risk meter is the wall watch, shown through people")
	_check(info["end_dialogue"] == "a3_act_end" and info["summary"].size() > 8, "the closing dialogue and the end summary are data")
	for case: Array in [[["virendra_suspicion = 4"], 1], [["virendra_suspicion = 2"], 0], [["virendra_suspicion = 3"], 1]]:
		GameState.reset()
		GameState.start_act(2)
		for flag: String in case[0]:
			GameState.apply(flag)
		GameState.start_act(3)
		_check(GameState.get_flag("wall_watch") == case[1], "carry-over %s: wall watch %d" % [case[0], case[1]])


func _test_board() -> void:
	_fresh()
	for id in ["k1_thin_stones", "k2_clamps_removed", "k3_mok_stone_cut", "k4_thon_debts_paid", "k5_heng_pays_thon", "k6_strangers_pace"]:
		_check(Board.card(id)["kind"] == "clue", "%s is a clue card" % id)
	_check(Board.clue_count() == Vector2i(0, 6), "Act 3 has six clues (%s)" % [Board.clue_count()])
	# K2 comes by rule: a packed joint looked at and the fitted sample tapped.
	GameState.add_card("k1_thin_stones")
	Board.award_cards()
	_check(not GameState.has_card("k2_clamps_removed"), "K2 is not given for K1 alone")
	GameState.apply("looked_joint = true")
	Board.award_cards()
	_check(not GameState.has_card("k2_clamps_removed"), "nor for the joint alone")
	GameState.apply("tapped_sample = true")
	Board.award_cards()
	_check(GameState.has_card("k2_clamps_removed"), "K2 comes once he has looked at the joint and tapped the fitted sample")
	_check(Board.link("k1_thin_stones", "k2_clamps_removed") == "w1_weakened_on_purpose", "K1 + K2: the wall is weakened on purpose")
	GameState.add_card("k3_mok_stone_cut")
	_check(Board.link("w1_weakened_on_purpose", "k3_mok_stone_cut") == "w2_risk_lives", "W1 + K3: someone would risk workers' lives")
	_check(Board.link("w1_weakened_on_purpose", "w2_risk_lives") == "t3_weak_wall" and GameState.get_flag("wall_strength") == "weak", "W1 + W2: the weak wall, weak")
	GameState.add_card("k4_thon_debts_paid")
	GameState.add_card("k5_heng_pays_thon")
	_check(Board.link("k4_thon_debts_paid", "k5_heng_pays_thon") == "w3_thon_paid_by_virendra", "K4 + K5: Thon was paid by Virendra's household")
	_check(Board.link("t3_weak_wall", "w3_thon_paid_by_virendra") == "t3_weak_wall" and GameState.get_flag("wall_strength") == "strong", "the weak wall + W3: strong")
	# Without K3 the strong wall also comes from W1 + W3.
	_fresh()
	for id in ["w1_weakened_on_purpose", "w3_thon_paid_by_virendra"]:
		GameState.add_card(id)
	Board.link("w1_weakened_on_purpose", "w3_thon_paid_by_virendra")
	_check(GameState.has_card("t3_weak_wall") and GameState.get_flag("wall_strength") == "strong", "W1 + W3 alone make a strong wall")
	# The player-level plan needs the name and the ledger from Acts 2 and 1.
	GameState.add_card("k6_strangers_pace")
	_check(Board.link("t3_weak_wall", "k6_strangers_pace") == "p1_scouts_counted", "the weak wall + K6: the strangers counted the weak stone")
	GameState.add_card("t2_overheard_name")
	_check(Board.link("t2_overheard_name", "water_ledger") == "", "the name and a ledger he does not hold make nothing")
	GameState.add_card("water_ledger")
	_check(Board.link("t2_overheard_name", "water_ledger") == "p2_low_water_open_gate", "the name + the ledger: low water and an open gate")
	_check(Board.link("p1_scouts_counted", "p2_low_water_open_gate") == "p3_virendras_plan" and Board.card("p3_virendras_plan").get("player_only", false), "P1 + P2: Virendra's plan, for the player only")


func _test_journal() -> void:
	_fresh()
	Journal.refresh(true)
	var ids: Array = Journal.open_goals().map(func(g: Dictionary) -> String: return g["id"])
	_check(ids == ["carve"], "day 1: carve the relief (%s)" % [ids])
	GameState.sleep()
	ids = Journal.open_goals().map(func(g: Dictionary) -> String: return g["id"])
	_check(ids == ["carve", "wall"], "day 2: and the embankment (%s)" % [ids])
	GameState.apply("relief_phases = 6")
	GameState.add_card("t3_weak_wall")
	ids = Journal.open_goals().map(func(g: Dictionary) -> String: return g["id"])
	_check(ids.is_empty(), "both done: nothing open")
	var hints := Journal.tips().map(func(t: Dictionary) -> String: return t["hint"])
	_check(hints.size() == 2 and not hints.any(func(h: String) -> bool: return h.contains("royal clerk")), "tips: keys and the working day, no watch yet")
	GameState.apply("wall_watch = 2")
	hints = Journal.tips().map(func(t: Dictionary) -> String: return t["hint"])
	_check(hints.size() == 3 and hints.has("A royal clerk watches the embankment crew."), "at wall watch 2 the journal says so")


func _test_site() -> void:
	_fresh()
	_site = load("res://scenes/world/work_site.tscn").instantiate()
	add_child(_site)
	await get_tree().process_frame
	await get_tree().process_frame
	var runner: Node = _site.get_node("ActRunner")
	_check(runner.get_script() == ActRunner and _site.runner == runner and runner.player == _site.player and runner.world == _site, "the work site uses the reusable ActRunner")
	_check(_site.player.hero == "Kosal" and GameState.act == 3, "the player is Kosal, in Act 3")
	_check(_site.map_size == Vector2i(80, 56), "the map is 80 by 56 tiles (inside the 80 by 80 of the map plan)")
	_check(_site.player.position.is_equal_approx(Vector3(10.5, 0, 33.5)), "Kosal wakes in the workers' camp")
	var unwired := 0
	for child in _site.get_children():
		if child.has_signal("activated"):
			var connected: bool = child.activated.get_connections().any(func(c: Dictionary) -> bool: return c["callable"].get_object() == runner)
			unwired += 0 if connected else 1
	_check(unwired == 0, "everything the player can use reports to the runner")
	_check(_site.relief_slots.size() == 6, "the relief panel has six slots")
	var bad := 0
	for id: String in _site.zones:
		var at: Vector3 = _site.zones[id]["pos"]
		if SOLID.contains(_site.map_rows[int(at.z)][int(at.x)]):
			bad += 1
	_check(bad == 0, "every named zone is on walkable ground")
	_check(_site.get_node_or_null("Ambience") != null and _site.hud.risk_label.text == "", "the HUD's risk label stays empty (the wall watch is shown through people)")
	# The panel shows what was carved, in order.
	GameState.systems["act3"] = {"relief": ["glory", "people"]}
	GameState.apply("relief_phases = 2")
	var glory: Color = _site.relief_slots[0].material_override.albedo_color
	var people: Color = _site.relief_slots[1].material_override.albedo_color
	var blank: Color = _site.relief_slots[2].material_override.albedo_color
	_check(glory == _site.GLORY_COLOUR and people == _site.PEOPLE_COLOUR and blank == _site.RELIEF_STONE, "the relief panel shows gold for Glory, teal for People, grey for uncarved")


func _reach(start: Vector2i, gate_open: bool) -> Dictionary:
	var rows: Array[String] = _site.map_rows
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := tile + step
			if seen.has(next) or next.y < 0 or next.y >= rows.size() or next.x < 0 or next.x >= rows[next.y].length():
				continue
			var ch := rows[next.y][next.x]
			if SOLID.contains(ch) and not (ch == "X" and gate_open):
				continue
			seen[next] = true
			queue.append(next)
	return seen


func _test_gate() -> void:
	_fresh()
	GameState.apply("wall_watch = 4")
	_site._update_sealed()
	for id: String in ["embankment_gate_0", "embankment_gate_1", "embankment_gate_2"]:
		_check(_site.door_open(id), "%s is open at wall watch 4" % id)
	var open := _reach(Vector2i(10, 33), true)
	for place: Array in [["the gallery", Vector2i(18, 4)], ["the workshop yard", Vector2i(16, 18)], ["the office", Vector2i(40, 13)], ["Thon's house front", Vector2i(29, 34)],
			["the healer", Vector2i(25, 39)], ["the temple garden", Vector2i(40, 43)], ["the stone landing", Vector2i(50, 19)], ["the road", Vector2i(60, 28)],
			["the weak section", Vector2i(62, 33)], ["the river gate", Vector2i(76, 31)]]:
		_check(open.has(place[1]), "reachable on foot: %s" % place[0])
	GameState.apply("wall_watch = 5")
	await get_tree().process_frame
	_check(not _site.door_open("embankment_gate_0") and not _site.door_open("embankment_gate_2"), "at wall watch 5 the gate is shut")
	_check(_site._blocks_sight(Vector3(45.5, 0, 32.5)), "a shut gate hides what is behind it")
	var shut := _reach(Vector2i(10, 33), false)
	_check(not shut.has(Vector2i(62, 33)) and not shut.has(Vector2i(47, 31)) and shut.has(Vector2i(60, 28)) and shut.has(Vector2i(18, 4)), "dismissed, Kosal cannot reach the embankment, but the road and the gallery stay open")
	_check(_site.get_node("ActRunner") != null, "the gate is one timber piece")
	var one: Node3D = _site.sealed["embankment_gate_0"]["leaf"]
	_check(one == _site.sealed["embankment_gate_1"]["leaf"] and one == _site.sealed["embankment_gate_2"]["leaf"], "the three gate tiles share one gate")
	GameState.apply("wall_watch = 2")
	await get_tree().process_frame
	await get_tree().physics_frame
	_check(_site.door_open("embankment_gate_1") and not one.visible, "an open gate is not drawn")


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_tree().root.push_input(event)


func _test_mat() -> void:
	var cases: Array = [[7, 0, false], [7, 3, true], [7, 4, true], [2, 0, true], [5, 2, true], [8, 1, true]]
	for case: Array in cases:
		_fresh()
		GameState.day = case[0]
		GameState.phase = case[1]
		_site.player.frozen = false
		var mat: Node3D = _site.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == "Kosal's mat")[0]
		_site.runner.activate(mat)
		await _frames(2)
		var texts: Array = _site.dialogue_box._runner.choices.map(func(c: Dictionary) -> String: return c["text"])
		_check(texts.has("Rest a while.") == (case[1] != 4), "day %d, %s: resting a while is offered except at night" % [case[0], GameState.phase_name()])
		_check(texts.has("Sleep until morning.") == case[2], "day %d, %s: the mat %s sleeping until morning" % [case[0], GameState.phase_name(), "offers" if case[2] else "does not offer"])
		while _site.dialogue_box.active:
			_key(KEY_1 + texts.size() - 1)  # "Not yet."
			await _frames(2)
		_site.player.frozen = false
	# Sleeping with the real keys.
	_fresh()
	_site.player.frozen = false
	var mat2: Node3D = _site.get_children().filter(func(c: Node) -> bool: return c.get("display_name") == "Kosal's mat")[0]
	_site.runner.activate(mat2)
	await _frames(2)
	_key(KEY_2)
	await _frames(6)
	_check(GameState.day == 2 and GameState.phase == 0, "choice 2 sleeps until the morning of day 2")


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
