extends Node
## Saves three PNGs with the AI art in place: the title, a portrait conversation, the end screen.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_art.tscn -- <title.png> <talk.png> <end.png>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	get_tree().root.add_child.call_deferred(title)
	await _save(args[0])
	title.queue_free()

	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await get_tree().physics_frame
	district.player.frozen = true
	district.dialogue_box.play("pheap_day2")
	await _save(args[1])
	district.dialogue_box._runner.advance()
	district.dialogue_box._runner.advance()
	district.dialogue_box._runner.advance()
	district.dialogue_box._runner.advance()
	district.dialogue_box._runner.advance()
	district.dialogue_box._show_current()
	GameState.apply("ledger_state = passed")
	GameState.apply("ledger_strength = strong")
	GameState.day = 11
	district.get_node("DayHud").refresh()
	district.get_node("DayHud").show_act_end()
	district.dialogue_box._panel.hide()
	await _save(args[2])
	get_tree().quit()


func _save(path: String) -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
