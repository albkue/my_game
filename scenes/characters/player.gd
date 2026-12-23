extends CharacterBody3D
signal hands_full  # interact pressed on something while both hands carry a thing

## Rith in 3D: sculpted Khmer water engineer with his faded indigo cloth, tall measuring rod,
## and shoulder bag. Walks on the ground relative to the telephoto three-quarter camera.
## Units are tiles (1 tile = 1 m); map x is world x, map row is world z.

const SPEED := 5.0  # tiles per second
const STEP_SPEED := 2.5  # metres per second when stepping down into or up out of a canal bed
## Turnable three-quarter telephoto camera (34 deg FOV for lush diorama compression matching
## the concept art). Zoom 0 is far and high, zoom 1 is close and lower.
const CAMERA_FOV := 34.0
const CAMERA_FAR := Vector2(24.0, 52.0)  # (distance, pitch) at zoom 0
const CAMERA_NEAR := Vector2(10.5, 34.0)  # (distance, pitch) at zoom 1
const CAMERA_START_ZOOM := 0.35
const CAMERA_TURN_SPEED := 2.2  # radians per second with Q / R or the stick
const CAMERA_MOUSE_TURN := 0.008  # radians per pixel of right-button drag
const CAMERA_ZOOM_STEP := 0.1  # per wheel notch
const CAMERA_ZOOM_SPEED := 1.2  # per second with the stick
const CAMERA_FOLLOW := 6.0  # smoothing; higher follows faster
## How far the camera's focus stays from the map edge, so little outside the map shows.
const CAMERA_MARGIN := Vector2(3.0, 3.0)

## Who the player is (acts.json "hero"); set before the player enters the tree.
var hero := "Rith"
## Set while a dialogue is open: no walking, no new conversations.
var frozen := false
## Camera heading in radians: 0 looks north (from the south), PI / 2 looks west (from the east).
## Walking is relative to it, so "up" always walks away from the camera.
var camera_yaw := 0.0
var camera_zoom := CAMERA_START_ZOOM

var _nearby: Array[Node3D] = []
var _last_target: Node3D
var _highlighted: Node3D
var _walk_time := 0.0
var _facing_yaw := 0.0
var _bounds := Rect2()  # map area in tiles; empty = no limit
## Callable(position: Vector3) -> Vector2: (height of the walkable ground, speed factor). A dry
## canal bed is lower; wading a ford is lower and slower.
var ground_at: Callable = func(_p: Vector3) -> Vector2: return Vector2(0, 1)
var _focus := Vector3.ZERO  # the point the camera looks at; eases towards Rith

@onready var camera: Camera3D = $Camera3D
@onready var prompt: Label3D = $Prompt
@onready var _body: Node3D = $Body


## Switches the character in the same scene (Act 4 hands the night from one hero to the next): the 3D
## body and the name above the head are built in `_ready`, so they are rebuilt here.
func set_hero(who: String) -> void:
	if who == hero:
		return
	hero = who
	if not is_node_ready():
		return
	var old := _body
	var body_script: Script = old.get_script() if old != null else null
	if old != null:
		remove_child(old)
		old.queue_free()
	_body = Node3D.new()
	_body.name = "Body"
	if body_script != null:
		_body.set_script(body_script)
	add_child(_body)
	move_child(_body, 0)
	_body.rotation.y = _facing_yaw
	if _body.has_method("setup"):
		_body.setup(hero)
	if has_node("Name"):
		$Name.text = hero


func _ready() -> void:
	_body.setup(hero)
	$Name.text = hero
	if camera:
		camera.fov = CAMERA_FOV
	$Name.position.y = 2.05
	prompt.position.y = 2.15
	_add_marker()
	snap_camera()


## A soft warm ground ring under Rith, so the player can find him easily from the high camera.
func _add_marker() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.50
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.90, 0.62, 0.42)
	var marker := MeshInstance3D.new()
	marker.name = "Marker"
	marker.mesh = ring
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.scale = Vector3(1, 0.08, 1)  # flatten the ring onto the ground
	marker.position.y = 0.025
	add_child(marker)


func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	# ui_* actions cover arrow keys and gamepad; WASD is added by the Controls autoload.
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var ground: Vector2 = ground_at.call(position)
	velocity = Vector3(input.x, 0, input.y).rotated(Vector3.UP, camera_yaw) * SPEED * ground.y * Carry.speed_factor()
	move_and_slide()
	# Rith walks on the ground; he steps down into a canal bed or a ford and back up over a moment.
	position.y = move_toward(position.y, ground.x, STEP_SPEED * delta)


