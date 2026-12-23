extends Node
## Act 4, slice 3, segment 2 "The Signal" (Rith at the water gate): the part in its three places and every way the
## gate ends up, played with real input (E for lines, number keys for choices, the use key held at the wheel):
## the complicit order (obey, refuse with and without a way out, pretend), the guarded gate, the crew, the old
## channels, the lone attempt that costs Rith his life, running to the river district, the countdown, and the
## transferred Rith. The tests read WHICH dialogues played and WHAT the rules wrote, never the words, so the
## author can rewrite the segment's dialogue files freely. Nothing is saved. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 60000 res://tests/test_act4_seg2.tscn

const Seg := preload("res://scenes/systems/segment_runner.gd")

var _failed := false
var _scene: Node3D
var _part := "s2_rith"


func _ready() -> void:
	await get_tree().process_frame
	await _test_canal_routes()
	await _test_crew()
	await _test_channels()
	await _test_complicit()
	await _test_guarded_and_far()
	await _test_timer()
	await _test_act1_untouched()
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
func _open(flags: Array, picks: Array = []) -> void:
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
	Seg.settle(1)  # the night as it stands after the dusk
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
	return Seg.settle()["flags"]


# ------------------------------------------------------------------------------------- Rith in the city

func _test_canal_routes() -> void:
	# Alone: the wheel offers "try anyway" and "leave the gate".
	await _open([])
	_check(_count("a4_s2_open") == 1 and _count("a4_s2_order") == 0, "canal: the opening plays, no order scene (Rith is not complicit)")
	_check(_thing("wheel") != null and _thing("channel") == null, "the gate wheel is there; the old channel only for a Rith who knows it")
	_check(_scene.segments.timer_left > 50.0, "the countdown of 60 seconds runs (%.1f)" % _scene.segments.timer_left)
	# Alone, try anyway: hold the wheel; releasing the key lets the bar fall back.
	_scene.runner.activate(_thing("wheel"))
	await _drive([1], func() -> bool: return _scene.wheel_progress > 0.0 or _route() != null, false, 200)
	_check(_count("a4_s2_wheel_alone") == 1 and _count("a4_s2_wheel_crew") == 0, "the wheel without a crew plays the lone choice")
	_check(Seg.night()["choices"].get("s2_pick") == "alone_try" and _route() == null, "'try anyway' records only a pick: the wheel has not turned yet")
	await _drive([], func() -> bool: return _scene.wheel_progress > 0.25, true, 400)
	var risen: float = _scene.wheel_progress
	_check(risen > 0.2 and risen < 1.0, "holding the use key fills the bar (%.2f)" % risen)
	await _drive([], func() -> bool: return false, false, 40)
	_check(_scene.wheel_progress < risen, "letting go lets it fall back (%.2f)" % _scene.wheel_progress)
	_check(_route() == null, "an unfinished turn records no route")
	await _drive([], func() -> bool: return _part_done(), true, 1500)
	_check(_part_done() and _count("a4_s2_done_alone_try") == 1, "the wheel turns, the lone ending plays and the part is over")
	var flags := _flags()
	_check(_route() == "alone_try" and flags["water_gate"] == "closed" and flags["rith_alive"] == false, "the rules: the gate closed, Rith dead")
	_check(Seg.night()["part"] == "s3_kosal", "a dead Rith has no later part, the night goes on to Kosal")
	# Alone, leave the gate.
	await _open([])
	_scene.runner.activate(_thing("wheel"))
	_check(await _drive([2], func() -> bool: return _part_done()), "choosing to leave the gate ends the part without a wheel")
	flags = _flags()
	_check(_route() == "alone_leave" and flags["water_gate"] == "open" and flags["rith_warned_family"] and flags["rith_alive"], "the gate stays open and the family is warned")


func _test_crew() -> void:
	await _open(["trust_crew = 2"])
	_scene.runner.activate(_thing("wheel"))
	await _drive([1], func() -> bool: return _scene.wheel_progress > 0.0, false, 200)
	_check(_count("a4_s2_wheel_crew") == 1 and Seg.night()["choices"].get("s2_pick") == "crew_stay", "with the crew the wheel plays the crew's choice; staying is a pick")
	await _drive([], func() -> bool: return _part_done(), true, 1500)
	var flags := _flags()
	_check(_count("a4_s2_done_crew_stay") == 1 and flags["water_gate"] == "closed" and not flags["rith_warned_family"] and flags["rith_alive"], "stay with the crew: closed, Rith alive, the family not warned")
	await _open(["trust_crew = 2"])
	_scene.runner.activate(_thing("wheel"))
	_check(await _drive([2], func() -> bool: return _part_done()), "running to the river district leaves the wheel to the crew")
	flags = _flags()
	_check(_route() == "crew_run" and flags["water_gate"] == "half" and flags["rith_warned_family"], "the family is warned, the gate only half closed")


