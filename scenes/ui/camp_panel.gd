extends CanvasLayer
## Act 5 ("Ashes") camp panel (vault: Act 5/Ashes Mechanics, section 4).
## One decision per day: view Food, Water, Shelter, Trust (0-10), toggle surviving companions on their
## natural roles, and Confirm. Modelled on scenes/ui/water_panel.gd. Keyboard, gamepad, mouse, Esc to cancel.

signal closed(applied: bool)

const Camp := preload("res://scenes/systems/act5_camp.gd")
const StartRules := preload("res://scenes/systems/act5_start_rules.gd")

var active := false
var last_summary := ""

var _panel: PanelContainer
var _title: Label
var _body: VBoxContainer
var _toggles: Dictionary = {}  # companion id -> CheckButton
var _confirm: Button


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


## Opens the camp panel for today's decision. Returns true if confirmed and applied.
func edit_camp() -> bool:
	_clear()
	_toggles.clear()
	var s := Camp.state()
	_title.text = tr("Survivors' camp — Day %d (%s)") % [GameState.day, tr(str(GameState.get_flag("camp_size")))]

	var stats := Label.new()
	stats.text = tr("Food %d/%d   ·   Water %d/%d   ·   Shelter %d/%d   ·   Trust %d/%d") % [
		int(s["food"]), StartRules.MAX_STAT,
		int(s["water"]), StartRules.MAX_STAT,
		int(s["shelter"]), StartRules.MAX_STAT,
		int(s["trust"]), StartRules.MAX_STAT,
	]
	_body.add_child(stats)

	var comps := Camp.companions()
	if comps.is_empty():
		var empty := Label.new()
		empty.text = tr("No surviving companions are available to assign.")
		_body.add_child(empty)
	else:
		var prior: Array = s.get("assigned", [])
		for comp: Dictionary in comps:
			var toggle := CheckButton.new()
			var cid: String = comp["id"]
			var bonus := " (+1 workers)" if comp["role"] == "shelter" and GameState.get_flag("workers_saved") else ""
			toggle.text = "%s — %s%s" % [tr(comp["name"]), tr(str(comp["role"]).capitalize()), tr(bonus)]
			toggle.button_pressed = prior.is_empty() or prior.has(cid)
			_body.add_child(toggle)
			_toggles[cid] = toggle

	if s.get("illness", false):
		var warn := Label.new()
		warn.text = "\u26a0 " + tr("Warning: low food or water is causing sickness in the camp.")
		warn.add_theme_color_override("font_color", Color(1.0, 0.55, 0.4))
		_body.add_child(warn)

	var actions := HBoxContainer.new()
	_confirm = Button.new()
	_confirm.text = tr("Confirm tasks")
	_confirm.disabled = not Camp.can_assign_today()
	_confirm.pressed.connect(_finish.bind(true))
	actions.add_child(_confirm)
	var cancel := Button.new()
	cancel.text = tr("Close")
	cancel.pressed.connect(_finish.bind(false))
	actions.add_child(cancel)
	_body.add_child(actions)

	active = true
	_panel.show()
	if _confirm.disabled:
		cancel.grab_focus()
	else:
		_confirm.grab_focus()
	return await closed


func selected_ids() -> Array[String]:
	var ids: Array[String] = []
	for cid: String in _toggles:
		if (_toggles[cid] as CheckButton).button_pressed:
			ids.append(cid)
	return ids


func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish(false)


func _finish(confirm: bool) -> void:
	var applied := false
	if confirm:
		var result := Camp.apply_day(selected_ids())
		applied = bool(result["applied"])
		last_summary = str(result["summary"])
	active = false
	_panel.hide()
	closed.emit(applied)


func _clear() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
