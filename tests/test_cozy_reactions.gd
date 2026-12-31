extends "res://tests/test_cozy_market.gd"
## Cozy Slice checks: follow-up talk about clues Rith has noticed.
## Reuses the helpers of test_cozy_market. Add "-- --shots=<folder>" (without --headless) for pictures.
## Run: Godot_console.exe --headless --path . --quit-after 8000 res://tests/test_cozy_reactions.tscn

var _said: Array[String] = []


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
	var act: CozyActivities = _s.activities
	mys.toast_emitted.connect(func(m: String) -> void: _said.append(m))

	# 1. The data has a usable line for everyone and every clue
	for clue: String in CozyMystery.CLUES:
		_check(mys._self_talk(clue).length() > 3, "rith has a line for %s" % clue)
		for npc: String in ["mae_srey", "ta_som", "cloth_dyer", "lamp_maker"]:
			mys._talking_to = npc
			var o: Dictionary = mys._talk_option(clue)
			_check(o.get("prompt", "") != "" and not o.get("lines", []).is_empty(), "%s can answer about %s" % [npc, clue])
	mys._talking_to = ""

	# 2. Nothing noticed yet: talks are as before
	await _stand(w.npc_mae_pos + Vector3(1.4, 0.3, 0.6))
	await _key(KEY_E)
	await _key(KEY_SPACE)
	await _key(KEY_SPACE)
	_check(mys.dialogue_open and _choices().is_empty(), "without a clue the last line has no choices")
	await _key(KEY_1)
	_check(mys.dialogue_open and mys._line_idx == 2, "a number key does nothing then")
	await _close()

	# 3. Rith speaks once per clue. The culvert is a passing thought, the spout a card.
	w.toggle_water_level()
	await _wait(2.0)
	await _stand(Vector3(24.6, -1.3, -5.9))
	await _wait(1.3)
	var line: String = mys._self_talk("culvert_tally")
	_check(_said.count(line) == 1 and not mys.dialogue_open, "culvert line is said without stopping him")
	await _shot("rith_culvert")
	await _stand(Vector3(19.5, 1.4, -4.5))
	await _stand(Vector3(24.6, -1.3, -5.9))
	await _wait(1.3)
	_check(_said.count(line) == 1, "a second visit is silent")
	await _stand(Vector3(27.9, 1.6, -2.3))
	await _key(KEY_E)
	_check(mys._lines == [mys._self_talk("estate_spout")], "the spout gets his line")
	await _close()
	await _key(KEY_E)
	_check(mys._lines != [mys._self_talk("estate_spout")], "but only the first time")
	_check(_choices().is_empty(), "Rith gets no choices when alone")
	await _close()

	# 4. Ta Som: choices only for the two clues found, only under his last line
	await _stand(w.npc_tasom_pos + Vector3(1.2, 0.4, 1.2))
	_check(mys.prompt_text == "[E] Talk to Ta Som", "nothing shows before the talk (%s)" % mys.prompt_text)
	await _key(KEY_E)
	_check(_choices().is_empty(), "the greeting comes first")
	await _key(KEY_SPACE)
	_check(_choices().size() == 2 and not "".join(_choices()).contains(mys._reactions["ta_som"]["night_cart"]["talk_option"]["prompt"]), "two choices, and the cart is not among them")
	var card: Control = _s.hud._dialogue_panel
	_check(absf(card.size.x - 660.0) < 1.0 and card.size.y < 220.0, "the talk card keeps its shape (%s)" % card.size)
	await _shot("choices")
	await _key(KEY_1)
	_check(mys._lines[0] == mys._reactions["ta_som"]["culvert_tally"]["talk_option"]["lines"][0], "1 asks about the culvert")
	_check(mys._cur_speaker == "Ta Som", "Ta Som answers")
	await _key(KEY_SPACE)
	_check(_choices().size() == 2, "both choices stay after the answer")
	await _shot("choices_asked")
	(_s.hud._topic_box.get_child(1) as Button).pressed.emit()
	await _frames(2)
	_check(mys._lines[0] == mys._reactions["ta_som"]["estate_spout"]["talk_option"]["lines"][0], "clicking the second one works")
	await _key(KEY_1)
	_check(mys._lines[0] == mys._reactions["ta_som"]["culvert_tally"]["talk_option"]["lines"][0], "a question can be repeated")
	await _key(KEY_ESCAPE)
	_check(not mys.dialogue_open and not _s.player.external_control, "leaving works from anywhere")

	# 5. Cooking and trading happen first and take the same number of key presses as before
	act.basket.assign(["Silver Carp", "Golden Rasbora"])
	await _stand(w.npc_mae_pos + Vector3(1.4, 0.3, 0.6))
	await _key(KEY_E)
	_check(mys.cooked_dishes == ["Silver Carp"] and _choices().size() == 2, "Mae cooks, and can be asked")
	await _shot("cook_choices")
	await _key(KEY_SPACE)
	_check(not mys.dialogue_open, "one key still ends the cooking talk")
	await _stand(w.npc_dyer_pos + Vector3(-0.8, 0.3, 2.2))
	await _key(KEY_E)
	_check(act.basket.is_empty() and mys.scarf_trades == 1, "the dyer still trades")
	await _key(KEY_2)
	_check(act.basket.is_empty() and mys.scarf_trades == 1 and mys._lines[0] == mys._reactions["cloth_dyer"]["estate_spout"]["talk_option"]["lines"][0], "asking does not trade again")
	await _close()

	# 6. Pheap has no reactions and stays as he was
	await _stand(w.npc_pheap_pos + Vector3(1.0, 0.4, 1.0))
	await _key(KEY_E)
	await _key(KEY_SPACE)
	_check(mys.dialogue_open and _choices().is_empty(), "Pheap has no follow-ups")
	await _close()

	print("COZY REACTIONS: ", "FAILED" if _failed else "all checks passed")
	get_tree().quit(1 if _failed else 0)


func _choices() -> Array:
	return _s.hud._topic_box.get_children().map(func(b: Button) -> String: return b.text)
