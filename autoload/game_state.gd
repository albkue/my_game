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
	if not (parsed is Dictionary and parsed.has("flags")):  # not assert(): release builds strip it
		push_error("Cannot read %s" % REGISTRY_PATH)
		parsed = {"flags": {}}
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
	if not _registry.has(flag_name):
		push_error("Unknown flag: %s" % flag_name)
		return null
	return _flags[flag_name]


func set_flag(flag_name: String, value: Variant) -> void:
	if not _registry.has(flag_name):
		push_error("Unknown flag: %s" % flag_name)
		return
	var spec: Dictionary = _registry[flag_name]
	if spec.has("values"):
		if not value in spec["values"]:
			push_error("Value %s not allowed for %s" % [value, flag_name])
			return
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


## Begins an act at day 1, morning, then applies its carry-over rules (data/acts.json "on_start": what the
## earlier acts left behind, e.g. Bopha starts with watched = 1 when Rith's ledger went to Virendra).
func start_act(number: int) -> void:
	act = number
	day = 1
	phase = 0
	for rule: Dictionary in act_info(number).get("on_start", []):
		if not rule.has("if") or check(rule["if"]):
			for action: String in rule.get("set", []):
				apply(action)
	time_changed.emit(day, phase)


## Moves the clock to a phase of the same day without using up time (Act 0 sets the light by beat).
func set_phase(new_phase: int) -> void:
	phase = clampi(new_phase, 0, PHASE_NAMES.size() - 1)
	time_changed.emit(day, phase)


func act_name() -> String:
	return _acts[str(act)]["name"]


func days_in_act() -> int:
	return int(_acts[str(act)]["days"])


## Who the player is in this act (data/acts.json "hero").
func hero_name() -> String:
	var night_hero: String = systems.get("act4", {}).get("hero", "")  # the night changes hands between parts
	if act == 4 and night_hero != "":
		return night_hero
	return _acts[str(act)].get("hero", "")


## Does this act run the system (data/acts.json "systems"), e.g. "water" in Act 1 only?
func act_has_system(system: String) -> bool:
	return _acts[str(act)].get("systems", []).has(system)


## The act's own settings from data/acts.json ("risk_meter", "summary", "scene" ...).
func act_info(number := -1) -> Dictionary:
	return _acts[str(act if number < 0 else number)]


## The data file of an act for a kind of data: "events", "clues" or "journal" -> res://data/<kind>/act<N>.json.
func act_data_path(kind: String, number: int) -> String:
	return "res://data/%s/act%d.json" % [kind, number]


## Every act that has a file of that kind (act number -> path), so the systems can load them all.
func act_data_files(kind: String) -> Dictionary:
	var files := {}
	for number in _acts:
		var path := act_data_path(kind, int(number))
		if FileAccess.file_exists(path):
			files[int(number)] = path
	return files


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
## "clues" (the clue cards held in this act), "water.<point>" (the water level at town, field or moat) and "water.gap_days" (days Rith measured less
## water than the record says), "has.<item>" (carried: true/false) and "beat" (Act 0: "beat == b3a_basket",
## "beat >= b5a_yay_mom").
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
	if parts.size() != 3:
		push_error("Bad condition: %s" % condition)
		return false
	var have: Variant
	if parts[0] == "day":
		have = day
	elif parts[0] == "act":
		have = act
	elif parts[0] == "phase":
		have = phase_name()
	elif parts[0].begins_with("card."):
		have = has_card(parts[0].substr(5))
	elif parts[0].begins_with("has."):
		have = Carry.has(parts[0].substr(4))
	elif parts[0] == "beat":  # Act 0: the director's current beat; ">=" compares the order of beats
		have = Tutorial.beat_index() if parts[1] not in ["==", "!="] else Tutorial.beat_id()
		if parts[1] not in ["==", "!="]:
			parts[2] = str(Tutorial.index_of(parts[2]))
	elif parts[0].begins_with("choice."):  # Act 4: what the player decided during the night
		have = systems.get("act4", {}).get("choices", {}).get(parts[0].substr(7))
	elif parts[0] == "clues":  # the clue cards held in this act (Act 3: Thon confesses once Kosal has two)
		have = Board.clue_count().x
	elif parts[0] == "water.measured_field":
		have = Water.log_entries().any(func(e: Dictionary) -> bool: return e["measured"].has("field"))
	elif parts[0] == "water.gap_days":
		have = Water.gap_days()
	elif parts[0].begins_with("water.released_"):
		have = Water.released(parts[0].substr(15))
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
	push_error("Bad operator in condition: %s" % condition)
	return false


## Action such as "trust_farmers += 1", "watched -= 1" or "chenda_has_token = true".
func apply(action: String) -> void:
	var parts := action.split(" ", false)
	if parts.size() != 3:
		push_error("Bad action: %s" % action)
		return
	var value: Variant = _parse_value(parts[2])
	if parts[0].begins_with("has."):  # "has.cloth = true": give or take an item (autoload Carry)
		if not (parts[1] == "=" and value is bool):
			push_error("Bad item action: %s" % action)
			return
		Carry.set_has(parts[0].substr(4), value)
		return
	if parts[0].begins_with("choice."):  # "choice.s2_route = crew_stay": a decision of the night, not a flag
		if parts[1] != "=":
			push_error("Bad choice action: %s" % action)
			return
		systems.get_or_add("act4", {}).get_or_add("choices", {})[parts[0].substr(7)] = value
		flag_changed.emit(parts[0], value)  # people shown "if choice..." follow it
		return
	match parts[1]:
		"=": set_flag(parts[0], value)
		"+=": add_to(parts[0], value)
		"-=": add_to(parts[0], -value)
		_: push_error("Bad operator in action: %s" % action)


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
