extends CanvasLayer
class_name CozyHud

## Minimal cozy HUD for Phase 1-3 Cozy Slice:
## mood/water/tally pills, soft toast, contextual [E]/[F] prompt,
## compact 2-4 line dialogue card, and optional Palm-Leaf Notebook [J].
## [H] hides UI completely for postcard viewing.

var _root: Control
var _mood_label: Label
var _water_label: Label
var _stats_label: Label
var _prompt_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue_panel: PanelContainer
var _speaker_lbl: Label
var _line_lbl: Label
var _topic_box: VBoxContainer

var _notebook: CozyNotebook
var _notebook_open: bool = false

var _visible_hud: bool = true
var _player: CozyPlayer
var _world: CozyWorldBuilder
var _activities: CozyActivities
var _mystery: CozyMystery


func setup(player: CozyPlayer, world: CozyWorldBuilder, mood_mgr: CozyMoodManager, activities: CozyActivities, mystery: CozyMystery) -> void:
	_player = player
	_world = world
	_activities = activities
	_mystery = mystery

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Top-left tiny mood, water, tally & notebook pills
	var top_box := VBoxContainer.new()
	top_box.position = Vector2(20, 18)
	top_box.add_theme_constant_override("separation", 4)
	_root.add_child(top_box)

	_mood_label = _pill_label(top_box, "Golden Afternoon  [T]")
	_water_label = _pill_label(top_box, "Canal: Full  [G]")
	_stats_label = _pill_label(top_box, "Basket: empty  ·  Lanterns: 0")
	_pill_label(top_box, "Notebook [J]")

	# Top-center gentle floating toast
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -320.0
	_toast_label.offset_right = 320.0
	_toast_label.offset_top = 26.0
	_toast_label.offset_bottom = 60.0
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", Color("#FFF8E7"))
	_toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.58))
	_toast_label.add_theme_constant_override("shadow_offset_y", 2)
	_root.add_child(_toast_label)

	# Center-bottom soft contextual prompt
	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.offset_left = -240.0
	_prompt_label.offset_right = 240.0
	_prompt_label.offset_top = -86.0
	_prompt_label.offset_bottom = -52.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 16)
	_prompt_label.add_theme_color_override("font_color", Color("#FFF6E5"))
	_prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	_root.add_child(_prompt_label)

	# Compact warm dialogue card (bottom center)
	_dialogue_panel = _build_warm_panel(Color(0.16, 0.12, 0.09, 0.88), Color("#D6A548"))
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue_panel.offset_left = -330.0
	_dialogue_panel.offset_right = 330.0
	_dialogue_panel.offset_top = -170.0
	_dialogue_panel.offset_bottom = -50.0
	_dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN # Choices push the card up, not off the screen
	_dialogue_panel.visible = false
	_root.add_child(_dialogue_panel)

	var dbox := VBoxContainer.new()
	dbox.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(dbox)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 15)
	_speaker_lbl.add_theme_color_override("font_color", Color("#FFB85C"))
	dbox.add_child(_speaker_lbl)

	_line_lbl = Label.new()
	_line_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_lbl.add_theme_font_size_override("font_size", 16)
	_line_lbl.add_theme_color_override("font_color", Color("#FFF5E1"))
	dbox.add_child(_line_lbl)

	_topic_box = VBoxContainer.new()
	_topic_box.add_theme_constant_override("separation", 2)
	dbox.add_child(_topic_box)

	var dhint := Label.new()
	dhint.text = "[E] / [Space] Next"
	dhint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dhint.add_theme_font_size_override("font_size", 12)
	dhint.add_theme_color_override("font_color", Color("#D8C39A"))
	dbox.add_child(dhint)

	# Palm-Leaf Notebook spread ([J] / [N])
	_notebook = CozyNotebook.new()
	_notebook.setup(world, activities, mystery)
	_root.add_child(_notebook)

	# Bottom subtle controls line
	var hint := Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -34
	hint.offset_bottom = -10
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.text = "WASD Move/Paddle · Q/R Orbit · E Use · F Fish · J Notebook · T Mood · G Water · H Hide UI"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88, 0.78))
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	hint.add_theme_constant_override("shadow_offset_y", 1)
	_root.add_child(hint)

	player.washed_ashore.connect(_show_toast.bind("Too deep here. Rith climbs back out, dripping"))
	mood_mgr.mood_changed.connect(_on_mood_changed)
	activities.toast_emitted.connect(_show_toast)
	activities.stats_changed.connect(_on_stats_changed)
	mystery.toast_emitted.connect(_show_toast)
	mystery.dialogue_changed.connect(_on_dialogue_changed)
	mystery.topics_changed.connect(_on_topics_changed)
	mystery.notebook_changed.connect(_notebook.refresh)


