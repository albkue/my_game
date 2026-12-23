extends StaticBody3D
## Interactable Khmer person (sculpted figure in their Character Design colours, solid) or
## 3D Khmer object (sluice winch wheel, notched gauge post, palm-leaf desk, sleeping mat, etc.).
## Either `dialogue_id` is set (talk) or `action` is ("gates", "measure" with `point`, "water_log",
## "board", "boat" with `destination` and the `point` whose water level it needs).
## Units are tiles (1 tile = 1 m); the node's origin is at ground level.

signal activated(thing: Node)

const Figure := preload("res://scenes/characters/figure.gd")
const AngkorProps := preload("res://scenes/world/angkor_props.gd")
const NpcBrain := preload("res://scenes/characters/npc_brain.gd")
const PERSON_SIZE := Vector3(0.75, 1.65, 0.75)
const OBJECT_SIZE := Vector3(0.75, 0.9, 0.75)
const TALK_RADIUS := 1.4

var display_name := ""
var dialogue_id := ""
var action := ""
var point := ""
var destination := Vector2i(-1, -1)  # boats: the landing tile they go to
var badge := {}  # prompt badge from the people file: {"kind": sleep / morning / phase / risk, "if": condition}
var id := ""  # what the tutorial and the story call it; the name unless the people file gives one
var routine := {}  # phase name -> [tile_x, tile_y]: where she is at that time of day (the people file "routine")
var wander := 0.0  # tiles: a person with a radius strolls about her spot (the people file "wander")
var carry_ok := false  # can be used while the player carries something in both hands
var show_if := ""  # a condition (data/maps/*_people.json); the thing is there only while it holds
var wary_if := ""  # while it holds she keeps her back to the player, stooped (being seen together is a risk)
var wary_line := ""  # what she says, once a day, when the player comes near while she is wary
var name_label: Label3D
var _material: StandardMaterial3D
var _figure: Node3D
var _zone: Area3D


func setup(p_name: String, p_dialogue: String, is_person: bool, p_action := "") -> void:
	display_name = p_name
	id = p_name
	dialogue_id = p_dialogue
	action = p_action
	var size := PERSON_SIZE if is_person else OBJECT_SIZE

	if is_person:
		_figure = Figure.new()
		_figure.setup(p_name)
		add_child(_figure)
		_material = _figure.cloth_material
		var brain := NpcBrain.new()
		brain.name = "Brain"
		add_child(brain)
		brain.setup(self, _figure)
	else:
		_material = AngkorProps.build_interactable_prop(self, p_name, action)

	name_label = Label3D.new()
	name_label.text = p_name
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = true
	name_label.pixel_size = 0.0068
	name_label.font_size = 24
	name_label.outline_size = 7
	name_label.modulate = Color(0.98, 0.94, 0.84, 0.92)
	name_label.position.y = 1.95 if is_person else 1.42
	add_child(name_label)

	if is_person:
		var body_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.75, 1.2, 0.75)
		body_shape.shape = box
		body_shape.position.y = 0.6
		add_child(body_shape)

	_zone = Area3D.new()
	var zone_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = TALK_RADIUS
	zone_shape.shape = sphere
	zone_shape.position.y = 0.6
	_zone.add_child(zone_shape)
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)
	add_child(_zone)


## Toggles whether this interactable can be targeted (e.g., hidden dry-canal culvert, a person who
## is only there at some suspicion level). A hidden thing is not solid either.
func set_enabled(on: bool) -> void:
	visible = on
	collision_layer = 1 if on else 0
	if _zone:
		_zone.monitoring = on


## Clear action-cost / risk badge shown in Rith's [E] prompt so players know before clicking
## whether an interaction is free, advances time, or carries suspicion risk.
## Which things carry a badge, and when, is data (the "badge" of a person or object in data/maps/*_people.json).
func prompt_badge() -> String:
	if badge.is_empty() or (badge.has("if") and not GameState.check(badge["if"])):
		return ""
	var words := Tutorial.badge_words(badge["kind"])  # the first sightings in Act 0 show words, then the icon
	match badge["kind"]:
		"sleep":
			return "  ·  [🌙" + (" " + tr("Sleep until dawn") if words else "") + "]"
		"morning":
			return "  ·  [⏳ " + tr("Uses morning") + "]"
		"phase":
			return "  ·  [⏳ " + tr("Uses phase") + "]"
		"risk":
			return "  ·  [👁 " + tr("Uses night · Risk") + "]"
	return ""


func _on_body_entered(body: Node) -> void:
	if body.has_method("add_nearby"):
		body.add_nearby(self)


func _on_body_exited(body: Node) -> void:
	if body.has_method("remove_nearby"):
		body.remove_nearby(self)


func interact() -> void:
	activated.emit(self)


## Glows gently while Rith is close enough to use it.
func set_highlight(on: bool) -> void:
	_material.emission_enabled = on
	_material.emission = _material.albedo_color.lightened(0.25)
	_material.emission_energy_multiplier = 0.55
	if _figure and _figure.has_method("set_model_highlight"):
		_figure.set_model_highlight(on)
