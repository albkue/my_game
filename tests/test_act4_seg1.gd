extends Node
## Act 4, slice 3, segment 1 "Dusk, The Quiet": the four dusk parts (Rith, Khim's gate, Bopha, Kosal) in their
## twelve places, played with real input (E for lines, the number keys for choices): what each position says,
## the moat lines, the two choices of the dusk (take the ledger to Khim, pass a kept name to an ally) and what
## the rules make of them. Nothing is saved. Run as a scene:
##   Godot_console.exe --headless --path . --quit-after 40000 res://tests/test_act4_seg1.tscn

const Rules := preload("res://scenes/systems/act4_rules.gd")
const Seg := preload("res://scenes/systems/segment_runner.gd")

var _failed := false
var _scene: Node3D
var _seen := ""  # every line the last part showed
var _choices_seen: Array[String] = []  # the choice texts of the last part


func _ready() -> void:
	await get_tree().process_frame
	await _test_rith()
	await _test_khim()
	await _test_bopha()
	await _test_kosal()
	await _test_segment_walk()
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


## A fresh night with these flags, the current part set to `part_id` (the parts before it done), its scene built.
func _open(flags: Array, part_id: String) -> void:
	if _scene != null:
		_scene.queue_free()
		await get_tree().process_frame
	GameState.reset()
	GameState.start_act(4)
	for flag: String in flags:
		GameState.apply(flag)
	Seg.begin_night()
	var done := []
	for part: Dictionary in Seg.parts():
		if part["id"] == part_id:
			break
		done.append(part["id"])
	Seg.night()["done"] = done
	Seg.night()["part"] = part_id
	_scene = load(Seg.current_scene()).instantiate()
	add_child(_scene)
	_seen = ""
	_choices_seen.clear()


## Presses through the part's talk (the picks are choice numbers in order, 1 after) until the player is free,
## recording what was shown. Returns true if the player came free.
func _talk(picks: Array = []) -> bool:
	var left := picks.duplicate()
	var box: CanvasLayer = _scene.dialogue_box
	var idle := 0
	for i in 3000:
		if box.active:
			idle = 0
			if _seen.find(box._runner.text) < 0:
				_seen += box._runner.text + "\n"
			if box._runner.choices.is_empty():
				_press_action("interact")
			else:
				for choice: Variant in box._runner.choices:
					var shown := String(choice["text"]) if choice is Dictionary else str(choice)
					if not _choices_seen.has(shown):
						_choices_seen.append(shown)
				_press_key(KEY_1 + int(left.pop_front() if not left.is_empty() else 1) - 1)
		elif i > 20 and (not _scene.player.frozen or Seg.night()["done"].has(_scene.segments.part_id)):
			idle += 1
			if idle >= 6:
				return true
		await get_tree().physics_frame
	return false


func _saw(text: String) -> bool:
	return _seen.find(text) >= 0


## The part's goal reached: the part is done. Returns the next part's id.
func _finish() -> String:
	var id: String = _scene.segments.part_id  # the part this scene plays (it may be over already: a part without a goal)
	var spec: Dictionary = Seg.spec_of(Seg.part_by_id(id))
	if not Seg.night()["done"].has(id):
		_scene.player.position = _scene.zone_of(spec["goal"]["reach"]) if spec["goal"].has("reach") else _scene.player.position
	for i in 90:
		if Seg.night()["done"].has(id):
			break
		await get_tree().process_frame
	return Seg.night()["part"]


# ------------------------------------------------------------------------------------- Rith

func _test_rith() -> void:
	await _open([], "s1_rith")
	_check(await _talk(), "Rith in the canal district: the dusk scene plays and he is free")
	_check(_saw("Mekong") and _saw("Chenda laughing") and not _saw("release of water"), "canal: the lamps, Chenda's laugh and the boatman (no Heng)")
	_check(not Seg.night()["choices"].has("dusk_khim"), "canal without a kept ledger: no choice about Khim")
	for row in [["low", "children walk across the cracked bed"], ["normal", "low, but it holds"], ["high", "full moat"]]:
		await _open(["moat_state = " + row[0]], "s1_rith")
		await _talk()
		_check(_saw(row[1]), "the moat line at dusk is the Act 1 moat: %s" % row[0])
		_check(_saw("could swim") == (row[0] == "high"), "moat %s: the guard's joke only at a full moat" % row[0])
		var shown := 0
		for m in ["children walk", "low, but it holds", "full moat"]:
			shown += 1 if _saw(m) else 0
		_check(shown == 1, "moat %s: exactly one of the three moat lines" % row[0])
	await _open(["rith_promoted = true", "rith_signed = true"], "s1_rith")
	await _talk()
	_check(_saw("release of water") and _saw("Be careful tonight") and not _saw("Mekong"), "gate house (chief engineer): Steward Heng announces the release of water")
	await _open(["ledger_state = hidden"], "s1_rith")
	await _talk()
	_check(_saw("glow on the horizon") and _saw("Two days' walk") and not _saw("Mekong"), "far reservoir: the hill above the empty reservoir")
	var next := await _finish()
	_check(next == "s1_bopha", "the far Rith's dusk ends at the next part")


