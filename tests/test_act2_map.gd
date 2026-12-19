extends Node
## Act 2, slice 1: the palace and temple map, the act's data (acts.json, clues, journal, events) and the
## servants' doors. Nothing is saved. Run as a scene:
## Godot_console.exe --headless --path . res://tests/test_act2_map.tscn

const ActRunner := preload("res://scenes/systems/act_runner.gd")
const SOLID := "#WZ~KBpdkjX"

var _failed := false
var _district: Node3D


func _ready() -> void:
	await get_tree().process_frame
	_test_acts_entry()
	_test_board()
	_test_journal()
	await _test_district()
	await _test_sleep_with_real_input()
	_test_doors_and_reachability()
	get_tree().quit(1 if _failed else 0)


func _fresh() -> void:
	GameState.reset()
	GameState.start_act(2)
	StoryDirector.skip_all()


func _test_acts_entry() -> void:
	_fresh()
	var info := GameState.act_info(2)
	_check(info["scene"] == "res://scenes/world/palace_district.tscn" and ResourceLoader.exists(info["scene"]), "Act 2 names its scene")
	_check(GameState.hero_name() == "Bopha" and GameState.days_in_act() == 8, "Act 2 is Bopha's, eight days")
	_check(not GameState.act_has_system("water") and info["systems"] == [], "Act 2 lists no systems")
	_check(info["risk_meter"]["flag"] == "watched" and info["risk_meter"]["show"] == false, "the act's risk meter is watched, shown through people")
	_check(int(info["moon_nights"]) == 8 and info["summary"].size() > 5, "the moon dial and the end summary are data")
	_check(StoryDirector.take_next_due().is_empty(), "the events file loads (no event yet in slice 1)")


## The clue file: B1 to B5, the insight, the overheard name in two strengths, the boy was Cham.
func _test_board() -> void:
	_fresh()
	for id in ["b1_river_gate", "b2_many_soldiers", "b3_gate_moon_governor", "b4_virendra_seal", "b5_bird_token"]:
		_check(Board.card(id)["kind"] == "clue", "%s is a clue card" % id)
	GameState.add_card("b1_river_gate")
	_check(Board.link("b1_river_gate", "b3_gate_moon_governor") == "", "B1 and B3 do not fit before the insight")
	GameState.add_card("b2_many_soldiers")
	_check(Board.link("b1_river_gate", "b2_many_soldiers") == "i5_not_peace", "B1 + B2: the embassy is not here for peace")
	GameState.add_card("b3_gate_moon_governor")
	_check(Board.link("i5_not_peace", "b3_gate_moon_governor") == "t2_overheard_name" and GameState.get_flag("name_strength") == "weak", "insight + B3: the overheard name, weak")
	GameState.add_card("b4_virendra_seal")
	_check(Board.link("t2_overheard_name", "b4_virendra_seal") == "t2_overheard_name" and GameState.get_flag("name_strength") == "strong", "name + B4: strong")
	# A strong ledger Bopha holds also makes it strong; a weak one, or one Bopha does not hold, does not.
	for case: Array in [["passed", "strong", "strong"], ["passed", "weak", "weak"], ["kept", "strong", "weak"], ["hidden", "strong", "weak"]]:
		_fresh()
		for id in ["b1_river_gate", "b2_many_soldiers", "b3_gate_moon_governor", "water_ledger"]:
			GameState.add_card(id)
		GameState.apply("ledger_state = %s" % case[0])
		GameState.apply("ledger_strength = %s" % case[1])
		Board.link("b1_river_gate", "b2_many_soldiers")
		Board.link("i5_not_peace", "b3_gate_moon_governor")
		Board.link("t2_overheard_name", "water_ledger")
		_check(GameState.get_flag("name_strength") == case[2], "ledger %s (%s) gives a %s name" % [case[0], case[1], case[2]])
	# The end summary counts only the clues of its own act.
	_fresh()
	GameState.add_card("b1_river_gate")
	GameState.add_card("c1_dry_field")
	_check(Board.clue_count() == Vector2i(1, 5), "Act 2 counts its own five clues (%s)" % [Board.clue_count()])
	GameState.start_act(1)
	_check(Board.clue_count() == Vector2i(1, 7), "Act 1 still counts its own seven (%s)" % [Board.clue_count()])
	# B5 and the prologue's boy: only with the bird token.
	_fresh()
	GameState.add_card("b5_bird_token")
	GameState.add_card("a0_boy_reeds")
	_check(Board.link("b5_bird_token", "a0_boy_reeds") == "" and not GameState.get_flag("card_boy_was_cham"), "B5 + the boy: nothing without the token")
	GameState.apply("chenda_has_token = true")
	_check(Board.link("b5_bird_token", "a0_boy_reeds") == "i6_boy_was_cham" and GameState.get_flag("card_boy_was_cham"), "B5 + the boy with the token: the boy was Cham")
	_check(Board.card("i6_boy_was_cham").get("player_only", false), "that card is marked for the player only")


