extends Node
## Saves PNGs of the palace and temple grounds: the quarters, the courtyard, the banquet pavilion, the garden
## at night and the kitchens. Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_act2.tscn -- <folder>


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	GameState.reset()
	GameState.start_act(2)
	var district: Node3D = load("res://scenes/world/palace_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = district.player
	await _shot(district, player, 0, Vector3(8.5, 0, 41.5), folder + "/1_quarters.png")
	await _shot(district, player, 1, Vector3(14.5, 0, 26.5), folder + "/2_courtyard.png")
	await _shot(district, player, 3, Vector3(57.5, 0, 28.5), folder + "/3_banquet.png")
	await _shot(district, player, 4, Vector3(58.5, 0, 13.5), folder + "/4_garden_night.png")
	await _shot(district, player, 2, Vector3(45.5, 0, 42.5), folder + "/5_kitchens.png")
	get_tree().quit()


func _shot(district: Node3D, player: CharacterBody3D, phase: int, at: Vector3, path: String) -> void:
	GameState.set_phase(phase)
	district._update_light(true)
	player.position = at
	player.snap_camera()
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