func _test_khim() -> void:
	var kept := ["ledger_state = kept", "ledger_hidden_with = ta_som"]
	await _open(kept, "s1_rith")
	await _talk([1])
	_check(_choices_seen.size() == 2 and _choices_seen[0].begins_with("Take the ledger"), "a kept ledger with Ta Som: the choice to take it to Captain Khim")
	_check(Seg.night()["choices"].get("dusk_khim") == true, "choosing 1 sets choice.dusk_khim = true")
	var next := await _finish()
	_check(next == "s1_rith_khim", "taking it to Khim adds Khim's part next")
	_check(GameState.get_flag("ledger_hidden_with") == "khim", "the rules give the ledger to Khim after the part")
	await _open(kept, "s1_rith")
	await _talk([2])
	_check(_saw("I'll know who to trust") and Seg.night()["choices"].get("dusk_khim") == false, "choosing 2 keeps it: the inner line, dusk_khim false")
	next = await _finish()
	_check(next == "s1_bopha" and GameState.get_flag("ledger_hidden_with") == "ta_som", "keeping it skips Khim's part and the ledger stays with Ta Som")
	await _open(["ledger_state = kept", "ledger_hidden_with = mae_srey"], "s1_rith")
	await _talk([1])
	_check(Seg.night()["choices"].get("dusk_khim") == true, "a kept ledger with Mae Srey also offers Khim")
	await _open(["ledger_state = kept", "ledger_hidden_with = room"], "s1_rith")
	await _talk([1])
	_check(not Seg.night()["choices"].has("dusk_khim"), "a ledger under the floor board is not offered to Khim")
	await _open(["ledger_state = kept", "ledger_hidden_with = ta_som", "virendra_suspicion = 5"], "s1_rith")
	await _talk([1])
	_check(not Seg.night()["choices"].has("dusk_khim") and _saw("glow on the horizon"), "a transferred Rith is far away and cannot go to Khim")
	# Khim's part: with orders he sends men to the gates; without he reads it in the morning.
	await _open(kept + ["name_state = delivered", "choice.dusk_khim = true"], "s1_rith_khim")
	await _talk()
	_check(_saw("Four men to the reservoir gates") and not _saw("in the morning"), "Khim with orders from Sankara: four men to the reservoir gates")
	await _open(kept + ["wall_state = guarded", "choice.dusk_khim = true"], "s1_rith_khim")
	await _talk()
	_check(_saw("Four men to the reservoir gates"), "Khim with Kosal's report (guarded wall): the same")
	await _open(kept + ["choice.dusk_khim = true"], "s1_rith_khim")
	await _talk()
	_check(_saw("I'll read it in the morning") and not _saw("Four men"), "Khim without orders: he will read it in the morning")
	next = await _finish()
	_check(next == "s1_bopha", "Khim's part ends at a goal (steps only) and the dusk goes on to Bopha")


# ------------------------------------------------------------------------------------- Bopha

