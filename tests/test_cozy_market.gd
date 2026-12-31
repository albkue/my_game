extends Node
## Cozy Slice checks: fish go into a basket, Mae Srey cooks them, two stalls trade them for colours.
## Drives the real scene with key events. Add "-- --shots=<folder>" (without --headless) for pictures.
## Run: Godot_console.exe --headless --path . --quit-after 8000 res://tests/test_cozy_market.tscn

var _failed := false
var _s: Node3D
var _shots := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	await get_tree().process_frame
	_s = load("res://scenes/cozy_slice/cozy_slice.tscn").instantiate()
	get_tree().root.add_child(_s)
	await _frames(5)
	var act: CozyActivities = _s.activities
	var mys: CozyMystery = _s.mystery

	# 0. The landing is dry land and Rith can walk from the spawn to the end of the pier.
	var w: CozyWorldBuilder = _s.world
	for p: Vector3 in [w.spawn_position, w.npc_mae_pos, w.hearth_pos, w.npc_dyer_pos, w.npc_lampwright_pos, Vector3(-29.6, 0, 3.4), w.npc_pheap_pos]:
		var h: float = w.sample_ground_height(p.x, p.z)
		_check(h > CozyWorldBuilder.WATER_FULL + 0.3, "dry ground at (%.0f, %.0f), %.2f m" % [p.x, p.z, h])
	for c in w.canoe_nodes:
		_check(w.get_canal_signed_dist(c.global_position.x, c.global_position.z) < -1.0, "canoe floats in the canal")
	await _shot("spawn")
	for p: Vector2 in [Vector2(-32.6, -6.4), Vector2(-29.4, -8.9), Vector2(-24.2, -7.2)]:
		await _walk_to(p)
	_check(act.prompt_text.contains("[F] Cast"), "the pier is reached on foot (at %s)" % _s.player.global_position)
	await _shot("pier")

	# 1. A real cast, bite and catch puts the fish in the basket.
	await _key(KEY_F)
	_check(act.fish_state == CozyActivities.FishState.WAITING, "F on the pier casts the line")
	act._fish_timer = 0.0
	await _frames(3)
	await _key(KEY_F)
	_check(act.basket.size() == 1 and act.fish_count == 1, "a catch goes into the basket")
	act.basket.clear()

	# 2. Every catch has a use, and the first talk with Mae is never replaced by cooking.
	for f in CozyActivities.FISH_TABLE:
		_check(f["name"] == CozyMystery.SANDAL or CozyMystery.DISHES.has(f["name"]), "%s has a dish" % f["name"])
	act.basket.assign(["Silver Carp", "Silver Carp", "Mekong Catfish", CozyMystery.SANDAL])
	await _stand(_s.world.npc_mae_pos + Vector3(1.4, 0.3, 0.6))
	_check(mys.prompt_text == "[E] Talk to Mae Srey", "first meeting is a talk (%s)" % mys.prompt_text)
	await _key(KEY_E)
	await _close()
	_check(act.basket.size() == 4, "the first talk takes nothing")

	# 3. Cooking prefers new dishes; repeats do not add notebook entries.
	await _key(KEY_E)
	await _shot("cook")
	_check(mys.cooked_dishes == ["Silver Carp"] and act.basket.size() == 3, "carp is cooked")
	await _close()
	await _key(KEY_E)
	await _close()
	_check(mys.cooked_dishes == ["Silver Carp", "Mekong Catfish"], "the uncooked catfish goes before the second carp")
	await _key(KEY_E)
	await _close()
	_check(not act.basket.has(CozyMystery.SANDAL) and mys.cooked_dishes.size() == 2, "the sandal is given back, not cooked")

	# 4. Stalls: no fish means a talk, a sandal is no payment, a fish changes the colour.
	act.basket.assign([CozyMystery.SANDAL])
	await _stand(_s.world.npc_dyer_pos + Vector3(-0.8, 0.3, 2.2))
	_check(mys.prompt_text == "[E] Talk to the cloth dyer", "a sandal buys nothing (%s)" % mys.prompt_text)
	act.basket.assign(["Golden Rasbora", "Silver Carp"])
	await _frames(2)
	await _shot("dyer_prompt")
	await _key(KEY_E)
	_check(act.basket == ["Golden Rasbora"], "the stall takes the fish Mae has already cooked")
	await _wait(1.0)
	_check(_s.player._scarf_mat.albedo_color.is_equal_approx(CozyMystery.SCARF_DYES[0]["color"]), "the scarf changes colour")
	await _shot("scarf")
	await _close()
	await _stand(_s.world.npc_lampwright_pos + Vector3(1.0, 0.3, 2.0))
	_check(mys.prompt_text.begins_with("[E] Trade Golden Rasbora for lotus pink"), "lamp maker offers a trade (%s)" % mys.prompt_text)
	await _key(KEY_E)
	await _close()
	_check(act.basket.is_empty(), "the lamp maker is paid")
	_s.world.spawn_released_lantern()
	_check(_s.world.lantern_lights[-1].light_color == CozyMystery.LANTERN_TINTS[0]["color"], "released lanterns use the traded colour")
	_check(_s.world.lantern_lights[0].light_color == CozyWorldBuilder.COL_LANTERN, "village lanterns keep their colour")

	# 5. An open conversation keeps E, G and F to itself.
	await _key(KEY_E)
	var full: bool = _s.world.is_water_full()
	await _key(KEY_G)
	_check(mys.dialogue_open and _s.world.is_water_full() == full, "G does not turn the sluice during a talk")
	await _close()
	_check(not _s.player.external_control, "the player can walk again after a talk")

	# 6. Deep water: wade at the bank, climb back after a fall, cross when the canal is drained.
	var washed := [0]
	_s.player.washed_ashore.connect(func() -> void: washed[0] += 1)
	var bank := Vector3(-29.5, 1.0, -1.0)
	var far_bank := Vector2(-18.5, 2.5)
	await _stand(bank)
	await _walk_to(far_bank, 150)
	_check(w.get_water_y() - _s.player.global_position.y < 0.9 and washed[0] == 0, "Rith stops at wading depth (%.2f m)" % (w.get_water_y() - _s.player.global_position.y))
	_check(_s.player.global_position.x < -24.0, "he does not cross the full canal on foot")
	await _shot("wade")
	await _walk_to(Vector2(bank.x, bank.z), 150)
	_check(_s.player.global_position.y > 0.2, "he can walk back out")
	await _stand(Vector3(-24.2, 0.7, -7.2))
	await _walk_to(Vector2(-19.5, -5.5), 90)
	_check(washed[0] > 0 and _s.player.global_position.y > 0.2, "walking off the pier puts him back on it")
	washed[0] = 0
	w.toggle_water_level()
	await _wait(2.5)
	await _stand(bank)
	await _walk_to(far_bank)
	_check(_s.player.global_position.distance_to(Vector3(far_bank.x, _s.player.global_position.y, far_bank.y)) < 1.0 and washed[0] == 0, "the drained canal can be crossed")
	await _stand(Vector3(-23.5, -1.2, 1.0))
	w.toggle_water_level()
	await _wait(2.5)
	_check(washed[0] == 1 and _s.player.global_position.y > CozyWorldBuilder.WATER_FULL, "a filling canal puts him ashore once")

	if _shots != "":
		await _key(KEY_J)
		await _shot("notebook")
		await _key(KEY_J)
		_s.mood_mgr.cycle_mood()
		await _stand(_s.world.shrine_steps_pos + Vector3(0, 0.5, 0))
		for i in 3:
			await _key(KEY_E)
		await _wait(3.0)
		await _shot("lanterns")
	print("COZY MARKET: ", "FAILED" if _failed else "all checks passed")
	get_tree().quit(1 if _failed else 0)


func _stand(pos: Vector3) -> void:
	_s.player.global_position = pos
	_s.player.velocity = Vector3.ZERO
	await _frames(20)


## Holds W with the camera turned toward the target, like a player would.
func _walk_to(target: Vector2, max_steps: int = 400) -> void:
	_send(KEY_W, true)
	for i in max_steps:
		var d: Vector2 = target - Vector2(_s.player.global_position.x, _s.player.global_position.z)
		if d.length() < 0.6:
			break
		_s.player._cam_yaw = atan2(-d.x, -d.y)
		_s.player._cam_yaw_target = _s.player._cam_yaw
		await get_tree().physics_frame
	_send(KEY_W, false)
	await _frames(10)


func _send(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func _key(code: Key) -> void:
	for down in [true, false]:
		_send(code, down)
		await _frames(2)


func _close() -> void:
	for i in 6:
		if not _s.mystery.dialogue_open:
			break
		await _key(KEY_SPACE)
	await _frames(2)


func _shot(shot_name: String) -> void:
	if _shots == "":
		return
	await _wait(1.2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_shots, shot_name])


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	print("PASS: " if ok else "FAIL: ", what)
	if not ok:
		_failed = true
