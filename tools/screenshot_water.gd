extends Node
## Saves two PNGs: the gate panel, and the water log after three days of measuring.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_water.tscn -- <gates.png> <log.png>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	GameState.reset()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = district.get_node("Player")
	var panel: CanvasLayer = district.get_node("WaterPanel")
	for child in district.get_children():
		if child.get("display_name") == "Gate wheel":
			player.position = child.position + Vector3(0, 0, 0.95)
	panel.edit_gates()
	await _save(args[0])
	panel._finish(false)

	for day in 3:
		Water.set_gates([2, 1, 0])
		Water.measure("town")
		Water.measure("field")
		GameState.sleep()
	panel.show_log()
	await _save(args[1])
	get_tree().quit()


func _save(path: String) -> void:
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
