extends CanvasLayer
## Investigation board: Rith's clue cards. Pick two, press Link; a matching pair makes a new card.
## `await show_board()`. Arrows + Enter or mouse to pick, Esc to close.

signal closed

const KIND_COLOR := {
	"clue": Color(0.98, 0.94, 0.84),  # warm palm-leaf parchment
	"insight": Color(0.76, 0.86, 1.0),  # faded indigo deduction
	"truth": Color(1.0, 0.84, 0.42),  # gold truth piece
	"memory": Color(0.90, 0.86, 0.76),  # something Chenda saw in the prologue (not counted as a clue)
}

const GRID_MAX_HEIGHT := 190.0

var active := false

## A shape for each kind of card, so the kinds read without colour.
const KIND_MARK := {"clue": "\u25cf", "insight": "\u25c6", "truth": "\u2605", "memory": "\u25cb"}

var _panel: PanelContainer
var _grid: GridContainer
var _scroll: ScrollContainer  # a full board scrolls, so Link and Close stay on screen
var _detail: Label
var _message: Label
var _link: Button
var _lens: Button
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
	var legend := Label.new()
	legend.text = "%s %s   %s %s   %s %s   %s %s" % [KIND_MARK["clue"], tr("Clue"), KIND_MARK["insight"], tr("Insight"),
		KIND_MARK["truth"], tr("Truth"), KIND_MARK["memory"], tr("Memory")]
	column.add_child(legend)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll = ScrollContainer.new()
	_scroll.follow_focus = true
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.add_child(_grid)
	column.add_child(_scroll)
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
	_lens = Button.new()
	_lens.toggle_mode = true
	_lens.text = tr("Who knows?")
	_lens.toggled.connect(_on_lens_toggled)
	actions.add_child(_lens)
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


func _on_lens_toggled(on: bool) -> void:
	Board.set_lens(on)
	_refresh()


## The lens belongs to the three acts where the truth pieces are gathered.
func _lens_shows() -> bool:
	return GameState.act >= 1 and GameState.act <= 3 and Board.lens_on()


## The lines the lens adds under a card's title.
func _lens_badge(card_id: String) -> String:
	var lines := ""
	var unknown := Board.unknown_to(card_id)
	if unknown.size() == 4:
		lines += "\n" + tr("Only you see this")
	elif not unknown.is_empty():
		var names: Array[String] = []
		for hero in unknown:
			names.append(tr(hero))
		lines += "\n" + tr("Unknown to %s") % ", ".join(names)
	if not Board.margin_notes(card_id).is_empty():
		lines += "  \u270e"
	return lines


## `toggled` passes `on` first; bind appends the card id after it.
func _on_card_toggled(on: bool, card_id: String) -> void:
	select(card_id, on)


## Link the two selected cards. Returns the new card id, or "" if they do not fit.
func link_selected() -> String:
	if _selected.size() != 2:
		return ""
	var a := _selected[0]
	var b := _selected[1]
	var made := Board.link(a, b)
	if made != "":
		_message.text = tr("New on the board: %s") % tr(Board.card(made)["title"])
	else:
		_message.text = _wrong_link_thought(a, b)
	_selected.clear()
	_refresh(made)
	return made


## Gives Rith a short detective thought on a mismatch so players reason rather than click blindly.
func _wrong_link_thought(a: String, b: String) -> String:
	if GameState.act_info().has("wrong_link"):  # the act's own voice (Act 0: Chenda)
		return tr(GameState.act_info()["wrong_link"])
	var ka: String = Board.card(a)["kind"]
	var kb: String = Board.card(b)["kind"]
	var hint := tr("Look for two clues that answer the same question: how water is lost, when it is taken, or who is behind it.")
	if ka == "insight" and kb == "clue":
		hint = tr("An insight needs another insight, or direct proof with a name or seal.")
	elif ka == "clue" and kb == "insight":
		hint = tr("Pair plain clues together first, or bring a seal that names who ordered the theft.")
	elif (a.contains("night") or a.contains("side_gate") or b.contains("night") or b.contains("side_gate")):
		hint = tr("The night clues belong with each other — what happens at night on the canals?")
	elif (a.contains("dry_field") or a.contains("measured") or b.contains("dry_field") or b.contains("measured")):
		hint = tr("Match what the farmers suffer with what my own measuring rod proves.")
	return tr("These two don't fit together.") + " " + hint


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
	_lens.visible = GameState.act >= 1 and GameState.act <= 3
	_lens.set_pressed_no_signal(Board.lens_on())
	for card_id in GameState.cards():
		var card := Board.card(card_id)
		var button := Button.new()
		button.toggle_mode = true
		button.button_pressed = _selected.has(card_id)
		button.text = KIND_MARK[card["kind"]] + " " + tr(card["title"]) + (_lens_badge(card_id) if _lens_shows() else "")
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(230, 56)
		button.modulate = KIND_COLOR[card["kind"]]
		button.toggled.connect(_on_card_toggled.bind(card_id))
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
			if _lens_shows():
				for note in Board.margin_notes(card_id):
					lines.append("\u270e " + note)
		_detail.text = "\n".join(lines) if not lines.is_empty() else tr("Pick a card to read it.")
	_link.disabled = _selected.size() != 2
	_fit_grid.call_deferred()


## As tall as the cards, up to a height that leaves room for the text and buttons.
func _fit_grid() -> void:
	_scroll.custom_minimum_size.y = minf(_grid.get_combined_minimum_size().y, GRID_MAX_HEIGHT)


## Deferred, so it runs after quick successive refreshes; looks the button up again by id.
func _focus(card_id: String) -> void:
	var button: Button = _buttons.get(card_id)
	if button and button.is_inside_tree():
		button.grab_focus()
