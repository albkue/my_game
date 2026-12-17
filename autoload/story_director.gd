extends Node
## Fixed story events by day and phase (data/events/act*.json). Each event fires once, at the first
## moment the clock reaches its slot, or later if Rith slept through it, so no event is ever lost.
## An event whose "if" is false when it falls due is skipped for good, unless it has "wait": true,
## in which case it keeps waiting until its "if" becomes true (e.g. the transfer at suspicion 5).
## An event with "ends_act": true ends the act once it has played. Fired and skipped events are
## saved in GameState.systems["story"].

const EVENT_FILES := {1: "res://data/events/act1.json"}

var _events := {}  # act -> Array of events


func _ready() -> void:
	for act in EVENT_FILES:
		_events[act] = JSON.parse_string(FileAccess.get_file_as_string(EVENT_FILES[act]))["events"]


## The next event that is due now (marked as fired), or {} if none.
func take_next_due() -> Dictionary:
	for event in _events.get(GameState.act, []):
		if _done().has(event["id"]) or not _is_due(event):
			continue
		var condition_met: bool = not event.has("if") or GameState.check(event["if"])
		if not condition_met and event.get("wait", false):
			continue  # keeps waiting
		_done().append(event["id"])
		if not condition_met:
			continue  # skipped for good
		return event
	return {}


## For tests: mark every event of the act as done, except the ones listed.
func skip_all(except: Array = []) -> void:
	for event in _events.get(GameState.act, []):
		if not except.has(event["id"]) and not _done().has(event["id"]):
			_done().append(event["id"])


func _is_due(event: Dictionary) -> bool:
	var day := int(event["day"])
	return GameState.day > day or (GameState.day == day and GameState.phase >= GameState.PHASE_NAMES.find(event["phase"]))


func _done() -> Array:
	return GameState.systems.get_or_add("story", {"done": []})["done"]