func _test_channels() -> void:
	await _open(["knows_old_channels = true", "ta_som_bond = 2"])
	_check(_thing("channel") != null, "a Rith who knows the old channels sees the way in")
	_scene.runner.activate(_thing("channel"))
	_check(await _drive([], func() -> bool: return _part_done()), "the old channel closes the gate quietly and ends the part")
	_check(_count("a4_s2_channels_ta_som") == 1 and _count("a4_s2_channels_sambath") == 0, "Ta Som's route plays his scene")
	var flags := _flags()
	_check(_route() == "channels" and flags["water_gate"] == "closed" and flags["rith_alive"] and not flags["rith_warned_family"], "gate closed, Rith alive, no time to warn the family")
	await _open(["knows_old_channels = true", "ta_som_bond = 0", "trust_crew = 3"])
	_scene.runner.activate(_thing("channel"))
	await _drive([], func() -> bool: return _part_done())
	_check(_count("a4_s2_channels_sambath") == 1 and _count("a4_s2_channels_ta_som") == 0, "Sambath's route plays the crew's scene")
	# Both ways open: the player picks by where he goes.
	await _open(["knows_old_channels = true", "trust_crew = 3"])
	_check(_thing("channel") != null and _thing("wheel") != null, "with the crew and the channels both ways are there")


# ------------------------------------------------------------------------------------- the complicit Rith

func _test_complicit() -> void:
	var signed := ["rith_promoted = true", "rith_signed = true"]
	await _open(signed, [1])
	_check(_count("a4_s2_order") == 1 and _count("a4_s2_open") == 0, "chief engineer who signed: Heng's order scene, not the opening")
	_check(Seg.night()["choices"].get("s2_order") == "obey" and _part_done(), "obeying ends the part at once")
	var flags := _flags()
	_check(flags["water_gate"] == "open" and flags["rith_complicit"] and Seg.night()["cards"].has("order"), "gate open, Rith complicit, the card of the sealed order")
	await _open(signed, [3])
	flags = _flags()
	_check(_part_done() and flags["water_gate"] == "half" and not flags["rith_complicit"], "pretending jams the gate half open")
	await _open(signed + ["knows_old_channels = true"], [2])
	_check(not _part_done() and _count("a4_s2_refuse_escape") == 1 and _count("a4_s2_refuse_locked") == 0, "refusing with the old channels: the escape scene, the part goes on")
	_check(_thing("channel") != null, "the escaped Rith can still reach the gate")
	_scene.runner.activate(_thing("channel"))
	await _drive([], func() -> bool: return _part_done())
	flags = _flags()
	_check(flags["water_gate"] == "closed" and flags["rith_alive"] and not flags["rith_complicit"], "he closes the gate from below: not complicit")
	await _open(signed + ["trust_crew = 1"], [2])
	_check(not _part_done() and _count("a4_s2_refuse_escape") == 1, "refusing with one friend in the crew: Sambath breaks the bar")
	await _open(signed, [2])
	_check(_count("a4_s2_refuse_locked") == 1 and _part_done(), "refusing with no way out: locked in until dawn, the part is over")
	flags = _flags()
	_check(flags["water_gate"] == "open" and flags["rith_alive"] and not flags["rith_complicit"], "locked in: the gate stays open, Rith lives, not complicit")


# ------------------------------------------------------------------------------------- guarded gate, transferred Rith

func _test_guarded_and_far() -> void:
	await _open(["ledger_state = kept", "ledger_hidden_with = ta_som", "name_state = delivered", "choice.dusk_khim = true"])
	_check(_count("a4_s2_guarded") == 1 and _part_done(), "Khim's men hold the gate: the scene plays and the part is over")
	_check(_flags()["water_gate"] == "closed" and Seg.night()["cards"].has("men_at_gate"), "gate closed, the card of Virendra's men")
	await _open(["ledger_state = hidden"])
	_check(_count("a4_s2_far") == 1 and _part_done() and _count("a4_s2_open") == 0, "the transferred Rith: the run through the fields, no gate")
	_check(_flags()["water_gate"] == "open", "he is too late: the gate is open")


func _test_timer() -> void:
	await _open(["trust_crew = 2"])
	_scene.segments.timer_left = 0.2
	await _drive([], func() -> bool: return false, false, 30)
	_check(Seg.night()["choices"].get("s2_timer_ok") == false and not _part_done(), "the countdown runs out: the part goes on")
	_scene.runner.activate(_thing("wheel"))
	await _drive([1], func() -> bool: return false, false, 60)
	await _drive([], func() -> bool: return _part_done(), true, 1500)
	_check(_flags()["water_gate"] == "half", "a late closing leaves the gate half open")


func _test_act1_untouched() -> void:
	if _scene != null:
		_scene.queue_free()
		await get_tree().process_frame
	GameState.reset()
	GameState.start_act(1)
	_scene = load("res://scenes/world/canal_district.tscn").instantiate()
	add_child(_scene)
	for i in 6:
		await get_tree().process_frame
	_check(_thing("wheel") == null and _thing("channel") == null and _thing("water_log") != null, "Act 1's canal district has none of the night's objects and keeps its own")
