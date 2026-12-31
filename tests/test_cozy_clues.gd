extends "res://tests/test_cozy_market.gd"
## Cozy Slice checks: the three quiet clues in each water and mood state, and the notebook spread.
## Reuses the helpers of test_cozy_market. Add "-- --shots=<folder>" (without --headless) for pictures.
## Run: Godot_console.exe --headless --path . --quit-after 8000 res://tests/test_cozy_clues.tscn


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	await get_tree().process_frame
	_s = load("res://scenes/cozy_slice/cozy_slice.tscn").instantiate()
	get_tree().root.add_child(_s)
	await _frames(5)
	var w: CozyWorldBuilder = _s.world
	var mys: CozyMystery = _s.mystery
	var book: CozyNotebook = _s.hud._notebook
	var cart: Node3D = w._night_cart_node

	# Notebook before anything is found
	await _key(KEY_J)
	_check(book.visible and book.ink.values().max() == 0.0, "an empty spread has no ink")
	await _shot("book_empty")
	await _key(KEY_J)

	# 1. Culvert, full canal: marks hidden, nothing to trigger from the bank
	_check(w._tally_mat.albedo_color.a == 0.0, "full water hides the marks")
	await _look(Vector3(28.2, 1.2, -5.2), Vector2(25.0, -6.4))
	await _wait(1.3)
	_check(mys.found_clues.is_empty(), "standing above the full culvert finds nothing")
	await _look(Vector3(20.6, 1.0, -7.4), Vector2(26.5, -6.4))
	await _shot("culvert_full")

	# Culvert, low canal: reached on foot from the inner bank
	w.toggle_water_level()
	await _wait(2.0)
	_check(w._tally_mat.albedo_color.a == 1.0 and w.is_tally_exposed(), "low water shows the marks")
	await _stand(Vector3(19.5, 1.4, -4.5))
	await _walk_to(Vector2(24.6, -5.9))
	_check(mys.found_clues.is_empty(), "walking up is not enough yet")
	_s.player._cam_yaw_target = -1.45
	_check(mys.prompt_text == "", "the culvert shows no prompt")
	await _wait(1.3)
	_check(mys.found_clues == ["culvert_tally"], "a second of standing still finds the marks (at %s)" % _s.player.global_position)
	_check(not mys.dialogue_open, "it does not interrupt the player")
	await _shot("culvert_low")

	# 2. Spout keeps running while the canal is low
	_check(_s.ambience.trickle.playing and _s.ambience.trickle.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "the spout trickles without a break")
	_check(_s.ambience.trickle.global_position.distance_to(w.spout_pos) < 0.1, "the sound comes from the spout")
	await _look(Vector3(27.9, 1.6, -2.3), Vector2(29.6, -4.2))
	_check(mys.prompt_text == "[E] Look closer", "the prompt does not name the spout (%s)" % mys.prompt_text)
	await _key(KEY_E)
	await _close()
	_check(mys.found_clues.has("estate_spout"), "looking at the spout is noted")
	_s.player._cam_dist_target = CozyPlayer.CAM_DIST_MIN
	await _look(Vector3(28.4, 1.6, -5.6), Vector2(30.2, -2.2))
	await _shot("spout_golden")

	# 3. Cart: ruts by day, cart after dusk
	_check(not cart.visible and not _blocked(w.night_cart_pos), "by day there is no cart to see or bump into")
	await _look(w.night_cart_pos + Vector3(-1.6, 0.4, 3.4), Vector2(30.6, 10.5))
	await _shot("ruts_day")
	await _key(KEY_E)
	_check(mys.dialogue_open and not mys.found_clues.has("night_cart"), "the ruts alone get a remark, not an entry")
	await _close()
	await _stand(Vector3(27.0, 1.3, 25.5))
	_s.mood_mgr.cycle_mood()
	await _wait(1.8)
	_check(cart.visible and _blocked(w.night_cart_pos), "at dusk the cart stands on the ruts")
	_check(not _s.ambience._creak.playing, "it is silent from afar")
	await _look(w.night_cart_pos + Vector3(-1.6, 0.4, 3.4), Vector2(30.6, 10.5))
	_check(_s.ambience._creak.playing, "it creaks when Rith comes near")
	await _shot("cart_dusk")
	_s.mood_mgr.cycle_mood()
	await _wait(1.8)
	await _shot("cart_night")
	await _key(KEY_E)
	await _close()
	_check(mys.found_clues.size() == 3, "the cart is noted at night")
	await _look(Vector3(27.9, 1.6, -2.3), Vector2(29.6, -4.2))
	_check(w._spout_glint.light_energy > 0.05 and w._spout_rings[0].material_override.albedo_color.a + w._spout_rings[1].material_override.albedo_color.a > 0.3, "ripples catch the moonlight")
	await _look(Vector3(28.4, 1.6, -5.6), Vector2(30.2, -2.2))
	await _shot("spout_night")
	_s.mood_mgr.cycle_mood()
	await _wait(2.0)
	_check(not cart.visible and not _blocked(w.night_cart_pos), "by morning the cart is gone")

	# 4. Notebook spread
	await _key(KEY_J)
	_check(book.ink["night_cart"] < 0.5, "new ink is not there at once")
	await _wait(1.9)
	_check(book.ink.values().min() == 1.0, "all three observations are inked on one spread")
	var text := _all_text(_s.hud)
	for id in CozyMystery.CLUES:
		_check(text.contains(CozyMystery.CLUES[id]), "caption of %s is on the page" % id)
	_check(not text.contains("/3") and not text.contains("/2") and not text.to_lower().contains("clue"), "no counters or the word clue in the interface")
	# The headless window is tiny, so compare with the project's default size
	var win := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	_check(book.size.x < win.x and book.size.y < win.y, "the spread %s fits a %s window" % [book.size, win])
	_check(book.get_global_rect().get_center().distance_to(_s.hud._root.size * 0.5) < 2.0, "the spread is centred")
	await _shot("book_full")

	await _key(KEY_J)
	await _check_unlocking()

	print("COZY CLUES: ", "FAILED" if _failed else "all checks passed")
	get_tree().quit(1 if _failed else 0)


