extends Node
## Act 1 water puzzle. Each morning Rith sets three gates. Each gate's canal ends at a measuring
## point: North -> town, East -> Pheap's field, Moat -> the moat. The official record lists what
## left the gates; Rith's own measurements show what arrived. Someone takes water on the way:
## through the hidden side gate on the East canal (every day) and with night carts on the Moat
## canal (from day 4, when the carts appear). So the field, and later the moat, get less than the
## record says, and with only 6 units a day, something always runs short.
## State lives in GameState.systems["water"] so it is saved with the game.

signal changed
signal nights_settled  # a day ended and the levels moved
signal gates_cut(names: Array)  # drought: gates lowered today because the reservoir cannot feed them

const GATES: Array[String] = ["North", "East", "Moat"]
const POINTS: Array[String] = ["town", "field", "moat"]  # where each gate's canal ends
const SETTINGS: Array[String] = ["closed", "half", "open"]
const FLOW: Array[int] = [0, 2, 4]  # units released per day for closed, half, open
const SUPPLY := 6  # what the reservoir can give per day in the early/mid dry season (Days 1-6)
const DROUGHT_FROM_DAY := 7  # from Day 7 the dry season bites harder
const DROUGHT_SUPPLY := 4  # reduced daily supply in deep drought (Days 7-10)
const NEED := 2  # what each place uses per day; less than this and its level drops
const MAX_DROP := 1  # ...by at most this much a day, so one bad choice never ruins a place. Difficulty knob.
const START_LEVEL := 5
const MAX_LEVEL := 10
const FIELD_WET := 7  # Pheap's quest is done at this field level (data/dialogue/pheap_day2.json)
const DRY_LEVEL := 2  # at or below this, the place counts as dry
const STOLEN := {"field": 1, "moat": 1}  # units taken on the way, per day
const MOAT_THEFT_FROM_DAY := 4
# The moat level when Act 1 ends sets moat_state, which Act 4 reads (vault note "Act 1 - Low Water").
const MOAT_LOW_AT := DRY_LEVEL  # at or below: low
const MOAT_HIGH_FROM := 7  # at or above: high; first guess, tune with the play-test logs


func _ready() -> void:
	GameState.time_changed.connect(_on_time_changed)  # connected first, so the last days settle before act_ended
	GameState.act_ended.connect(_on_act_ended)


func state() -> Dictionary:
	if not GameState.systems.has("water"):
		GameState.systems["water"] = {
			"gates": [1, 1, 1],
			"last_day": GameState.day,
			"levels": {"town": START_LEVEL, "field": START_LEVEL, "moat": START_LEVEL},
			"log": [],
		}
	return GameState.systems["water"]


func gates() -> Array:
	return state()["gates"].map(func(g: Variant) -> int: return int(g))


func level(point: String) -> int:
	return int(state()["levels"][point])


func total(settings: Array) -> int:
	var sum := 0
	for g in settings:
		sum += FLOW[int(g)]
	return sum


## Daily reservoir supply: 6 units on Days 1-6, dropping to 4 units from Day 7 as drought deepens.
func daily_supply(day := -1) -> int:
	var d := GameState.day if day < 0 else day
	return DROUGHT_SUPPLY if d >= DROUGHT_FROM_DAY else SUPPLY


func can_set_gates() -> bool:
	return GameState.phase == 0 and not GameState.is_act_over()


## Set today's gates (morning only). Returns false if not allowed or more than today's supply.
func set_gates(settings: Array) -> bool:
	if not can_set_gates() or settings.size() != GATES.size() or total(settings) > daily_supply():
		return false
	state()["gates"] = settings.map(func(g: Variant) -> int: return int(g))
	_entry(GameState.day)["recorded"] = _flows(gates())
	changed.emit()
	return true


## "Same gates as yesterday": gates stay as set, so this re-releases them. Not on Day 1 (there is no
## yesterday), not after the morning, and not on a day the drought lowered a gate (not yesterday's then).
func can_repeat_gates() -> bool:
	var settings := gates()
	return GameState.day > 1 and can_set_gates() and int(state().get("cut_day", 0)) != GameState.day and settings.size() == GATES.size() \
		and settings.all(func(g: int) -> bool: return g >= 0 and g < SETTINGS.size()) and total(settings) <= daily_supply()


func repeat_gates() -> bool:
	return can_repeat_gates() and set_gates(gates())


## Units the gate to a point releases today, whatever arrives.
func released(point: String) -> int:
	return FLOW[gates()[POINTS.find(point)]]


