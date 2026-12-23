extends CanvasLayer
## Water gate controls (`await edit_gates()` -> released?) and the water log (`await show_log()`):
## the official record next to Rith's own measurements. Arrows + Enter, mouse, Esc to cancel.

signal closed(released: bool)

var active := false

var _panel: PanelContainer
var _title: Label
var _body: VBoxContainer
var _rows: Array = []  # per gate: its three setting buttons
var _total: Label
var _release: Button
var _repeat: Button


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
	_title = Label.new()
	_title.add_theme_color_override("font_color", Color(0.95, 0.75, 0.3))
	column.add_child(_title)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	column.add_child(_body)
	_panel.hide()


func edit_gates() -> bool:
	_clear()
	_title.text = tr("Water gates: today's release")
	var current := Water.gates()
	_rows = []
	for g in Water.GATES.size():
		var row := HBoxContainer.new()
		var name_label := Label.new()
		var point: String = Water.POINTS[g]
		name_label.text = tr("%s gate to the %s (water %d/%d)") % [
			tr(Water.GATES[g]), tr(point), Water.level(point), Water.MAX_LEVEL]
		var change := Water.last_change(point)
		if change != 0:
			name_label.text += "  %s%d" % ["\u25b2" if change > 0 else "\u25bc", absi(change)]
		name_label.custom_minimum_size.x = 300
		row.add_child(name_label)
		var group := ButtonGroup.new()
		var buttons: Array[Button] = []
		for s in Water.SETTINGS.size():
			var button := Button.new()
			button.text = "%s (%d)" % [tr(Water.SETTINGS[s].capitalize()), Water.FLOW[s]]
			button.toggle_mode = true
			button.button_group = group
			button.button_pressed = s == current[g]
			button.custom_minimum_size.x = 110
			button.toggled.connect(_on_setting_toggled)
			row.add_child(button)
			buttons.append(button)
		_rows.append(buttons)
		_body.add_child(row)
	var status := Label.new()
	if GameState.day >= Water.DROUGHT_FROM_DAY:
		status.text = tr("Deep drought (Day %d): reservoir drops to %d units today. You cannot keep every place full.") % [GameState.day, Water.daily_supply()]
		status.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42))
	elif GameState.day >= Water.MOAT_THEFT_FROM_DAY:
		status.text = tr("Dry season (Day %d): the moat is dropping faster than the record says. Supply: %d units.") % [GameState.day, Water.daily_supply()]
		status.add_theme_color_override("font_color", Color(0.95, 0.82, 0.52))
	else:
		status.text = tr("Dry season (Day %d): reservoir holds %d units today.") % [GameState.day, Water.daily_supply()]
		status.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
	_body.add_child(status)
	_total = Label.new()
	_body.add_child(_total)
	var need := Label.new()
	need.text = tr("Each place uses %d units a day, but the record only says what leaves a gate, not what arrives. A level that falls (\u25bc) is not getting enough. 6 units cannot fill all three: choose who waits.") % Water.NEED
	need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if GameState.check("card.c1_dry_field == true and pheap_field_done == false"):
		need.text += "\n" + tr("Pheap's field needs water %d (now %d).") % [Water.FIELD_WET, Water.level("field")]
	need.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66))
	_body.add_child(need)
	var actions := HBoxContainer.new()
	_release = Button.new()
	_release.text = tr("Release water")
	_release.pressed.connect(_finish.bind(true))
	actions.add_child(_release)
	_repeat = Button.new()
	_repeat.text = tr("Same gates as yesterday")
	_repeat.disabled = not Water.can_repeat_gates()
	_repeat.pressed.connect(_repeat_gates)
	actions.add_child(_repeat)
	var cancel := Button.new()
	cancel.text = tr("Cancel")
	cancel.pressed.connect(_finish.bind(false))
	actions.add_child(cancel)
	_body.add_child(actions)
	_update_total()
	_open()
	_rows[0][current[0]].grab_focus()
	return await closed


func show_log() -> void:
	_clear()
	_title.text = tr("Water log: the official record, and what I measured myself") + "   \u25bc " + tr("less arrived")
	var table := RichTextLabel.new()
	table.bbcode_enabled = true
	table.fit_content = true
	table.scroll_active = false
	table.custom_minimum_size = Vector2(720, 0)
	table.add_theme_constant_override("table_h_separation", 28)
	table.add_theme_constant_override("table_v_separation", 4)
	table.text = _log_table()
	_body.add_child(table)
	var levels := Label.new()
	levels.text = tr("Water levels now: town %d, field %d, moat %d (of %d)") % [
		Water.level("town"), Water.level("field"), Water.level("moat"), Water.MAX_LEVEL]
	_body.add_child(levels)
	var close := Button.new()
	close.text = tr("Close")
	close.pressed.connect(_finish.bind(false))
	_body.add_child(close)
	_open()
	close.grab_focus()
	await closed


## The gate setting chosen in each row (0 closed, 1 half, 2 open).
func selected() -> Array:
	var settings := []
	for buttons in _rows:
		var chosen := 0
		for s in buttons.size():
			if buttons[s].button_pressed:
				chosen = s
		settings.append(chosen)
	return settings


func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish(false)


func _on_setting_toggled(_on: bool) -> void:
	_update_total()


func _update_total() -> void:
	var total := Water.total(selected())
	var cap := Water.daily_supply()
	_total.text = tr("Water released: %d of %d units") % [total, cap]
	_release.disabled = total > cap


func _repeat_gates() -> void:
	if Water.repeat_gates():
		active = false
		_panel.hide()
		closed.emit(true)  # the same as a release: the district spends the morning


func _finish(release: bool) -> void:
	var released := release and Water.set_gates(selected())
	if release and not released:
		return  # over the supply: stay open
	active = false
	_panel.hide()
	closed.emit(released)


func _open() -> void:
	active = true
	_panel.show()


func _clear() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


func _log_table() -> String:
	var lines := "[table=4][cell][b]%s[/b][/cell]" % tr("Day")
	for g in Water.GATES.size():
		lines += "[cell][b]%s[/b][/cell]" % (tr("%s gate, %s") % [tr(Water.GATES[g]), tr(Water.POINTS[g])])
	for entry in Water.log_entries():
		lines += "[cell]%d[/cell]" % int(entry["day"])
		for g in Water.GATES.size():
			var point: String = Water.POINTS[g]
			var rec := int(entry["recorded"][g])
			var has_meas: bool = entry["measured"].has(point)
			var measured: String = str(int(entry["measured"][point])) if has_meas else "-"
			var cell := "%s %d · %s %s" % [tr("record"), rec, tr("measured"), measured]
			if has_meas and int(entry["measured"][point]) < rec:
				cell = "[color=#ff9a62]\u25bc %s[/color]" % cell  # the arrow says "less arrived" without the colour
			lines += "[cell]%s[/cell]" % cell
	return lines + "[/table]"
