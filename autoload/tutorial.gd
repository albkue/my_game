extends Node
## The Act 0 director (vault: Act 0 Beats, Prompt Policy). It reads data/tutorial/act0.json: a list of
## beats, each with a success event, optional events, a nudge ladder and effects. The director only
## watches the world and asks for effects; it decides no story outcome except which beat is next.
## State: GameState.systems["act0"] (the beat and the log, saved so Continue restarts a beat) and
## GameState.systems["tutorial"] (which prompts were shown already).
##
## Events are reported by the world: report("interacted", id), ("dialogue_finished", id),
## ("choice_made", id), ("slept"), ("board_linked"), ("journal_opened"). The director itself watches
## movement, zones, what the camera sees, carrying, conditions and waits.
## Effects (data): caption, think, set, card, toast, pulse, glyph, phase, teleport, fade, dialogue,
## end_act, skip. `set` and `card` run here; the rest go to the ActRunner through effect_requested.

signal beat_changed(beat_id: String)
signal effect_requested(effect: Dictionary)
signal glyph_changed(verb: String)  # "" hides it
signal goal_changed  # the Goal line may appear (a beat's ladder reached L3)

const DATA_PATH := "res://data/tutorial/act0.json"
const DEFAULT_NUDGES: Array[float] = [20.0, 40.0, 60.0, 120.0]
const BADGE_WORDS_SIGHTINGS := 3
const ADVANCE_HINT_LINES := 2

## Where the "no hints" choice and "Act 0 done" live: the settings file, not the save (survives replays).
var settings_path := "user://settings.cfg"
var hints_enabled := true
var act0_completed := false
## Tests: waits end at once and idle time does not matter.
var skip_waits := false

var player: Node3D
var _beats: Array = []
var _index := {}  # beat id -> position in the list
var _zones := {}  # zone id -> {"pos": Vector3, "radius": float}
var _glyph := ""
var _glyph_ok: Array[String] = []  # verbs the ladder (L3) opened for this beat
var _t_beat := 0.0
var _t_idle := 0.0
var _t_off := 0.0
var _level := 0
var _distance := 0.0
var _carried := 0.0
var _last_pos := Vector3.ZERO
var _checking := 0.0
var _glyph_age := 0.0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_beats = data["beats"]
	for i in _beats.size():
		_index[_beats[i]["id"]] = i
	load_settings()


# ---------------------------------------------------------------- settings

func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) == OK:
		hints_enabled = bool(config.get_value("tutorial", "hints", true))
		act0_completed = bool(config.get_value("profile", "act0_completed", false))


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("tutorial", "hints", hints_enabled)
	config.set_value("profile", "act0_completed", act0_completed)
	config.save(settings_path)


func set_hints(on: bool) -> void:
	hints_enabled = on
	save_settings()


# ---------------------------------------------------------------- state

func is_active() -> bool:
	return GameState.act_info().get("tutorial", false) and not _beats.is_empty()


func beat_id() -> String:
	return str(_act0().get("beat", ""))


## Position of the current beat in the list (-1 before the act starts).
func beat_index() -> int:
	return _index.get(beat_id(), -1)


func index_of(id: String) -> int:
	assert(_index.has(id), "Unknown beat: %s" % id)
	return _index[id]


func beat() -> Dictionary:
	return _beats[beat_index()] if beat_index() >= 0 else {}


## Act 0 shows a goal line only in a beat that has one, and only once its ladder reached L3.
func has_goal_line() -> bool:
	return _level >= 3 and beat().has("goal")


func beats() -> Array:
	return _beats


func _act0() -> Dictionary:
	return GameState.systems.get_or_add("act0", {"beat": "", "t": 0.0, "log": [], "once": []})


func _shown() -> Dictionary:
	return GameState.systems.get_or_add("tutorial", {"shown": [], "counts": {}})


func has_shown(verb: String) -> bool:
	return _shown()["shown"].has(verb)


