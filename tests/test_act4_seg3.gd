extends Node
## Act 4, slice 3, segment 3 "The Boats" (Kosal at the embankment): the fleet and the boy, the four walls (held
## three ways, weak from the camp or the feast), the breach (hold with the stones or lead the workers away), Thon's
## death, the crossing with Rith, and the evidence cards, played with real input (E for lines, number keys for
## choices, the stones carried by using the pile and the gap). The tests read WHICH dialogues played and WHAT the
## rules wrote, never the words. Nothing is saved. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 80000 res://tests/test_act4_seg3.tscn

const Seg := preload("res://scenes/systems/segment_runner.gd")

var _failed := false
var _scene: Node3D
var _part := "s3_kosal"


func _ready() -> void:
	await get_tree().process_frame
	await _test_held()
	await _test_boats_and_cards()
	await _test_hold()
	await _test_lead_away()
	await _test_feast()
	await _test_thon_and_cross()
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
func _open(flags: Array, picks: Array = [], part_id := "s3_kosal") -> void:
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
	Seg.settle(Seg.part_by_id(part_id)["segment"] - 1)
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


# ------------------------------------------------------------------------------------- the walls that hold

func _test_held() -> void:
	for wall in ["repaired", "guarded", "guarded_repaired"]:
		await _open(["wall_state = " + wall])
		_check(_count("a4_s3_boats") == 1, "wall %s: the river is full of boats" % wall)
		_check(_part_done() and _count("a4_s3_weak") == 0 and _count("a4_s3_camp") == 0, "wall %s: no breach scene, the part is over" % wall)
		_check(_count("a4_s3_" + wall) == 1, "wall %s: its own scene plays" % wall)
		var flags := _flags()
		_check(flags["embankment"] == "held" and flags["kosal_alive"] and flags["workers_saved"], "wall %s: the embankment holds, Kosal lives, the workers are saved" % wall)
	await _open(["wall_state = guarded_repaired", "thon_state = redeemed"])
	_check(Seg.next_part_id() == "s3_cross" or Seg.next_part_id() == "s4_bopha", "a repaired wall that holds: Thon is never at risk (no Thon part)")
	_check(not Seg.next_part_id().begins_with("s3_thon"), "no Thon scene when the wall holds")


func _test_boats_and_cards() -> void:
	await _open(["wall_state = repaired", "told_indra_gate = full"])
	_check(_scene._boats.size() == 6, "the Cham fleet is on the river (six boats)")
	_check(_count("a4_s3_indra_full") == 1 and _count("a4_s3_indra_vague") == 0, "Indra on the lead boat: the script's lines")
	_check(GameState.has_card("a4_boy_guided_boats") and not GameState.has_card("a4_order"), "'A boy guided the boats' is on the board after the part, and only that evidence")
	await _open(["wall_state = repaired", "told_indra_gate = vague"])
	_check(_count("a4_s3_indra_vague") == 1 and _count("a4_s3_indra_full") == 0, "Indra unsure: the other scene")
	await _open(["wall_state = repaired", "told_indra_gate = none"])
	_check(_count("a4_s3_indra_full") + _count("a4_s3_indra_vague") == 0 and not GameState.has_card("a4_boy_guided_boats"), "no Indra, no scene, no card")
	var boat_x: float = _scene._boats[0].position.x
	await _drive([], func() -> bool: return false, false, 30)
	_check(_scene._boats[0].position.x > boat_x, "the boats move up the river")
	await _open(["wall_state = weak", "wall_strength = strong", "told_indra_gate = none"])
	_check(not GameState.has_card("a4_breach_prepared"), "'The breach was prepared' is not on the board before the breach")
	_check(_count("a4_s3_camp_embankment") == 1 and _count("a4_s3_weak") == 1, "weak wall at the camp: the first ram, then the breach scene")
	_check(_scene.player.position.x > 45.0, "he runs from the camp to the embankment")


# ------------------------------------------------------------------------------------- holding the breach

func _thing_named(thing_name: String) -> Node3D:
	for child in _scene.get_children():
		if child.get("display_name") == thing_name and child.visible:
			return child
	return null


func _test_hold() -> void:
	# With the workers: three stones, carried one at a time from the pile to the gap.
	await _open(["wall_state = weak", "workers_trust = 2", "wall_strength = strong"], [1])
	_check(Seg.night()["choices"].get("s3_kosal") == "hold" and not _part_done(), "the first choice 'hold the breach' starts the stones, the part goes on")
	_check(_thing_named("Stone pile") != null and _thing_named("The gap") != null, "the pile and the gap are there")
	_scene.runner.activate(_thing_named("The gap"))
	await _drive([], func() -> bool: return false, false, 20)
	_check(Seg.night().get("hold", {}).get("placed", 0) == 0, "the gap takes nothing from empty hands")
	for round in 3:
		_scene.runner.activate(_thing_named("Stone pile"))
		await _drive([], func() -> bool: return Carry.has("stone"), false, 120)
		_check(Carry.has("stone"), "stone %d: taken from the pile (hands full)" % (round + 1))
		if round == 0:
			_scene.runner.activate(_thing_named("Stone pile"))
			await _drive([], func() -> bool: return false, false, 30)
			_check(Seg.night()["hold"]["taken"] == 1, "with a stone in the hands the pile gives no second one")
		_scene.runner.activate(_thing_named("The gap"))
		await _drive([], func() -> bool: return Seg.night()["hold"]["placed"] == round + 1 or _part_done(), false, 400)
	_check(_part_done() and _count("a4_s3_hold_allies") == 1 and _count("a4_s3_hold_alone") == 0, "the third stone ends it: the scene of the held breach, the part is over")
	var flags := _flags()
	_check(flags["embankment"] == "breached_late" and flags["kosal_alive"] and flags["workers_saved"] and flags["mae_srey_alive"], "the rules: breached late, Kosal alive wounded, the workers saved, Mae Srey lives")
	_check(GameState.has_card("a4_breach_prepared"), "'The breach was prepared' is on the board after the segment")
	_check(not Carry.has("stone"), "no stone is left in his hands")
	# Alone: the pile holds one stone and the breach cannot be held.
	await _open(["wall_state = weak", "workers_trust = 0"], [1])
	_scene.runner.activate(_thing_named("Stone pile"))
	await _drive([], func() -> bool: return Carry.has("stone"), false, 120)
	_scene.runner.activate(_thing_named("The gap"))
	await _drive([], func() -> bool: return _part_done(), false, 400)
	_check(_part_done() and _count("a4_s3_hold_alone") == 1 and _count("a4_s3_hold_allies") == 0, "alone, one stone ends it: the lone scene")
	flags = _flags()
	_check(flags["embankment"] == "breached" and not flags["kosal_alive"] and not flags["workers_saved"], "the rules: breached, Kosal dead, the workers not saved")
	_check(Seg.next_part_id() == "s4_bopha", "a dead Kosal has no Thon part, no crossing, no later part: the night goes to Bopha")


