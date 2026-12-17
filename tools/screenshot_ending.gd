extends Node
## Saves two PNGs: the title screen, and the Act 1 end screen for a sample run.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_ending.tscn -- <title.png> <end.png>


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	get_tree().root.add_child.call_deferred(title)
	await _save(args[0])
	title.queue_free()

	GameState.reset()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await get_tree().physics_frame
	for card_id in ["c1_dry_field", "c2_measured_less", "c3_night_carts", "c4_side_gate", "c6_sale_order"]:
		GameState.add_card(card_id)
	for action in ["ledger_state = passed", "ledger_strength = strong", "dara_state = witness", "virendra_suspicion = 3"]:
		GameState.apply(action)
	GameState.day = 11
	district.get_node("DayHud").refresh()
	district.get_node("DayHud").show_act_end()
	await _save(args[1])
	get_tree().quit()


func _save(path: String) -> void:
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
