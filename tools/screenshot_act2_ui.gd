extends Node
## Saves PNGs of Act 2's screens: a court conversation with tone icons and the Read-face prompt, the reading
## and the hidden reply, the dance, the people who show `watched`, and the shut temple gate.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_act2_ui.tscn -- <folder>

const Dance := preload("res://scenes/systems/dance.gd")


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	GameState.reset()
	GameState.start_act(2)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/palace_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	for i in 4:
		await get_tree().physics_frame
	var player: CharacterBody3D = district.player
	player.frozen = true
	var box: CanvasLayer = district.dialogue_box
	GameState.set_phase(2)
	player.position = Vector3(12.5, 0, 40.5)
	player.snap_camera()
	# 1: a court conversation, a face that can be read.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue/a2_leakena_day1.json"))
	box.play_data(data)
	await _settle()
	for i in 12:  # on to the line that has replies and a face to read
		if box._runner.can_read():
			break
		_action("interact")
		await _settle()
	await _shot(folder + "/1_court_reply.png")
	_action("read_face")
	await _settle()
	await _shot(folder + "/2_face_read.png")
	while box.active:
		_action("interact")
		await get_tree().physics_frame
		await get_tree().physics_frame
		if box._runner.choices.size() > 0:
			_key(KEY_1)
	# 2: the dance.
	var dance := Dance.new()
	district.add_child(dance)
	dance.begin()
	await _frames(70)
	await _shot(folder + "/3_dance_glance.png")
	_action("ui_right")
	await _frames(110)
	await _shot(folder + "/4_dance_window.png")
	dance.queue_free()
	# 3: watched shown through people, and the shut gate.
	GameState.set_phase(1)
	GameState.apply("watched = 3")
	player.position = Vector3(14.5, 0, 33.5)
	player.snap_camera()
	await _settle()
	await _shot(folder + "/5_watched_3.png")
	GameState.apply("watched = 5")
	player.position = Vector3(26.0, 0, 22.5)
	player.snap_camera()
	await _settle()
	await _shot(folder + "/6_gate_shut.png")
	get_tree().quit()


func _settle() -> void:
	for i in 24:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


func _action(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	get_tree().root.push_input(e)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	get_tree().root.push_input(e)
