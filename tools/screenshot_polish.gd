extends Node
## Saves three PNGs: canals and gates by day, a watchman at night, and the journal.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_polish.tscn -- <day.png> <night.png> <journal.png>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	GameState.apply("rod_quest = asked")
	GameState.add_card("c1_dry_field")
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = district.player
	Water.set_gates([2, 0, 1])
	player.position = Vector3(10.5, 0, 9.5)
	player.snap_camera()
	await _save(args[0], 40)

	GameState.day = 4
	GameState.phase = 4
	district._update_light(true)
	district._update_watchmen()
	district.get_node("DayHud").refresh()
	player.position = Vector3(15, 0, 8)
	player.snap_camera()
	await _save(args[1], 60)

	district.journal_panel.show_journal()
	await _save(args[2], 5)
	get_tree().quit()


func _save(path: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
