extends Node
class_name CozyMystery

## Phase 3: Light, curiosity-driven NPC chats (2-4 lines max), 3 optional world mystery hooks,
## scenic vista sketches, and a cozy unified Palm-Leaf Notebook ([J] or [N]).
## Zero calendar locks. Zero fail states.

signal toast_emitted(message: String)
signal dialogue_changed(speaker: String, line: String)
signal notebook_changed()
## Follow-up choices under an NPC's last line: [{"text": String, "asked": bool}], or [] for none.
signal topics_changed(topics: Array[Dictionary])

## What Rith writes in the notebook. Observations only: never a name to ask or a place to go.
const CLUES: Dictionary = {
	"culvert_tally": "Marks on the culvert wall—too fresh for the rain, and too low to reach when the canal is full.",
	"estate_spout": "A private spout keeps running even when the canal is low. Someone behind the wall isn't rationing.",
	"night_cart": "Heavy wheels after dark—deep ruts toward the estate side gate, nothing parked there by morning.",
}
const REACTIONS_PATH := "res://data/cozy_slice/clue_reactions.json"
const CULVERT_LINGER: float = 1.0 # Seconds of standing still before he notices the marks

## One dish per catch. The first time each is cooked it goes in the notebook.
const DISHES: Dictionary = {
	"Silver Carp": {"dish": "Sour soup", "line": "Tamarind, morning glory, and your carp. Sit, it only needs a moment."},
	"Lotus Gourami": {"dish": "Lotus-leaf parcel", "line": "Wrapped in a lotus leaf, straight on the embers. My mother cooked it no other way."},
	"Golden Rasbora": {"dish": "Crisp little fish", "line": "So small! We fry them whole and eat the luck, bones and all."},
	"Striped Snakehead": {"dish": "Split-bamboo grill", "line": "A split of bamboo, a pinch of salt, slow smoke. Turn it when I tell you."},
	"Mekong Catfish": {"dish": "Steamed amok", "line": "This feeds the whole lane! Coconut, banana leaf, and patience."},
}
const SANDAL: String = "Old Woven Sandal"

const SCARF_DYES: Array[Dictionary] = [
	{"name": "turmeric", "color": Color("#D99A2B")},
	{"name": "indigo", "color": Color("#3E5C8A")},
	{"name": "leaf green", "color": Color("#6E8F4E")},
	{"name": "plain cream", "color": Color("#DFC9A6")},
]
const LANTERN_TINTS: Array[Dictionary] = [
	{"name": "lotus pink", "color": Color("#FF8FB0")},
	{"name": "jade", "color": Color("#7FE0B0")},
	{"name": "moon blue", "color": Color("#8FB8FF")},
	{"name": "honey gold", "color": Color("#FFB85C")},
]

var world: CozyWorldBuilder
var player: CozyPlayer
var ambience: CozyAmbience
var activities: CozyActivities

var found_clues: Array[String] = []
var seen_vistas: Array[String] = []
var cooked_dishes: Array[String] = []
var scarf_trades: int = 0
var lantern_trades: int = 0
var prompt_text: String = ""
var dialogue_open: bool = false

var _nearby_id: String = ""
var _lines: Array[String] = []
var _line_idx: int = 0
var _cur_speaker: String = ""
var _prev_sitting: bool = false
var _met_mae: bool = false
var _linger: float = 0.0
var _near_cart: bool = false
var _reactions: Dictionary = {} # npc id -> clue id -> {self_talk} or {talk_option: {prompt, lines}}
var _talking_to: String = ""
var _topics: Array[String] = [] # Clue ids offered right now
var _asked: Dictionary = {} # "npc/clue" -> true, this session only


func setup(w: CozyWorldBuilder, p: CozyPlayer, a: CozyAmbience, act: CozyActivities) -> void:
	world = w
	player = p
	ambience = a
	activities = act
	_reactions = _load_reactions()


func get_clue_count() -> int:
	return found_clues.size()


func get_vista_count() -> int:
	return seen_vistas.size()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return

	if dialogue_open:
		# The card owns the keyboard, so [E] cannot also board a canoe or sit on a bench
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_E or ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER:
			_advance_dialogue()
		elif ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
			choose_topic(ke.keycode - KEY_1)
		elif ke.keycode == KEY_ESCAPE:
			_close_dialogue()
		return

	# The HUD shows the activity prompt first, so [E] follows the same order
	if ke.keycode == KEY_E and _nearby_id != "" and not player.external_control and activities.prompt_text == "":
		get_viewport().set_input_as_handled()
		_trigger_interact(_nearby_id)


func _process(delta: float) -> void:
	if not world or not player:
		return

	_notice_culvert(delta)
	_hear_cart()

	# Auto-record postcard sketch the moment player sits on a scenic vista bench
	if player.is_sitting and not _prev_sitting and player.active_bench_label != "":
		_record_vista(player.active_bench_label)
	_prev_sitting = player.is_sitting

	if dialogue_open or player.external_control:
		prompt_text = ""
		return

	_update_proximity()


