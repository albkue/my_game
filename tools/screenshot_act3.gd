extends Node
## Saves PNGs of the work site: the camp, the gallery with the relief panel, the stone landing, the embankment
## and the shut gate. Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_act3.tscn -- <folder>


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	GameState.reset()
	GameState.start_act(3)
	StoryDirector.skip_all()
	var site: Node3D = load("res://scenes/world/work_site.tscn").instantiate()
	get_tree().root.add_child.call_deferred(site)
	for i in 4:
		await get_tree().physics_frame
	var player: CharacterBody3D = site.player
	player.frozen = true
	GameState.systems["act3"] = {"relief": ["glory", "people", "people"]}
	GameState.apply("relief_phases = 3")
	await _shot(site, player, 0, Vector3(11.5, 0, 32.5), folder + "/1_camp.png")
	await _shot(site, player, 1, Vector3(18.5, 0, 6.5), folder + "/2_gallery.png")
	await _shot(site, player, 2, Vector3(50.5, 0, 19.5), folder + "/3_landing.png")
	await _shot(site, player, 2, Vector3(62.5, 0, 33.5), folder + "/4_embankment.png")
	GameState.apply("wall_watch = 5")
	await _shot(site, player, 2, Vector3(41.5, 0, 32.0), folder + "/5_gate_shut.png")
	get_tree().quit()


func _shot(site: Node3D, player: CharacterBody3D, phase: int, at: Vector3, path: String) -> void:
	GameState.set_phase(phase)
	site._update_light(true)
	player.position = at
	player.snap_camera()
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