## 5. World state, Rith's one-time line and the NPC choices, all through the adapters below.
## Expected texts come from the JSON file itself, not from the game's loaded copy.
func _check_unlocking() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/cozy_slice/clue_reactions.json"))
	var found: Array[String] = []
	_reset_slice_clues()
	await _set_water_state("full")
	await _set_mood("morning_mist")
	_check(not _is_clue_visible("culvert_tally") and _is_clue_visible("estate_spout"), "full: marks hidden, spout runs")
	_check(_is_ruts_visible() and not _is_night_cart_silhouette_visible(), "morning_mist: ruts, no cart")
	await _check_prompts(data, found)
	_check(await _inspect_clue("culvert_tally") == "", "full: the culvert gives nothing")
	_check(await _inspect_clue("night_cart") == "", "morning_mist: the ruts do not count as the cart")
	_check(_s.mystery.found_clues.is_empty(), "neither attempt unlocks a clue")

	await _set_water_state("low")
	_check(_is_clue_visible("culvert_tally") and _is_clue_visible("estate_spout"), "low: marks shown, spout still runs")
	await _check_inspect(data, found, "culvert_tally")

	await _set_mood("golden_afternoon")
	_check(_is_ruts_visible() and not _is_night_cart_silhouette_visible(), "golden_afternoon: ruts, no cart")
	await _check_inspect(data, found, "estate_spout")

	await _set_mood("dusk_lanterns")
	_check(_is_ruts_visible() and _is_night_cart_silhouette_visible() and _is_clue_visible("night_cart"), "dusk_lanterns: ruts and cart")
	await _check_inspect(data, found, "night_cart")

	await _set_mood("moonlit_night")
	_check(_is_ruts_visible() and _is_night_cart_silhouette_visible(), "moonlit_night: ruts and cart")
	_reset_slice_clues()
	found.clear()
	await _check_prompts(data, found)


func _check_inspect(data: Dictionary, found: Array[String], clue: String) -> void:
	var first: String = await _inspect_clue(clue)
	_check(first != "" and first == data["rith"][clue]["self_talk"], "%s: Rith says his line (%s)" % [clue, first])
	_check(await _inspect_clue(clue) == "", "%s: he does not repeat it" % clue)
	found.append(clue)
	await _check_prompts(data, found)


func _check_prompts(data: Dictionary, found: Array[String]) -> void:
	for npc: String in ["mae_srey", "ta_som", "cloth_dyer", "lamp_maker"]:
		var want: Array[String] = []
		for clue in found:
			want.append(data[npc][clue]["talk_option"]["prompt"])
		var got: Array[String] = await _get_npc_clue_prompts(npc)
		_check(got == want, "%s offers %d follow-ups after %s %s" % [npc, want.size(), found, "" if got == want else str(got)])


# --- Adapters: the only place that knows how the slice is built. Those that act on the game need `await`. ---