func _test_journal() -> void:
	_fresh()
	Journal.refresh(true)
	var ids: Array = Journal.open_goals().map(func(g: Dictionary) -> String: return g["id"])
	_check(ids == ["kitchen"], "day 1: the kitchen goal only (%s)" % [ids])
	GameState.apply("ledger_state = passed")
	ids = Journal.open_goals().map(func(g: Dictionary) -> String: return g["id"])
	_check(ids.has("hide_ledger") and not ids.has("find_way"), "a passed ledger opens the hiding goal")
	GameState.apply("ledger_hidden_with = bopha_mat")
	GameState.sleep()
	ids = Journal.open_goals().map(func(g: Dictionary) -> String: return g["id"])
	_check(ids == ["find_way", "kitchen"], "day 2: find a way to Sankara, kitchen; the ledger is hidden (%s)" % [ids])


func _test_district() -> void:
	_fresh()
	_district = load("res://scenes/world/palace_district.tscn").instantiate()
	add_child(_district)
	await get_tree().process_frame
	var runner: Node = _district.get_node("ActRunner")
	_check(runner.get_script() == ActRunner and _district.runner == runner and runner.player == _district.player and runner.world == _district, "the palace uses the reusable ActRunner")
	_check(_district.player.hero == "Bopha" and GameState.act == 2, "the player is Bopha, in Act 2")
	_check(_district.map_size == Vector2i(72, 50), "the map is 72 by 50 tiles (inside the 80 by 80 the map plan allows)")
	_check(_district.player.position.is_equal_approx(Vector3(5.5, 0, 43.5)), "Bopha wakes at her mat in the dancers' quarters")
	var unwired := 0
	for child in _district.get_children():
		if child.has_signal("activated"):
			var connected: bool = child.activated.get_connections().any(func(c: Dictionary) -> bool: return c["callable"].get_object() == runner)
			unwired += 0 if connected else 1
	_check(unwired == 0, "everything the player can use reports to the runner")
	# Each kind of ground asks its manner of Bopha.
	for case: Array in [[Vector3(14.5, 0, 26.5), "temple"], [Vector3(12.5, 0, 40.5), "temple"], [Vector3(45.5, 0, 19.5), "court"],
			[Vector3(57.5, 0, 28.5), "court"], [Vector3(58.5, 0, 8.5), "court"], [Vector3(38.5, 0, 27.5), "court"],
			[Vector3(45.5, 0, 28.5), "servant"], [Vector3(45.5, 0, 42.5), "servant"], [Vector3(14.5, 0, 19.5), ""], [Vector3(60.5, 0, 6.5), ""]]:
		_check(_district.manner_at(case[0]) == case[1], "the ground at %s asks the manner '%s'" % [case[0], case[1]])
	var north: Dictionary = _district.zones["garden_gate"]
	_check(_district.map_rows[int(north["pos"].z)][int(north["pos"].x)] == "g", "named zones sit on the map")
	_check(_district.get_node_or_null("Ambience") != null and _district.hud.risk_label != null and _district.hud.risk_label.text == "", "the HUD's risk label stays empty (watched is shown through people)")
	# The lamps burn from the evening.
	var lit_morning: bool = _district._lamps.any(func(l: OmniLight3D) -> bool: return l.light_energy > 0.0)
	GameState.set_phase(3)
	var lit_evening: bool = _district._lamps.all(func(l: OmniLight3D) -> bool: return l.light_energy > 0.0)
	GameState.set_phase(0)
	_check(not lit_morning and lit_evening, "the lamps burn from the evening on")


