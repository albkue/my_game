extends Node
## Goals and hints for the player (data/journal/act*.json). Nothing is saved: which goals are open or
## done is worked out from GameState every time, so it is always in step with a loaded game.
## Emits goal_added / goal_done when the story moves, for the on-screen notices.

signal goal_added(goal: Dictionary)
signal goal_done(goal: Dictionary)

## Guidance switch: the gold goal markers and the on-screen hint line. Off, because they tell the
## player where to go and spell out the board links, which the play-tests must not do (vault:
## Project Review, question E1). Turn on only for a later round if testers get lost.
var guidance := false

var _goals := {}  # act -> Array of goals
var _state := {}  # goal id -> "hidden" / "open" / "done", as last seen


func _ready() -> void:
	var files := GameState.act_data_files("journal")  # data/journal/act<N>.json
	for act in files:
		_goals[act] = JSON.parse_string(FileAccess.get_file_as_string(files[act]))["goals"]
	GameState.flag_changed.connect(_on_state_changed)
	GameState.card_added.connect(_on_state_changed)
	GameState.time_changed.connect(_on_state_changed)


## Open goals in priority order (tips excluded).
func open_goals() -> Array:
	return _goals_for().filter(func(goal: Dictionary) -> bool: return is_goal(goal) and status(goal) == "open")


func done_goals() -> Array:
	return _goals_for().filter(func(goal: Dictionary) -> bool: return is_goal(goal) and status(goal) == "done")


func tips() -> Array:
	return _goals_for().filter(func(goal: Dictionary) -> bool: return not is_goal(goal) and (not goal.has("show_if") or GameState.check(goal["show_if"])))


func current_goal() -> Dictionary:
	var open := open_goals()
	return open[0] if not open.is_empty() else {}


func is_goal(goal: Dictionary) -> bool:
	return goal.has("done_if")


func status(goal: Dictionary) -> String:
	if goal.has("done_if") and GameState.check(goal["done_if"]):
		return "done"
	if goal.has("show_if") and not GameState.check(goal["show_if"]):
		return "hidden"
	return "open"


## Re-read every goal. `silent` (after loading or starting) updates the record without notices.
func refresh(silent := false) -> void:
	for goal in _goals_for():
		if not is_goal(goal):
			continue
		var now := status(goal)
		var before: String = _state.get(goal["id"], "")
		_state[goal["id"]] = now
		if silent or before == now or before == "":
			continue
		if now == "open":
			goal_added.emit(goal)
		elif now == "done":
			goal_done.emit(goal)


func _on_state_changed(_a: Variant = null, _b: Variant = null) -> void:
	refresh()


func _goals_for() -> Array:
	return _goals.get(GameState.act, [])
