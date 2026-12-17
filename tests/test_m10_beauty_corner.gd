extends Node
## M10 checks: Canal District Beauty Corner (24 m x 24 m visual-target benchmark).
## Verifies sculpted terrain elevation, all Visual Style Guide checklist landmarks, telephoto camera,
## ACES/SSAO/fog look-dev, and Rith walking smoothly across sculpted bunds and the hamlet mound.
## Run: Godot_console.exe --headless --path . --quit-after 8000 res://tests/test_m10_beauty_corner.tscn

var _failed := false


func _ready() -> void:
	await get_tree().process_frame
	var corner: Node3D = load("res://scenes/world/beauty_corner.tscn").instantiate()
	get_tree().root.add_child(corner)
	await _frames(2)

	# 1. Sculpted terrain elevation (not flat 0 m slabs).
	var canal_h: float = corner.terrain_height(corner.CANAL_X_CENTER, 14.0)
	var paddy_h: float = corner.terrain_height(10.8, 18.0)
	var bund_h: float = corner.terrain_height(13.6, 17.6)
	var mound_h: float = corner.terrain_height(14.8, 8.8)
	_check(canal_h < -0.55, "canal channel is carved deeply below ground (y = %.2f)" % canal_h)
	_check(paddy_h < bund_h - 0.15, "rice paddy bed sits lower than its surrounding earth bund (paddy %.2f < bund %.2f)" % [paddy_h, bund_h])
	_check(mound_h > 0.35, "hamlet sits on a gently raised grassy mound (y = %.2f)" % mound_h)

	# 2. All Beauty Corner checklist landmarks exist.
	for key in ["terrain", "water", "village_pond", "gate_house", "stilt_houses", "buffalo", "ox_cart", "palms", "paddies", "estate_wall", "horizon", "rith"]:
		_check(corner.checklist_nodes.has(key) and is_instance_valid(corner.checklist_nodes[key]), "Beauty Corner includes %s" % key)

	# 3. Telephoto camera & atmospheric look-dev match Visual Style Guide.
	_check(corner.showcase_camera.fov >= 28.0 and corner.showcase_camera.fov <= 36.0, "showcase camera uses telephoto FOV (%.1f deg)" % corner.showcase_camera.fov)
	_check(corner.environment.tonemap_mode == Environment.TONE_MAPPER_ACES and corner.environment.ssao_enabled and corner.environment.fog_enabled,
		"WorldEnvironment enables ACES tonemapping, SSAO, and atmospheric fog")

	# 4. Playable Rith walks smoothly and follows the sculpted 3D terrain heightfield.
	var player: CharacterBody3D = corner.player
	var start_pos := player.position
	Input.action_press("ui_up")
	await _frames(40)
	Input.action_release("ui_up")
	await _frames(4)
	_check(player.position.z < start_pos.z - 0.8, "Rith walks across the Beauty Corner bunds (z %.2f -> %.2f)" % [start_pos.z, player.position.z])
	var expected_y: float = corner.terrain_height(player.position.x, player.position.z)
	_check(absf(player.position.y - expected_y) < 0.25, "Rith follows smooth sculpted terrain height (y %.2f vs %.2f)" % [player.position.y, expected_y])

	# 5. Camera toggle switches cleanly between gameplay and showcase view.
	corner.set_showcase_view(true)
	_check(corner.showcase_camera.current, "showcase camera activates cleanly")
	corner.set_showcase_view(false)
	_check(player.camera.current, "gameplay camera restores cleanly")

	corner.queue_free()
	await _frames(1)
	get_tree().quit(1 if _failed else 0)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	_failed = _failed or not ok
