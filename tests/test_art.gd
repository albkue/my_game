extends Node
## Checks for the AI-generated placeholder art: portraits in dialogue, the title and end paintings.
## Run as a scene: Godot_console.exe --headless --path . res://tests/test_art.tscn

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await _frames(1)
	var box: CanvasLayer = district.get_node("DialogueBox")
	var portrait: TextureRect = box._portrait

	# Grey-box figures wear each character's colours from data/characters.json.
	var Figure := load("res://scenes/characters/figure.gd")
	var rith_body: Node3D = district.player.get_node("Body")
	_check(rith_body.cloth_material.albedo_color == Figure.look_for("Rith")["cloth"], "Rith wears his indigo cloth")
	var ta_som: Node = null
	for child in district.get_children():
		if child.get("display_name") == "Ta Som":
			ta_som = child
	_check(ta_som != null and ta_som._material.albedo_color == Figure.look_for("Ta Som")["cloth"], "Ta Som wears his own colour")
	var crimson: Color = Figure.look_for("Lord Virendra")["cloth"]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json"))
	var wearing_crimson: Array = []
	for who: String in data["characters"]:
		if Figure.look_for(who)["cloth"] == crimson:
			wearing_crimson.append(who)
	wearing_crimson.sort()
	_check(wearing_crimson == ["Crimson guard", "Lord Virendra", "Steward Heng", "Virendra's man"], "only Virendra's household wears crimson (%s)" % [wearing_crimson])
	_check(Figure.look_for("Chenda")["top"] != null and Figure.look_for("Bopha")["top"] != null,
		"the two girls under 18 are always covered above the waist")

	box.play("pheap_day2")
	await _frames(1)
	_check(box._runner.speaker == "Pheap" and portrait.visible and portrait.texture != null, "Pheap's lines show her portrait")
	_press_to_speaker(box, "Rith")
	_check(box._runner.speaker == "Rith" and portrait.visible, "Rith's lines (and thoughts) show his portrait")
	var rith_texture := portrait.texture
	_press_to_speaker(box, "Pheap")
	_check(portrait.texture != rith_texture, "the portrait changes with the speaker")
	for i in 20:
		if not box.active:
			break
		_push("interact")
		await _frames(1)
	await _frames(2)

	box.play("sambath_day1")
	await _frames(1)
	_check(box._runner.speaker == "Sambath" and not portrait.visible, "a speaker without a portrait shows none")
	box.play_data({"nodes": {"start": {"text": "x"}}})
	for i in 30:
		if not box.active:
			break
		_push("interact")
		await _frames(1)

	var hud: CanvasLayer = district.get_node("DayHud")
	_check(hud.end_backdrop.texture != null and not hud.end_backdrop.visible, "the end painting is loaded and hidden during play")
	hud.show_act_end()
	_check(hud.end_backdrop.visible and hud.end_panel.visible, "the end screen shows the moat painting and the summary")
	district.queue_free()
	await _frames(1)

	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	get_tree().root.add_child(title)
	await _frames(1)
	var found := false
	for child in title.get_children():
		if child is TextureRect and child.texture != null:
			found = true
	_check(found, "the title screen has its painting")
	title.queue_free()
	get_tree().quit(1 if _failed else 0)


func _press_to_speaker(box: CanvasLayer, speaker: String) -> void:
	for i in 12:
		if box._runner.speaker == speaker or not box.active:
			return
		box._runner.advance()
		box._show_current()


func _push(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	get_tree().root.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
