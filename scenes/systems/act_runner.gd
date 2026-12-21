extends Node
## Runs an act inside any district scene: what happens after the player uses something (time, due
## story events, the end of the act), the play-test log, autosave and the journal key.
## A district scene builds its world, creates one ActRunner, hands it the player, the panels and
## itself as `world`, and connects every Interactable's `activated` signal to `activate`.
## `world` must have `run_action(thing: Node) -> Dictionary` (a coroutine) for the actions that
## belong to its own systems (gates, measuring, boats ...); it returns {"time": phases, "sleep": bool}.
## Dialogue, the board and the journal are the same in every act and are handled here.

signal act_finished(next_act: int)  # the act's end card has been shown and the next act has begun

const PLAYTEST_DIR := "user://playtest"
const DialogueBox := preload("res://scenes/ui/dialogue_box.gd")

var player: CharacterBody3D
var dialogue_box: CanvasLayer
var hud: CanvasLayer
var board_panel: CanvasLayer
var journal_panel: CanvasLayer
var world: Node
var pause_panel: CanvasLayer
var _queue: Array[Dictionary] = []  # effects the tutorial asked for that need the player's attention
var _busy := false


## Hands the runner the player; it then listens to the player and the Act 0 director.
func connect_systems() -> void:
	player.hands_full.connect(_on_hands_full)
	Tutorial.effect_requested.connect(on_effect)
	Carry.received.connect(_on_item_received)
	if pause_panel != null and pause_panel.has_signal("closed"):
		pause_panel.closed.connect(_on_pause_closed)


func _on_pause_closed() -> void:
	if not GameState.is_act_over():
		player.frozen = false


## "Received: <item>" the first time a person hands something over (Prompt Policy, 12).
func _on_item_received(item_id: String) -> void:
	if Tutorial.is_active() and not Tutorial.has_shown("received"):
		Tutorial.mark_used("received")
		hud.toast(tr("Received: %s") % tr(Carry.item(item_id)["name"]))


func _on_hands_full() -> void:
	hud.caption("", "My hands are full.")


## The player used a person or an object: do it, let time pass, then run the story.
func activate(thing: Node) -> void:
	player.frozen = true
	Tutorial.report("interacted", thing.id)
	# Play-test record of what the player did and when; saved with the game, so it spans sessions.
	GameState.systems.get_or_add("playtest", {"actions": []})["actions"].append(
		{"day": GameState.day, "phase": GameState.phase_name(), "used": thing.display_name, "t": Tutorial.elapsed()})
	var result := {"time": 0, "sleep": false}
	match thing.action:
		"":
			result = await dialogue_box.play(thing.dialogue_id)
		"board":
			Board.mark_opened()
			await board_panel.show_board()
		_:
			result = await world.run_action(thing)
	# Time passes only after the conversation, so the act never ends mid-sentence.
	if result["sleep"]:
		Tutorial.report("slept")
		GameState.sleep()
	else:
		GameState.spend_phases(result["time"])
	await run_story()


## Play every story event that is now due (late ones included), then end the act if the days are
## over. The player stays frozen until the last event has finished.
func run_story() -> void:
	Board.award_cards()  # clues that arrive by themselves after any action (data/clues: "award_if")
	var event := StoryDirector.take_next_due()
	while not event.is_empty():
		await _play_event(event)  # events take no extra time
		if event.get("ends_act", false):
			StoryDirector.skip_all()  # nothing else happens in this act
			GameState.end_act_now()
		event = StoryDirector.take_next_due()
	var on_end: Dictionary = GameState.act_info().get("on_end", {})
	if GameState.is_act_over() and not on_end.is_empty():
		await _finish_act(on_end)
		return
	if GameState.is_act_over():
		var ending: String = GameState.act_info().get("end_dialogue", "act%d_end" % GameState.act)
		if FileAccess.file_exists(DialogueBox.DIALOGUE_PATH % ending):
			await dialogue_box.play(ending)
		hud.show_act_end()  # the player stays frozen
		if SaveSystem.autosave_enabled:  # a real game, not a test or a tool
			hud.add_end_note(tr("Play-test log saved to: %s") % ProjectSettings.globalize_path(write_playtest_log()))
	else:
		if Board.nudge_due():
			Board.mark_nudged()
			await think(tr("Some of what I have found might fit together. The board is where I work that out."))
		player.frozen = false
	autosave()


## One story event: its dialogue, or its steps in order. A step is a dialogue and/or a scene of the district
## (`world.run_scene(id)`, for what needs the map: a dance, a teleport, a rule) and/or actions to run, and it
## is skipped when its "if" is false. data/events/act*.json: {"steps": [{"dialogue", "scene", "set", "if", "time"}]};
## "time": true charges the phases the dialogue's choices cost (Act 3's accident: carrying Mok to the healer).
func _play_event(event: Dictionary) -> void:
	var steps: Array = event.get("steps", [{"dialogue": event.get("dialogue", "")}])
	for step: Dictionary in steps:
		if step.has("if") and not GameState.check(step["if"]):
			continue
		if step.get("dialogue", "") != "":
			var result: Dictionary = await dialogue_box.play(step["dialogue"])
			if step.get("time", false):  # an event takes no time of its own; a step may ask for what a choice in it costs
				GameState.spend_phases(int(result["time"]))
		if step.has("scene"):
			await world.run_scene(step["scene"])
		for action: String in step.get("set", []):
			GameState.apply(action)


