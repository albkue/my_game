extends Node
## Act 4, slice 3, segment 5 "Dawn": Rith (the old channel and Ta Som, the reservoir road, the plain canal bank, the
## guilt of the complicit), Bopha on the temple steps, Kosal (Mok, Vichet, Khim's helmet), Virendra seen by whoever
## lives, Chenda's minute and the end of the night with its ending image, played with real input. The tests read
## WHICH dialogues played and WHAT the rules wrote, never the words. Nothing is saved. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 80000 res://tests/test_act4_seg5.tscn

const Seg := preload("res://scenes/systems/segment_runner.gd")

var _failed := false
var _scene: Node3D
var _part := "s5_rith"


func _ready() -> void:
	await get_tree().process_frame
	await _test_rith()
	await _test_bopha_and_kosal()
	await _test_virendra()
	await _test_chenda_and_end()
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
func _open(flags: Array, picks: Array = [], part_id := "s5_rith") -> void:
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
	return Seg.settle(5)["flags"]


func _thing_named(thing_name: String) -> Node3D:
	for child in _scene.get_children():
		if child.get("display_name") == thing_name and child.visible:
			return child
	return null


# ------------------------------------------------------------------------------------- Rith

func _test_rith() -> void:
	await _open(["knows_old_channels = true", "choice.s2_route = channels"])
	_check(_count("a4_s5_rith_channels") == 1 and _count("a4_s5_rith_plain") == 0 and _part_done(), "the old channels known: the crowd at the channel mouth and Ta Som")
	_check(_flags()["ta_som_alive"] == false, "the rules: Ta Som stays behind and dies")
	await _open(["knows_old_channels = true", "trust_crew = 3", "ta_som_bond = 0", "choice.s2_route = channels"])
	_check(_count("a4_s5_rith_channels") == 1 and _flags()["ta_som_alive"] == false, "the Sambath route also costs Ta Som (decision 4)")
	await _open([])
	_check(_count("a4_s5_rith_plain") == 1 and _count("a4_s5_rith_channels") == 0, "no channels: Rith leads people along the canals (draft scene)")
	_check(_flags()["ta_som_alive"] == true, "Ta Som lives")
	await _open(["ledger_state = hidden", "knows_old_channels = true"])
	_check(_count("a4_s5_rith_reservoir") == 1 and _count("a4_s5_rith_channels") == 0 and _count("a4_s5_rith_plain") == 0, "the transferred Rith is on the reservoir road, not at the channels")
	_check(_flags()["ta_som_alive"] == true, "so Ta Som lives (decision D2)")
	await _open(["rith_promoted = true", "rith_signed = true", "choice.s2_order = obey"])
	_check(_count("a4_s5_rith_complicit") == 1 and _count("a4_s5_rith_plain") == 1, "the complicit Rith sees the boats from the road after his own scene")
	await _open(["rith_promoted = true", "rith_signed = true", "choice.s2_order = pretend"])
	_check(_count("a4_s5_rith_complicit") == 0, "pretending leaves him without that guilt")


# ------------------------------------------------------------------------------------- Bopha, Kosal

func _test_bopha_and_kosal() -> void:
	await _open([], [], "s5_bopha")
	_check(_count("a4_s5_bopha") == 1 and _part_done(), "the temple steps: the soldier and the news of the king")
	await _open(["wall_state = guarded", "thon_state = redeemed", "vichet_safe = true"], [], "s5_kosal")
	_check(_count("a4_s5_kosal") == 1 and _count("a4_s5_kosal_vichet") == 1 and _count("a4_s5_khim_gate") == 0, "Thon dead at a guarded wall, Vichet safe: the boy in the crowd; Khim lives, no helmet")
	await _open(["wall_state = repaired", "thon_state = redeemed", "vichet_safe = true"], [], "s5_kosal")
	_check(_count("a4_s5_kosal_vichet") == 0 and _count("a4_s5_khim_gate") == 1, "Thon lives behind a repaired wall: no Vichet scene; Khim dies at the river gate (draft scene)")
	await _open(["wall_state = guarded", "thon_state = redeemed"], [], "s5_kosal")
	_check(_count("a4_s5_kosal_vichet") == 0, "Vichet is not safe: no boy in the crowd")


# ------------------------------------------------------------------------------------- Virendra

func _after_dawn_next(flags: Array, extra: Array) -> String:
	await _open(flags, [], "s5_kosal")
	for action: String in extra:
		GameState.apply(action)
	Seg.settle(5)
	return Seg.next_part_id()


func _test_virendra() -> void:
	_check(await _after_dawn_next([], []) == "s5_virendra", "Bopha lives: she sees Virendra at the gate of his compound")
	await _open([], [], "s5_virendra")
	_check(_count("a4_s5_virendra") == 1 and _part_done(), "the sight: stage directions only, once")
	_check(await _after_dawn_next(["bopha_informant = true"], []) == "s5_virendra_kosal", "Bopha is dead: Kosal is the closest")
	await _open(["bopha_informant = true", "wall_state = weak", "workers_trust = 0"], [], "s5_virendra_kosal")
	_check(_count("a4_s5_virendra") == 1, "Kosal sees him")
	var alone := await _after_dawn_next(["bopha_informant = true", "wall_state = weak", "workers_trust = 0"], ["choice.s3_kosal = hold", "choice.s3_hold = done", "choice.s2_route = alone_leave"])
	_check(alone == "s5_virendra_rith" or alone == "s5_chenda", "Bopha and Kosal dead: Rith is the one left (%s)" % alone)
	var none := await _after_dawn_next(["bopha_informant = true", "wall_state = weak", "workers_trust = 0"], ["choice.s3_kosal = hold", "choice.s2_route = alone_try"])
	_check(none == "s5_chenda", "all three dead: nobody sees him, the night goes on to Chenda (%s)" % none)


# ------------------------------------------------------------------------------------- Chenda, the end

func _test_chenda_and_end() -> void:
	await _open(["chenda_has_token = true", "moat_state = low"], [], "s5_chenda")
	_check(_count("a4_s5_chenda_open") == 1 and _count("a4_s5_chenda") == 0 and not _part_done(), "Chenda's minute begins: the river bank, the reeds, the boats; she is free")
	_check(_scene.segments.wait_left > 50.0 and _scene.segments.wait_left <= 60.0, "one minute of free control (%.1f s left)" % _scene.segments.wait_left)
	_scene.player.position += Vector3(2, 0, 0)
	await _drive([], func() -> bool: return false, false, 30)
	_check(_scene.segments.wait_left < 60.0, "the minute runs while she walks")
	_scene.segments.wait_left = 0.2
	await _drive([], func() -> bool: return _part_done() and _count("a4_s5_chenda") == 1 and _count("a4_act_end") == 1, false, 600)
	_check(_count("a4_s5_chenda") == 1 and _part_done(), "the minute ends by itself and her last scene plays")
	_check(Seg.night()["part"] == "" and GameState.is_act_over(), "the night is over: no part is left and the act has ended")
	_check(_count("a4_act_end") == 1, "the end of the act plays: the fire in the moat, then Act 5's caption")
	var flags := _flags()
	_check(flags["virendra_exposed"] in ["none", "suspected", "accused"] and flags["moat_night"] == "low", "the flags are final now")