func _process(delta: float) -> void:
	var target := nearest()
	prompt.visible = target != null and not frozen
	if prompt.visible:
		var badge: String = target.prompt_badge() if target.has_method("prompt_badge") else ""
		prompt.text = Tutorial.prompt_text(target.name_label.text, badge)
		if target != _last_target and target.get("badge") != null and not target.badge.is_empty():
			Tutorial.note_badge_sighting(target.badge["kind"])
	_last_target = target if prompt.visible else null
	Tutorial.offer_interact(prompt.visible)
	$Name.visible = not prompt.visible  # the prompt takes the place above Rith's head
	if target != _highlighted:  # light up whoever E would talk to; the prompt carries their name
		if is_instance_valid(_highlighted):
			_highlighted.set_highlight(false)
			_highlighted.name_label.visible = true
		if target:
			target.set_highlight(true)
			target.name_label.visible = false
		_highlighted = target

	# Natural character turn + leg/arm stride instead of cartoon squash/hop.
	var moving := velocity.length() > 0.05
	if moving:
		_walk_time += delta * 9.5
		var target_yaw := atan2(velocity.x, velocity.z)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, minf(delta * 12.0, 1.0))
		_body.rotation.y = _facing_yaw
	else:
		_walk_time = 0.0
	if _body.has_method("set_walk_cycle"):
		_body.set_walk_cycle(_walk_time, moving)

	if not frozen:
		camera_yaw += Input.get_axis("camera_right", "camera_left") * CAMERA_TURN_SPEED * delta
		var zoom_input := Input.get_axis("camera_zoom_out", "camera_zoom_in")
		camera_zoom = clampf(camera_zoom + zoom_input * CAMERA_ZOOM_SPEED * delta, 0.0, 1.0)
	_focus = _focus.lerp(_focus_goal(), minf(delta * CAMERA_FOLLOW, 1.0))
	_place_camera()


func _unhandled_input(event: InputEvent) -> void:
	if frozen:
		return
	# Mouse camera: drag with the right button to turn, wheel to zoom (one step per notch).
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		camera_yaw -= event.relative.x * CAMERA_MOUSE_TURN
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = minf(camera_zoom + CAMERA_ZOOM_STEP, 1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = maxf(camera_zoom - CAMERA_ZOOM_STEP, 0.0)
	if not event.is_action_pressed("interact"):
		return
	var target := nearest()
	if target:
		get_viewport().set_input_as_handled()
		if Carry.held() != "" and not target.carry_ok:
			hands_full.emit()  # both hands are full: only a place to put the thing down works
			return
		target.interact()


## Keeps the camera's focus inside the map (in tiles).
func set_camera_limits(bounds: Rect2) -> void:
	_bounds = bounds
	snap_camera()


## Moves the camera to Rith at once, without easing (loading, teleports, screenshots).
func snap_camera() -> void:
	_focus = _focus_goal()
	if camera:
		_place_camera()


## Current camera distance (m) and downward angle (degrees), from the zoom.
func camera_view() -> Vector2:
	return CAMERA_FAR.lerp(CAMERA_NEAR, camera_zoom)


func _focus_goal() -> Vector3:
	var focus := Vector2(global_position.x, global_position.z)
	if _bounds.has_area():
		var lo := _bounds.position + CAMERA_MARGIN
		var hi := _bounds.end - CAMERA_MARGIN
		focus = Vector2(clampf(focus.x, lo.x, maxf(lo.x, hi.x)), clampf(focus.y, lo.y, maxf(lo.y, hi.y)))
	return Vector3(focus.x, 0.85, focus.y)  # look at Rith's chest, not his feet


## The camera sits behind the focus point, as seen from the heading, and looks down at it.
func _place_camera() -> void:
	var view := camera_view()
	var pitch := deg_to_rad(view.y)
	var back := Vector3(0, 0, 1).rotated(Vector3.UP, camera_yaw)
	camera.global_position = _focus + back * cos(pitch) * view.x + Vector3.UP * sin(pitch) * view.x
	camera.rotation = Vector3(-pitch, camera_yaw, 0)


func add_nearby(thing: Node3D) -> void:
	if not _nearby.has(thing):
		_nearby.append(thing)


func remove_nearby(thing: Node3D) -> void:
	_nearby.erase(thing)


func nearest() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for thing in _nearby:
		if not is_instance_valid(thing) or not thing.visible:  # a disabled thing keeps no prompt (its zone fires no exit)
			continue
		var distance := global_position.distance_squared_to(thing.global_position)
		if distance < best_distance:
			best = thing
			best_distance = distance
	return best