## The only way to pass time without an errand: the mat, used with the real keys.
func _test_sleep_with_real_input() -> void:
	_fresh()
	GameState.apply("ledger_state = missed")
	var box: CanvasLayer = _district.dialogue_box
	_district.player.frozen = false
	await _frames(3)
	_check(not box.active, "no conversation is open")
	_push_action("interact")
	await _frames(3)
	_check(box.active, "E at the mat starts its conversation")
	for i in 30:
		if not box.active:
			break
		if box._runner.choices.is_empty():
			_push_action("interact")
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_2  # 1 rests a while, 2 sleeps until morning
			key.pressed = true
			get_tree().root.push_input(key)
		await _frames(2)
	await _frames(3)
	_check(not box.active and GameState.day == 2 and GameState.phase == 0, "choice 2 sleeps until the morning of day 2")
	_check(not _district.player.frozen, "Bopha can move again")


func _test_doors_and_reachability() -> void:
	_fresh()
	GameState.apply("neary_ally = false")
	_district._update_sealed()
	_check(not _district.door_open("corridor_door") and not _district.door_open("guest_house_door"), "without Neary both servants' doors are shut")
	var body: StaticBody3D = _district.sealed["corridor_door"]["body"]
	var shape: CollisionShape3D = body.get_child(0)
	_check(not shape.disabled and _district.sealed["corridor_door"]["leaf"].visible, "a shut door blocks and is drawn")
	_check(_district._blocks_sight(Vector3(45.5, 0, 36.5)), "a shut door hides what is behind it")
	var shut := _reach(Vector2i(5, 43), false)
	for place: Array in [["the kitchens", Vector2i(45, 42)], ["Sankara's door (outside)", Vector2i(38, 21)], ["the banquet", Vector2i(57, 28)],
			["the garden", Vector2i(58, 8)], ["the courtyard", Vector2i(14, 26)], ["the town gate", Vector2i(2, 22)], ["the far shrine", Vector2i(7, 46)]]:
		_check(shut.has(place[1]), "reachable on foot: %s" % place[0])
	for place: Array in [["the servants' corridor", Vector2i(45, 28)], ["inside Sankara's hall", Vector2i(38, 27)], ["the guest house", Vector2i(63, 43)]]:
		_check(not shut.has(place[1]), "not reachable without a route: %s" % place[0])
	GameState.apply("neary_ally = true")
	await get_tree().process_frame
	_check(_district.door_open("corridor_door") and _district.door_open("guest_house_door") and not _district.door_open("ouk_door"), "with Neary as a friend both servants' doors open, Ouk's stays shut")
	await get_tree().physics_frame
	_check(shape.disabled and not _district.sealed["corridor_door"]["leaf"].visible, "an open door does not block and is not drawn")
	_check(not _district._blocks_sight(Vector3(45.5, 0, 36.5)), "an open door hides nothing")
	var open := _reach(Vector2i(5, 43), true)
	for place: Array in [["the servants' corridor", Vector2i(45, 28)], ["inside Sankara's hall", Vector2i(38, 27)], ["the guest house", Vector2i(63, 43)]]:
		_check(open.has(place[1]), "reachable with Neary's doors: %s" % place[0])
	# Every named zone stands on ground a person can stand on.
	var bad := 0
	for id: String in _district.zones:
		var at: Vector3 = _district.zones[id]["pos"]
		if SOLID.contains(_district.map_rows[int(at.z)][int(at.x)]):
			bad += 1
	_check(bad == 0, "every named zone is on walkable ground")


## Tiles Bopha can reach on foot from `start`. Ouk stands in Sankara's door until a route is open.
func _reach(start: Vector2i, doors_open: bool) -> Dictionary:
	var rows: Array[String] = _district.map_rows
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := tile + step
			if seen.has(next) or next.y < 0 or next.y >= rows.size() or next.x < 0 or next.x >= rows[next.y].length():
				continue
			var ch := rows[next.y][next.x]
			# Neary's doors open with her friendship; Ouk's door opens only for the audience (told_sankara).
			# The temple's east gate (x = 28) is open until watched 5.
			if SOLID.contains(ch) and not (ch == "X" and (next.x == 28 or doors_open and next != Vector2i(38, 22))):
				continue
			seen[next] = true
			queue.append(next)
	return seen


func _push_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