func _test_lead_away() -> void:
	await _open(["wall_state = weak", "workers_trust = 0"], [2, 1])
	_check(_part_done() and _count("a4_s3_camp") == 1, "leading the workers away: the destination choice, then the part is over")
	_check(Seg.night()["choices"].get("s3_destination") == "river" and Seg.night()["choices"].get("s3_kosal") == "lead_away", "toward the river district is recorded")
	_check(_thing_named("Stone pile") == null, "no stones when he leads them away")
	var flags := _flags()
	_check(flags["embankment"] == "breached" and flags["kosal_alive"] and flags["workers_saved"], "breached, Kosal alive, the workers saved")
	await _open(["wall_state = weak"], [2, 2])
	_check(Seg.night()["choices"].get("s3_destination") == "temple", "to the temple is recorded")


func _test_feast() -> void:
	await _open(["wall_state = weak", "kosal_famous = true"])
	_check(_count("a4_s3_feast") == 1 and _count("a4_s3_feast_search") == 1 and _count("a4_s3_weak") == 0, "at the feast he arrives after the breach: the search, no choice")
	_check(_part_done(), "the part is over")
	var flags := _flags()
	_check(flags["embankment"] == "breached" and flags["kosal_alive"] and not flags["workers_saved"], "breached, Kosal lives, the workers not saved (no trust)")


# ------------------------------------------------------------------------------------- Thon, the crossing

func _test_thon_and_cross() -> void:
	await _open(["wall_state = weak", "thon_state = redeemed"], [], "s3_thon")
	_check(_count("a4_s3_thon") == 1 and _part_done(), "Thon redeemed at a weak wall: his death scene, then it is over")
	_check(_flags()["thon_alive"] == false, "the rules: Thon is dead")
	await _open(["wall_state = guarded", "thon_state = redeemed"], [], "s3_thon")
	_check(_count("a4_s3_thon") == 1, "Thon at a guarded wall: the same")
	await _open(["name_state = carried_home"], [1], "s3_cross")
	_check(_count("a4_s3_cross_rith") == 1 and _part_done(), "the crossing plays: Kosal meets Rith at the burning landing")
	_check(Seg.night()["choices"].get("s3_cross") == "with_rith", "choosing to go with Rith is recorded")
	var flags := _flags()
	_check(flags["rith_warned_family"] and flags["mae_srey_alive"], "going with Rith warns the family: Mae Srey lives")
	await _open(["wall_state = repaired", "knows_old_channels = true", "choice.s2_route = channels"], [2], "s3_cross")
	_check(Seg.night()["choices"].get("s3_cross") == "stay" and not _flags()["rith_warned_family"], "staying with the workers does not warn the family")


func _test_part_order() -> void:
	# Who is in the segment: the Thon part and the crossing only when the rules say so.
	await _open(["wall_state = guarded", "thon_state = redeemed"])
	var order: Array[String] = []
	while Seg.night()["part"] != "" and Seg.night()["part"].begins_with("s3_") and order.size() < 4:
		var id: String = Seg.night()["part"]
		order.append(id)
		Seg.night()["done"].append(id)
		Seg.settle(3)
		Seg.night()["part"] = Seg.next_part_id()
	_check(Seg.night()["done"].has("s3_kosal") and order == ["s3_thon", "s3_cross"], "after the embankment part come Thon's part and the crossing, in that order (%s)" % ", ".join(order))
	_check(GameState.get_flag("rith_at_river") == true and GameState.get_flag("thon_alive") == false, "Rith is in the river district and Thon is dead in the flags")
	await _open(["wall_state = repaired"])
	GameState.apply("choice.s2_order = refuse")
	_check(Seg.settle(3)["flags"]["rith_at_river"] == true, "Rith is at the river by default")
	Seg.night()["flags"]["rith_promoted"] = true
	Seg.night()["flags"]["rith_signed"] = true
	Seg.night()["flags"]["trust_crew"] = 0
	Seg.night()["flags"]["knows_old_channels"] = false
	_check(Seg.settle(3)["flags"]["rith_at_river"] == false and Seg.next_part_id() != "s3_cross", "a Rith locked in the gate house is not at the landing: no crossing")
