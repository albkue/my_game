extends Node
## Saves PNGs of the prologue: the house at dawn, the walkway with the basket, the landing at midday,
## the reeds at dusk and the walkway at night with the guard.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_act0.tscn -- <folder>


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	GameState.reset()
	GameState.start_act(0)
	var district: Node3D = load("res://scenes/world/river_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = district.player
	district.hud.set_glyph("move")
	district.hud.caption("Mae Srey", "There she is.")
	await _shot(district, player, "b2a_move", 0, Vector3(6.5, 0, 8.5), folder + "/1_house.png")
	GameState.systems.erase("tutorial")
	await _shot(district, player, "b3a_basket", 1, Vector3(9.5, 0, 8.7), folder + "/1b_use.png")
	district.hud.set_glyph("")
	await _shot(district, player, "b3b_carry", 0, Vector3(20, 0, 8), folder + "/2_walkway.png")
	await _shot(district, player, "b5a_yay_mom", 1, Vector3(36, 0, 22), folder + "/3_landing.png")
	await _shot(district, player, "b8b_indra", 3, Vector3(55, 0, 23), folder + "/4_reeds.png")
	await _shot(district, player, "b9b_cross", 4, Vector3(20, 0, 8), folder + "/5_night.png")
	get_tree().quit()


func _shot(district: Node3D, player: CharacterBody3D, beat: String, phase: int, at: Vector3, path: String) -> void:
	Tutorial.jump_to(beat)
	GameState.set_phase(phase)
	district._update_light(true)
	player.position = at
	player.snap_camera()
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
