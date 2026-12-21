extends Node
## Act 4, slice 3, segment 4 "The Fire" (Bopha): her five places (the palace with Sankara, summoned by Virendra,
## the far shrine, the dancers' quarters, home), the choices (Sankara, quarters, home, the crossing), the stealth at
## the shrine, the warning that reached the palace, the crossing in the smoke, Chenda lost, the moat shot and Mae
## Srey, played with real input. The tests read WHICH dialogues played and WHAT the rules wrote, never the words.
## Nothing is saved. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 80000 res://tests/test_act4_seg4.tscn

const Seg := preload("res://scenes/systems/segment_runner.gd")

var _failed := false
var _scene: Node3D
var _part := "s4_bopha"


func _ready() -> void:
	await get_tree().process_frame
	await _test_home_and_quarters()
	await _test_palace_sankara()
	await _test_informant()
	await _test_shrine()
	await _test_smoke_and_river()
	await _test_part_order()
	Input.action_release("interact")
	if _scene != null:
		_scene.queue_free()
	get_tree().quit(1 if _failed else 0)


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok


func _press_action(action_name: String) -> void:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	get_tree().root.push_input(event)


func _press_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_tree().root.push_input(event)


## A night with these flags (and choices already made), at segment 2; the part's scene is built and its opening talk
## pressed through.
func _open(flags: Array, picks: Array = [], part_id := "s4_bopha") -> void:
	_part = part_id
	if _scene != null:
		_scene.queue_free()
		await get_tree().process_frame
	GameState.reset()
	GameState.start_act(4)
	for flag: String in flags:
		if not flag.begins_with("choice."):
			GameState.apply(flag)
	Seg.begin_night()
	for flag: String in flags:  # the night's decisions can only be made once the night has begun
		if flag.begins_with("choice."):
			GameState.apply(flag)
	var done := []
	for part: Dictionary in Seg.parts():
		if part["id"] == _part:
			break
		done.append(part["id"])
	Seg.night()["done"] = done
	Seg.night()["part"] = _part
	var seg_no: int = Seg.part_by_id(part_id)["segment"]
	Seg.settle(seg_no - 1 if done.size() == 0 or Seg.part_by_id(done[done.size() - 1])["segment"] < seg_no else seg_no)  # a later part of the segment follows its earlier parts
	_scene = load(Seg.current_scene()).instantiate()
	add_child(_scene)
	await _drive(picks, func() -> bool: return not _scene.player.frozen or _part_done())


func _part_done() -> bool:
	return Seg.night()["done"].has(_part)


func _played() -> Array[String]:
	return _scene.dialogue_box.played


func _count(id: String) -> int:
	return _played().count(id)


## Presses through dialogue (choice picks in order, 1 after) and, when nothing is showing, holds the use key
## (the wheel), until `until` is true or the frames run out. Returns whether it was true.
func _drive(picks: Array, until: Callable, hold := false, frames := 2500) -> bool:
	var left := picks.duplicate()
	var box: CanvasLayer = _scene.dialogue_box
	var calm := 0
	for i in frames:
		if box.active:
			calm = 0
			Input.action_release("interact")
			if box._runner.choices.is_empty():
				_press_action("interact")
			else:
				_press_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
		else:
			calm += 1
			if hold:
				Input.action_press("interact")
			if i > 5 and calm >= 6 and until.call():
				Input.action_release("interact")
				return true
		await get_tree().physics_frame
	Input.action_release("interact")
	return false


func _thing(action_name: String) -> Node3D:
	for child in _scene.get_children():
		if child.get("action") == action_name and child.visible:
			return child
	return null


## Uses a thing and plays its talk; `hold` keeps the use key down while no dialogue shows.
func _use(thing: Node3D, picks: Array, until: Callable, hold := false) -> bool:
	_scene.runner.activate(thing)
	return await _drive(picks, until, hold)


func _route() -> Variant:
	return Seg.night()["choices"].get("s2_route")


func _flags() -> Dictionary:
	return Seg.settle(4)["flags"]


func _thing_named(thing_name: String) -> Node3D:
	for child in _scene.get_children():
		if child.get("display_name") == thing_name and child.visible:
			return child
	return null


# ------------------------------------------------------------------------------------- home and the quarters