func _reset_slice_clues() -> void:
	_s.mystery.found_clues.clear()
	_s.mystery._asked.clear()
	_s.mystery._linger = 0.0
	for id: String in _s.hud._notebook.ink:
		_s.hud._notebook._set_ink(0.0, id)


## "full" or "low"; waits until the water has settled.
func _set_water_state(state: String) -> void:
	if _s.world.is_water_full() != (state == "full"):
		await _key(KEY_G)
		await _wait(2.0)


## Presses T until the named preset is active, then waits for the light to change.
func _set_mood(mood: String) -> void:
	for i in CozyMoodManager.PRESETS.size():
		if _s.mood_mgr.get_current_name().to_snake_case() == mood:
			break
		await _key(KEY_T)
	_check(_s.mood_mgr.get_current_name().to_snake_case() == mood, "mood is %s" % mood)
	await _wait(2.0)


func _is_clue_visible(clue_id: String) -> bool:
	match clue_id:
		"culvert_tally":
			return _s.world._tally_mat.albedo_color.a > 0.9
		"estate_spout":
			return _s.world.get_node("EstateSpout").is_visible_in_tree() and _s.ambience.trickle.playing
		"night_cart":
			return _is_night_cart_silhouette_visible()
	return false


func _is_ruts_visible() -> bool:
	var ruts: Node3D = _s.world.get_node("Phase3CharactersAndHooks/CartRuts")
	return ruts.is_visible_in_tree() and ruts.get_child_count() > 0


func _is_night_cart_silhouette_visible() -> bool:
	return _s.world._night_cart_node.is_visible_in_tree()


## Goes there and looks, as a player would. Returns Rith's self_talk if he said it, else "".
func _inspect_clue(clue_id: String) -> String:
	var line: String = _s.mystery._self_talk(clue_id)
	var heard: Array[String] = []
	var listen := func(speaker: String, text: String) -> void:
		if speaker == "Rith":
			heard.append(text)
	var overhear := func(text: String) -> void: heard.append(text)
	_s.mystery.dialogue_changed.connect(listen)
	_s.mystery.toast_emitted.connect(overhear)
	match clue_id:
		"culvert_tally": # No key: he stands still in front of it for a second
			await _stand(Vector3(19.5, 1.4, -4.5))
			await _stand(Vector3(24.6, -1.3, -5.9))
			await _wait(1.2)
		"estate_spout":
			await _stand(Vector3(27.9, 1.6, -2.3))
			await _key(KEY_E)
		"night_cart":
			await _stand(_s.world.night_cart_pos + Vector3(-1.6, 0.4, 3.4))
			await _key(KEY_E)
	await _close()
	_s.mystery.dialogue_changed.disconnect(listen)
	_s.mystery.toast_emitted.disconnect(overhear)
	return line if heard.has(line) else ""


## Talks to the NPC up to the last line and reads the choices off the talk card.
func _get_npc_clue_prompts(npc_id: String) -> Array[String]:
	var spots: Dictionary = {
		"mae_srey": _s.world.npc_mae_pos + Vector3(1.4, 0.3, 0.6),
		"ta_som": _s.world.npc_tasom_pos + Vector3(1.2, 0.4, 1.2),
		"cloth_dyer": _s.world.npc_dyer_pos + Vector3(-0.8, 0.3, 2.2),
		"lamp_maker": _s.world.npc_lampwright_pos + Vector3(1.0, 0.3, 2.0),
	}
	await _stand(spots[npc_id])
	await _key(KEY_E)
	_check(_s.mystery._talking_to == npc_id, "talking to %s" % npc_id)
	while _s.mystery._line_idx < _s.mystery._lines.size() - 1:
		await _key(KEY_SPACE)
	var prompts: Array[String] = []
	for b: Button in _s.hud._topic_box.get_children():
		prompts.append(b.text.substr(1).strip_edges()) # Drops the choice number
	await _key(KEY_ESCAPE)
	return prompts


## Stands at `pos` with the camera behind, looking toward `target`.
func _look(pos: Vector3, target: Vector2) -> void:
	var d: Vector2 = target - Vector2(pos.x, pos.z)
	_s.player._cam_yaw = atan2(-d.x, -d.y)
	_s.player._cam_yaw_target = _s.player._cam_yaw
	await _stand(pos)


func _blocked(pos: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = pos + Vector3(0.0, 0.72, 0.0)
	return not _s.get_world_3d().direct_space_state.intersect_point(q).is_empty()


func _all_text(node: Node) -> String:
	var out: String = node.text + "\n" if node is Label else ""
	for c in node.get_children():
		out += _all_text(c)
	return out
