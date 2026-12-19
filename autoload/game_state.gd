extends Node
## Single source of truth for the story. Every flag must be declared in data/flags.json.

signal flag_changed(flag_name: String, value: Variant)
signal time_changed(day: int, phase: int)
signal act_ended(act: int)
signal card_added(card_id: String)

const REGISTRY_PATH := "res://data/flags.json"
const ACTS_PATH := "res://data/acts.json"
const PHASE_NAMES: Array[String] = ["Morning", "Midday", "Afternoon", "Evening", "Night"]

var act := 0  # 0 = prologue
var day := 1
var phase := 0  # 0 morning, 1 midday, 2 afternoon, 3 evening, 4 night

## State of systems such as the water puzzle (GameState.systems["water"]); saved with the game.
var systems: Dictionary = {}

var _registry: Dictionary = {}
var _flags: Dictionary = {}
var _acts: Dictionary = {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGISTRY_PATH))
	assert(parsed is Dictionary and parsed.has("flags"), "Cannot read %s" % REGISTRY_PATH)
	_registry = parsed["flags"]
	_acts = JSON.parse_string(FileAccess.get_file_as_string(ACTS_PATH))["acts"]
	reset()


func reset() -> void:
	act = 0
	day = 1
	phase = 0
	_flags.clear()
	systems = {}
	for flag_name in _registry:
		var initial: Variant = _registry[flag_name]["default"]
		# JSON numbers load as floats; keep int flags as ints so comparisons and saves stay exact.
		_flags[flag_name] = int(initial) if _registry[flag_name]["type"] == "int" else initial


func get_flag(flag_name: String) -> Variant:
	assert(_registry.has(flag_name), "Unknown flag: %s" % flag_name)
	return _flags[flag_name]


func set_flag(flag_name: String, value: Variant) -> void:
	assert(_registry.has(flag_name), "Unknown flag: %s" % flag_name)
	var spec: Dictionary = _registry[flag_name]
	if spec.has("values"):
		assert(value in spec["values"], "Value %s not allowed for %s" % [value, flag_name])
	if spec.has("min"):
		value = clampi(int(value), int(spec["min"]), int(spec["max"]))
	if _flags[flag_name] == value:
		return
	_flags[flag_name] = value
	flag_changed.emit(flag_name, value)


## For counters such as watched or trust_crew; clamps to the registry range.
func flag_max(flag_name: String) -> int:
	return int(_registry[flag_name]["max"])


func add_to(flag_name: String, amount: int) -> void:
	set_flag(flag_name, int(get_flag(flag_name)) + amount)


func start_act(number: int) -> void:
	act = number
	day = 1
	phase = 0
	time_changed.emit(day, phase)


func act_name() -> String:
	return _acts[str(act)]["name"]


func days_in_act() -> int:
	return int(_acts[str(act)]["days"])


func phase_name() -> String:
	return PHASE_NAMES[phase]


func is_act_over() -> bool:
	return day > days_in_act()


## Use up phases: a conversation that matters, a puzzle, sneaking. Walking is free.
func spend_phases(count: int) -> void:
	if count <= 0 or is_act_over():
		return
	var total := phase + count
	@warning_ignore("integer_division")
	day += total / PHASE_NAMES.size()
	phase = total % PHASE_NAMES.size()
	_time_moved()


## End the act now, e.g. when Rith is transferred away from the city.
func end_act_now() -> void:
	if is_act_over():
		return
	day = days_in_act() + 1
	phase = 0
	_time_moved()


## Sleep until the next morning.
func sleep() -> void:
	if is_act_over():
		return
	day += 1
	phase = 0
	_time_moved()


func _time_moved() -> void:
	time_changed.emit(day, phase)
	if is_act_over():
		act_ended.emit(act)


## Condition such as "watched >= 3", "ledger_state == kept" or "bopha_said_no == true". Several can be
## joined with " and " (all must hold) or " or " (one is enough; "or" binds weaker than "and"):
## "knows_old_channels == false and trust_crew >= 3", "trust_crew >= 2 or ta_som_bond >= 2".
## Besides flags it can read "day" (a number), "phase" (Morning ... Night), "card.<id>" (true/false)
## "water.<point>" (the water level at town, field or moat) and "water.gap_days" (days Rith measured less
## water than the record says).
func check(condition: String) -> bool:
	if " or " in condition:
		for part in condition.split(" or "):
			if check(part):
				return true
		return false
	if " and " in condition:
		for part in condition.split(" and "):
			if not check(part):
				return false
		return true
	var parts := condition.split(" ", false)
	assert(parts.size() == 3, "Bad condition: %s" % condition)
	var have: Variant
	if parts[0] == "day":
		have = day
	elif parts[0] == "phase":
		have = phase_name()
	elif parts[0].begins_with("card."):
		have = has_card(parts[0].substr(5))
	elif parts[0] == "water.gap_days":
		have = Water.gap_days()
	elif parts[0].begins_with("water."):
		have = Water.level(parts[0].substr(6))
	else:
		have = get_flag(parts[0])
	var want: Variant = _parse_value(parts[2])
	match parts[1]:
		"==": return have == want
		"!=": return have != want
		">=": return have >= want
		"<=": return have <= want
		">": return have > want
		"<": return have < want
	assert(false, "Bad operator in condition: %s" % condition)
	return false


## Action such as "trust_farmers += 1", "watched -= 1" or "chenda_has_token = true".
func apply(action: String) -> void:
	var parts := action.split(" ", false)
	assert(parts.size() == 3, "Bad action: %s" % action)
	var value: Variant = _parse_value(parts[2])
	match parts[1]:
		"=": set_flag(parts[0], value)
		"+=": add_to(parts[0], value)
		"-=": add_to(parts[0], -value)
		_: assert(false, "Bad operator in action: %s" % action)


func _parse_value(raw: String) -> Variant:
	if raw == "true" or raw == "false":
		return raw == "true"
	if raw.is_valid_int():
		return raw.to_int()
	return raw


## Clue cards on the investigation board (found clues, insights, truth pieces). Saved with the game.
func cards() -> Array:
	return systems.get_or_add("board", {"cards": []})["cards"]


func has_card(card_id: String) -> bool:
	return cards().has(card_id)


func add_card(card_id: String) -> void:
	if has_card(card_id):
		return
	cards().append(card_id)
	card_added.emit(card_id)


func to_dict() -> Dictionary:
	return {"act": act, "day": day, "phase": phase, "flags": _flags.duplicate(), "systems": systems.duplicate(true)}


## Unknown flags from old saves are ignored; flags missing from old saves keep their defaults.
func from_dict(data: Dictionary) -> void:
	reset()
	act = int(data.get("act", 0))
	day = int(data.get("day", 1))
	phase = int(data.get("phase", 0))
	systems = data.get("systems", {}).duplicate(true)
	var saved: Dictionary = data.get("flags", {})
	for flag_name in saved:
		if _registry.has(flag_name):
			var value: Variant = saved[flag_name]
			# JSON turns ints into floats; put int flags back to ints.
			_flags[flag_name] = int(value) if _registry[flag_name]["type"] == "int" else value