func _test_home_and_quarters() -> void:
	await _open(["name_state = carried_home", "moat_state = high"], [2])
	_check(_count("a4_s4_home") == 1 and _part_done(), "home: Mae Srey and the boat, the choice, the part is over")
	_check(Seg.night()["choices"].get("s4_home") == "back", "going back for the neighbours is recorded")
	var flags := _flags()
	_check(flags["bopha_alive"] and flags["bopha_to_river"] and flags["refugees"] == 1, "the rules: she is at the river district, one group of neighbours saved (moat high, gate open: normal)")
	await _open(["name_state = carried_home", "moat_state = high"], [1])
	_check(Seg.night()["choices"].get("s4_home") == "stay" and _flags()["refugees"] == 0, "staying together saves no neighbours")
	await _open(["name_state = kept"], [2])
	_check(_count("a4_s4_quarters") == 1 and Seg.night()["choices"].get("s4_quarters") == "home", "the quarters: Kanha gathers the dancers; running home is recorded")
	_check(_flags()["bopha_to_river"], "running home puts her in the river district")
	await _open(["name_state = kept"], [1])
	_check(Seg.night()["choices"].get("s4_quarters") == "temple" and not _flags()["bopha_to_river"], "going with Kanha takes her to the temple, away from the river")


# ------------------------------------------------------------------------------------- Sankara

func _test_palace_sankara() -> void:
	await _open(["name_state = delivered", "bopha_voice = 2"])
	_check(_count("a4_s4_palace_sankara") == 1 and not _part_done(), "the palace with Sankara: she leads the servants out; the part goes on until the outer gate")
	_scene.player.position = _scene.zone_of("town_gate")
	await _drive([], func() -> bool: return _part_done(), false, 200)
	_check(_part_done() and Seg.night()["part"] == "s4_sankara", "at the outer gate the next part is the choice about Sankara")
	await _open(["name_state = delivered", "bopha_voice = 2"], [1], "s4_sankara")
	_check(_count("a4_s4_sankara_choice") == 1 and Seg.night()["choices"].get("s4_sankara") == "back" and _flags()["sankara_alive"], "going back with a voice of 2: Sankara lives")
	await _open(["name_state = delivered", "bopha_voice = 1"], [1], "s4_sankara")
	_check(not _flags()["sankara_alive"], "going back with a voice of 1: he stays and dies")
	await _open(["name_state = delivered", "bopha_voice = 3", "ledger_state = passed", "ledger_hidden_with = sankara"], [2], "s4_sankara")
	var flags := _flags()
	_check(Seg.night()["choices"].get("s4_sankara") == "follow" and not flags["sankara_alive"] and flags["ledger_hidden_with"] == "lost", "following the dancers: Sankara dies and the ledger he holds is lost")


# ------------------------------------------------------------------------------------- the informant

func _test_informant() -> void:
	await _open(["bopha_informant = true"])
	_check(_count("a4_s4_informant") == 1 and _count("a4_s4_untouched") == 0 and _part_done(), "summoned by Virendra, with no ally: the dead end, nothing else")
	_check(_flags()["bopha_alive"] == false and Seg.next_part_id() != "s4_sankara", "the rules: Bopha is dead; her later parts are gone")
	for ally in ["neary_ally", "leakena_ally", "kanha_ally"]:
		await _open(["bopha_informant = true", ally + " = true"])
		_check(_count("a4_s4_informant") == 1 and _count("a4_s4_untouched") == 1 and _part_done(), "with %s: she escapes and sees Virendra's house untouched" % ally)
		_check(_flags()["bopha_alive"] and GameState.has_card("a4_house_untouched"), "with %s: alive, and the card of Virendra's house is on the board" % ally)
	await _open(["bopha_informant = true", "bopha_said_no = true"])
	_check(_count("a4_s4_informant") == 0 and _count("a4_s4_quarters") == 1, "she refused him: no informant scene, she is in the dancers' quarters")


# ------------------------------------------------------------------------------------- the far shrine

