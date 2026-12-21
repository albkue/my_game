extends Node
## Saves the same view of a few maps at each graphics level (Low, Medium, High) and writes the frame rate of each
## into fps.txt, so the cost of a level can be seen next to its look. Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_lighting.tscn -- <folder>

const GraphicsQuality := preload("res://scenes/world/graphics_quality.gd")
## scene, act that starts it, phase (0 morning .. 4 night), zone to stand at, file prefix
const VIEWS := [
	["canal_district", 1, 3, "market", "canal_evening"],
	["palace_district", 2, 1, "courtyard", "palace_midday"],
	["work_site", 3, 2, "embankment_west", "worksite_afternoon"],
	["river_district", 0, 3, "landing", "river_evening"],
]


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var folder := OS.get_cmdline_user_args()[0]
	var report := FileAccess.open(folder + "/fps.txt", FileAccess.WRITE)
	for view: Array in VIEWS:
		GameState.reset()
		GameState.start_act(int(view[1]))
		StoryDirector.skip_all()
		var world: Node3D = load("res://scenes/world/%s.tscn" % view[0]).instantiate()
		get_tree().root.add_child.call_deferred(world)
		for i in 4:
			await get_tree().physics_frame
		world.player.frozen = true
		GameState.set_phase(int(view[2]))
		world._update_light(true)
		world.player.position = world.zone_of(view[3])
		world.player.snap_camera()
		await get_tree().create_timer(2.5).timeout  # the sun and sky ease to the phase over about a second
		for level in 3:
			GraphicsQuality.apply(world.environment, level)
			await get_tree().create_timer(1.5).timeout  # SDFGI needs a moment to build
			var started := Time.get_ticks_msec()
			for i in 120:
				await get_tree().process_frame
			var fps := 120.0 / maxf((Time.get_ticks_msec() - started) / 1000.0, 0.001)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [folder, view[4], GraphicsQuality.LEVELS[level]])
			report.store_line("%s %s %.0f fps" % [view[4], GraphicsQuality.LEVELS[level], fps])
		world.queue_free()
		await get_tree().process_frame
	report.close()
	get_tree().quit()