## The zone the player is put in when a saved game is loaded in this beat ("Continue returns to the
## start of a beat").
func restart_zone() -> String:
	return str(beat().get("restart", ""))


# ---------------------------------------------------------------- run

## Called by the district when its world exists: the player and the named places (zones).
func attach(p_player: Node3D, zones: Dictionary) -> void:
	player = p_player
	_zones = zones
	_last_pos = player.position
	if is_active():
		var id := beat_id()
		enter(id if id != "" else _beats[0]["id"])


func enter(id: String) -> void:
	var s := _act0()
	s["beat"] = id
	_t_beat = 0.0
	_t_idle = 0.0
	_t_off = 0.0
	_level = 0
	_distance = 0.0
	_carried = 0.0
	_glyph_ok.clear()
	if _glyph != "":
		_set_glyph("")
	if player != null and is_instance_valid(player):
		player.frozen = bool(beat().get("frozen", false))  # beat 1: the player only listens
	s["log"].append({"id": id, "enter_s": snappedf(float(s["t"]), 0.1), "l1": 0, "l2": 0, "l3": 0, "l4": 0, "assisted": false})
	beat_changed.emit(id)
	run_effects(beat().get("enter", []))


## The current beat is done: its exit effects run and the next beat begins.
func complete(assisted := false) -> void:
	var finished := beat()
	var entry: Dictionary = _act0()["log"][-1]
	entry["success_s"] = snappedf(float(_act0()["t"]), 0.1)
	entry["assisted"] = assisted
	run_effects(finished.get("exit", []))
	var next := ""
	for option: Dictionary in finished.get("next", []):
		if not option.has("if") or GameState.check(option["if"]):
			next = option["to"]
			break
	if next == "" and beat_index() + 1 < _beats.size():
		next = _beats[beat_index() + 1]["id"]
	if next != "":
		enter(next)


## For tests and tools: jump to a beat without running the beats in between.
func jump_to(id: String) -> void:
	enter(id)


func run_effects(effects: Array) -> void:
	for effect: Dictionary in effects:
		if effect.has("if") and not GameState.check(effect["if"]):
			continue
		for action: String in effect.get("set", []):
			GameState.apply(action)
		if effect.has("card"):
			GameState.add_card(effect["card"])
		if effect.has("phase"):
			GameState.set_phase(int(effect["phase"]))
		if effect.has("glyph"):
			request_glyph(effect["glyph"])
		var rest := effect.duplicate()
		for key in ["set", "card", "phase", "glyph", "if"]:
			rest.erase(key)
		if not rest.is_empty():
			effect_requested.emit(rest)


## Something happened in the world. Beats that wait for it complete; optional events run once.
func report(type: String, id := "", amount := 0.0) -> void:
	if not is_active() or beat_index() < 0:
		return
	_t_idle = 0.0
	if type == "interacted":
		mark_used("interact")
	elif type == "journal_opened":
		mark_used("journal")
	elif type == "target_seen" and id == "heron":
		mark_used("look")
	var current := beat()
	for option: Dictionary in current.get("optional", []):
		var once: Array = _act0()["once"]
		if once.has(option["id"]) or not _matches(option["on"], type, id, amount):
			continue
		once.append(option["id"])
		run_effects(option["do"])
	if current.has("success") and _matches(current["success"], type, id, amount):
		complete()


func _matches(spec: Dictionary, type: String, id: String, _amount: float) -> bool:
	return spec["type"] == type and (not spec.has("id") or spec["id"] == id)


func _process(delta: float) -> void:
	if not is_active() or player == null or not is_instance_valid(player) or beat_index() < 0:
		return
	if player.frozen and not beat().get("frozen", false):  # a conversation: the clocks wait
		_last_pos = player.position
		return
	var s := _act0()
	if _glyph == "journal":  # the J glyph beside the first card goes after a minute
		_glyph_age += delta
		if _glyph_age > 60.0:
			mark_used("journal")
	s["t"] = float(s["t"]) + delta
	_t_beat += delta
	var step := player.position.distance_to(_last_pos)
	_last_pos = player.position
	if step < 3.0:  # a jump is a teleport, not walking
		_distance += step
		if Carry.held() != "":
			_carried += step
	_t_idle = 0.0 if step > 0.002 else _t_idle + delta
	if _distance > 0.5:
		mark_used("move")
	if not _in_any_zone(beat().get("path", [])) and beat().has("path"):
		_t_off += delta
	_checking += delta
	_check_success()
	_check_nudges()


