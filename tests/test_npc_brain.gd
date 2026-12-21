extends Node
## People in a district are alive: they breathe and shift, face the player who comes close, gesture while they
## speak, stroll only if the people file says so (and only inside the radius), and freeze under the pause menu.

const PausePanel := preload("res://scenes/ui/pause_panel.gd")

var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.start_act(1)
	StoryDirector.skip_all()
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await get_tree().process_frame
	await get_tree().process_frame

	var people := {}
	for child in district.get_children():
		if child.get("display_name") != null and child.get_node_or_null("Brain") != null:
			people[child.display_name] = child
	_check(people.has("Ta Som") and people.has("Trader") and people.has("Mae Srey"), "every person in the district has a brain")
	var objects_with_brain := 0
	for child in district.get_children():
		if child.get("display_name") != null and child.get_node_or_null("Brain") != null and not child.get("dialogue_id") == null and child.display_name in ["Board", "Gate wheel"]:
			objects_with_brain += 1
	_check(objects_with_brain == 0, "objects (the board, the gate wheel) have no brain")

	var som: StaticBody3D = people["Ta Som"]
	var brain = som.get_node("Brain")
	var fig: Node3D = som._figure
	var player: CharacterBody3D = district.player
	player.frozen = true

	# Breathing: the torso height moves over time and stays within a hair of its rest height.
	var low := 10.0
	var high := -10.0
	player.position = som.position + Vector3(40, 0, 40)  # far away: nobody to look at
	for i in 120:
		brain._process(0.05)
		low = minf(low, fig._torso_pivot.position.y)
		high = maxf(high, fig._torso_pivot.position.y)
	_check(high - low > 0.004 and low > 0.77 and high < 0.80, "a standing person breathes (torso height %.3f to %.3f)" % [low, high])

	# Noticing: close, she turns to the player; far, she returns to rest.
	var rest_yaw: float = brain._rest_yaw
	player.position = som.position + Vector3(2.0, 0, 0)  # due east of her: yaw atan2(1, 0) = PI / 2
	for i in 60:
		brain._process(0.05)
	_check(absf(angle_difference(fig.rotation.y, PI / 2.0)) < 0.15, "she turns to face a player who comes close")
	player.position = som.position + Vector3(40, 0, 40)
	for i in 120:
		brain._process(0.05)
	_check(absf(angle_difference(fig.rotation.y, rest_yaw)) < 0.9, "she goes back to her own direction when the player leaves (idle glances aside)")

	# Speaking: the right hand gestures while she is the speaker, and rests after.
	var base_right: float = fig._idle_arm_base["right"]
	brain.on_speaker("Ta Som")
	var raised := 0.0
	for i in 60:
		brain._process(0.05)
		raised = maxf(raised, base_right - fig._right_arm.rotation.x)
	_check(raised > 0.3, "she gestures while she speaks (arm raised %.2f)" % raised)
	brain.on_speaker("Sambath")  # someone else is speaking
	for i in 60:
		brain._process(0.05)
	_check(absf(fig._right_arm.rotation.x - base_right) < 0.07, "she rests her arm when someone else speaks")
	brain.on_speaker("")

	# Strolling: only the Trader (the people file gives a radius); she stays inside it and Ta Som stays put.
	var trader: StaticBody3D = people["Trader"]
	var trader_brain = trader.get_node("Brain")
	var home: Vector3 = trader_brain.home
	var far := trader.position + Vector3(40, 0, 40)
	player.position = far
	var moved := false
	var inside := true
	var som_home: Vector3 = som.position
	for i in 400:
		trader_brain._process(0.25)
		brain._process(0.25)
		moved = moved or trader.position.distance_to(home) > 0.2
		inside = inside and trader.position.distance_to(home) <= float(trader.wander) + 0.05
	_check(trader.wander > 0.0 and moved, "a person with a wander radius strolls")
	_check(inside, "she never leaves her radius")
	_check(som.position == som_home, "a person without a radius stays on her spot")
	player.position = trader.position + Vector3(1.5, 0, 0)
	var before: Vector3 = trader.position
	for i in 40:
		trader_brain._process(0.25)
	_check(trader.position.distance_to(before) < 0.05, "she stops strolling when the player is close")

	# The pause menu freezes everyone.
	PausePanel.any_open = true
	var t_before: float = brain._time
	brain._process(0.5)
	_check(brain._time == t_before, "nobody animates while the pause menu is open")
	PausePanel.any_open = false

	district.queue_free()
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
