extends CanvasLayer
## The pause menu (Esc), as the Act 0 prompt policy lists it: Resume, Controls (rebinding), Hints on/off,
## Back to title. It freezes the player, not the engine. Hints and keys are saved in the settings
## files, never in the game save.

signal quit_to_title
signal closed

const GraphicsQuality := preload("res://scenes/world/graphics_quality.gd")
const Access := preload("res://scenes/ui/access_settings.gd")
const REBINDABLE := {"interact": "Interact / talk", "journal": "Journal", "run": "Run (hold)", "read_face": "Read face"}
const FROM_ACT_2 := ["run", "read_face"]  # keys of the court, listed once the game has reached Act 2

## True while any pause menu is open. The tree is not paused (timers and tweens run on), so things that
## move on their own (watchmen, the Act 0 dog) read this and stand still.
static var any_open := false

var active := false
var resume_button: Button
var hints_button: Button
var graphics_button: Button
var text_button: Button
var title_button: Button
var rebind_buttons := {}  # action -> Button
var _panel: PanelContainer
var _waiting := ""  # the action being rebound: the next key pressed is its new key


func _ready() -> void:
	layer = 20
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var heading := Label.new()
	heading.text = tr("Paused")
	column.add_child(heading)
	resume_button = Button.new()
	resume_button.text = tr("Resume")
	resume_button.pressed.connect(close)
	column.add_child(resume_button)
	hints_button = Button.new()
	hints_button.pressed.connect(_toggle_hints)
	column.add_child(hints_button)
	graphics_button = Button.new()
	graphics_button.pressed.connect(_cycle_graphics)
	column.add_child(graphics_button)
	text_button = Button.new()
	text_button.pressed.connect(_cycle_text_speed)
	column.add_child(text_button)
	for action: String in REBINDABLE:
		if FROM_ACT_2.has(action) and GameState.act < 2:
			continue
		var button := Button.new()
		button.pressed.connect(_start_rebind.bind(action))
		column.add_child(button)
		rebind_buttons[action] = button
	title_button = Button.new()
	title_button.text = tr("Back to title")
	title_button.pressed.connect(quit_to_title.emit)
	column.add_child(title_button)
	add_child(_panel)
	_panel.hide()


func open() -> void:
	active = true
	any_open = true
	_refresh()
	_panel.show()
	resume_button.grab_focus()


func close() -> void:
	active = false
	any_open = false
	_waiting = ""
	_panel.hide()
	closed.emit()


func _exit_tree() -> void:
	any_open = false  # left to the title while open


func _refresh() -> void:
	hints_button.text = tr("Hints: on") if Tutorial.hints_enabled else tr("Hints: off")
	graphics_button.text = tr("Graphics: %s") % tr(GraphicsQuality.level_name())
	text_button.text = tr("Text speed: %s") % tr(Access.level_name())
	for action: String in rebind_buttons:
		rebind_buttons[action].text = "%s: %s" % [tr(REBINDABLE[action]), tr("press a key or button...") if _waiting == action else Controls.glyph(action)]


func _cycle_graphics() -> void:
	GraphicsQuality.cycle()
	get_tree().call_group("graphics_listeners", "apply_graphics")
	_refresh()


func _cycle_text_speed() -> void:
	Access.cycle()
	_refresh()


func _toggle_hints() -> void:
	Tutorial.set_hints(not Tutorial.hints_enabled)
	_refresh()


func _start_rebind(action: String) -> void:
	_waiting = action
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if _waiting != "":
		if event is InputEventJoypadButton and event.pressed:  # a pad button rebinds the pad half
			get_viewport().set_input_as_handled()
			Controls.rebind_button(_waiting, event.button_index)
			_waiting = ""
			_refresh()
		elif event is InputEventKey and event.pressed and not event.echo:
			get_viewport().set_input_as_handled()
			if event.keycode != KEY_ESCAPE:
				Controls.rebind(_waiting, event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)
			_waiting = ""
			_refresh()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