func _test_bopha() -> void:
	await _open(["name_state = carried_home"], "s1_bopha")
	await _talk()
	_check(_saw("braids Bopha's hair") and _saw("temple sandals") and not _saw("A boy gave me this"), "home: Mae Srey braids Bopha's hair (no token without chenda_has_token)")
	await _open(["name_state = carried_home", "chenda_has_token = true"], "s1_bopha")
	await _talk()
	_check(_saw("A boy gave me this") and not _saw("Lots of people carve birds"), "home with the bird token: Chenda shows it")
	GameState.add_card("b5_bird_token")
	await _open(["name_state = carried_home", "chenda_has_token = true"], "s1_bopha")
	GameState.add_card("b5_bird_token")
	await _talk()
	_check(_saw("Lots of people carve birds"), "home with the token and B5 found in Act 2: Bopha thinks of the guard's belt")
	await _open(["name_state = delivered"], "s1_bopha")
	await _talk()
	_check(_saw("under Minister Sankara's guard") and not _saw("Tell Lady Kanha"), "palace with Sankara (draft): calm, lamps, no warning choice")
	await _open(["bopha_informant = true"], "s1_bopha")
	await _talk()
	_check(_saw("in Lord Virendra's colours"), "palace, summoned by Virendra (draft)")
	await _open(["watched = 3"], "s1_bopha")
	await _talk()
	_check(_saw("Whoever you are, I can hear you breathing"), "far shrine at watched 3: the footsteps on gravel")
	await _open([], "s1_bopha")
	await _talk()
	_check(_saw("The dancers' quarters") and not _saw("Tonight. It's tonight"), "dancers' quarters (draft); a name not kept: no warning scene")
	# The warning: only a kept name can be passed on, only to an ally.
	await _open(["name_state = kept", "kanha_ally = true", "neary_ally = true"], "s1_bopha")
	await _talk([1])
	_check(_choices_seen.size() == 3 and _saw("Kitchens hear everything first"), "a kept name with two allies: three ways to tell, Kanha first")
	_check(Seg.night()["choices"].get("dusk_warn") == "kanha", "telling Kanha sets choice.dusk_warn = kanha")
	await _finish()
	_check(GameState.get_flag("palace_warned") == true, "the rules turn it into palace_warned")
	await _open(["name_state = kept", "kanha_ally = true", "neary_ally = true"], "s1_bopha")
	await _talk([2])
	_check(_saw("guards eat in my kitchen") and Seg.night()["choices"].get("dusk_warn") == "neary", "telling Neary: the guards hear it with their rice")
	await _open(["name_state = kept", "neary_ally = true"], "s1_bopha")
	await _talk([1])
	_check(_choices_seen.size() == 2 and Seg.night()["choices"].get("dusk_warn") == "neary", "with only Neary the first choice is Neary")
	await _open(["name_state = kept"], "s1_bopha")
	await _talk([1])
	_check(_choices_seen.size() == 1 and Seg.night()["choices"].get("dusk_warn") == "none" and _saw("Not yet"), "a kept name with no ally: only 'Tell no one'")
	await _finish()
	_check(GameState.get_flag("palace_warned") == false, "no ally, no warning")
	await _open(["name_state = kept", "kanha_ally = true"], "s1_bopha")
	await _talk([2])
	_check(Seg.night()["choices"].get("dusk_warn") == "none", "choosing 'Tell no one' with an ally keeps the name to herself")
	await _finish()
	_check(GameState.get_flag("palace_warned") == false, "not told: palace_warned stays false")


# ------------------------------------------------------------------------------------- Kosal

func _test_kosal() -> void:
	for wall in ["repaired", "guarded", "guarded_repaired"]:
		await _open(["wall_state = " + wall], "s1_kosal")
		await _talk()
		_check(_saw("sharing rice") and _saw("Warning against what?") and _saw("Eating."), "embankment (%s): the workers share rice, Mok jokes" % wall)
	await _open(["wall_state = weak", "kosal_famous = true"], "s1_kosal")
	await _talk()
	_check(_saw("whose army made the king smile") and _saw("Over a hollow wall"), "the feast: the praise and the hollow wall")
	await _open(["wall_state = weak"], "s1_kosal")
	await _talk()
	_check(_saw("hear stone breaking") and not _saw("army made the king smile"), "the workers' camp: he cannot sleep")
	var next := await _finish()
	_check(next == "s2_rith", "the camp's part ends at the fire and segment 1 hands over to segment 2")


# ------------------------------------------------------------------------------------- the whole segment

func _test_segment_walk() -> void:
	# The kept-ledger night: Rith to Khim, Bopha tells Kanha, Kosal at the embankment: four parts of segment 1.
	var flags := ["ledger_state = kept", "ledger_hidden_with = ta_som", "name_state = kept", "kanha_ally = true", "wall_state = guarded"]
	await _open(flags, "s1_rith")
	var played: Array[String] = []
	var guard := 0
	while String(Seg.night()["part"]).begins_with("s1_") and guard < 8:
		guard += 1
		var id: String = Seg.night()["part"]
		if guard > 1:
			await _open_current()
		_check(await _talk([1]), "segment 1, %s: the talk ends and the player is free" % id)
		played.append(id)
		await _finish()
	_check(played == ["s1_rith", "s1_rith_khim", "s1_bopha", "s1_kosal"], "segment 1 plays four parts in order (%s)" % ", ".join(played))
	_check(Seg.night()["part"] == "s2_rith", "and hands over to segment 2, Rith at the gate")
	_check(GameState.get_flag("ledger_hidden_with") == "khim" and GameState.get_flag("palace_warned") == true and GameState.get_flag("water_gate") == "open",
		"after the dusk the ledger is with Khim and the palace is warned; the gate flag is not settled before segment 2")
	_check(Seg.settle(2)["flags"]["water_gate"] == "closed", "and the rules close the gate in segment 2 (Khim's guard)")


func _open_current() -> void:
	if _scene != null:
		_scene.queue_free()
		await get_tree().process_frame
	_scene = load(Seg.current_scene()).instantiate()
	add_child(_scene)
	_seen = ""
	_choices_seen.clear()
