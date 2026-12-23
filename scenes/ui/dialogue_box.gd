extends CanvasLayer
## Bottom-of-screen dialogue panel. `var result = await box.play("pheap_day2")` runs one dialogue
## to the end and returns {"time": phases used, "sleep": bool}.
## Continue: E, Enter or Space. Choose: Up/Down + Enter, mouse, or the number keys 1-3.

signal finished

const DIALOGUE_PATH := "res://data/dialogue/%s.json"
const PORTRAITS_PATH := "res://data/portraits.json"
const Runner := preload("res://scenes/systems/dialogue_runner.gd")
const Access := preload("res://scenes/ui/access_settings.gd")

var active := false
var played: Array[String] = []  # the ids of the dialogues played in this scene, in order (tests read it)

var _reveal: Tween
var _current_id := ""  # the dialogue file being played ("" for dialogue built in code)
var _lock_until := 0  # ms: choices cannot be picked before this (data/acts.json "choice_lock")

var _runner := Runner.new()
var _panel: PanelContainer
var _speaker: Label
var _portrait: TextureRect
var _portraits := {}  # speaker name -> Texture2D
var _text: RichTextLabel
var _choice_box: VBoxContainer
var _hint: Label
var _read_prompt: Label  # "Read face (F)" on a line that has something to read
var _read_text: RichTextLabel  # what the reading showed
const TONES := {  # data/acts.json "tone_tags": the court's three ways of speaking: icon, colour
	"Pleasing": ["🪶", Color(0.96, 0.72, 0.78)],
	"Honest": ["✋", Color(0.98, 0.84, 0.45)],
	"Careful": ["🤲", Color(0.66, 0.80, 0.92)],
}


func _ready() -> void:
	layer = 10
	_build()
	_panel.hide()
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS_PATH))["portraits"]
	for speaker in listed:
		_portraits[speaker] = load(listed[speaker])


func play(dialogue_id: String) -> Dictionary:
	played.append(dialogue_id)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_PATH % dialogue_id))
	assert(data is Dictionary, "Cannot read dialogue %s" % dialogue_id)
	_current_id = dialogue_id
	var result := await play_data(data)
	_current_id = ""
	Tutorial.report("dialogue_finished", dialogue_id)
	return result


## Run dialogue data built in code, e.g. a single thought.
func play_data(data: Dictionary) -> Dictionary:
	_runner.start(data)
	if not _runner.finished:
		active = true
		_panel.show()
		_show_current()
		await finished
	return {"time": _runner.time_spent, "sleep": _runner.sleeps}


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if _revealing() and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_reveal.kill()  # first press shows the whole line
		_text.visible_ratio = 1.0
		return
	if event.is_action_pressed("read_face") and _runner.can_read():
		get_viewport().set_input_as_handled()
		_read_face()
		return
	if _runner.choices.is_empty():
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			Sfx.play("blip")
			_runner.advance()
			_show_current()
	elif event is InputEventKey and event.pressed and not event.echo:
		var index: int = event.keycode - KEY_1
		if index >= 0 and index < _runner.choices.size():
			get_viewport().set_input_as_handled()
			_choose(index)
	# With the choice lock no button has focus yet: the first Up/Down puts it on one.
	if not _runner.choices.is_empty() and _choice_box.get_child_count() > 0 and get_viewport().gui_get_focus_owner() == null:
		if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up"):
			get_viewport().set_input_as_handled()
			if not _locked():
				_choice_box.get_child(0 if event.is_action_pressed("ui_down") else _choice_box.get_child_count() - 1).grab_focus()


## True while the choice lock holds: mashing Enter or a number key picks nothing (vault: Prompt Policy, 4).
func _locked() -> bool:
	return Time.get_ticks_msec() < _lock_until


func _choose(index: int) -> void:
	if _locked():
		return
	Tutorial.report("choice_made", _current_id)
	Sfx.play("choice")
	_runner.choose(index)
	_show_current()


