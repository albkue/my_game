extends StaticBody3D
## Grey-box person (purple, solid) or object (yellow, walk-over) that the player can use.
## Either `dialogue_id` is set (talk) or `action` is ("gates", "measure" with `point`, "water_log").
## Units are tiles (1 tile = 1 m); the node's origin is at ground level.

signal activated(thing: Node)

const PERSON_COLOR := Color(0.62, 0.35, 0.80)
const OBJECT_COLOR := Color(0.95, 0.80, 0.20)
const PERSON_SIZE := Vector3(0.75, 1.2, 0.75)
const OBJECT_SIZE := Vector3(0.75, 0.5, 0.75)
const TALK_RADIUS := 1.4

var display_name := ""
var dialogue_id := ""
var action := ""
var point := ""
var name_label: Label3D
var _material: StandardMaterial3D


func setup(p_name: String, p_dialogue: String, is_person: bool) -> void:
	display_name = p_name
	dialogue_id = p_dialogue
	var size := PERSON_SIZE if is_person else OBJECT_SIZE

	_material = StandardMaterial3D.new()
	_material.albedo_color = PERSON_COLOR if is_person else OBJECT_COLOR
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = _material
	visual.position.y = size.y / 2
	add_child(visual)

	name_label = Label3D.new()
	name_label.text = p_name
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = true
	name_label.pixel_size = 0.008
	name_label.font_size = 26
	name_label.outline_size = 8
	name_label.position.y = size.y + 0.35
	add_child(name_label)

	if is_person:
		var body_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		body_shape.shape = box
		body_shape.position.y = size.y / 2
		add_child(body_shape)

	var zone := Area3D.new()
	var zone_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = TALK_RADIUS
	zone_shape.shape = sphere
	zone_shape.position.y = 0.6
	zone.add_child(zone_shape)
	zone.body_entered.connect(_on_body_entered)
	zone.body_exited.connect(_on_body_exited)
	add_child(zone)


func _on_body_entered(body: Node) -> void:
	if body.has_method("add_nearby"):
		body.add_nearby(self)


func _on_body_exited(body: Node) -> void:
	if body.has_method("remove_nearby"):
		body.remove_nearby(self)


func interact() -> void:
	activated.emit(self)


## Glows while Rith is close enough to use it.
func set_highlight(on: bool) -> void:
	_material.emission_enabled = on
	_material.emission = _material.albedo_color
	_material.emission_energy_multiplier = 0.45
