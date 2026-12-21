extends Node
## Every person named in a people file has a look of her own (no one falls back to the default), no two people
## are the same figure, every accessory in the data is one the figure knows, and the new body options show.

const Figure := preload("res://scenes/characters/figure.gd")
const KNOWN_ACCESSORIES := ["headband", "rope_band", "arm_cloth", "shoulder_cloth", "apron", "gold_ornament", "cane", "spear", "basket"]

var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json"))
	var characters: Dictionary = looks["characters"]

	var people: Array[String] = []
	var dir := DirAccess.open("res://data/maps")
	for file: String in dir.get_files():
		if file.ends_with("_people.json"):
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + file))
			for spec: Dictionary in data["people"]:
				if spec.get("kind", "") == "person" and not people.has(spec["name"]):
					people.append(spec["name"])
	var missing: Array[String] = []
	for person in people:
		if not characters.has(person):
			missing.append(person)
	_check(missing.is_empty(), "every person in a people file has her own look (missing: %s)" % ", ".join(missing))

	# No two characters wear the same thing (the same two names as one person excepted).
	var seen := {}
	var twins: Array[String] = []
	for person: String in characters:
		if person == "Sankara":  # the same man as "Minister Sankara"
			continue
		var spec: Dictionary = characters[person]
		var key := JSON.stringify([spec.get("cloth"), spec.get("top"), spec.get("hair"), spec.get("height"), spec.get("width"), spec.get("accessories")])
		if seen.has(key):
			twins.append("%s = %s" % [person, seen[key]])
		seen[key] = person
	_check(twins.is_empty(), "no two characters look the same (%s)" % ", ".join(twins))

	var unknown: Array[String] = []
	for person: String in characters:
		for accessory: String in characters[person].get("accessories", []):
			if not KNOWN_ACCESSORIES.has(accessory):
				unknown.append("%s: %s" % [person, accessory])
	_check(unknown.is_empty(), "every accessory in the data exists in figure.gd (%s)" % ", ".join(unknown))

	# Crimson is Virendra's household only (Character Design): nobody else's main cloth is crimson.
	var crimson := Color.html("#7A1E26")
	var strays: Array[String] = []
	for person: String in characters:
		if Color.html(characters[person]["cloth"]).is_equal_approx(crimson) and not person in ["Lord Virendra", "Crimson guard", "Steward Heng", "Virendra's man"]:
			strays.append(person)
	_check(strays.is_empty(), "crimson cloth is worn only by Virendra's household (%s)" % ", ".join(strays))

	# All of them build, and the body options show on the figure.
	var figures := {}
	for person: String in characters:
		var figure := Figure.new()
		figure.setup(person)
		add_child(figure)
		figures[person] = figure
	_check(figures.size() == characters.size(), "every character builds a figure")
	_check(figures["Sreypov"].scale.y < figures["Minister Sankara"].scale.y, "the young dancer is smaller than the minister")
	_check(figures["Embassy cook"].scale.x > figures["Indra"].scale.x + 0.2, "the cook is broader than the thin boy")
	_check(figures["Yay Mom"]._torso_pivot.rotation.x > 0.15 and figures["Captain Khim"]._torso_pivot.rotation.x > 0.05, "the old woman and the tired soldier stoop")
	_check(figures["Minister Sankara"]._torso_pivot.rotation.x < 0.0, "the minister holds himself rigidly upright")
	var plain: int = figures["Sambath"]._torso_pivot.get_child_count()
	_check(figures["Captain Khim"]._torso_pivot.get_child_count() > plain, "the captain wears his coiled rope")
	_check(figures["Leakena"]._torso_pivot.get_child_count() > figures["Sreypov"]._torso_pivot.get_child_count(), "Leakena wears her gold ornament and Sreypov does not")
	_check(figures["Embassy cook"]._torso_pivot.get_child_count() >= plain + 1, "the cook wears an apron and a headband (cropped hair has one piece less than a knot)")
	_check(figures["Yay Mom"]._right_arm.get_child_count() > figures["Sreypov"]._right_arm.get_child_count(), "Yay Mom carries a cane")
	_check(figures["Captain Khim"].look_for("Captain Khim")["hair_style"] == "short", "the soldier has cropped hair")

	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)
