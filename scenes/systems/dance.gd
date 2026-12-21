extends CanvasLayer
## The banquet dance (vault: Act 2/Court Etiquette and Face Reading, 5). A short scene, not a rhythm game:
## three moments pass while Bopha dances, and she can look left, right or beside her.
##   A  Lord Virendra lifts his cup to Jayasena (left): always seen, so the garden scene makes sense.
##   B  Minister Sankara watches the Cham soldiers (right) and C  Leakena watches Bopha (beside her):
##      both open at the same time and each needs a second of looking, so only one can be caught cleanly.
## Turning more than once while they are open costs composure; with none left Bopha stumbles.
## Keys: ui_left / ui_right / ui_down (A D S, arrows, stick or pad). `finished` carries the result.

signal finished(result: Dictionary)

## The rules, without any screen: `turn` and `step` are all the player and the clock do.
class Rules extends RefCounted:
	const DURATION := 6.0
	const GLANCE_AT := 1.0  # A is shown at this time whatever the player does
	const WINDOW_FROM := 3.0
	const WINDOW_TO := 4.5
	const CATCH_SECONDS := 1.0
	const OUT_OF_RHYTHM := 1.2  # a look needs this long when she wears Sreypov's worn bells
	const START_COMPOSURE := 1
	const TARGETS := {"B": "right", "C": "down"}  # moment -> gaze that catches it
	var t := 0.0
	var gaze := "none"  # left, right, down (beside her) or none
	var composure := START_COMPOSURE
	var turns_in_window := 0
	var stumbled := false
	var done := false
	var caught: Array[String] = []
	var catch_seconds := CATCH_SECONDS
	var _held := {"B": 0.0, "C": 0.0}

	func window_open() -> bool:
		return t >= WINDOW_FROM and t < WINDOW_TO

	func turn(to: String) -> void:
		if done or to == gaze:
			return
		gaze = to
		if window_open():
			turns_in_window += 1
			if turns_in_window > 1:
				composure -= 1
				if composure <= 0:
					stumbled = true
					done = true

	func step(delta: float) -> void:
		if done:
			return
		var before := t
		t += delta
		if before < GLANCE_AT and t >= GLANCE_AT and not caught.has("A"):
			caught.append("A")
		if window_open():
			for moment: String in TARGETS:
				if gaze == TARGETS[moment]:
					_held[moment] += delta
					if _held[moment] >= catch_seconds and not caught.has(moment):
						caught.append(moment)
		if t >= DURATION:
			done = true

	func result() -> Dictionary:
		return {"caught": caught.duplicate(), "stumbled": stumbled, "composure": composure}


const KEYS := {"ui_left": "left", "ui_right": "right", "ui_down": "down"}

var rules := Rules.new()
var _announced := false
var _gaze_label: Label
var _status_label: Label
var _marks := {}  # gaze -> Label


func begin() -> void:
	layer = 20
	if GameState.get_flag("anklet_state") == "given":  # she gave Sreypov her bells: slightly out of rhythm
		rules.catch_seconds = Rules.OUT_OF_RHYTHM
	var holder := CenterContainer.new()  # centres the panel across the top of the screen
	holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 90
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var panel := PanelContainer.new()
	holder.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("The dance")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	for gaze: String in ["left", "down", "right"]:
		var mark := Label.new()
		mark.text = {"left": "◀", "down": "▼", "right": "▶"}[gaze]
		mark.add_theme_font_size_override("font_size", 34)
		row.add_child(mark)
		_marks[gaze] = mark
	_gaze_label = Label.new()
	_gaze_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_gaze_label)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status_label)
	var help := Label.new()
	help.text = tr("Look with A / S / D or the arrow keys: left, beside you, right")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	column.add_child(help)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	for action: String in KEYS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			rules.turn(KEYS[action])
			_refresh()
			_announce_if_done()
			return


func _physics_process(delta: float) -> void:
	if rules.done:
		return
	rules.step(delta)
	_refresh()
	_announce_if_done()


## The dance ends when the music does or when Bopha stumbles; either way the result is sent once.
func _announce_if_done() -> void:
	if rules.done and not _announced:
		_announced = true
		finished.emit(rules.result())


func _refresh() -> void:
	for gaze: String in _marks:
		_marks[gaze].modulate = Color(1.0, 0.85, 0.4) if rules.gaze == gaze else Color(0.6, 0.6, 0.6)
	# What is happening is shown while it lasts, never what it means.
	_gaze_label.text = ""
	if rules.window_open():
		_gaze_label.text = tr("The minister sits apart on the right.\nLeakena dances close beside you.")
	elif rules.t >= Rules.GLANCE_AT and rules.t < Rules.GLANCE_AT + 1.2:
		_gaze_label.text = tr("A cup is raised across the hall.")
	_status_label.text = tr("Composure: %s") % ("●" if rules.composure > 0 else "○")
