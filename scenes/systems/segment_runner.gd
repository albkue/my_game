extends Node
## Act 4 has no days: the night is a list of parts (data/segments/act4.json), each one character in one place
## with a title card, some steps, a goal (walk to a zone, or just the steps) and an optional countdown. A district
## scene creates this node when the act's data has "segments" (district_base.build_common); it plays the part
## that is current, writes what Act4Rules says after it and hands over to the next part, which is another
## scene. It never decides an outcome: the choices go to GameState.systems["act4"]["choices"] and only
## Act4Rules turns them into flags (vault: Act 4/Night of Fire Mechanics, section 2).

signal part_finished(next_id: String)  # "" when the night is over

const Act4Rules := preload("res://scenes/systems/act4_rules.gd")
const LIGHT := {"Evening": 3, "Night": 4, "Morning": 0}  # the phase whose light the part uses (no time passes)
const FireEffects := preload("res://scenes/world/fire_effects.gd")
const FALLBACK_SCENE := "res://scenes/world/river_district.tscn"  # the last part's place, when the night is over

var runner: Node  # the act runner of the district
var world: Node  # the district scene
var part_id := ""
var timer_left := -1.0  # seconds left of the countdown, -1 when there is none
var wait_left := -1.0  # seconds of free walking left in a part whose goal is `{"wait": seconds}` (Chenda's minute)
var _timer_late := false
var _timer_label: Label


## The list of parts, from the file the act names (acts.json "segments").
static func parts() -> Array:
	var path: String = GameState.act_info(4)["segments"]
	return JSON.parse_string(FileAccess.get_file_as_string(path))["parts"]


static func night() -> Dictionary:
	return GameState.systems.get("act4", {})


## The first call of the act: the Acts 1 to 3 flags are kept as they are now (the rules always read this
## snapshot, so what the night writes never moves a character), then the first part is chosen.
static func begin_night() -> void:
	var flags := Act4Rules.from_game_state()
	var start := Act4Rules.start(flags)
	GameState.systems["act4"] = {"flags": flags, "start": start, "choices": {}, "done": [], "cards": [], "part": "", "last_scene": FALLBACK_SCENE}
	GameState.set_flag("truth_count", start["truth_count"])
	GameState.systems["act4"]["part"] = next_part_id()


## The first part not yet done whose condition holds and which has a place for its character's position.
static func next_part_id() -> String:
	var done: Array = night()["done"]
	for part: Dictionary in parts():
		if done.has(part["id"]) or (part.has("if") and not GameState.check(part["if"])):
			continue
		if not spec_of(part).is_empty():
			return part["id"]
	return ""


static func part_by_id(id: String) -> Dictionary:
	for part: Dictionary in parts():
		if part["id"] == id:
			return part
	return {}


## Where and how a part is played for its character's position at the start of the night ("*" suits all).
static func spec_of(part: Dictionary) -> Dictionary:
	var at: Dictionary = part["at"]
	var position: String = night()["start"]["positions"].get(part["who"], "*")
	return at.get(position, at.get("*", {}))


## The scene that plays the current part (the dispatcher uses it for a new night and for a loaded game).
static func current_scene() -> String:
	var id: String = night().get("part", "")
	if id == "":
		return night().get("last_scene", FALLBACK_SCENE)
	return spec_of(part_by_id(id))["scene"]


## What Act4Rules says now: written to the flags (provisional until the last part) and kept for the cards.
static func settle(upto_segment := 5) -> Dictionary:
	var n := night()
	var result := Act4Rules.resolve(n["flags"], n["choices"], upto_segment)
	for key: String in result["flags"]:
		GameState.set_flag(key, result["flags"][key])
	n["cards"] = result["cards"]
	for card_id: String in result["cards"]:  # the evidence on the board (data/clues/act4.json), once its segment is over
		GameState.add_card("a4_" + card_id)
	return result


## Called by the district once its world exists.
func start() -> void:
	if GameState.act != 4:
		return
	if night().is_empty():
		begin_night()
	part_id = night()["part"]
	if part_id == "":
		await _end_night()
		return
	var part := part_by_id(part_id)
	var spec := spec_of(part)
	if spec["scene"] != world.scene_file_path and world.scene_file_path != "":  # a load into the wrong place
		get_tree().change_scene_to_file(spec["scene"])
		return
	await _play(part, spec)


