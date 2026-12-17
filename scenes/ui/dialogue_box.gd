extends CanvasLayer
## Bottom-of-screen dialogue panel. `var result = await box.play("pheap_day2")` runs one dialogue
## to the end and returns {"time": phases used, "sleep": bool}.
## Continue: E, Enter or Space. Choose: Up/Down + Enter, mouse, or the number keys 1-3.

signal finished

const DIALOGUE_PATH := "res://data/dialogue/%s.json"
const PORTRAITS_PATH := "res://data/portraits.json"
const Runner := preload("res://scenes/systems/dialogue_runner.gd")

var active := false

const REVEAL_CHARS_PER_SECOND := 90.0

var _reveal: Tween

var _runner := Runner.new()
var _panel: PanelContainer
var _speaker: Label
var _portrait: TextureRect
var _portraits := {}  # speaker name -> Texture2D
var _text: RichTextLabel
var _choice_box: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 10
	_build()
	_panel.hide()
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PORTRAITS_PATH))["portraits"]
	for speaker in listed:
		_portraits[speaker] = load(listed[speaker])


func play(dialogue_id: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIALOGUE_PATH % dialogue_id))
	assert(data is Dictionary, "Cannot read dialogue %s" % dialogue_id)
	return await play_data(data)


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


func _choose(index: int) -> void:
	Sfx.play("choice")
	_runner.choose(index)
	_show_current()


func _show_current() -> void:
	if _runner.finished:
		active = false
		_panel.hide()
		finished.emit()
		return
	_speaker.text = tr(_runner.speaker)
	_portrait.texture = _portraits.get(_runner.speaker)
	_portrait.visible = _portrait.texture != null
	# English text doubles as the translation key (gettext style), so tr() works once Khmer exists.
	var line := tr(_runner.text).replace("[", "[lb]")
	_text.text = "[i]%s[/i]" % line if _runner.inner else line
	_start_reveal(line.length())
	for child in _choice_box.get_children():
		_choice_box.remove_child(child)
		child.queue_free()
	for i in _runner.choices.size():
		var choice: Dictionary = _runner.choices[i]
		var button := Button.new()
		var tag: String = "[%s] " % tr(choice["tag"]) if choice["tag"] != "" else ""
		button.text = "%d. %s%s" % [i + 1, tag, tr(choice["text"])]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_choose.bind(i))
		_choice_box.add_child(button)
		if i == 0:
			button.grab_focus()
	_hint.text = tr("Up/Down + Enter, or 1-3") if not _runner.choices.is_empty() else tr("E / Enter: continue")


## Typewriter effect. Skipped when running headless (automated tests): nobody is reading there.
func _start_reveal(characters: int) -> void:
	if _reveal:
		_reveal.kill()
	_text.visible_ratio = 1.0
	if DisplayServer.get_name() == "headless":
		return
	_text.visible_characters = 0
	_reveal = create_tween()
	_reveal.tween_property(_text, "visible_characters", characters, characters / REVEAL_CHARS_PER_SECOND)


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

	_choice_box = VBoxContainer.new()
	column.add_child(_choice_box)

	_hint = Label.new()
	_hint.add_theme_color_override("font_color", Color(0.65, 0.65, 0.65))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_hint)
