extends Node3D
## A night watchman: walks a patrol path and sees in a cone of lantern light. If Rith stays in the
## light (with nothing solid between them) for CATCH_SECONDS, `spotted` is emitted. Out only at night.
## Units are tiles (1 tile = 1 m); sight is checked on the ground plane (x, z).

signal spotted

const Figure := preload("res://scenes/characters/figure.gd")
const PausePanel := preload("res://scenes/ui/pause_panel.gd")

const VIEW_DISTANCE := 4.7
const VIEW_HALF_ANGLE := 0.61  # radians: a cone about 70 degrees wide
const CATCH_SECONDS := 0.6
const SPEED := 1.4
const PAUSE_SECONDS := 1.0
## How long it waits at each corner; a district may lengthen it to help a player who keeps being caught.
var pause_seconds := PAUSE_SECONDS
const LANTERN_HEIGHT := 1.25

## How far and how wide this watchman sees. A district may widen them (Act 2's day guards).
var view_distance := VIEW_DISTANCE
var view_half_angle := VIEW_HALF_ANGLE
## Callable() -> bool: when set, the watchman only counts the target as seen while it returns true
## (Act 2's day guards care about a dancer who runs, not one who walks).
var watch_when: Callable = Callable()

## Patrol points in world positions (y = 0), walked in a loop.
var path: Array[Vector3] = []
var target: Node3D
## Callable(position: Vector3) -> bool: true where walls or buildings block sight.
var blocks_sight: Callable = func(_p: Vector3) -> bool: return false
## Direction the watchman looks, on the ground plane (y = 0).
var facing := Vector3.RIGHT
var alert := 0.0  # 0..1: how close Rith is to being spotted
## A man who only shows that eyes are about: a lantern, no light fan on the ground, and he never spots anyone.
var cue_only := false

var _index := 0
var _pause := 0.0
var _walk_time := 0.0
var _view: Node3D  # turns with `facing`; holds the cone, lamp and body
var _body: Node3D
var _mark: Label3D


func _ready() -> void:
	_view = Node3D.new()
	add_child(_view)
	if not cue_only:  # the fan on the ground means "he can see you here"
		_view.add_child(_cone_mesh())
	var lantern := SpotLight3D.new()
	lantern.light_color = Color(1.0, 0.76, 0.38)
	lantern.light_energy = 4.2
	lantern.spot_range = view_distance + 1.4
	lantern.spot_angle = rad_to_deg(view_half_angle)
	lantern.position = Vector3(0.32, LANTERN_HEIGHT, 0)
	# A SpotLight3D shines along its -Z axis; tilt it down a little and turn it to face +X.
	lantern.rotation = Vector3(-0.28, -PI / 2, 0)
	_view.add_child(lantern)

	# Glowing clay oil flame bulb held out in front of the watchman.
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.085
	fm.height = 0.17
	flame.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.85, 0.45)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.72, 0.25)
	fmat.emission_energy_multiplier = 3.0
	flame.material_override = fmat
	flame.position = Vector3(0.36, LANTERN_HEIGHT - 0.12, 0.18)
	_view.add_child(flame)

	_body = Figure.new()
	_body.setup("Watchman")
	_body.rotation.y = PI / 2  # Figure faces +Z by default; align with +X inside _view
	_view.add_child(_body)

	_mark = Label3D.new()
	_mark.text = "!"
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.font_size = 64
	_mark.pixel_size = 0.01
	_mark.modulate = Color(1.0, 0.3, 0.2)
	_mark.outline_size = 12
	_mark.position.y = 2.15
	_mark.visible = false
	add_child(_mark)
	if path.size() > 0:
		position = path[0]


## A soft warm fan on the ground that shows where the lantern light reaches.
func _cone_mesh() -> MeshInstance3D:
	var points := PackedVector3Array()
	for i in 12:
		var a := lerpf(-view_half_angle, view_half_angle, i / 12.0)
		var b := lerpf(-view_half_angle, view_half_angle, (i + 1) / 12.0)
		points.append(Vector3.ZERO)
		points.append(Vector3(cos(b), 0, sin(b)) * view_distance)
		points.append(Vector3(cos(a), 0, sin(a)) * view_distance)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 0.80, 0.36, 0.16)
	var cone := MeshInstance3D.new()
	cone.mesh = mesh
	cone.material_override = material
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.position.y = 0.03  # just above the ground
	return cone


func _physics_process(delta: float) -> void:
	if not visible:
		alert = 0.0
		return
	if PausePanel.any_open:  # the pause menu stops the patrol and the alert meter
		return
	var moved := _walk(delta)
	_view.rotation.y = -atan2(facing.z, facing.x)
	if moved:
		_walk_time += delta * 6.5
	else:
		_walk_time = 0.0
	if _body and _body.has_method("set_walk_cycle"):
		_body.set_walk_cycle(_walk_time, moved)
	if not cue_only and target and can_see(target.global_position) and (watch_when.is_null() or watch_when.call()):
		alert += delta / CATCH_SECONDS
	else:
		alert = maxf(alert - delta, 0.0)
	_mark.visible = alert > 0.0
	if alert >= 1.0:
		alert = 0.0
		spotted.emit()


## True if `point` is inside the light cone and nothing solid stands in between.
func can_see(point: Vector3) -> bool:
	var to := point - global_position
	to.y = 0.0
	if to.length() > view_distance or facing.angle_to(to) > view_half_angle:
		return false
	var steps := maxi(int(to.length() / 0.25), 1)
	for i in range(1, steps):
		if blocks_sight.call(global_position + to * (float(i) / steps)):
			return false
	return true


func _walk(delta: float) -> bool:
	if path.size() < 2:
		return false
	if _pause > 0.0:
		_pause -= delta
		return false
	var to := path[_index] - position
	if to.length() < 0.03:
		_index = (_index + 1) % path.size()
		facing = (path[_index] - position).normalized()
		_pause = pause_seconds
		return false
	facing = to.normalized()
	position += facing * minf(SPEED * delta, to.length())
	return true
