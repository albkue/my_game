extends CanvasLayer
## Top-left time display ("Act 1: Low Water · Day 3 of 10 · Afternoon · Waxing crescent · 26 nights"), the act's
## risk meter (top right, only when data/acts.json says "show") and the end-of-act screen with a summary of what
## the player did (useful for play-testing). What the act is called, how its meter reads and what the summary
## says all come from data/acts.json.

signal back_to_title
signal continue_pressed  # the end screen's button into the next act (acts.json "next_act")

const END_BACKDROP := "res://art/ai/end_moat.png"
const MOON_CYCLE := 29  # nights from one new moon to the next, as the dial counts them

var time_label: Label
var risk_label: Label
var controls_label: Label  # the always-on controls line (acts.json "hud": {"controls": false} hides it)
var caption_label: Label  # a short line of someone's voice that never blocks input
var glyph_box: PanelContainer  # the one button picture a tutorial may show at a time
var saved_mark_label: Label
var _card: ColorRect  # the title card at the end of Act 0
var _card_label: Label
var _card_caption: Label
var _glyph_verb := ""
var goal_label: Label
var hint_label: Label
var _toasts: Array[String] = []
var _toasting := false
var back_button: Button
var end_panel: PanelContainer
var continue_button: Button
var end_backdrop: TextureRect
var _end_label: Label
var toast_label: Label
var fade: ColorRect
var _fade_label: Label
var _shown_day := 0


func _ready() -> void:
	layer = 5
	time_label = Label.new()
	time_label.position = Vector2(14, 10)
	time_label.add_theme_color_override("font_outline_color", Color.BLACK)
	time_label.add_theme_constant_override("outline_size", 6)
	add_child(time_label)
	risk_label = Label.new()  # the act's risk meter, off unless acts.json shows it
	risk_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	risk_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	risk_label.position += Vector2(-14, 10)
	risk_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	risk_label.add_theme_color_override("font_outline_color", Color.BLACK)
	risk_label.add_theme_constant_override("outline_size", 6)
	add_child(risk_label)

	# Controls, always on screen for the play-test (first-time players); not in Act 0.
	var controls := Label.new()
	controls_label = controls
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.position += Vector2(14, -34)
	controls.modulate.a = 0.75
	controls.add_theme_font_size_override("font_size", 14)
	controls.add_theme_color_override("font_outline_color", Color.BLACK)
	controls.add_theme_constant_override("outline_size", 5)
	add_child(controls)
	goal_label = Label.new()
	goal_label.position = Vector2(14, 36)
	goal_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.6))
	goal_label.add_theme_color_override("font_outline_color", Color.BLACK)
	goal_label.add_theme_constant_override("outline_size", 6)
	add_child(goal_label)
	hint_label = Label.new()  # how to do the goal, so first-time players are never lost
	hint_label.position = Vector2(14, 62)
	hint_label.size = Vector2(620, 0)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hint_label.add_theme_constant_override("outline_size", 5)
	hint_label.modulate.a = 0.85
	add_child(hint_label)

	end_backdrop = TextureRect.new()  # the moat at dusk, behind the end-of-act summary
	end_backdrop.texture = load(END_BACKDROP)
	end_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	end_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	end_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_backdrop.hide()
	add_child(end_backdrop)

	end_panel = PanelContainer.new()
	end_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)  # leaves the painting visible
	end_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	end_panel.offset_right = -36
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	end_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	_end_label = Label.new()
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_end_label)
	continue_button = Button.new()
	continue_button.pressed.connect(continue_pressed.emit)
	continue_button.hide()
	column.add_child(continue_button)
	back_button = Button.new()
	back_button.text = tr("Back to title")
	back_button.pressed.connect(back_to_title.emit)
	column.add_child(back_button)
	end_panel.hide()
	add_child(end_panel)

	toast_label = Label.new()
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.position.y = 44
	toast_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	toast_label.add_theme_constant_override("outline_size", 6)
	toast_label.modulate.a = 0.0
	add_child(toast_label)

	# Full-screen fade with the new day's number, when a night ends.
	fade = ColorRect.new()
	fade.color = Color(0.03, 0.03, 0.05)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	_fade_label = Label.new()
	_fade_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade_label.add_theme_font_size_override("font_size", 40)
	_fade_label.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
	fade.add_child(_fade_label)
	add_child(fade)
	move_child(fade, 0)

	caption_label = Label.new()
	caption_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	caption_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caption_label.position.y = 84
	caption_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.8))
	caption_label.add_theme_color_override("font_outline_color", Color.BLACK)
	caption_label.add_theme_constant_override("outline_size", 6)
	caption_label.modulate.a = 0.0
	add_child(caption_label)
	saved_mark_label = Label.new()  # a small quill, no words (Prompt Policy, 17)
	saved_mark_label.text = "✒"
	saved_mark_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	saved_mark_label.position += Vector2(-44, -44)
	saved_mark_label.modulate.a = 0.0
	add_child(saved_mark_label)
	glyph_box = PanelContainer.new()
	glyph_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	glyph_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	glyph_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	glyph_box.offset_bottom = -150
	glyph_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph_box.hide()
	add_child(glyph_box)
	_card = ColorRect.new()
	_card.color = Color.BLACK
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.modulate.a = 0.0
	var card_column := VBoxContainer.new()
	card_column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card_column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card_column.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card_label = Label.new()
	_card_label.add_theme_font_size_override("font_size", 56)
	_card_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_column.add_child(_card_label)
	_card_caption = Label.new()
	_card_caption.add_theme_font_size_override("font_size", 22)
	_card_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card_column.add_child(_card_caption)
	_card.add_child(card_column)
	add_child(_card)
	Controls.device_changed.connect(_on_device_changed)
	Tutorial.glyph_changed.connect(set_glyph)
	Tutorial.goal_changed.connect(refresh)
	Tutorial.beat_changed.connect(_on_story_changed)

	_shown_day = GameState.day
	GameState.time_changed.connect(_on_time_changed)
	GameState.flag_changed.connect(_on_story_changed)
	GameState.card_added.connect(_on_story_changed)
	refresh()


