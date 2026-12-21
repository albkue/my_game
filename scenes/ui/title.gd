extends Control
## Title screen: Continue (when there is a save) or New game. Starting either turns autosave on.

const DISTRICT_SCENE := "res://scenes/world/canal_district.tscn"

const BACKDROP := "res://art/ai/title_canal_district.png"

var continue_button: Button
var new_button: Button
var nohints_button: Button
## Tests turn this off, so pressing a button does not replace the scene they run in.
var auto_change := true
signal scene_requested(path: String)
var skip_panel: PanelContainer  # replays of the prologue: play it again, or say what Chenda did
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
	subtitle.text = tr("Grey-box prototype · Prologue and Act 1: Low Water")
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
	new_button.text = tr("Begin")
	new_button.pressed.connect(_on_new_game.bind(true))
	column.add_child(new_button)
	nohints_button = Button.new()  # for players who know games (vault: Act 0 Prompt Policy, 3)
	nohints_button.text = tr("Begin without hints")
	nohints_button.pressed.connect(_on_new_game.bind(false))
	column.add_child(nohints_button)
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
	# The scene that plays the saved act is data (acts.json "scene").
	_go(GameState.act_info().get("scene", DISTRICT_SCENE))


## Begin: the prologue (Act 0). When it was played before, the player may skip it by saying what Chenda
## did, which sets the flags the later acts read (vault: Act 0 Decisions Needed, D1).
func _go(scene: String) -> void:
	scene_requested.emit(scene)
	if auto_change:
		get_tree().change_scene_to_file(scene)


func _on_new_game(hints: bool) -> void:
	Tutorial.set_hints(hints)
	if Tutorial.act0_completed:
		_show_skip_card()
		return
	_start_prologue()


func _start_prologue() -> void:
	GameState.reset()
	GameState.start_act(0)
	SaveSystem.autosave_enabled = true
	_go(GameState.act_info(0)["scene"])


## What Chenda did, as the prologue would have set it: helped (and has the token), reported, or walked away.
const SKIP_OUTCOMES := {
	"helped": ["prologue_helped_indra = true", "chenda_has_token = true", "told_indra_gate = vague"],
	"reported": ["prologue_reported_indra = true"],
	"walked": [],
}


func _show_skip_card() -> void:
	skip_panel = PanelContainer.new()
	skip_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	skip_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	skip_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	skip_panel.add_child(column)
	var heading := Label.new()
	heading.text = tr("You have played the prologue before.")
	column.add_child(heading)
	var replay := Button.new()
	replay.text = tr("Replay prologue")
	replay.pressed.connect(_start_prologue)
	column.add_child(replay)
	for outcome: String in ["helped", "reported", "walked"]:
		var button := Button.new()
		button.text = {"helped": tr("Skip: Chenda helped the boy"), "reported": tr("Skip: Chenda reported him"),
			"walked": tr("Skip: Chenda walked away")}[outcome]
		button.pressed.connect(_skip_prologue.bind(outcome))
		column.add_child(button)
	add_child(skip_panel)
	replay.grab_focus()


func _skip_prologue(outcome: String) -> void:
	GameState.reset()
	for action: String in SKIP_OUTCOMES[outcome]:
		GameState.apply(action)
	GameState.start_act(1)
	SaveSystem.autosave_enabled = true
	_go(DISTRICT_SCENE)
