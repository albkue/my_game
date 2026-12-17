extends Node
## Saves two screenshots of the M10 Beauty Corner:
##   1. Concept-art showcase view (matching place_canal_rice_fields.png framing)
##   2. Gameplay view following Rith on the paddy bund
## Run (needs a window):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_m10.tscn -- <showcase.png> <gameplay.png>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var corner: Node3D = load("res://scenes/world/beauty_corner.tscn").instantiate()
	get_tree().root.add_child.call_deferred(corner)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 1. Concept-art framing view (hide Rith's floating name/ring for clean benchmark shot).
	corner.set_showcase_view(true)
	corner.player.get_node("Name").visible = false
	await _save(args[0])

	# 2. Live gameplay camera centered on Rith on the paddy bund.
	corner.player.get_node("Name").visible = true
	corner.set_showcase_view(false)
	corner.player.camera_yaw = deg_to_rad(-18.0)
	corner.player.camera_zoom = 0.45
	corner.player.snap_camera()
	await _save(args[1])
	get_tree().quit()


func _save(path: String) -> void:
	for i in 22:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
