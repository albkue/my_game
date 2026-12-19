extends CanvasLayer
## Top-left time display ("Act 1: Low Water · Day 3 of 10 · Afternoon") and the end-of-act screen
## with a summary of what Rith did (useful for play-testing).

signal back_to_title

const END_BACKDROP := "res://art/ai/end_moat.png"

const LEDGER_TEXT := {
	"hidden": "You gave the ledger to Lord Virendra.",
	"kept": "You kept the ledger hidden.",
	"passed": "You gave the ledger to Bopha, for Minister Sankara.",
	"missed": "You never put the ledger together.",
}
const DARA_TEXT := {
	"silent": "Dara kept writing the false numbers.",
	"fled": "Dara ran to Lord Virendra.",
	"witness": "Dara is hiding with the gate crew, ready to speak.",
	"missing": "Dara has disappeared.",
}

const HIDDEN_TEXT := {
	"none": "You carried it away with you.",
	"ta_som": "It is with Ta Som.",
	"mae_srey": "It is with Mae Srey.",
	"room": "It is under your floor board.",
	"lost": "Someone found it under your floor board and took it.",
}

var time_label: Label
var goal_label: Label
var hint_label: Label
var _toasts: Array[String] = []
var _toasting := false
var back_button: Button
var end_panel: PanelContainer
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

	# Controls, always on screen for the play-test (first-time players).
	var controls := Label.new()
	controls.text = tr("WASD walk  ·  Q/R or right-drag turn  ·  wheel zoom  ·  E talk/use  ·  J journal")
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


func refresh() -> void:
	var goal := Journal.current_goal()
	goal_label.text = "" if goal.is_empty() or GameState.is_act_over() else tr("Goal: %s   (J: journal)") % tr(goal["text"])
	hint_label.text = "" if goal_label.text == "" or not Journal.guidance else tr(goal["hint"])
	if GameState.is_act_over():
		time_label.text = "Act %d: %s · the days are over" % [GameState.act, tr(GameState.act_name())]
		return
	time_label.text = "Act %d: %s · Day %d of %d · %s · %s" % [
		GameState.act, tr(GameState.act_name()), GameState.day, GameState.days_in_act(),
		tr(GameState.phase_name()), _moon_label(GameState.day, GameState.days_in_act())]


func _moon_label(day: int, total: int) -> String:
	var frac := float(day) / maxf(float(total), 1.0)
	if day >= total:
		return tr("New moon eve")
	if frac >= 0.7:
		return tr("Waning crescent")
	if frac >= 0.4:
		return tr("Waning moon")
	return tr("Dry season")


func show_act_end() -> void:
	var ledger: String = tr(LEDGER_TEXT[GameState.get_flag("ledger_state")])
	var strength: String = GameState.get_flag("ledger_strength")
	if strength != "none":
		ledger += " (%s)" % tr(strength)
	if GameState.get_flag("ledger_state") == "kept":
		ledger += " " + tr(HIDDEN_TEXT[GameState.get_flag("ledger_hidden_with")])
	var clues := Board.clue_count()
	var lines: Array[String] = [
		tr("End of Act %d: %s") % [GameState.act, tr(GameState.act_name())],
		"",
		ledger,
		tr(DARA_TEXT[GameState.get_flag("dara_state")]),
		tr("You signed Lord Virendra's record.") if GameState.get_flag("rith_signed") else tr("You did not sign the record."),
		tr("Lord Virendra's suspicion: %d of %d") % [GameState.get_flag("virendra_suspicion"), GameState.flag_max("virendra_suspicion")],
		tr("Clues found: %d of %d") % [clues.x, clues.y],
		tr("Water at the end: town %d, field %d, moat %d") % [Water.level("town"), Water.level("field"), Water.level("moat")],
		"",
		tr("The prototype ends here. Act 2 is not built yet."),
	]
	if GameState.get_flag("virendra_suspicion") >= GameState.flag_max("virendra_suspicion"):
		lines.insert(4, tr("Lord Virendra had you sent away from the city."))
	_end_label.text = "\n".join(lines)
	end_backdrop.show()
	end_panel.show()
	back_button.grab_focus()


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