## Standing still on the drained bed in front of the marks is enough. Leaving resets it.
func _notice_culvert(delta: float) -> void:
	var pp: Vector3 = player.global_position
	var there: bool = world.is_tally_exposed() and pp.y < CozyWorldBuilder.WATER_FULL and pp.distance_to(world.culvert_pos) < 2.8
	if not there:
		_linger = 0.0
		return
	if _linger >= CULVERT_LINGER or player.external_control or player.velocity.length() > 0.4:
		return
	_linger += delta
	if _linger >= CULVERT_LINGER:
		if ambience:
			ambience.play_scrape(world.culvert_pos)
		if _discover_clue("culvert_tally"):
			# A passing thought, not a talk card: he is free to keep walking
			emit_signal("toast_emitted", _self_talk("culvert_tally"))


func _hear_cart() -> void:
	var d: float = player.global_position.distance_to(world.night_cart_pos)
	if not world.is_night_mood() or d > 11.0:
		_near_cart = false
	elif d < 7.5 and not _near_cart:
		_near_cart = true
		if ambience:
			ambience.play_creak(world.night_cart_pos)


func _update_proximity() -> void:
	_nearby_id = ""
	prompt_text = ""
	var pp: Vector3 = player.global_position

	# 1) Things worth a closer look. The prompt never says what they are, and the culvert has none.
	if pp.distance_to(world.spout_pos) < 3.6:
		_nearby_id = "estate_spout"
	elif pp.distance_to(world.night_cart_pos) < 4.2:
		_nearby_id = "night_cart" if world.is_night_mood() else "ruts"
	if _nearby_id != "":
		prompt_text = "[E] Look closer"
		return

	# 2) Market landing: people stand close together here, so the nearest one wins
	var market: Dictionary = {"mae_srey": world.npc_mae_pos, "cloth_dyer": world.npc_dyer_pos, "lamp_maker": world.npc_lampwright_pos}
	var best: float = 3.4
	for id: String in market:
		var d: float = pp.distance_to(market[id])
		if d < best:
			best = d
			_nearby_id = id
	if _nearby_id != "":
		prompt_text = _market_prompt(_nearby_id)
		return

	# 3) Friendly short-line NPCs
	if pp.distance_to(world.npc_pheap_pos) < 3.6:
		_nearby_id = "pheap"
		prompt_text = "[E] Talk to Pheap"
		return
	if pp.distance_to(world.npc_tasom_pos) < 3.4:
		_nearby_id = "ta_som"
		prompt_text = "[E] Talk to Ta Som"
		return


## Next catch to hand over, or "" if there is none. Mae gets dishes she has not cooked yet;
## stalls get fish she has already cooked. Nobody but Mae wants the sandal.
func _pick_catch(for_mae: bool) -> String:
	var fallback: String = ""
	for item in activities.basket:
		if item == SANDAL:
			if for_mae:
				return item
			continue
		if cooked_dishes.has(item) != for_mae:
			return item
		if fallback == "":
			fallback = item
	return fallback


func _next_dye() -> Dictionary:
	return SCARF_DYES[scarf_trades % SCARF_DYES.size()]


func _next_tint() -> Dictionary:
	return LANTERN_TINTS[lantern_trades % LANTERN_TINTS.size()]


func _market_prompt(id: String) -> String:
	var item: String = _pick_catch(id == "mae_srey")
	match id:
		"mae_srey":
			if not _met_mae or item == "":
				return "[E] Talk to Mae Srey"
			if item == SANDAL:
				return "[E] Show Mae Srey the sandal"
			return "[E] Cook %s with Mae Srey" % item
		"cloth_dyer":
			return "[E] Talk to the cloth dyer" if item == "" else "[E] Trade %s for a %s scarf" % [item, _next_dye()["name"]]
		_:
			return "[E] Talk to the lamp maker" if item == "" else "[E] Trade %s for %s lanterns" % [item, _next_tint()["name"]]


func _cook_with_mae(item: String) -> void:
	activities.take_from_basket(item)
	if item == SANDAL:
		_start_dialogue("Mae Srey", ["Chenda's sandal! She swore a crocodile took it.", "I'll dry it by the fire. Say nothing, I want to see her face."])
		return
	world.spawn_hearth_steam()
	if ambience:
		ambience.play_chime(0.84)
	var dish: Dictionary = DISHES[item]
	if not cooked_dishes.has(item):
		cooked_dishes.append(item)
		emit_signal("toast_emitted", "New supper in the notebook — %s" % dish["dish"])
		emit_signal("notebook_changed")
	_start_dialogue("Mae Srey", [dish["line"]])


func _trade_scarf(item: String) -> void:
	var dye: Dictionary = _next_dye()
	scarf_trades += 1
	activities.take_from_basket(item)
	player.set_scarf_color(dye["color"])
	if ambience:
		ambience.play_chime(1.12)
	_start_dialogue("Cloth Dyer", ["A fair fish for a fair cloth. There, %s suits you." % dye["name"]])


func _trade_lantern(item: String) -> void:
	var tint: Dictionary = _next_tint()
	lantern_trades += 1
	activities.take_from_basket(item)
	world.released_lantern_color = tint["color"]
	if ambience:
		ambience.play_chime(1.25)
	_start_dialogue("Lamp Maker", ["Thin paper, %s. Set them down at the shrine steps after dusk." % tint["name"]])


