extends Node
## Saves one clean PNG of each map (no HUD, no dialogue): the river district, the canal district, the palace
## grounds, the work site and the survivors' camp, and two views of the Night of Fire (the Cham boats at the
## embankment, the water-gate house). Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_maps.tscn -- <folder>

const Seg := preload("res://scenes/systems/segment_runner.gd")
const SHOTS := [
	# name, act, scene, phase (0 morning .. 4 night), where (x, z in metres), camera zoom (0 far .. 1 near), night part ("" = none), camera yaw
	["map_river_district", 0, "river_district", 2, Vector2(36.5, 22.5), 0.2, "", 0.0],
	["map_canal_district", 1, "canal_district", 0, Vector2(24.0, 12.0), 0.0, "", 0.0],
	["map_palace_district", 2, "palace_district", 3, Vector2(60.0, 28.0), 0.15, "", 0.0],
	["map_work_site", 3, "work_site", 1, Vector2(18.5, 9.0), 0.2, "", 0.0],
	["map_survivors_camp", 5, "survivors_camp", 2, Vector2(14.0, 12.0), 0.2, "", 0.0],
	["night_boats_at_the_embankment", 4, "work_site", 4, Vector2(50.0, 31.0), 0.3, "s3_kosal", PI],
	["night_water_gate_house", 4, "canal_district", 4, Vector2(8.0, 9.0), 0.3, "s2_rith", 0.0],
]


func _ready() -> void:
	await get_tree().process_frame  # the root is busy while this scene starts
	var folder := OS.get_cmdline_user_args()[0]
	for shot: Array in SHOTS:
		await _shot(shot, folder)
	get_tree().quit()


func _shot(shot: Array, folder: String) -> void:
	GameState.reset()
	GameState.start_act(int(shot[1]))
	StoryDirector.skip_all()
	if shot[6] != "":  # a part of the night: its start state, so its props (the boats) exist
		Seg.begin_night()
		var done := []
		for part: Dictionary in Seg.parts():
			if part["id"] == shot[6]:
				break
			done.append(part["id"])
		Seg.night()["done"] = done
		Seg.night()["part"] = shot[6]
	var scene: Node3D = load("res://scenes/world/%s.tscn" % shot[2]).instantiate()
	get_tree().root.add_child(scene)
	for i in 120:  # the river district builds a little later than the others
		await get_tree().process_frame
		if scene.get("player") != null and scene.hud != null:
			break
	var player: CharacterBody3D = scene.player
	player.frozen = true
	scene.hud.hide()
	scene.dialogue_box.hide()
	GameState.set_phase(int(shot[3]))
	scene._update_light(true)
	var at: Vector2 = shot[4]
	player.position = Vector3(at.x, 0, at.y)
	player.camera_zoom = float(shot[5])
	player.camera_yaw = float(shot[7])
	player.snap_camera()
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, shot[0]])
	scene.queue_free()
	await get_tree().process_frame
