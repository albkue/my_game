extends Node
## Daily routines: the walkable grid follows the physics world, every routine tile of the people file can be
## reached, a person goes where the hour puts her (walking a short way, simply being there after a long one),
## and a conversation or the pause menu holds her still.

const NpcNav := preload("res://scenes/characters/npc_nav.gd")
const PausePanel := preload("res://scenes/ui/pause_panel.gd")

var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	var district := await _district()
	var nav = NpcNav.for_world(district)
	_check(not nav.is_walkable(Vector2i(0, 0)) and nav.is_walkable(Vector2i(12, 12)), "the grid blocks the outer wall and opens the main street")
	_check(not nav.is_walkable(Vector2i(13, 17)), "the grid blocks the market building")

	var people := _people(district)
	_check(people.has("Mae Srey") and people["Mae Srey"].routine.has("Midday"), "the people file gives Mae Srey a routine")

	# Every routine tile is open ground that can be reached from where its person stands in the morning.
	var unreachable: Array[String] = []
	var longest := 0
	for person_name: String in people:
		var person: StaticBody3D = people[person_name]
		var from := Vector2i(floori(person.position.x), floori(person.position.z))
		for phase: String in person.routine:
			if not GameState.PHASE_NAMES.has(phase):
				unreachable.append("%s has no phase %s" % [person_name, phase])
				continue
			var spot: Array = person.routine[phase]
			var tile := Vector2i(int(spot[0]), int(spot[1]))
			var route: Array[Vector3] = nav.path(from, tile)
			if not nav.is_walkable(tile) or route.is_empty():
				unreachable.append("%s %s %s" % [person_name, phase, tile])
			longest = maxi(longest, route.size())
	_check(unreachable.is_empty(), "every routine spot is open ground and reachable (%s)" % ", ".join(unreachable))
	_check(longest > 0, "the routes have length (longest %d tiles)" % longest)

	# Morning: she stands on her spot. Midday: she walks to the shade, around the market, and arrives.
	var mae: StaticBody3D = people["Mae Srey"]
	var brain = mae.get_node("Brain")
	_check(floori(mae.position.x) == 11 and floori(mae.position.z) == 17, "in the morning Mae Srey is at her spot")
	var player: CharacterBody3D = district.player
	player.frozen = true
	player.position = mae.position + Vector3(30, 0, 0)  # far from her: no turning to the player
	GameState.set_phase(1)
	_check(brain.state == brain.State.ROUTE, "at midday she sets off on foot")
	brain._process(0.1)
	_check(mae.position.distance_to(Vector3(11.5, 0, 17.5)) < 0.3, "she walks, she does not jump (%.2f tiles after a moment)" % mae.position.distance_to(Vector3(11.5, 0, 17.5)))
	for i in 200:
		brain._process(0.1)
	_check(floori(mae.position.x) == 18 and floori(mae.position.z) == 17 and brain.state != brain.State.ROUTE, "she arrives in the shade and stops")

	# A conversation holds her; the pause menu freezes her.
	GameState.set_phase(3)
	brain._process(0.1)
	var held_at: Vector3 = mae.position
	brain.on_speaker("Mae Srey")
	for i in 20:
		brain._process(0.1)
	_check(mae.position == held_at, "while she is the speaker she stays put")
	brain.on_speaker("")
	PausePanel.any_open = true
	brain._process(0.5)
	_check(mae.position == held_at, "the pause menu holds her too")
	PausePanel.any_open = false
	for i in 200:
		brain._process(0.1)
	_check(floori(mae.position.x) == 11 and floori(mae.position.z) == 17, "in the evening she is back at the fire")

	# A long way is simply done: she is there at once.
	var sam: StaticBody3D = people["Sambath"]
	var sam_brain = sam.get_node("Brain")
	sam.routine = {"Night": [46, 19]}
	GameState.set_phase(4)
	_check(floori(sam.position.x) == 46 and floori(sam.position.z) == 19 and sam_brain.state == sam_brain.State.IDLE, "a route longer than %d tiles is taken as already done" % sam_brain.ROUTE_TELEPORT)

	# A scene that loads at midday starts with everyone where the hour puts them.
	district.queue_free()
	await get_tree().process_frame
	GameState.reset()
	GameState.start_act(1)
	GameState.set_phase(1)
	district = await _district()
	people = _people(district)
	var mae_midday: StaticBody3D = people["Mae Srey"]
	_check(floori(mae_midday.position.x) == 18 and floori(mae_midday.position.z) == 17, "a scene loaded at midday has Mae Srey in the shade at once")

	district.queue_free()
	await get_tree().process_frame
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _district() -> Node3D:
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	for i in 3:
		await get_tree().physics_frame
	return district


func _people(district: Node3D) -> Dictionary:
	var people := {}
	for child in district.get_children():
		if child.get("display_name") != null and child.get_node_or_null("Brain") != null:
			people[child.display_name] = child
	return people


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)
