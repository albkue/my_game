extends Node
## Fixed story events by day and phase (data/events/act*.json). Each event fires once, at the first
## moment the clock reaches its slot, or later if Rith slept through it, so no event is ever lost.
## An event whose "if" is false when it falls due is skipped for good, unless it has "wait": true,
## in which case it keeps waiting until its "if" becomes true (e.g. the transfer at suspicion 5).
## An event with "next_dawn": true plays at the first morning after its "if" became true (with
## "wait": true), so the player keeps the rest of that day and the night: the transfer and the room search.
## An event with "ends_act": true ends the act once it has played. Fired and skipped events are
## saved in GameState.systems["story"].

var _events := {}  # act -> Array of events


func _ready() -> void:
	var files := GameState.act_data_files("events")  # data/events/act<N>.json
	for act in files:
		_events[act] = JSON.parse_string(FileAccess.get_file_as_string(files[act]))["events"]


## The next event that is due now (marked as fired), or {} if none.
func take_next_due() -> Dictionary:
	for event in _events.get(GameState.act, []):
		if _done().has(event["id"]) or not _is_due(event):
			continue
		var condition_met: bool = not event.has("if") or GameState.check(event["if"])
		if not condition_met and event.get("wait", false):
			continue  # keeps waiting
		if condition_met and event.get("next_dawn", false) and not _dawn_has_come(event["id"]):
			continue  # armed today, plays on a later day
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


## Marks the event as armed on the first day its condition holds; true once a later day has begun.
func _dawn_has_come(event_id: String) -> bool:
	var armed: Dictionary = GameState.systems.get_or_add("story", {"done": []}).get_or_add("armed", {})
	if not armed.has(event_id):
		armed[event_id] = GameState.day
	return GameState.day > int(armed[event_id])


func _is_due(event: Dictionary) -> bool:
	var day := int(event["day"])
	return GameState.day > day or (GameState.day == day and GameState.phase >= GameState.PHASE_NAMES.find(event["phase"]))


func _done() -> Array:
	return GameState.systems.get_or_add("story", {"done": []})["done"]
