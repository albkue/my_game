extends Node
## Slice 3 map test for Act 5 ("Ashes"): survivors_camp.tscn dimensions, zones, Board,
## sealed old-channel gate (knows_old_channels), lighting, and acts.json scene link.

var _camp: Node3D
var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.start_act(5)
	_check(GameState.act_info().get("scene", "") == "res://scenes/world/survivors_camp.tscn", "acts.json links act 5 to survivors_camp.tscn")

	_camp = load("res://scenes/world/survivors_camp.tscn").instantiate()
	get_tree().root.add_child(_camp)
	await get_tree().process_frame
	await get_tree().process_frame

	_check(_camp.map_size == Vector2i(40, 30), "survivors_camp is 40 by 30 tiles (inside 40x40 budget)")
	_check(_camp.player != null and _camp.player.hero == "Chenda", "player spawns as Chenda")
	_check(_camp.zones.has("camp") and _camp.zones.has("reservoir") and _camp.zones.has("channel_gate") and _camp.zones.has("reunion"), "core camp zones exist")
	_check(_camp.zones.has("camp_table") and _camp.zones.has("lim_stall") and _camp.zones.has("road_in"), "utility camp zones exist")

	var has_board := false
	var has_camp_table := false
	for child in _camp.get_children():
		if child.get("action") == "board":
			has_board = true
		if child.get("action") == "camp":
			has_camp_table = true
	_check(has_board, "investigation board exists at camp")
	_check(has_camp_table, "camp table interactable exists at camp")

	# QA-05 companion visibility follows alive / trust_farmers flags
	var companions := {
		"Rith": ["rith_alive", true, false],
		"Bopha": ["bopha_alive", true, false],
		"Kosal": ["kosal_alive", true, false],
		"Mae Srey": ["mae_srey_alive", true, false],
		"Sankara": ["sankara_alive", true, false],
		"Pheap": ["trust_farmers", 2, 0],
	}
	for npc_name: String in companions:
		var spec: Array = companions[npc_name]
		var flag_name: String = spec[0]
		GameState.set_flag(flag_name, spec[1])
		await get_tree().process_frame
		var npc: Node3D = null
		for child in _camp.get_children():
			if child.get("display_name") == npc_name:
				npc = child
				break
		_check(npc != null and npc.visible, "%s visible when %s is %s" % [npc_name, flag_name, str(spec[1])])
		GameState.set_flag(flag_name, spec[2])
		await get_tree().process_frame
		_check(npc != null and not npc.visible, "%s hidden when %s is %s" % [npc_name, flag_name, str(spec[2])])

	# Sealed old-channel gate responds to knows_old_channels
	_check(not _camp.door_open("old_channel_0"), "old channel gate shut when knows_old_channels is false")
	GameState.set_flag("knows_old_channels", true)
	await get_tree().process_frame
	_check(_camp.door_open("old_channel_0") and _camp.door_open("old_channel_3"), "old channel gate opens when knows_old_channels is true")
	GameState.set_flag("knows_old_channels", false)
	await get_tree().process_frame
	_check(not _camp.door_open("old_channel_0"), "old channel gate shuts again when flag cleared")

	# Lamps off by day, lit at evening/night
	GameState.set_phase(0)
	_check(_camp._lamps[0].light_energy == 0.0, "camp lamps off in morning")
	GameState.set_phase(3)
	_check(_camp._lamps[0].light_energy > 0.0, "camp lamps lit in evening")

	_camp.queue_free()
	await get_tree().process_frame
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)
