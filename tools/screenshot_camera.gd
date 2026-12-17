extends Node
## Saves three PNGs of the turnable camera (North canal drained): the start view, turned and zoomed in, turned the
## other way and zoomed out. Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_camera.tscn -- <start.png> <close.png> <far.png>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = district.player
	Water.set_gates([0, 2, 1])  # North gate closed: its canal is drained and walkable
	player.position = Vector3(10.5, 0, 9.5)
	player.snap_camera()
	await _save(args[0])

	player.camera_yaw = deg_to_rad(135)
	player.camera_zoom = 1.0
	player.snap_camera()
	await _save(args[1])

	player.camera_yaw = deg_to_rad(-100)
	player.camera_zoom = 0.0
	player.snap_camera()
	await _save(args[2])
	get_tree().quit()


func _save(path: String) -> void:
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
