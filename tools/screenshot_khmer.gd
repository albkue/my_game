extends Control
## Saves one PNG of Khmer text in the game's UI font (through system fallback), so a Khmer reader
## can check the shaping by eye. Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_khmer.tscn -- <khmer.png>


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color(0.1, 0.09, 0.08)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var label := Label.new()
	label.text = "ខ្មែរ\nទឹកនៅបារាយណ៍ទាបណាស់\nThe water in the baray is very low."
	label.add_theme_font_size_override("font_size", 48)
	label.position = Vector2(60, 60)
	add_child(label)
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
