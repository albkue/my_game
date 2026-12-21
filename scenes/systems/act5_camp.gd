extends RefCounted
## Act 5 ("Ashes") camp state, one-decision-per-day task resolution, under-house cutaway helper,
## and zero-death capture-escape helper (vault: Act 5/Ashes Mechanics, sections 4-6; D1, D3, D6, D10).
## All camp data lives in GameState.systems["act5"] so SaveSystem covers it with no schema bump.

const StartRules := preload("res://scenes/systems/act5_start_rules.gd")

const STAT_KEYS: Array[String] = ["food", "water", "shelter", "trust"]
const LOW_THRESHOLD := 2
const ROLE_STAT := {"water": "water", "trust": "trust", "shelter": "shelter", "food": "food", "court": "trust"}


## Returns (and lazily initializes from Act5StartRules) GameState.systems["act5"].
static func state() -> Dictionary:
	if not GameState.systems.has("act5"):
		var start := StartRules.start(StartRules.from_game_state())
		GameState.systems["act5"] = {
			"food": int(start["food_start"]),
			"water": int(start["water_start"]),
			"shelter": int(start["shelter_start"]),
			"trust": int(start["trust_start"]),
			"camp_day": 0,
			"assigned": [],
			"illness": false,
			"refugees_left": 0,
			"captures": 0,
			"proof_ledger": false,
			"proof_dara": false,
			"proof_order": false,
			"proof_breach": false,
			"has_plan": false,
			"heng_captured": false,
			"sankara_held": false,
			"rith_testifying": false,
			"rith_locked_in": false,
			"killed_virendra": false,
			"buried": [],
		}
		GameState.set_flag("camp_size", str(start["camp_size"]))
	return GameState.systems["act5"]


## True when today's single camp decision has not yet been confirmed.
static func can_assign_today() -> bool:
	return GameState.act == 5 and GameState.day >= 2 and int(state().get("camp_day", 0)) < GameState.day and not GameState.is_act_over()


## Surviving companions that have a camp role slot.
static func companions() -> Array[Dictionary]:
	return StartRules.start(StartRules.from_game_state())["companions"]


## Applies one day's companion assignments (id list), D3 workers_saved shelter bonus, and D1 low-stat costs.
## Returns {"applied": bool, "summary": String, "deltas": Dictionary}.
static func apply_day(assigned_ids: Array) -> Dictionary:
	if not can_assign_today():
		return {"applied": false, "summary": "", "deltas": {}}
	var s := state()
	var available := companions()
	var worker_bonus := 1 if GameState.get_flag("workers_saved") else 0  # D3
	var deltas := {"food": 0, "water": 0, "shelter": 0, "trust": 0}
	var notes: Array[String] = []
	var valid_assigned: Array[String] = []

	for comp: Dictionary in available:
		var cid: String = comp["id"]
		if not assigned_ids.has(cid):
			continue
		valid_assigned.append(cid)
		var stat: String = ROLE_STAT.get(str(comp["role"]), "trust")
		var gain := 1
		if stat == "shelter" and worker_bonus > 0:
			gain += worker_bonus
			worker_bonus = 0  # D3: applied once per morning when Kosal or workers assigned
		deltas[stat] = int(deltas[stat]) + gain
		notes.append("%s +%d (%s)" % [stat.capitalize(), gain, comp["name"]])

	# D1: baseline daily consumption if nobody covered food/water; low stats cause illness / departure warning.
	if int(deltas["food"]) == 0:
		deltas["food"] = -1
	if int(deltas["water"]) == 0:
		deltas["water"] = -1

	for key: String in STAT_KEYS:
		s[key] = clampi(int(s[key]) + int(deltas[key]), StartRules.MIN_STAT, StartRules.MAX_STAT)

	# D1 consequences (never kills or removes named plot companions).
	s["illness"] = int(s["food"]) <= LOW_THRESHOLD or int(s["water"]) <= LOW_THRESHOLD
	if int(s["trust"]) <= LOW_THRESHOLD:
		s["refugees_left"] = int(s["refugees_left"]) + 1
		notes.append("Some survivors left the camp.")
	if s["illness"]:
		notes.append("Low food or water: sickness in the camp.")

	s["assigned"] = valid_assigned
	s["camp_day"] = GameState.day
	return {"applied": true, "summary": ", ".join(notes), "deltas": deltas}


## D10: Under-house crawl cutaway helper. Hides roofs/upper walls while Chenda stands on a 'c' tile.
static func update_cutaway(map_rows: Array[String], player_pos: Vector3, roofs: Array[Node3D]) -> bool:
	var tile := Vector2i(floori(player_pos.x), floori(player_pos.z))
	var under := false
	if tile.y >= 0 and tile.y < map_rows.size() and tile.x >= 0 and tile.x < map_rows[tile.y].length():
		under = map_rows[tile.y][tile.x] == "c"
	for roof: Node3D in roofs:
		if is_instance_valid(roof):
			roof.visible = not under
	return under


## Zero-death capture rule (Act 5 - Ashes:65, 239): records capture and advances one day.
static func record_capture() -> int:
	var s := state()
	s["captures"] = int(s.get("captures", 0)) + 1
	GameState.sleep()
	return int(s["captures"])