func _check_success() -> void:
	var current := beat()
	for spec: Dictionary in _watched_specs(current):
		var fired := false
		match spec["type"]:
			"moved_distance": fired = _distance >= float(spec["meters"])
			"reached_zone": fired = _in_zone(spec["id"])
			"carried": fired = Carry.held() == spec["id"] and _carried >= float(spec["meters"])
			"target_seen": fired = target_seen(spec["id"], float(spec.get("range", 9.0)), float(spec.get("angle", 35.0)))
			"wait": fired = skip_waits or _t_beat >= float(spec["seconds"])
			"condition": fired = _checking >= 0.2 and GameState.check(spec["if"])
		if not fired:
			continue
		if spec["type"] == "condition":
			_checking = 0.0
		report(spec["type"], str(spec.get("id", "")))
		return


## The success event and the optional events that the director watches itself (not the reported ones).
func _watched_specs(current: Dictionary) -> Array:
	var specs: Array = []
	if current.has("success"):
		specs.append(current["success"])
	for option: Dictionary in current.get("optional", []):
		if not _act0()["once"].has(option["id"]):
			specs.append(option["on"])
	return specs.filter(func(spec: Dictionary) -> bool: return spec["type"] in ["moved_distance", "reached_zone", "carried", "target_seen", "wait", "condition"])


func _check_nudges() -> void:
	var current := beat()
	if not current.has("nudges") or skip_waits:
		return
	var mode: String = current.get("stuck", "elapsed")
	var clock := _t_beat
	if mode == "idle":
		clock = _t_idle
	elif mode == "off_path":
		clock = _t_off
	var after: Array = current.get("after", DEFAULT_NUDGES)
	while _level < 4 and clock >= float(after[_level]):
		_level += 1
		if _level == 3 and current.has("goal"):
			goal_changed.emit()
		var key := "l%d" % _level
		var entry: Dictionary = _act0()["log"][-1]
		entry[key] = int(entry[key]) + 1
		var step: Variant = current["nudges"].get(key)
		if step == null:
			continue
		var effects: Array = step if step is Array else [step]
		if key == "l3" and not hints_enabled:  # no-hints mode keeps L1, L2 and L4 (they are in the world)
			effects = effects.filter(func(effect: Dictionary) -> bool: return not effect.has("glyph"))
		run_effects(effects)
		if effects.any(func(effect: Dictionary) -> bool: return effect.get("skip", false)):
			complete(true)
			return


func _in_zone(id: String) -> bool:
	if not _zones.has(id):
		return false
	var zone: Dictionary = _zones[id]
	return Vector2(player.position.x - zone["pos"].x, player.position.z - zone["pos"].z).length() <= float(zone["radius"])


func _in_any_zone(ids: Array) -> bool:
	return ids.any(func(id: String) -> bool: return _in_zone(id))


func zone_position(id: String) -> Vector3:
	return _zones[id]["pos"] if _zones.has(id) else Vector3.ZERO


## Is the zone (a place) in front of the camera and close? The three-quarter stand-in for "look at":
## in first person it becomes the view cone (vault: Cost and Risks).
func target_seen(id: String, max_range := 9.0, max_angle := 35.0) -> bool:
	if not _zones.has(id) or player == null or not player.get("camera"):
		return false
	var to_target: Vector3 = _zones[id]["pos"] - player.position
	to_target.y = 0.0
	if to_target.length() > max_range:
		return false
	var forward: Vector3 = -player.camera.global_transform.basis.z
	forward.y = 0.0
	return rad_to_deg(forward.normalized().angle_to(to_target.normalized())) <= max_angle