## Plays a list of steps (the same as an event's) outside the day cycle: the night's parts use it.
func play_steps(steps: Array) -> void:
	await _play_event({"steps": steps})


## Writes the finished run (outcome, flags, clues, water, what the player did) as JSON to
## user://playtest/, one file per run, for the M8 play-test. Returns the file's path.
func write_playtest_log() -> String:
	DirAccess.make_dir_recursive_absolute(PLAYTEST_DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := PLAYTEST_DIR.path_join("act%d_%s.json" % [GameState.act, stamp])
	var log := {
		"finished": Time.get_datetime_string_from_system(),
		"clues_found": Board.clue_count().x,
		"water_log": Water.log_entries(),
		"state": GameState.to_dict(),
	}
	if Tutorial.is_active():
		log["tutorial"] = Tutorial.log_block()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(log, "  "))
	return path


func autosave() -> void:
	GameState.systems["player"] = {"pos": [player.position.x, player.position.z]}  # in tiles
	SaveSystem.autosave()
	if SaveSystem.autosave_enabled:
		hud.saved_mark()


## One inner thought of the player's character, as a one-line dialogue.
func think(text: String) -> void:
	await dialogue_box.play_data({"nodes": {"start": {"speaker": GameState.hero_name(), "inner": true, "text": text}}})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and pause_panel != null and not pause_panel.active and not player.frozen:
		get_viewport().set_input_as_handled()
		player.frozen = true
		pause_panel.open()
		return
	if event.is_action_pressed("journal") and not player.frozen:
		get_viewport().set_input_as_handled()
		player.frozen = true
		Tutorial.report("journal_opened")
		await journal_panel.show_journal()
		player.frozen = false


## The act is over and has an end card (data/acts.json "on_end"): show it, begin the next act and, in a
## real game, open its scene. Tests only get the signal and the new state.
func _finish_act(on_end: Dictionary) -> void:
	await hud.title_card(on_end["card"], on_end["caption"])
	if SaveSystem.autosave_enabled:  # the prologue's own play-test log (act0_<date>.json)
		hud.add_end_note(tr("Play-test log saved to: %s") % ProjectSettings.globalize_path(write_playtest_log()))
	if Tutorial.is_active():
		Tutorial.act0_completed = true
		Tutorial.save_settings()
	begin_next_act(int(on_end["next_act"]))


## Starts the next act: the bag is emptied, the player goes where the next map says, the act's carry-over
## rules run (GameState.start_act) and, in a real game, its scene opens. Tests only get the signal and
## the new state. The end screen's Continue button calls it for acts with "next_act".
func begin_next_act(next_act := -1) -> void:
	if next_act < 0:
		next_act = int(GameState.act_info().get("next_act", -1))
	if next_act < 0:
		return
	Carry.clear()
	GameState.systems.erase("player")  # the next act starts where its map says
	GameState.start_act(next_act)
	if SaveSystem.autosave_enabled:
		SaveSystem.autosave()
	act_finished.emit(next_act)
	if SaveSystem.autosave_enabled:
		get_tree().change_scene_to_file(GameState.act_info(next_act)["scene"])


# ---------------------------------------------------------------- effects asked for by the Act 0 director

## Effects that only show something run at once; the others (a thought, a conversation, a fade) wait
## until the player is free, so they never cut into a conversation.
func on_effect(effect: Dictionary) -> void:
	for key in ["think", "dialogue", "teleport", "fade", "end_act"]:
		if effect.has(key):
			_queue.append(effect)
			return
	_run_effect(effect)


func _process(_delta: float) -> void:
	if _queue.is_empty() or _busy or player == null or player.frozen or dialogue_box.active:
		return
	_busy = true
	player.frozen = true
	while not _queue.is_empty():
		await _run_effect(_queue.pop_front())
	if not GameState.is_act_over():
		player.frozen = false
	_busy = false


func _run_effect(effect: Dictionary) -> void:
	if effect.has("caption"):
		hud.caption(effect["caption"].get("speaker", ""), effect["caption"]["text"])
	if effect.has("toast"):
		hud.toast(effect["toast"])
	if effect.has("sound"):
		Sfx.play(effect["sound"])
	if effect.has("pulse") and world.has_method("pulse"):
		world.pulse(effect["pulse"])
	if effect.has("think"):
		await think(effect["think"])
	if effect.has("dialogue"):
		await dialogue_box.play(effect["dialogue"])
	if effect.has("teleport") or effect.has("fade"):
		await hud.fade_out()
		if effect.has("teleport"):
			player.position = Tutorial.zone_position(effect["teleport"])
			player.snap_camera()
		await hud.fade_in()
	if effect.get("end_act", false):
		GameState.end_act_now()
		await run_story()