## The Read-face button (F, or X on a pad): once per conversation, on a line that has a tell.
func _read_face() -> void:
	Sfx.play("blip")
	_runner.read_face()
	_show_choices(false)


func _show_current() -> void:
	if _runner.finished:
		active = false
		get_tree().call_group("npc_brains", "on_speaker", "")
		_panel.hide()
		finished.emit()
		return
	get_tree().call_group("npc_brains", "on_speaker", _runner.speaker)  # that person gestures while she speaks
	_speaker.text = tr(_runner.speaker)
	_portrait.texture = _portraits.get(_runner.speaker)
	_portrait.visible = _portrait.texture != null
	# English text doubles as the translation key (gettext style), so tr() works once Khmer exists.
	var line := tr(_runner.text).replace("[", "[lb]")
	_text.text = "[i]%s[/i]" % line if _runner.inner else line
	_start_reveal(line.length())
	_show_choices(true)


## The reading (if any), the Read-face prompt and the choice buttons of the current line. A new line
## starts the choice lock; reading a face on the same line does not.
func _show_choices(new_line: bool) -> void:
	_read_text.visible = _runner.read_text != ""
	_read_text.text = "[i][color=#d9c27a]%s[/color][/i]" % tr(_runner.read_text).replace("[", "[lb]")
	_read_prompt.visible = _runner.can_read() or _runner.read_text != ""
	_read_prompt.text = tr("Read face (%s)") % Controls.glyph("read_face") if _runner.can_read() else tr("Face read")
	for child in _choice_box.get_children():
		_choice_box.remove_child(child)
		child.queue_free()
	var lock: float = float(GameState.act_info().get("choice_lock", 0.0))
	if new_line:
		_lock_until = Time.get_ticks_msec() + int(lock * 1000.0) if not _runner.choices.is_empty() else 0
	for i in _runner.choices.size():
		var choice: Dictionary = _runner.choices[i]
		var button := Button.new()
		var tag: String = "[%s] " % tr(choice["tag"]) if choice["tag"] != "" else ""
		if TONES.has(choice["tag"]) and GameState.act_info().get("tone_tags", false):
			tag = "%s %s" % [TONES[choice["tag"]][0], tag]
			button.add_theme_color_override("font_color", TONES[choice["tag"]][1])
		if choice.get("read", false):
			tag = "👁 " + tag
		button.text = "%d. %s%s" % [i + 1, tag, tr(choice["text"])]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_choose.bind(i))
		_choice_box.add_child(button)
		if i == 0 and lock == 0.0:
			button.grab_focus()
	_hint.text = Tutorial.dialogue_hint("choose" if not _runner.choices.is_empty() else "advance")


## Typewriter effect. Skipped when running headless (automated tests): nobody is reading there.
func _start_reveal(characters: int) -> void:
	if _reveal:
		_reveal.kill()
	_text.visible_ratio = 1.0
	var seconds := Access.reveal_seconds(characters)
	if DisplayServer.get_name() == "headless" or seconds <= 0.0:  # "Instant" text speed
		return
	_text.visible_characters = 0
	_reveal = create_tween()
	_reveal.tween_property(_text, "visible_characters", characters, seconds)


func _revealing() -> bool:
	return _reveal != null and _reveal.is_running()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = 40
	_panel.offset_right = -40
	_panel.offset_bottom = -24
	add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	_panel.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(124, 124)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)

	_speaker = Label.new()
	_speaker.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
	column.add_child(_speaker)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 48)
	column.add_child(_text)

	_read_text = RichTextLabel.new()
	_read_text.bbcode_enabled = true
	_read_text.fit_content = true
	_read_text.scroll_active = false
	_read_text.hide()
	column.add_child(_read_text)

	_choice_box = VBoxContainer.new()
	column.add_child(_choice_box)

	_read_prompt = Label.new()
	_read_prompt.add_theme_color_override("font_color", Color(0.85, 0.76, 0.45))
	_read_prompt.hide()
	column.add_child(_read_prompt)

	_hint = Label.new()
	_hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_hint)
