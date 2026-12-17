extends Node
## Saves a PNG of a conversation at its first choice screen (Pheap's by default), for checking the layout.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_dialogue.tscn -- <output.png> [phase 0-4] [dialogue id]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var player: CharacterBody3D = district.get_node("Player")
	var box: CanvasLayer = district.get_node("DialogueBox")
	if args.size() > 1:
		GameState.phase = int(args[1])
		district._update_light()
		district.hud.refresh()
	if args.size() > 2:
		player.frozen = true
		box.play(args[2])
	else:
		for child in district.get_children():
			if child.get("display_name") == "Pheap":
				player.position = child.position + Vector3(-1.25, 0, 0)
		for i in 3:
			await get_tree().physics_frame
		_press()
	for i in 10:
		await get_tree().physics_frame
		if not box._runner.choices.is_empty():
			break
		_press()
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()


func _press() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	get_tree().root.push_input(event)
