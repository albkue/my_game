extends Node3D
## A night watchman: walks a patrol path and sees in a cone of lantern light. If Rith stays in the
## light (with nothing solid between them) for CATCH_SECONDS, `spotted` is emitted. Out only at night.
## Units are tiles (1 tile = 1 m); sight is checked on the ground plane (x, z).

signal spotted

const VIEW_DISTANCE := 4.7
const VIEW_HALF_ANGLE := 0.61  # radians: a cone about 70 degrees wide
const CATCH_SECONDS := 0.6
const SPEED := 1.4
const PAUSE_SECONDS := 1.0
const LANTERN_HEIGHT := 1.1

## Patrol points in world positions (y = 0), walked in a loop.
var path: Array[Vector3] = []
var target: Node3D
## Callable(position: Vector3) -> bool: true where walls or buildings block sight.
var blocks_sight: Callable = func(_p: Vector3) -> bool: return false
## Direction the watchman looks, on the ground plane (y = 0).
var facing := Vector3.RIGHT
var alert := 0.0  # 0..1: how close Rith is to being spotted

var _index := 0
var _pause := 0.0
var _view: Node3D  # turns with `facing`; holds the cone and the lantern
var _mark: Label3D


func _ready() -> void:
	_view = Node3D.new()
	add_child(_view)
	_view.add_child(_cone_mesh())
	var lantern := SpotLight3D.new()
	lantern.light_color = Color(1.0, 0.80, 0.45)
	lantern.light_energy = 3.0
	lantern.spot_range = VIEW_DISTANCE + 1.0
	lantern.spot_angle = rad_to_deg(VIEW_HALF_ANGLE)
	lantern.position = Vector3(0, LANTERN_HEIGHT, 0)
	# A SpotLight3D shines along its -Z axis; tilt it down a little and turn it to face +X.
	lantern.rotation = Vector3(-0.25, -PI / 2, 0)
	_view.add_child(lantern)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.75, 1.2, 0.75)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.20, 0.22, 0.38)
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = material
	body.position.y = 0.6
	add_child(body)

	_mark = Label3D.new()
	_mark.text = "!"
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.font_size = 64
	_mark.pixel_size = 0.01
	_mark.modulate = Color(1.0, 0.3, 0.2)
	_mark.outline_size = 12
	_mark.position.y = 1.9
	_mark.visible = false
	add_child(_mark)
	if path.size() > 0:
		position = path[0]


## A flat fan on the ground that shows where the lantern light reaches.
func _cone_mesh() -> MeshInstance3D:
	var points := PackedVector3Array()
	for i in 12:
		var a := lerpf(-VIEW_HALF_ANGLE, VIEW_HALF_ANGLE, i / 12.0)
		var b := lerpf(-VIEW_HALF_ANGLE, VIEW_HALF_ANGLE, (i + 1) / 12.0)
		points.append(Vector3.ZERO)
		points.append(Vector3(cos(b), 0, sin(b)) * VIEW_DISTANCE)
		points.append(Vector3(cos(a), 0, sin(a)) * VIEW_DISTANCE)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 0.85, 0.4, 0.18)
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
	_walk(delta)
	_view.rotation.y = -atan2(facing.z, facing.x)
	if target and can_see(target.global_position):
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
	if to.length() > VIEW_DISTANCE or facing.angle_to(to) > VIEW_HALF_ANGLE:
		return false
	var steps := maxi(int(to.length() / 0.25), 1)
	for i in range(1, steps):
		if blocks_sight.call(global_position + to * (float(i) / steps)):
			return false
	return true


func _walk(delta: float) -> void:
	if path.size() < 2:
		return
	if _pause > 0.0:
		_pause -= delta
		return
	var to := path[_index] - position
	if to.length() < 0.03:
		_index = (_index + 1) % path.size()
		facing = (path[_index] - position).normalized()
		_pause = PAUSE_SECONDS
		return
	facing = to.normalized()
	position += facing * minf(SPEED * delta, to.length())