# ---------------------------------------------------------------- prompts (Prompt Policy)

## A glyph (a button picture) may appear only once per verb, only when hints are on, and only where
## the beat allows it or the ladder reached L3.
func glyph_allowed(verb: String) -> bool:
	if not is_active() or not hints_enabled or has_shown(verb):
		return false
	return _glyph_ok.has(verb) or beat().get("allow_glyph", []).has(verb)


func request_glyph(verb: String) -> void:
	if not glyph_allowed_by_ladder(verb):
		return
	if not _glyph_ok.has(verb):
		_glyph_ok.append(verb)
	if verb != "interact":  # the interact card waits until something is in reach (offer_interact)
		_set_glyph(verb)


## The player says each frame whether something can be used: the interact card shows only then.
func offer_interact(in_reach: bool) -> void:
	if in_reach and _glyph == "" and glyph_allowed("interact"):
		_set_glyph("interact")
	elif not in_reach and _glyph == "interact":
		_set_glyph("")


func glyph_allowed_by_ladder(verb: String) -> bool:
	return is_active() and hints_enabled and not has_shown(verb) and (_glyph == "" or _glyph == verb)


func _set_glyph(verb: String) -> void:
	_glyph = verb
	_glyph_age = 0.0
	glyph_changed.emit(verb)


func current_glyph() -> String:
	return _glyph


## The verb was done: its glyph never comes back.
func mark_used(verb: String) -> void:
	if not is_active() or has_shown(verb):
		return
	_shown()["shown"].append(verb)
	_glyph_ok.erase(verb)
	if _glyph == verb:
		_set_glyph("")


## The text above the player when something can be used: "[E] Basket" in the other acts; in Act 0
## the key only the first time (when allowed) and the name alone afterwards.
func prompt_text(target_name: String, badge_text: String) -> String:
	if not is_active():
		return "[%s] %s%s" % [Controls.glyph("interact"), target_name, badge_text]
	var key := "[%s] " % Controls.glyph("interact") if glyph_allowed("interact") else ""
	return "%s%s%s" % [key, target_name, badge_text]


## Badge words ("Sleep until dawn") are shown for the first three sightings in Act 0, then the icon only.
func badge_words(kind: String) -> bool:
	if not is_active():
		return true
	return int(_shown()["counts"].get("badge_" + kind, 0)) <= BADGE_WORDS_SIGHTINGS


func note_badge_sighting(kind: String) -> void:
	if is_active():
		var counts: Dictionary = _shown()["counts"]
		counts["badge_" + kind] = int(counts.get("badge_" + kind, 0)) + 1


## The hint line under a dialogue: always in the other acts; in Act 0 only for the first two lines
## and the first choice, and not at all without hints.
func dialogue_hint(kind: String) -> String:
	var text := tr("%s / Enter: continue") % Controls.glyph("interact") if kind == "advance" else tr("Up/Down + Enter, or 1-3")
	if not is_active():
		return text
	var counts: Dictionary = _shown()["counts"]
	var used := int(counts.get(kind, 0))
	var limit := ADVANCE_HINT_LINES if kind == "advance" else 1
	if not hints_enabled or used >= limit:
		return ""
	counts[kind] = used + 1
	return text


## Seconds of play since the prologue began (0 in the other acts).
func elapsed() -> float:
	return snappedf(float(_act0()["t"]), 0.1) if is_active() else 0.0


## A short summary of the run for the play-test log (vault: Act 0 Test Plan, "Log format").
func log_block() -> Dictionary:
	var s := _act0()
	var l3 := 0
	for entry: Dictionary in s["log"]:
		l3 += int(entry["l3"])
	return {
		"device": Controls.last_device,
		"hints_mode": "on" if hints_enabled else "off",
		"total_seconds": int(float(s["t"])),
		"beats": s["log"],
		"prompts_shown": _shown()["shown"],
		"l3_total": l3,
		"quit_at": null,
	}
