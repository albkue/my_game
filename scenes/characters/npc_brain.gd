extends Node
## The small mind of a person in a district: she breathes and shifts her weight, glances about now and then,
## turns to face the player who comes close, gestures while she is the one speaking in a conversation, and
## (if the people file gives her a "wander" radius) strolls a few steps around her spot. It never decides the
## story and never moves a person out of reach: the radius is small and the person comes back to rest the
## moment the player is near, a conversation runs, or the pause menu is open.
## Made by `Interactable.setup` for every person; a rigged .glb model is left to its own animation clips.

const PausePanel := preload("res://scenes/ui/pause_panel.gd")

const NOTICE_RADIUS := 5.0  # tiles: closer than this and she turns to the player
const NOTICE_RADIUS_NEAR := 3.2  # tiles: closer than this and she stops wandering
const TURN_RATE := 3.2  # how fast the body follows the target direction
const WALK_SPEED := 0.9  # tiles per second when strolling
const GLANCE_EVERY := Vector2(4.0, 9.0)  # seconds between idle glances

enum State { IDLE, WALK }

var npc: StaticBody3D  # the Interactable
var figure: Node3D
var home := Vector3.ZERO
var state := State.IDLE
var speaking := false

var _time := 0.0
var _clock_offset := 0.0
var _rest_yaw := 0.0
var _yaw := 0.0
var _glance_yaw := 0.0
var _glance_timer := 0.0
var _glance_left := 0.0
var _wait := 0.0
var _goal := Vector3.ZERO
var _walk_phase := 0.0
var _talk := 0.0
var _noticing := 0.0


func setup(p_npc: StaticBody3D, p_figure: Node3D) -> void:
	npc = p_npc
	figure = p_figure
	_clock_offset = randf() * 100.0  # nobody breathes in step
	_glance_timer = randf_range(GLANCE_EVERY.x, GLANCE_EVERY.y)
	_wait = randf_range(2.0, 6.0)
	add_to_group("npc_brains")


func _ready() -> void:
	home = npc.position
	_rest_yaw = figure.rotation.y
	_yaw = _rest_yaw


## Called by the dialogue box for every line: the name of the speaker ("" when the conversation is over).
func on_speaker(speaker_name: String) -> void:
	speaking = speaker_name != "" and speaker_name == npc.display_name


func _process(delta: float) -> void:
	if not npc.visible or PausePanel.any_open or not figure.has_method("idle"):
		return
	_time += delta
	var player: Node3D = _player()
	var to_player := Vector3.ZERO
	var dist := INF
	if player != null:
		to_player = player.global_position - npc.global_position
		to_player.y = 0.0
		dist = to_player.length()
	var near := dist < NOTICE_RADIUS
	_noticing = move_toward(_noticing, 1.0 if near else 0.0, delta * 2.0)

	# Where is she looking?
	var target_yaw := _rest_yaw
	if state == State.WALK:
		var heading := _goal - npc.position
		target_yaw = atan2(heading.x, heading.z)
	elif near and dist > 0.01:
		target_yaw = atan2(to_player.x, to_player.z)
	elif _glance_left > 0.0:
		target_yaw = _rest_yaw + _glance_yaw
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-TURN_RATE * delta))
	figure.rotation.y = _yaw
	_update_glance(delta, near)

	# Strolling: only if the people file asks for it, and never while someone is close or talking.
	var radius: float = float(npc.get("wander") if npc.get("wander") != null else 0.0)
	var busy := dist < NOTICE_RADIUS_NEAR or speaking
	if radius > 0.0:
		_update_walk(delta, radius, busy)
	elif state == State.WALK:
		state = State.IDLE

	_talk = move_toward(_talk, 1.0 if speaking else 0.0, delta * 3.0)
	if state == State.WALK:
		_walk_phase += delta * WALK_SPEED * 5.0
		figure.set_walk_cycle(_walk_phase, true)
	else:
		figure.idle(_time + _clock_offset, _talk)


func _update_glance(delta: float, near: bool) -> void:
	if near or state == State.WALK:
		_glance_left = 0.0
		return
	if _glance_left > 0.0:
		_glance_left -= delta
		return
	_glance_timer -= delta
	if _glance_timer <= 0.0:
		_glance_timer = randf_range(GLANCE_EVERY.x, GLANCE_EVERY.y)
		_glance_left = randf_range(1.2, 2.4)
		_glance_yaw = randf_range(-0.7, 0.7)


func _update_walk(delta: float, radius: float, busy: bool) -> void:
	if busy:
		if state == State.WALK:
			state = State.IDLE
			_wait = randf_range(1.0, 3.0)
			figure.set_walk_cycle(0.0, false)
		return
	if state == State.IDLE:
		_wait -= delta
		if _wait <= 0.0:
			var angle := randf() * TAU
			_goal = home + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.4, 1.0) * radius
			state = State.WALK
		return
	var step := _goal - npc.position
	step.y = 0.0
	if step.length() <= WALK_SPEED * delta:
		npc.position = Vector3(_goal.x, npc.position.y, _goal.z)
		state = State.IDLE
		_wait = randf_range(3.0, 8.0)
		figure.set_walk_cycle(0.0, false)
	else:
		npc.position += step.normalized() * WALK_SPEED * delta


func _player() -> Node3D:
	var world := npc.get_parent()
	if world != null and world.get("player") != null:
		return world.get("player")
	return null
