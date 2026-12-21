extends Node
## Saves PNGs of every character in data/characters.json standing in rows, to compare the looks side by side.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_npc_lineup.tscn -- <folder>

const Figure := preload("res://scenes/characters/figure.gd")
const PER_ROW := 9


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json"))
	var names: Array = looks["characters"].keys()
	var world := Node3D.new()
	add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.9, 0.88, 0.82)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	world.add_child(sun)
	var rows := ceili(float(names.size()) / PER_ROW)
	for i in names.size():
		var figure := Figure.new()
		figure.setup(names[i])
		figure.position = Vector3((i % PER_ROW) * 1.5, 0, (i / PER_ROW) * 2.2)
		world.add_child(figure)
		var label := Label3D.new()
		label.text = names[i]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.0045
		label.no_depth_test = true
		label.position = figure.position + Vector3(0, 2.05, 0)
		world.add_child(label)
	var camera := Camera3D.new()
	camera.fov = 30
	var center := Vector3((PER_ROW - 1) * 0.75, 0.9, (rows - 1) * 1.1)
	camera.position = center + Vector3(0, 3.6, 17.0)
	world.add_child(camera)
	camera.look_at(center, Vector3.UP)
	camera.current = true
	get_window().size = Vector2i(1700, 900)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder + "/lineup.png")
	get_tree().quit()
