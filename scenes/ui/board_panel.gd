extends CanvasLayer
## Investigation board: Rith's clue cards. Pick two, press Link; a matching pair makes a new card.
## `await show_board()`. Arrows + Enter or mouse to pick, Esc to close.

signal closed

const KIND_COLOR := {
	"clue": Color(1, 1, 1),
	"insight": Color(0.75, 0.88, 1.0),
	"truth": Color(1.0, 0.85, 0.45),
}

var active := false

var _panel: PanelContainer
var _grid: GridContainer
var _detail: Label
var _message: Label
var _link: Button
var _selected: Array[String] = []
var _buttons := {}  # card id -> its button in the grid


func _ready() -> void:
	layer = 10
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var title := Label.new()
	title.text = tr("Investigation board: pick two cards that belong together, then Link")
	title.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
	column.add_child(title)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	column.add_child(_grid)
	_detail = Label.new()
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(700, 48)
	column.add_child(_detail)
	_message = Label.new()
	_message.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5))
	column.add_child(_message)
	var actions := HBoxContainer.new()
	_link = Button.new()
	_link.text = tr("Link")
	_link.pressed.connect(link_selected)
	actions.add_child(_link)
	var close := Button.new()
	close.text = tr("Close")
	close.pressed.connect(_close)
	actions.add_child(close)
	column.add_child(actions)
	_panel.hide()


func show_board() -> void:
	_selected.clear()
	_message.text = ""
	_refresh()
	active = true
	_panel.show()
	if _grid.get_child_count() > 0:
		_grid.get_child(0).grab_focus()
	await closed


func select(card_id: String, on: bool) -> void:
	if on and not _selected.has(card_id):
		_selected.append(card_id)
		if _selected.size() > 2:
			_selected.pop_front()
	elif not on:
		_selected.erase(card_id)
	_message.text = ""
	_refresh(card_id)


## Link the two selected cards. Returns the new card id, or "" if they do not fit.
func link_selected() -> String:
	if _selected.size() != 2:
		return ""
	var made := Board.link(_selected[0], _selected[1])
	_message.text = tr("New on the board: %s") % tr(Board.card(made)["title"]) if made != "" \
		else tr("These two don't fit together.")
	_selected.clear()
	_refresh(made)
	return made


func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	active = false
	_panel.hide()
	closed.emit()


func _refresh(focus_id := "") -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_buttons.clear()
	for card_id in GameState.cards():
		var card := Board.card(card_id)
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = _selected.has(card_id)
		button.text = tr(card["title"])
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(230, 56)
		button.modulate = KIND_COLOR[card["kind"]]
		button.toggled.connect(select.bind(card_id))
		_grid.add_child(button)
		_buttons[card_id] = button
	if focus_id != "":
		_focus.call_deferred(focus_id)
	if GameState.cards().is_empty():
		_detail.text = tr("No clues yet. Measure, listen, and look where nobody looks.")
	else:
		var lines: Array[String] = []
		for card_id in _selected:
			lines.append("%s: %s" % [tr(Board.card(card_id)["title"]), tr(Board.card(card_id)["text"])])
		_detail.text = "\n".join(lines) if not lines.is_empty() else tr("Pick a card to read it.")
	_link.disabled = _selected.size() != 2


## Deferred, so it runs after quick successive refreshes; looks the button up again by id.
func _focus(card_id: String) -> void:
	var button: Button = _buttons.get(card_id)
	if button and button.is_inside_tree():
		button.grab_focus()
