extends SceneTree
## M1 check: Rith moves, and is stopped by water and buildings.
## Run: Godot_console.exe --headless --path . -s res://tests/test_m1_movement.gd

func _initialize() -> void:
	_run()


func _run() -> void:
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	root.add_child(district)
	await physics_frame
	var player: CharacterBody3D = district.get_node("Player")
	var start := player.position
	# Units are tiles (1 tile = 1 m); Rith's box is 0.75 wide, so his edge is 0.375 from his centre.

	# East from the start tile: the first canal begins at x = 7.
	await _hold("ui_right", 120)
	var x := player.position.x
	_check(x > start.x + 1.0, "Rith moves right (from %.2f to %.2f)" % [start.x, x])
	_check(x < 7.0 - 0.34, "Rith is stopped by the canal (x = %.2f)" % x)

	# South, in the gap beside Rith's house: the river begins at z = 21.
	await _hold("ui_down", 120)
	var z := player.position.z
	_check(z > start.z + 0.6, "Rith moves south (from %.2f to %.2f)" % [start.z, z])
	_check(z < 21.0 - 0.34, "Rith is stopped by the river (z = %.2f)" % z)
	_check(absf(player.position.y) < 0.001, "Rith stays on the ground (y = %.3f)" % player.position.y)

	# Directly south of Rith's house (tiles x 2-5, rows 16-19, so its south face is z = 20):
	# walking north must stop with Rith's edge on the house, at z = 20 + 0.375.
	player.position = Vector3(4, 0, 20.6)
	await _hold("ui_up", 60)
	var house_z := player.position.z
	_check(absf(house_z - 20.375) < 0.05, "Rith is stopped by the house (z = %.2f)" % house_z)

	# The fixed three-quarter camera looks down at Rith from above and to the south.
	player.snap_camera()
	var camera: Camera3D = player.camera
	_check(camera.global_position.y > 5.0 and camera.global_position.z > player.position.z,
		"the camera is above and south of Rith")
	_check(is_equal_approx(camera.rotation_degrees.x, -player.CAMERA_PITCH_DEGREES) and camera.rotation_degrees.y == 0.0,
		"the camera keeps its fixed angle")

	quit(1 if _failed else 0)


var _failed := false


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	for i in frames:
		await physics_frame
	Input.action_release(action)
	await physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
