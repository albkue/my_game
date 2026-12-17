extends CanvasLayer
## The journal: open goals with hints, finished goals, and everyday tips. J or Esc closes it.
## `await show_journal()`.

signal closed

var active := false
var text: RichTextLabel

var _panel: PanelContainer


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
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_active = true  # long journals scroll inside a panel that fits the screen
	text.custom_minimum_size = Vector2(760, 470)
	column.add_child(text)
	var close := Button.new()
	close.text = tr("Close (J)")
	close.pressed.connect(_close)
	column.add_child(close)
	_panel.hide()


func show_journal() -> void:
	text.text = _compose()
	active = true
	_panel.show()
	await closed


func _unhandled_input(event: InputEvent) -> void:
	# The J press that opens the journal reaches this panel before the district opens it, so it is
	# never mistaken for a "close".
	if not active:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	active = false
	_panel.hide()
	closed.emit()


func _compose() -> String:
	var gold := "[color=#f2bf4d]%s[/color]"
	var lines: Array[String] = [gold % ("[b]%s[/b]" % tr("Journal: Act %d, day %d") % [GameState.act, GameState.day])]
	lines.append("")
	lines.append("[b]%s[/b]" % tr("To do"))
	var open := Journal.open_goals()
	if open.is_empty():
		lines.append(tr("Nothing for now. Talk to people, measure the water, look around."))
	for goal in open:
		lines.append("• [b]%s[/b]" % _escape(tr(goal["text"])))
		lines.append("   [color=#bbbbbb]%s[/color]" % _escape(tr(goal["hint"])))
	var done := Journal.done_goals()
	if not done.is_empty():
		lines.append("")
		lines.append("[b]%s[/b]" % tr("Done"))
		for goal in done:
			lines.append("[color=#8a8a8a][s]%s[/s][/color]" % _escape(tr(goal["text"])))
	lines.append("")
	lines.append("[b]%s[/b]" % tr("Every day"))
	for tip in Journal.tips():
		lines.append("• %s: [color=#bbbbbb]%s[/color]" % [_escape(tr(tip["text"])), _escape(tr(tip["hint"]))])
	return "\n".join(lines)


func _escape(value: String) -> String:
	return value.replace("[", "[lb]")
