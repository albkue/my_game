extends Control
## Title screen: Continue (when there is a save) or New game. Starting either turns autosave on.

const DISTRICT_SCENE := "res://scenes/world/canal_district.tscn"

const BACKDROP := "res://art/ai/title_canal_district.png"

var continue_button: Button
var new_button: Button
var message: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := TextureRect.new()
	background.texture = load(BACKDROP)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	# Title at the top, menu in the calm lower part of the painting.
	var heading := VBoxContainer.new()
	heading.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	heading.grow_horizontal = Control.GROW_DIRECTION_BOTH
	heading.offset_top = 36
	add_child(heading)
	var title := Label.new()
	title.text = tr("Before the Fire")
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	title.add_theme_constant_override("outline_size", 12)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_child(title)
	var subtitle := Label.new()
	subtitle.text = tr("Grey-box prototype · Act 1: Low Water")
	subtitle.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	subtitle.add_theme_constant_override("outline_size", 8)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_child(subtitle)

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.offset_bottom = -30
	column.custom_minimum_size.x = 300
	column.add_theme_constant_override("separation", 8)
	add_child(column)

	continue_button = Button.new()
	var saved := SaveSystem.peek(SaveSystem.autosave_slot)
	continue_button.disabled = saved.is_empty()
	continue_button.text = tr("Continue") if saved.is_empty() else \
		tr("Continue: Act %d, day %d") % [int(saved.get("act", 1)), int(saved.get("day", 1))]
	continue_button.pressed.connect(_on_continue)
	column.add_child(continue_button)
	new_button = Button.new()
	new_button.text = tr("New game")
	new_button.pressed.connect(_on_new_game)
	column.add_child(new_button)
	var quit := Button.new()
	quit.text = tr("Quit")
	quit.pressed.connect(get_tree().quit)
	column.add_child(quit)
	message = Label.new()
	message.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4))
	column.add_child(message)

	(new_button if continue_button.disabled else continue_button).grab_focus()


func _on_continue() -> void:
	if SaveSystem.load_game(SaveSystem.autosave_slot) != OK:
		message.text = tr("That save could not be read. Start a new game instead.")
		return
	SaveSystem.autosave_enabled = true
	get_tree().change_scene_to_file(DISTRICT_SCENE)


func _on_new_game() -> void:
	GameState.reset()
	SaveSystem.autosave_enabled = true
	get_tree().change_scene_to_file(DISTRICT_SCENE)