func _on_mood_changed(mood_name: String, _idx: int) -> void:
	if _mood_label:
		_mood_label.text = "%s  [T]" % mood_name


func _on_stats_changed() -> void:
	if _stats_label:
		var n: int = _activities.basket.size()
		_stats_label.text = "Basket: %s  ·  Lanterns: %d" % ["empty" if n == 0 else str(n), _activities.lanterns_count]
	_notebook.refresh()


func _on_dialogue_changed(speaker: String, line: String) -> void:
	if speaker == "":
		_dialogue_panel.visible = false
	else:
		_speaker_lbl.text = speaker
		_line_lbl.text = line
		_dialogue_panel.visible = true


## Plain text choices: number key or click. One already asked is only a little paler.
func _on_topics_changed(topics: Array[Dictionary]) -> void:
	for old in _topic_box.get_children():
		_topic_box.remove_child(old)
		old.queue_free()
	for i in range(topics.size()):
		var b := Button.new()
		b.text = "%d   %s" % [i + 1, topics[i]["text"]]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE # Space must keep meaning "next"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15)
		var col := Color("#E8CF9C")
		col.a = 0.55 if topics[i]["asked"] else 1.0
		b.add_theme_color_override("font_color", col)
		b.pressed.connect(_mystery.choose_topic.bind(i))
		_topic_box.add_child(b)


func _show_toast(msg: String) -> void:
	if _toast_label:
		_toast_label.text = msg
		_toast_label.modulate.a = 1.0
		_toast_timer = maxf(3.4, msg.length() * 0.08)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	if ke.keycode == KEY_H:
		_visible_hud = not _visible_hud
		_root.visible = _visible_hud
	elif ke.keycode == KEY_J or ke.keycode == KEY_N:
		_notebook_open = not _notebook_open
		_notebook.set_open(_notebook_open)
	elif ke.keycode == KEY_ESCAPE and _notebook_open:
		_notebook_open = false
		_notebook.set_open(false)


func _process(delta: float) -> void:
	if _world and _water_label:
		_water_label.text = "Canal: %s  [G]" % ("Full" if _world.is_water_full() else "Low (dry beds open)")

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer < 0.7 and _toast_label:
			_toast_label.modulate.a = maxf(0.0, _toast_timer / 0.7)
	elif _toast_label:
		_toast_label.text = ""

	if not _player or not _prompt_label:
		return

	if _mystery.dialogue_open:
		_prompt_label.text = ""
		_player.block_bench_interact = true
		return

	var act_prompt: String = _activities.prompt_text if _activities else ""
	var mys_prompt: String = _mystery.prompt_text if _mystery else ""
	var chosen: String = act_prompt if act_prompt != "" else mys_prompt
	_player.block_bench_interact = chosen.contains("[E]")

	if chosen != "":
		_prompt_label.text = chosen
	elif _player.is_sitting:
		_prompt_label.text = "[E] or Move to stand up"
	elif _player.active_bench_label != "":
		_prompt_label.text = "[E] Sit & sketch view — %s" % _player.active_bench_label
	else:
		_prompt_label.text = ""


func _pill_label(parent: Node, txt: String) -> Label:
	var panel := _build_warm_panel(Color(0.11, 0.13, 0.16, 0.48), Color(1, 1, 1, 0.08))
	parent.add_child(panel)
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color("#FFF3DC"))
	panel.add_child(lbl)
	return lbl


func _build_warm_panel(bg: Color, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	return panel
