extends Node
## Saves a PNG of the investigation board midway through Act 1, with two cards picked.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_board.tscn -- <board.png>


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	GameState.reset()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child.call_deferred(district)
	await get_tree().physics_frame
	await get_tree().physics_frame
	GameState.day = 6
	for card_id in ["c1_dry_field", "c2_measured_less", "c3_night_carts", "c4_side_gate", "c5_orders_from_above"]:
		GameState.add_card(card_id)
	Board.link("c1_dry_field", "c2_measured_less")
	var board: CanvasLayer = district.get_node("BoardPanel")
	board.show_board()
	board.select("c3_night_carts", true)
	board.select("c4_side_gate", true)
	for i in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
