extends CharacterBody3D
## Rith as a grey-box: an orange block that walks on the ground plane, collides, and talks to
## whoever is nearest. Units are tiles (1 tile = 1 m); map x is world x, map row is world z.

const SPEED := 5.0  # tiles per second
## Fixed three-quarter view: the camera looks down at this angle from this distance.
const CAMERA_PITCH_DEGREES := 55.0
const CAMERA_DISTANCE := 13.0
const CAMERA_FOLLOW := 6.0  # smoothing; higher follows faster
## How far the camera's focus stays from the map edge, so little outside the map shows.
const CAMERA_MARGIN := Vector2(7.0, 4.0)

## Set while a dialogue is open: no walking, no new conversations.
var frozen := false

var _nearby: Array[Node3D] = []
var _highlighted: Node3D
var _walk_time := 0.0
var _bounds := Rect2()  # map area in tiles; empty = no limit

@onready var camera: Camera3D = $Camera3D
@onready var prompt: Label3D = $Prompt
@onready var _body: MeshInstance3D = $Body


func _ready() -> void:
	camera.rotation_degrees = Vector3(-CAMERA_PITCH_DEGREES, 0, 0)
	snap_camera()


func _physics_process(_delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	# ui_* actions cover arrow keys and gamepad; WASD is added by the Controls autoload.
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = Vector3(input.x, 0, input.y) * SPEED
	move_and_slide()
	position.y = 0.0  # Rith walks on the ground plane only


func _process(delta: float) -> void:
	var target := nearest()
	prompt.visible = target != null and not frozen
	if prompt.visible:
		prompt.text = "[E] %s" % target.display_name
	if target != _highlighted:  # light up whoever E would talk to
		if is_instance_valid(_highlighted):
			_highlighted.set_highlight(false)
		if target:
			target.set_highlight(true)
		_highlighted = target
	# Walk bob: a small hop and squash while moving.
	if velocity.length() > 0.05:
		_walk_time += delta
		var hop := absf(sin(_walk_time * 12.0))
		_body.position.y = 0.6 + hop * 0.1
		var squash := (1.0 - hop) * 0.06
		_body.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
	else:
		_walk_time = 0.0
		_body.position.y = 0.6
		_body.scale = Vector3.ONE
	camera.global_position = camera.global_position.lerp(_camera_goal(), minf(delta * CAMERA_FOLLOW, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if frozen or not event.is_action_pressed("interact"):
		return
	var target := nearest()
	if target:
		get_viewport().set_input_as_handled()
		target.interact()


## Keeps the camera's focus inside the map (in tiles).
func set_camera_limits(bounds: Rect2) -> void:
	_bounds = bounds
	snap_camera()


## Moves the camera to Rith at once, without easing (loading, teleports, screenshots).
func snap_camera() -> void:
	if camera:
		camera.global_position = _camera_goal()


func _camera_goal() -> Vector3:
	var focus := Vector2(global_position.x, global_position.z)
	if _bounds.has_area():
		var lo := _bounds.position + CAMERA_MARGIN
		var hi := _bounds.end - CAMERA_MARGIN
		focus = Vector2(clampf(focus.x, lo.x, maxf(lo.x, hi.x)), clampf(focus.y, lo.y, maxf(lo.y, hi.y)))
	var pitch := deg_to_rad(CAMERA_PITCH_DEGREES)
	return Vector3(focus.x, sin(pitch) * CAMERA_DISTANCE, focus.y + cos(pitch) * CAMERA_DISTANCE)


func add_nearby(thing: Node3D) -> void:
	if not _nearby.has(thing):
		_nearby.append(thing)


func remove_nearby(thing: Node3D) -> void:
	_nearby.erase(thing)


func nearest() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for thing in _nearby:
		var distance := global_position.distance_squared_to(thing.global_position)
		if distance < best_distance:
			best = thing
			best_distance = distance
	return best