## What arrives at each point today with the current gates.
func arrivals() -> Dictionary:
	var flows := _flows(gates())
	var result := {}
	for i in POINTS.size():
		var point := POINTS[i]
		result[point] = maxi(flows[i] - _stolen(point, GameState.day), 0)
	return result


## Rith measures at a point: the amount is written in his own log and returned. Free action.
func measure(point: String) -> int:
	var amount: int = arrivals()[point]
	_entry(GameState.day)["measured"][point] = amount
	Board.award_cards()  # clues that arrive by themselves, e.g. C2 (data/clues: "award_if")
	changed.emit()
	return amount


## How much a level moved at the last day's end (0 before the first night).
func last_change(point: String) -> int:
	return int(state().get("change", {}).get(point, 0))


func log_entries() -> Array:
	return state()["log"]


## Days on which Rith measured at two or more points and at least one got less than the record.
## Three such days give the "measured less" clue (C2); the rule is "award_if" in data/clues/act1.json.
func gap_days() -> int:
	var count := 0
	for entry in state()["log"]:
		var measured: Dictionary = entry["measured"]
		if measured.size() < 2:
			continue
		for i in POINTS.size():
			var point := POINTS[i]
			if measured.has(point) and int(measured[point]) < int(entry["recorded"][i]):
				count += 1
				break
	return count


func _on_time_changed(day: int, _phase: int) -> void:
	if not GameState.act_has_system("water"):
		return  # only the acts that list "water" in data/acts.json settle it
	var s := state()
	# Settle every day that has ended, once each, with the gates as they were.
	var ended := int(s["last_day"]) < day
	while int(s["last_day"]) < day:
		_fit_to_supply(int(s["last_day"]))  # a jump over several days meets the drought too
		_settle(int(s["last_day"]))
		s["last_day"] = int(s["last_day"]) + 1
	if ended and not GameState.is_act_over():
		nights_settled.emit()
	if not GameState.is_act_over():
		var cut := _fit_to_supply(day)
		if not cut.is_empty():
			gates_cut.emit(cut)
	changed.emit()


## low / normal / high for a moat level (Act 1 -> Act 4).
func moat_state_for(moat_level: int) -> String:
	if moat_level <= MOAT_LOW_AT:
		return "low"
	if moat_level >= MOAT_HIGH_FROM:
		return "high"
	return "normal"


func _on_act_ended(ended_act: int) -> void:
	if ended_act == 1:
		GameState.set_flag("moat_state", moat_state_for(level("moat")))


## The reservoir never gives more than the day's supply, wherever the gates were left: the smallest
## opening shuts first; on a tie the moat goes before the field, and the field before the town.
## Returns the names of the gates it lowered.
func _fit_to_supply(day: int) -> Array:
	var settings := gates()
	var cut: Array = []
	while total(settings) > daily_supply(day):
		var pick := -1
		for g in settings.size():
			if settings[g] > 0 and (pick < 0 or settings[g] <= settings[pick]):
				pick = g
		settings[pick] -= 1
		cut.append(GATES[pick])
	if not cut.is_empty():
		state()["gates"] = settings
		state()["cut_day"] = day
		for entry in log_entries():  # a save from before this rule may already hold today's record
			if int(entry["day"]) == day:
				entry["recorded"] = _flows(settings)
	return cut


func _settle(day: int) -> void:
	_entry(day)  # the official record is written every day, measured or not
	var flows := _flows(gates())
	var levels: Dictionary = state()["levels"]
	for i in POINTS.size():
		var point := POINTS[i]
		var arrived := maxi(flows[i] - _stolen(point, day), 0)
		var before := int(levels[point])
		levels[point] = clampi(before + maxi(arrived - NEED, -MAX_DROP), 0, MAX_LEVEL)
		if not state().has("change"):
			state()["change"] = {}
		state()["change"][point] = int(levels[point]) - before


func _stolen(point: String, day: int) -> int:
	if point == "moat" and day < MOAT_THEFT_FROM_DAY:
		return 0
	return STOLEN.get(point, 0)


func _flows(settings: Array) -> Array:
	return settings.map(func(g: Variant) -> int: return FLOW[int(g)])


func _entry(day: int) -> Dictionary:
	var entries: Array = state()["log"]
	for entry in entries:
		if int(entry["day"]) == day:
			return entry
	var entry := {"day": day, "recorded": _flows(gates()), "measured": {}}
	entries.append(entry)
	return entry