func _on_time_changed(day: int, _phase: int) -> void:
	refresh()
	if day != _shown_day and not GameState.is_act_over():
		_shown_day = day
		_fade_label.text = tr("Day %d") % day
		Sfx.play("day")
		var tween := create_tween()
		tween.tween_property(fade, "modulate:a", 1.0, 0.3)
		tween.tween_interval(0.7)
		tween.tween_property(fade, "modulate:a", 0.0, 0.6)


## Fades the screen to black and back, without a label (boat trips and other jumps).
func fade_out() -> void:
	_fade_label.text = ""
	await create_tween().tween_property(fade, "modulate:a", 1.0, 0.3).finished


func fade_in() -> void:
	await create_tween().tween_property(fade, "modulate:a", 0.0, 0.4).finished


func _on_story_changed(_a: Variant = null, _b: Variant = null) -> void:
	refresh()


## Which lines the act draws (data/acts.json "hud"; all by default).
func _hud_on(part: String) -> bool:
	return GameState.act_info().get("hud", {}).get(part, true)


func _on_device_changed(_device: String) -> void:
	refresh()
	set_glyph(_glyph_verb)


func refresh() -> void:
	controls_label.visible = _hud_on("controls")
	controls_label.text = tr("%s walk  ·  Q/R or right-drag turn  ·  wheel zoom  ·  %s talk/use  ·  %s journal") % [
		"WASD" if Controls.last_device == "keyboard" else tr("Left stick"), Controls.glyph("interact"), Controls.glyph("journal")]
	var goal := Journal.current_goal()
	if Tutorial.is_active():
		goal = Tutorial.beat().get("goal", {})  # Act 0 shows a goal only where a beat's ladder says so
	var goal_on := _hud_on("goal") or (Tutorial.is_active() and Tutorial.has_goal_line())
	goal_label.text = "" if not goal_on or goal.is_empty() or GameState.is_act_over() else tr("Goal: %s   (%s: journal)") % [tr(goal["text"]), Controls.glyph("journal")]
	hint_label.text = "" if goal_label.text == "" or not Journal.guidance else tr(goal["hint"])
	var meter: Dictionary = GameState.act_info().get("risk_meter", {})
	risk_label.text = ""
	if meter.get("show", false) and _hud_on("risk") and not GameState.is_act_over():
		risk_label.text = "%s: %d / %d" % [tr(meter["label"]), GameState.get_flag(meter["flag"]), GameState.flag_max(meter["flag"])]
	time_label.visible = _hud_on("time")
	if GameState.is_act_over():
		time_label.text = "Act %d: %s · the days are over" % [GameState.act, tr(GameState.act_name())]
		return
	time_label.text = "Act %d: %s · Day %d of %d · %s" % [
		GameState.act, tr(GameState.act_name()), GameState.day, GameState.days_in_act(), tr(GameState.phase_name())]
	var moon := _moon_label()
	if moon != "":
		time_label.text += " · " + moon


## The moon dial (vault: Gameplay Improvements): one dial for the whole story, counting nights to the
## new moon of the attack. data/acts.json "moon_nights" is the number of nights left on day 1 of the act.
func _moon_label() -> String:
	var info := GameState.act_info()
	if not info.has("moon_nights"):
		return ""
	var left: int = int(info["moon_nights"]) - (GameState.day - 1)
	if left <= 0:
		return tr("New moon")
	var age: int = MOON_CYCLE - left  # nights since the last new moon
	var phase_name := tr("Waning crescent")
	if left == 1:
		phase_name = tr("New moon eve")
	elif age < 2:
		phase_name = tr("New moon")
	elif age < 7:
		phase_name = tr("Waxing crescent")
	elif age < 11:
		phase_name = tr("First quarter")
	elif age < 18:
		phase_name = tr("Full moon")
	elif age < 22:
		phase_name = tr("Waning moon")
	return "%s · %s" % [phase_name, tr("%d nights") % left]


