extends Node
## Bot play-through of Act 4, the night. NOT a play-tester: it cannot say whether the night is good. It plays every part
## of the night through the real district scenes with seeded random choices, using the real objects (the wheel, the old
## channel, the stones) and pressing through every dialogue, starting from different things Acts 1 to 3 can leave
## behind, to find soft-locks and to check that the flags the scenes wrote equal the rules' answer for the choices made.
## Headless:  Godot_console.exe --headless --path . res://tools/bot_act4.tscn -- [runs]
## Prints one "BOT4 {json}" line per run. Does not save.

const Rules := preload("res://scenes/systems/act4_rules.gd")
const Seg := preload("res://scenes/systems/segment_runner.gd")
const MAX_FRAMES := 6000  # per part
## What Acts 1 to 3 can leave: flags set before the night begins.
const CARRY := [
	["ledger_state = passed", "name_state = delivered", "wall_state = guarded_repaired", "knows_old_channels = true", "trust_crew = 3", "bopha_voice = 3", "neary_ally = true",
		"kanha_ally = true", "workers_trust = 4", "thon_state = redeemed", "moat_state = high", "vichet_safe = true", "told_indra_gate = none"],
	["ledger_state = hidden", "name_state = missed", "wall_state = weak", "dara_state = missing", "moat_state = low", "rith_promoted = true", "rith_signed = true",
		"told_indra_gate = full", "kosal_famous = true"],
	["rith_promoted = true", "rith_signed = true", "name_state = carried_home", "wall_state = repaired", "trust_crew = 1"],
	["bopha_informant = true", "wall_state = weak", "workers_trust = 0", "ledger_state = kept", "ledger_hidden_with = ta_som", "name_state = kept"],
	["watched = 5", "name_state = wasted", "wall_state = guarded", "trust_crew = 2", "knows_old_channels = true", "ta_som_bond = 2"],
	["virendra_suspicion = 5", "name_state = kept", "kanha_ally = true", "wall_state = weak", "workers_trust = 2", "chenda_has_token = true", "told_indra_gate = vague"],
	["ledger_state = passed", "name_state = delivered", "bopha_voice = 2", "wall_state = repaired", "thon_state = redeemed"],
	["name_state = wasted", "wall_state = weak", "workers_trust = 3", "ledger_state = missed"],
]

var _rng := RandomNumberGenerator.new()
var _scene: Node3D
var _stuck := ""


func _ready() -> void:
	await get_tree().process_frame
	var runs := 8
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			runs = int(arg)
	for i in runs:
		await _run(i + 1, CARRY[i % CARRY.size()])
	get_tree().quit(0)


func _run(seed_no: int, carry: Array) -> void:
	_rng.seed = seed_no
	_stuck = ""
	GameState.reset()
	GameState.start_act(4)
	for flag: String in carry:
		GameState.apply(flag)
	Seg.begin_night()
	var played: Array[String] = []
	var guard := 0
	while Seg.night()["part"] != "" and guard < 30 and _stuck == "":
		guard += 1
		var id: String = Seg.night()["part"]
		played.append(id)
		await _play_part(id)
	await _frames(20)
	var answer: Dictionary = Rules.resolve(Seg.night()["flags"], Seg.night()["choices"])["flags"]
	var match_rules := true
	for key: String in answer:
		match_rules = match_rules and GameState.get_flag(key) == answer[key]
	var result := {"seed": seed_no, "carry": carry, "parts": played, "finished_act": GameState.is_act_over(), "stuck": _stuck, "rules_match": match_rules,
		"choices": Seg.night()["choices"], "cards": GameState.cards().filter(func(c: String) -> bool: return c.begins_with("a4_"))}
	for key in ["truth_count", "water_gate", "embankment", "rith_alive", "bopha_alive", "kosal_alive", "mae_srey_alive", "thon_alive", "ta_som_alive", "sankara_alive",
			"refugees", "moat_night", "virendra_exposed", "ledger_hidden_with"]:
		result[key] = GameState.get_flag(key)
	print("BOT4 " + JSON.stringify(result))
	if _scene != null:
		_scene.queue_free()
		_scene = null
	await _frames(2)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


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


func _thing(action_name: String) -> Node3D:
	for child in _scene.get_children():
		if child.get("action") == action_name and child.visible:
			return child
	return null


## One part, played the way a player would: talk, then do what the goal asks with the objects of the place.
func _play_part(id: String) -> void:
	if _scene != null:
		_scene.queue_free()
		await _frames(2)
	_scene = load(Seg.current_scene()).instantiate()
	get_tree().root.add_child(_scene)
	await _frames(3)
	var spec: Dictionary = Seg.spec_of(Seg.part_by_id(id))
	var goal: Dictionary = spec.get("goal", {})
	var box: CanvasLayer = _scene.dialogue_box
	var acted := 0
	var seen_at_shrine := false
	for frame in MAX_FRAMES:
		if Seg.night()["done"].has(id):
			Input.action_release("interact")
			return
		if box.active:
			Input.action_release("interact")
			if box._runner.choices.is_empty():
				_press_action("interact")
			else:
				_press_key(KEY_1 + _rng.randi_range(0, mini(box._runner.choices.size(), 3) - 1))
		elif not _scene.player.frozen and frame > 30:
			if _holding():
				Input.action_press("interact")
			elif frame % 20 == 0:
				if goal.has("reach"):
					_scene.player.position = _scene.zone_of(goal["reach"])
				elif goal.has("wait"):
					_scene.segments.wait_left = 0.3
				elif goal.has("when"):
					if id == "s4_bopha" and not seen_at_shrine and _rng.randf() < 0.4 and _scene.has_method("_on_shrine_seen"):
						seen_at_shrine = true  # the men see her once, sooner or later
						_scene._on_shrine_seen()
					elif id == "s4_bopha" and _scene.zones.has("shrine_exit"):
						_scene.player.position = _scene.zone_of("shrine_exit")
					else:
						await _gate_or_stones()
						acted += 1
		await get_tree().physics_frame
	_stuck = id
	Input.action_release("interact")


## The wheel is being turned: the use key must be held.
func _holding() -> bool:
	return _scene.get("wheel_progress") != null and Seg.night()["choices"].has("s2_pick") and not Seg.night()["choices"].has("s2_route")


## The gate puzzle and the stones: use whatever the place offers, at random.
func _gate_or_stones() -> void:
	if Carry.has("stone") and _thing("stone_place") != null:
		_scene.runner.activate(_thing("stone_place"))
		return
	var options: Array[Node3D] = []
	for action_name in ["wheel", "channel", "stone_take"]:
		if _thing(action_name) != null:
			options.append(_thing(action_name))
	if options.is_empty():
		return
	_scene.runner.activate(options[_rng.randi_range(0, options.size() - 1)])
