extends Node
## The fire effects of the Night of Fire: the flicker stays in range, a fire group builds its particles and
## lights, the segment runner puts fires in and out by the part's data, and every segment 4 part has fires.

const FireEffects := preload("res://scenes/world/fire_effects.gd")
const SegmentRunner := preload("res://scenes/systems/segment_runner.gd")

var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame

	var low := 10.0
	var high := -10.0
	for i in 4000:
		var f: float = FireEffects.flicker(float(i) * 0.37)
		low = minf(low, f)
		high = maxf(high, f)
	_check(low >= 0.55 and high <= 1.0, "the flicker stays between 0.55 and 1.0 (%.2f to %.2f)" % [low, high])

	var fx := Node3D.new()
	fx.set_script(FireEffects)
	add_child(fx)
	fx.setup([{"at": [10, 5], "size": 1.0}, {"at": [14, 9], "size": 1.5}, {"at": [3, 3]}])
	_check(fx.get_child_count() == 3 and fx.light_count() == 3, "three sources make three fires with three lights")
	var fire: Node3D = fx.get_child(1)
	_check(fire.position == Vector3(14, 0, 9), "a fire stands on its tile")
	var particles := 0
	var all_emit := true
	for child in fire.get_children():
		if child is GPUParticles3D:
			particles += 1
			all_emit = all_emit and child.emitting
	_check(particles == 3 and all_emit, "each fire has flames, smoke and embers, all emitting")
	var many: Array = []
	for i in 12:
		many.append({"at": [i, i]})
	var capped := Node3D.new()
	capped.set_script(FireEffects)
	add_child(capped)
	capped.setup(many)
	_check(capped.light_count() == FireEffects.MAX_FIRES, "no more than MAX_FIRES fires are built")
	capped.queue_free()

	var energies_ok := true
	for i in 30:
		await get_tree().process_frame
		for light: OmniLight3D in fx._lights:
			var base: float = fx._base_energy[fx._lights.find(light)]
			energies_ok = energies_ok and light.light_energy >= base * 0.55 and light.light_energy <= base * 1.0001
	_check(energies_ok, "the lights flicker but never go dark or past their strength")
	fx.queue_free()

	# The runner: a part with a "fire" list gets fires; the next part replaces them; an empty list puts them out.
	var runner := SegmentRunner.new()
	var world := Node3D.new()
	runner.world = world
	add_child(world)
	runner._set_fire([{"at": [5, 5], "size": 1.0}])
	_check(world.get_node_or_null("Fire") != null and world.get_node("Fire").light_count() == 1, "the runner builds the part's fire")
	runner._set_fire([{"at": [1, 1]}, {"at": [2, 2]}])
	await get_tree().process_frame
	var fires := 0
	for child in world.get_children():
		if child.name.begins_with("Fire"):
			fires += 1
	_check(fires == 1 and world.get_node("Fire").light_count() == 2, "the next part replaces the fires instead of adding to them")
	runner._set_fire([])
	await get_tree().process_frame
	_check(world.get_node_or_null("Fire") == null, "an empty list puts the fires out")
	runner.free()
	world.queue_free()

	# The data: segment 4 is the burning night, so every one of its parts has fires; no other segment has any.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/segments/act4.json"))
	var data_ok := true
	var bad := ""
	for part: Dictionary in data["parts"]:
		for key: String in part["at"]:
			var spec: Dictionary = part["at"][key]
			var fire_list: Array = spec.get("fire", [])
			var want := int(part["segment"]) == 4
			if want != not fire_list.is_empty() or fire_list.size() > FireEffects.MAX_FIRES:
				data_ok = false
				bad = "%s/%s" % [part["id"], key]
			for source: Dictionary in fire_list:
				var at: Array = source["at"]
				var size := float(source.get("size", 1.0))
				if at.size() != 2 or float(at[0]) < 0 or float(at[1]) < 0 or float(at[0]) > 100 or float(at[1]) > 100 or size <= 0.0 or size > 3.0:
					data_ok = false
					bad = "%s/%s" % [part["id"], key]
	_check(data_ok, "segment 4 parts have fires and others none, all well formed %s" % bad)

	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)