func _test_shrine() -> void:
	await _open(["watched = 4"])
	_check(_count("a4_s4_shrine") == 1 and Seg.night()["choices"].get("s4_shrine") == "on" and not _part_done(), "the far shrine: the footsteps, the stealth is on")
	_check(_scene.watchmen.size() == 1 and _scene.watchmen[0].get_meta("kind") == "shrine", "the men at the shrine are there")
	# Seen at watched 4: back to the start, never fatal.
	_scene.player.position = _scene.zone_of("shrine_exit") - Vector3(8, 0, 0)
	_scene._on_shrine_seen()
	await _drive([], func() -> bool: return false, false, 200)
	_check(_count("a4_s4_shrine_caught") == 1 and not _part_done(), "seen at watched 4: the caught scene, the part goes on")
	_check(_scene.player.position.distance_to(_scene.zone_of("far_shrine")) < 3.0, "she is back at the shrine")
	_check(Seg.night()["choices"].get("s4_shrine") == "on" and not Seg.night()["choices"].has("s4_shrine_ok"), "and the sequence is still on")
	# The exit.
	_scene.player.position = _scene.zone_of("shrine_exit")
	await _drive([], func() -> bool: return _part_done(), false, 300)
	_check(_part_done() and Seg.night()["choices"].get("s4_shrine_ok") == true, "reaching the exit ends the sequence: unseen")
	_check(_flags()["bopha_alive"], "she lives")
	# Seen at watched 5: the end.
	await _open(["watched = 5"])
	_scene._on_shrine_seen()
	await _drive([], func() -> bool: return _part_done(), false, 400)
	_check(_count("a4_s4_shrine_dead") == 1 and _part_done() and Seg.night()["choices"].get("s4_shrine_ok") == false, "seen at watched 5: the last scene, the part is over")
	_check(_flags()["bopha_alive"] == false, "the rules: Bopha is dead")
	# Leakena draws them away.
	await _open(["watched = 5", "leakena_ally = true"])
	_check(_count("a4_s4_shrine_leakena") == 1 and _part_done() and not _scene._sees_at_shrine(), "with Leakena the stealth is skipped and the men cannot see her")
	_check(_flags()["bopha_alive"], "she lives")


# ------------------------------------------------------------------------------------- smoke, the moat, the river

func _test_smoke_and_river() -> void:
	await _open(["name_state = carried_home", "moat_state = high", "name_strength = strong"], [1], "s4_cross")
	_check(_count("a4_s4_cross") == 1 and Seg.night()["choices"].get("s4_cross") == "search", "the crossing: she asks for Chenda; searching is recorded")
	await _open(["name_state = carried_home", "moat_state = high"], [2], "s4_cross")
	_check(Seg.night()["choices"].get("s4_cross") == "lead" and _flags()["refugees"] == 1, "leading the neighbours out saves one group")
	await _open(["name_state = carried_home"], [], "s4_chenda_lost")
	_check(_count("a4_s4_chenda_lost") == 1 and _part_done(), "Chenda is lost in the crowd")
	for row in [["low", "moat_state = normal", "alone_leave"], ["normal", "moat_state = normal", "crew_stay"], ["high", "moat_state = high", "crew_stay"]]:
		await _open([row[1], "trust_crew = 2", "choice.s2_route = " + row[2]], [], "s4_moat")
		_check(_count("a4_s4_moat_" + row[0]) == 1 and _count("a4_s4_moat_low") + _count("a4_s4_moat_normal") + _count("a4_s4_moat_high") == 1, "the moat shot at the attack: %s (one of the three)" % row[0])
	await _open(["name_state = delivered", "knows_old_channels = true", "choice.s2_route = channels"], [], "s4_mae_srey")
	_check(_count("a4_s4_mae_srey_dead") == 1 and _count("a4_s4_mae_srey_alive") == 0, "nobody warned the family: the burned house")
	await _open(["name_state = carried_home"], [], "s4_mae_srey")
	_check(_count("a4_s4_mae_srey_alive") == 1 and _count("a4_s4_mae_srey_dead") == 0, "the name was carried home: Mae Srey in the boat")


func _test_part_order() -> void:
	await _open(["name_state = carried_home"])
	var order: Array[String] = []
	var guard := 0
	while Seg.night()["part"] != "" and String(Seg.night()["part"]).begins_with("s4_") and guard < 10:
		guard += 1
		var id: String = Seg.night()["part"]
		order.append(id)
		Seg.night()["done"].append(id)
		Seg.settle(4)
		Seg.night()["part"] = Seg.next_part_id()
	_check(order == ["s4_cross", "s4_chenda_lost", "s4_moat", "s4_mae_srey"], "the river-district night: the smoke, Chenda lost, the moat, the family (%s)" % ", ".join(order))
	await _open(["name_state = delivered", "palace_warned = false"])
	order.clear()
	while Seg.night()["part"] != "" and String(Seg.night()["part"]).begins_with("s4_") and order.size() < 10:
		var id: String = Seg.night()["part"]
		order.append(id)
		Seg.night()["done"].append(id)
		Seg.settle(4)
		Seg.night()["part"] = Seg.next_part_id()
	_check(order == ["s4_bopha", "s4_sankara", "s4_moat", "s4_mae_srey"], "the palace night: the walk out, the choice about Sankara, the moat, the family (%s)" % ", ".join(order))