func _trigger_interact(id: String) -> void:
	_talking_to = id
	var item: String = _pick_catch(id == "mae_srey")
	if id == "mae_srey" and _met_mae and item != "":
		_cook_with_mae(item)
		return
	if id == "cloth_dyer" and item != "":
		_trade_scarf(item)
		return
	if id == "lamp_maker" and item != "":
		_trade_lantern(item)
		return
	match id:
		"cloth_dyer":
			_start_dialogue("Cloth Dyer", ["That scarf has seen a few seasons. Bring me a fish and I'll dye it fresh."])
		"lamp_maker":
			_start_dialogue("Lamp Maker", ["Everyone floats the same gold lantern. One fish, and yours will be a colour of its own."])
		"mae_srey":
			_met_mae = true
			_start_dialogue("Mae Srey", [
				"Morning, Rith. Rest by the hearth whenever the road gets noisy.",
				"If you catch a bright fish off the pier, bring it here. The fire is always lit.",
				"Funny how the estate trees stay green while everyone else waits for rain, isn't it?"
			])
		"pheap":
			if world.is_water_full():
				_start_dialogue("Pheap", [
					"Hear that? The rice is drinking again. Good work at the sluice, engineer.",
					"Days like this make it feel like the city can breathe."
				])
			else:
				_start_dialogue("Pheap", [
					"My clay is cracking already... though I suppose low water lets you walk the canal beds.",
					"If you ever peek along the East bank when it drains, tell me where our water goes."
				])
		"ta_som":
			_start_dialogue("Ta Som", [
				"The lotus pond listens better than the clerks ever do.",
				"Release a lantern from the steps when dusk settles [T]. Watch where the current bends."
			])
		"estate_spout":
			var first: bool = _discover_clue("estate_spout")
			_start_dialogue("Rith", [_self_talk("estate_spout") if first else "This stone has not been dry in a long time."])
		"night_cart":
			var first: bool = _discover_clue("night_cart")
			_start_dialogue("Rith", [_self_talk("night_cart") if first else "Still here. Still nobody with it."])
		"ruts":
			_start_dialogue("Rith", [
				"Narrow wheels, pressed deep. The load was heavy.",
				"The ruts just stop. The grass is flat, and there is nothing on it."
			])


## Returns true the first time only.
func _discover_clue(key: String) -> bool:
	if found_clues.has(key):
		return false
	found_clues.append(key)
	if ambience:
		ambience.play_chime(0.75)
	emit_signal("toast_emitted", "Rith writes something down")
	emit_signal("notebook_changed")
	return true


# --- Follow-up talk about what Rith has noticed ---

func _load_reactions() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(REACTIONS_PATH))
	if data is Dictionary:
		return data
	push_error("Cozy Slice: cannot read %s" % REACTIONS_PATH) # Everyone still talks, only without follow-ups
	return {}


func _self_talk(clue: String) -> String:
	return _reactions.get("rith", {}).get(clue, {}).get("self_talk", "...")


func _talk_option(clue: String) -> Dictionary:
	return _reactions.get(_talking_to, {}).get(clue, {}).get("talk_option", {})


func choose_topic(index: int) -> void:
	if index < 0 or index >= _topics.size():
		return
	var clue: String = _topics[index]
	_asked["%s/%s" % [_talking_to, clue]] = true
	var lines: Array[String] = []
	lines.assign(_talk_option(clue)["lines"])
	_start_dialogue(_cur_speaker, lines)


## Shows the current line. Under the last one, adds a choice for each clue already found.
func _show_line() -> void:
	emit_signal("dialogue_changed", _cur_speaker, _lines[_line_idx])
	_topics.clear()
	var shown: Array[Dictionary] = []
	if _line_idx == _lines.size() - 1:
		for clue in found_clues:
			var option: Dictionary = _talk_option(clue)
			if not option.is_empty():
				_topics.append(clue)
				shown.append({"text": option["prompt"], "asked": _asked.has("%s/%s" % [_talking_to, clue])})
	emit_signal("topics_changed", shown)


func _record_vista(label: String) -> void:
	if seen_vistas.has(label):
		return
	seen_vistas.append(label)
	if ambience:
		ambience.play_chime(1.38)
	emit_signal("toast_emitted", "Postcard sketch saved — %s" % label)
	emit_signal("notebook_changed")


func _start_dialogue(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	dialogue_open = true
	player.external_control = true
	_cur_speaker = speaker
	_lines = lines
	_line_idx = 0
	_show_line()


func _advance_dialogue() -> void:
	_line_idx += 1
	if _line_idx >= _lines.size():
		_close_dialogue()
		return
	_show_line()


func _close_dialogue() -> void:
	dialogue_open = false
	player.external_control = false
	_cur_speaker = ""
	_lines = [] # Not clear(): the array belongs to whoever started the talk
	_talking_to = ""
	_topics.clear()
	emit_signal("dialogue_changed", "", "")
