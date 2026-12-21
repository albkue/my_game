extends Node
## Saves PNGs of the Night of Fire effects: the fires of a few segment 4 parts, seen from the game camera.
## Run (needs a window, not --headless):
##   Godot_v4.8-stable_win64_console.exe --path . res://tools/screenshot_fire.tscn -- <folder>

const FireEffects := preload("res://scenes/world/fire_effects.gd")
## Scene, zone, file name, and the act that starts the scene (act 4 would hand over to the segment runner,
## which changes scene; the fires are the same data, so the shot borrows the district's own act).
const SHOTS := [
	["palace_district", "town_gate", "1_palace_town_gate", 2],
	["palace_district", "sankara_hall", "2_palace_sankara_hall", 2],
	["river_district", "landing", "3_river_landing", 0],
	["river_district", "home", "4_river_home", 0],
]


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/segments/act4.json"))
	for shot: Array in SHOTS:
		GameState.reset()
		GameState.start_act(int(shot[3]))
		StoryDirector.skip_all()
		var world: Node3D = load("res://scenes/world/%s.tscn" % shot[0]).instantiate()
		get_tree().root.add_child.call_deferred(world)
		for i in 4:
			await get_tree().physics_frame
		world.player.frozen = true
		GameState.set_phase(4)
		world._update_light(true)
		world.player.position = world.zone_of(shot[1])
		world.player.snap_camera()
		var fire := Node3D.new()
		fire.set_script(FireEffects)
		world.add_child(fire)
		fire.setup(_fire_of(data, shot[0], shot[1]))
		for i in 90:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, shot[2]])
		world.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _fire_of(data: Dictionary, scene: String, zone: String) -> Array:
	for part: Dictionary in data["parts"]:
		for key: String in part["at"]:
			var spec: Dictionary = part["at"][key]
			if spec["scene"].ends_with(scene + ".tscn") and spec["zone"] == zone and spec.has("fire"):
				return spec["fire"]
	return []