func show_act_end() -> void:
	var lines: Array[String] = [tr("End of Act %d: %s") % [GameState.act, tr(GameState.act_name())], ""]
	for entry: Dictionary in GameState.act_info().get("summary", []):
		if entry.has("if") and not GameState.check(entry["if"]):
			continue
		var text := _fill(tr(entry["text"]))
		if entry.get("append", false) and lines.size() > 2:
			lines[-1] += " " + text
		else:
			lines.append(text)
	_end_label.text = "\n".join(lines)
	end_backdrop.show()
	end_panel.show()
	var next_act: int = int(GameState.act_info().get("next_act", -1))
	continue_button.visible = next_act >= 0 and GameState.act_info(next_act).has("scene")
	if continue_button.visible:
		continue_button.text = tr("Continue: Act %d, %s") % [next_act, tr(GameState.act_info(next_act)["name"])]
		continue_button.grab_focus()
	else:
		back_button.grab_focus()


## Fills the {placeholders} of a summary line: {flag}, {max:flag}, {clues_found}, {clues_total}, {water:point}.
func _fill(text: String) -> String:
	var clues := Board.clue_count()
	var pattern := RegEx.create_from_string("\\{([^}]+)\\}")
	var result := text
	for found: RegExMatch in pattern.search_all(text):
		var key := found.get_string(1)
		var value := ""
		if key == "clues_found":
			value = str(clues.x)
		elif key == "clues_total":
			value = str(clues.y)
		elif key.begins_with("max:"):
			value = str(GameState.flag_max(key.substr(4)))
		elif key.begins_with("water:"):
			value = str(Water.level(key.substr(6)))
		else:
			value = tr(str(GameState.get_flag(key)))
		result = result.replace(found.get_string(), value)
	return result


## A line in someone's voice at the top of the screen for a few seconds. It never blocks input.
func caption(speaker: String, text: String) -> void:
	caption_label.text = "%s: %s" % [tr(speaker), tr(text)] if speaker != "" else tr(text)
	var tween := create_tween()
	caption_label.modulate.a = 1.0
	tween.tween_interval(3.2)
	tween.tween_property(caption_label, "modulate:a", 0.0, 0.6)


## The quill mark after a checkpoint, for the first three saves of Act 0 only.
func saved_mark() -> void:
	var counts: Dictionary = GameState.systems.get_or_add("tutorial", {"shown": [], "counts": {}})["counts"]
	if not Tutorial.is_active() or int(counts.get("saved_mark", 0)) >= 3:
		return
	counts["saved_mark"] = int(counts.get("saved_mark", 0)) + 1
	saved_mark_label.modulate.a = 1.0
	create_tween().tween_property(saved_mark_label, "modulate:a", 0.0, 2.0)


## One button picture, shaped so it works without reading: key caps for the keyboard, a stick or a
## button for a pad. verb: "move", "look", "journal" ("" hides it). Only one is shown at a time.
func set_glyph(verb: String) -> void:
	_glyph_verb = verb
	for child in glyph_box.get_children():
		glyph_box.remove_child(child)
		child.queue_free()
	glyph_box.visible = verb != ""
	if verb == "":
		return
	var row := HBoxContainer.new()
	var caps: Array[String] = []
	if Controls.last_device == "pad":
		caps.assign({"move": ["◉ L"], "look": ["◉ R"], "journal": [Controls.glyph("journal")]}[verb])
	else:
		caps.assign({"move": ["W", "A", "S", "D"], "look": ["Q", "R"], "journal": [Controls.glyph("journal")]}[verb])
	for cap in caps:
		var key := PanelContainer.new()
		var label := Label.new()
		label.text = cap
		label.custom_minimum_size = Vector2(34, 34)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_child(label)
		row.add_child(key)
	glyph_box.add_child(row)


## The title card between acts: black, the name, a caption, then (the caller changes the scene).
func title_card(card: String, caption_text: String) -> void:
	var quick := DisplayServer.get_name() == "headless"
	_card_label.text = tr(card)
	_card_caption.text = tr(caption_text)
	var tween := create_tween()
	tween.tween_property(_card, "modulate:a", 1.0, 0.05 if quick else 1.2)
	tween.tween_interval(0.05 if quick else 3.5)
	await tween.finished


## Takes the title card away again (a part of the night: the card shows, then the screen opens).
func clear_title_card() -> void:
	var quick := DisplayServer.get_name() == "headless"
	await create_tween().tween_property(_card, "modulate:a", 0.0, 0.05 if quick else 0.8).finished


## Adds a line under the end-of-act summary (for example where the play-test log was saved).
func add_end_note(text: String) -> void:
	_end_label.text += "\n\n" + text


## Short notice at the top of the screen, e.g. "New clue: Night carts". Notices queue up, so two at
## once are shown one after the other.
func toast(text: String) -> void:
	_toasts.append(text)
	if not _toasting:
		_next_toast()


func _next_toast() -> void:
	if _toasts.is_empty():
		_toasting = false
		return
	_toasting = true
	toast_label.text = _toasts.pop_front()
	toast_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(_next_toast)