## Burning places of the part (data/segments/act4.json "fire"); an empty list puts the fires out.
func _set_fire(sources: Array) -> void:
	var old := world.get_node_or_null("Fire")
	if old != null:
		world.remove_child(old)
		old.queue_free()
	if sources.is_empty():
		return
	var fire := Node3D.new()
	fire.name = "Fire"
	fire.set_script(FireEffects)
	world.add_child(fire)
	fire.setup(sources)


func _play(part: Dictionary, spec: Dictionary) -> void:
	var player: CharacterBody3D = world.player
	player.frozen = true
	night()["hero"] = String(part["who"]).capitalize()
	player.set_hero(night()["hero"])
	night()["last_scene"] = spec["scene"]
	GameState.set_phase(LIGHT[spec.get("light", "Night")])
	_set_fire(spec.get("fire", []))
	player.position = world.zone_of(spec["zone"])
	player.snap_camera()
	var title: Array = spec["title"]
	await runner.hud.title_card(title[0], title[1])
	await runner.hud.clear_title_card()
	await runner.play_steps(spec.get("steps", []))
	var goal: Dictionary = spec.get("goal", {})
	if spec.has("timer"):
		timer_left = float(spec["timer"]["seconds"])
		_timer_late = false
		_make_timer_label()
	wait_left = float(goal["wait"]) if goal.has("wait") else -1.0
	player.frozen = false
	while true:
		await get_tree().process_frame
		if world.dialogue_box.active or player.frozen:  # a conversation or an action of the scene is running
			continue
		if _goal_reached(goal, player):
			break
		_tick(spec)
		if wait_left > 0.0:
			wait_left = maxf(wait_left - get_process_delta_time(), 0.0)
	_clear_timer()
	player.frozen = true
	await runner.play_steps(spec.get("after", []))  # what follows the goal (the last line after Chenda's minute)
	await _finish_part()


func _goal_reached(goal: Dictionary, player: Node3D) -> bool:
	if goal.has("when"):  # a condition on the flags and the choices: the part ends when it holds
		return GameState.check(goal["when"])
	if goal.has("wait"):
		return wait_left <= 0.0
	if not goal.has("reach"):
		return true
	var zone: Dictionary = world.zones[goal["reach"]]
	var flat := Vector2(player.position.x - zone["pos"].x, player.position.z - zone["pos"].z)
	return flat.length() <= float(zone["radius"])


## One frame of the countdown; when it runs out the part's `on_fail` actions run once and the part goes on.
func _tick(spec: Dictionary) -> void:
	if timer_left < 0.0:
		return
	timer_left = maxf(timer_left - get_process_delta_time(), 0.0)
	if _timer_label != null:
		_timer_label.text = "%d" % ceili(timer_left)
	if timer_left == 0.0 and not _timer_late:
		_timer_late = true
		for action: String in spec["timer"].get("on_fail", []):
			GameState.apply(action)


func _make_timer_label() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Countdown"
	add_child(layer)
	_timer_label = Label.new()
	_timer_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_timer_label.position.y = 90.0
	_timer_label.add_theme_font_size_override("font_size", 40)
	_timer_label.text = "%d" % ceili(timer_left)
	layer.add_child(_timer_label)


func _clear_timer() -> void:
	timer_left = -1.0
	if _timer_label != null:
		_timer_label.get_parent().queue_free()
		_timer_label = null


## The part is over: the rules write their flags, the next part is chosen, the game is saved, and in a real
## game the next part's scene opens. Tests only get the signal and the new state.
func _finish_part() -> void:
	var n := night()
	n["done"].append(part_id)
	settle(int(part_by_id(part_id)["segment"]))
	n["part"] = next_part_id()
	GameState.systems.erase("player")  # every part starts at its own zone
	part_finished.emit(n["part"])
	if n["part"] == "":
		await _end_night()
		return
	runner.autosave()
	if SaveSystem.autosave_enabled:
		await runner.hud.fade_out()
		get_tree().change_scene_to_file(current_scene())


func _end_night() -> void:
	GameState.end_act_now()
	await runner.run_story()
