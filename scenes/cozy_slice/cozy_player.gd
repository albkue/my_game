extends CharacterBody3D
class_name CozyPlayer

## Stylized Rith character + smooth third-person scenic camera (Phase 1 Spec Section 4).
## Controls: WASD / Arrows move, Shift jog, Right-drag or Q/R orbit, Wheel zoom, E bench vista.

signal washed_ashore()

const WALK_SPEED: float = 4.2
const JOG_SPEED: float = 6.8
const GRAVITY: float = 18.0
const TURN_SPEED: float = 9.0
const WADE_DEPTH: float = 0.65 # Deepest he walks in. The drained canal bed is 0.55 deep, so it stays open
const SWIM_DEPTH: float = 0.95 # Fell off the pier, or the canal filled around him

const CAM_FOV_DEFAULT: float = 52.0
const CAM_DIST_DEFAULT: float = 7.5
const CAM_DIST_MIN: float = 4.8
const CAM_DIST_MAX: float = 12.5
const CAM_PITCH_DEFAULT: float = -0.30 # ~ -17°
const CAM_PITCH_MIN: float = -0.78     # -45°
const CAM_PITCH_MAX: float = 0.21      # +12°

var world: CozyWorldBuilder
var active_bench_label: String = ""
var is_sitting: bool = false
var external_control: bool = false
var block_bench_interact: bool = false

var _model: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _walk_t: float = 0.0
var _last_dry_pos: Vector3
var _scarf_mat: StandardMaterial3D

var _cam_pivot: Node3D
var _spring_arm: SpringArm3D
var _cam: Camera3D
var _cam_yaw: float = 0.0
var _cam_yaw_target: float = 0.0
var _cam_pitch: float = CAM_PITCH_DEFAULT
var _cam_pitch_target: float = CAM_PITCH_DEFAULT
var _cam_dist: float = CAM_DIST_DEFAULT
var _cam_dist_target: float = CAM_DIST_DEFAULT
var _dragging: bool = false

var _bench_data: Dictionary = {}
var _bench_sway_t: float = 0.0


func _ready() -> void:
	_build_collision()
	_build_rith_mesh()
	_build_camera_rig()


func setup(w: CozyWorldBuilder) -> void:
	world = w
	global_position = w.spawn_position
	_last_dry_pos = w.spawn_position
	_cam_yaw = w.spawn_yaw
	_cam_yaw_target = w.spawn_yaw
	if _model:
		_model.rotation.y = w.spawn_yaw + PI
	if _cam_pivot:
		_cam_pivot.global_position = global_position + Vector3(0.0, 1.55, 0.0)


func set_facing_yaw(yaw: float) -> void:
	if _model:
		_model.rotation.y = yaw


func set_scarf_color(col: Color) -> void:
	create_tween().tween_property(_scarf_mat, "albedo_color", col, 0.8)


func _build_collision() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	col.shape = cap
	col.position.y = 0.85
	add_child(col)
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(52.0)


func _build_rith_mesh() -> void:
	_model = Node3D.new()
	_model.name = "RithModel"
	add_child(_model)

	var mat_skin := _mat(Color("#B8845B"), 0.72)
	var mat_sampot := _mat(Color("#364F6B"), 0.86) # Indigo engineer cloth
	var mat_scarf := _mat(Color("#DFC9A6"), 0.88)  # Warm cream shoulder scarf
	_scarf_mat = mat_scarf
	var mat_hair := _mat(Color("#2B2320"), 0.85)
	var mat_belt := _mat(Color("#8E5F47"), 0.75)

	# Torso & shoulder scarf (classic bare-chested relief look + sash per project notes)
	var torso := _box(_model, Vector3(0.46, 0.56, 0.28), Vector3(0.0, 1.06, 0.0), mat_skin)
	torso.name = "Torso"
	var sash := _box(_model, Vector3(0.14, 0.58, 0.32), Vector3(-0.08, 1.07, 0.0), mat_scarf)
	sash.rotation.z = 0.46
	_box(_model, Vector3(0.48, 0.1, 0.31), Vector3(0.0, 0.78, 0.0), mat_belt)
	_box(_model, Vector3(0.5, 0.28, 0.32), Vector3(0.0, 0.65, 0.0), mat_sampot)

	# Head & hair knot
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.18
	hs.height = 0.36
	head.mesh = hs
	head.material_override = mat_skin
	head.position = Vector3(0.0, 1.54, 0.0)
	_model.add_child(head)
	var hair := MeshInstance3D.new()
	var hcap := SphereMesh.new()
	hcap.radius = 0.188
	hcap.height = 0.22
	hair.mesh = hcap
	hair.material_override = mat_hair
	hair.position = Vector3(0.0, 1.62, -0.02)
	_model.add_child(hair)
	_box(_model, Vector3(0.12, 0.12, 0.12), Vector3(0.0, 1.68, -0.14), mat_hair)

	# Legs
	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.12, 0.58, 0.0)
	_model.add_child(_leg_l)
	_box(_leg_l, Vector3(0.16, 0.56, 0.17), Vector3(0.0, -0.28, 0.0), mat_sampot)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.12, 0.58, 0.0)
	_model.add_child(_leg_r)
	_box(_leg_r, Vector3(0.16, 0.56, 0.17), Vector3(0.0, -0.28, 0.0), mat_sampot)

	# Arms
	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.31, 1.28, 0.0)
	_model.add_child(_arm_l)
	_box(_arm_l, Vector3(0.12, 0.52, 0.12), Vector3(0.0, -0.22, 0.0), mat_skin)

	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.31, 1.28, 0.0)
	_model.add_child(_arm_r)
	_box(_arm_r, Vector3(0.12, 0.52, 0.12), Vector3(0.0, -0.22, 0.0), mat_skin)
	# Measuring rod carried casually in right hand
	_box(_arm_r, Vector3(0.05, 1.55, 0.05), Vector3(0.02, -0.12, 0.16), _mat(Color("#C9A86A"), 0.7))


func _build_camera_rig() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "ScenicCamPivot"
	_cam_pivot.top_level = true
	add_child(_cam_pivot)

	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = CAM_DIST_DEFAULT
	_spring_arm.margin = 0.25
	_spring_arm.collision_mask = 1
	_spring_arm.add_excluded_object(get_rid())
	_cam_pivot.add_child(_spring_arm)

	_cam = Camera3D.new()
	_cam.fov = CAM_FOV_DEFAULT
	_cam.far = 360.0
	_cam.current = true
	_spring_arm.add_child(_cam)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist_target = maxf(CAM_DIST_MIN, _cam_dist_target - 0.65)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist_target = minf(CAM_DIST_MAX, _cam_dist_target + 0.65)
	elif event is InputEventMouseMotion and _dragging and not is_sitting:
		var mm := event as InputEventMouseMotion
		_cam_yaw_target -= mm.relative.x * 0.0055
		_cam_pitch_target = clampf(_cam_pitch_target - mm.relative.y * 0.0045, CAM_PITCH_MIN, CAM_PITCH_MAX)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_E:
			_try_toggle_bench()


func _physics_process(delta: float) -> void:
	# Q / R keyboard orbit (smooth laptop-friendly alternative to mouse drag)
	if not is_sitting:
		if Input.is_physical_key_pressed(KEY_Q):
			_cam_yaw_target += 1.65 * delta
		if Input.is_physical_key_pressed(KEY_R):
			_cam_yaw_target -= 1.65 * delta

	if external_control:
		# Activity owns movement (paddling or fishing); keep camera orbiting smoothly
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, delta * 8.0)
		_model.position.y = lerpf(_model.position.y, 0.0, delta * 8.0)
		_update_camera(delta)
		return

	var input_vec := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input_vec.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input_vec.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input_vec.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input_vec.y += 1.0

	if is_sitting and input_vec.length_squared() > 0.01:
		is_sitting = false

	var dir := Vector3.ZERO
	if not is_sitting and input_vec.length_squared() > 0.01:
		input_vec = input_vec.normalized()
		var basis_yaw := Basis(Vector3.UP, _cam_yaw)
		dir = (basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var spd: float = JOG_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	velocity.x = lerpf(velocity.x, dir.x * spd, clampf(delta * 10.0, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * spd, clampf(delta * 10.0, 0.0, 1.0))

	_stay_out_of_deep_water()
	move_and_slide()
	_return_if_swimming()

	# Keep comfortably inside sculpted jungle rim (~45x36 m)
	global_position.x = clampf(global_position.x, -44.0, 42.0)
	global_position.z = clampf(global_position.z, -35.5, 31.5)

	# Character turn & gentle walking swing
	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	if horiz_spd > 0.25 and dir.length_squared() > 0.01:
		var target_y: float = atan2(dir.x, dir.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, target_y, clampf(delta * TURN_SPEED, 0.0, 1.0))
		_walk_t += delta * (horiz_spd * 1.9)
		var swing: float = sin(_walk_t) * 0.48
		_leg_l.rotation.x = swing
		_leg_r.rotation.x = -swing
		_arm_l.rotation.x = -swing * 0.72
		_arm_r.rotation.x = swing * 0.42
		_model.position.y = absf(sin(_walk_t)) * 0.055
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, delta * 8.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, delta * 8.0)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.0, delta * 8.0)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.0, delta * 8.0)
		_model.position.y = lerpf(_model.position.y, 0.0, delta * 8.0)

	_update_bench_proximity()
	_update_camera(delta)


## At wading depth, removes only the part of the movement that heads further in,
## so he slides along the bank and can always walk out. Piers and bridges are above water and not affected.
func _stay_out_of_deep_water() -> void:
	if world.get_water_y() - global_position.y < WADE_DEPTH:
		return
	var x: float = global_position.x
	var z: float = global_position.z
	var here: float = world.get_canal_signed_dist(x, z)
	var to_bank := Vector2(world.get_canal_signed_dist(x + 0.2, z) - here, world.get_canal_signed_dist(x, z + 0.2) - here).normalized()
	var move := Vector2(velocity.x, velocity.z)
	var inward: float = minf(0.0, move.dot(to_bank))
	move -= to_bank * inward
	velocity.x = move.x
	velocity.z = move.y


func _return_if_swimming() -> void:
	# Dry means above the full water line, so the spot is still dry after the sluice opens
	if is_on_floor() and global_position.y > CozyWorldBuilder.WATER_FULL:
		_last_dry_pos = global_position
	elif world.get_water_y() - global_position.y > SWIM_DEPTH:
		global_position = _last_dry_pos + Vector3(0.0, 0.1, 0.0)
		velocity = Vector3.ZERO
		washed_ashore.emit()


func _update_bench_proximity() -> void:
	active_bench_label = ""
	if not world or is_sitting:
		return
	for spot in world.vista_spots:
		var p: Vector3 = spot["pos"]
		if global_position.distance_to(p) < 3.6:
			active_bench_label = spot["label"]
			_bench_data = spot
			break


func _try_toggle_bench() -> void:
	if external_control or block_bench_interact:
		return
	if is_sitting:
		is_sitting = false
		return
	if active_bench_label != "" and not _bench_data.is_empty():
		is_sitting = true
		_bench_sway_t = 0.0


func _update_camera(delta: float) -> void:
	if not _cam_pivot:
		return
	if is_sitting and not _bench_data.is_empty():
		_bench_sway_t += delta
		var cp: Vector3 = _bench_data["cam_pos"] + Vector3(sin(_bench_sway_t * 0.25) * 0.35, cos(_bench_sway_t * 0.2) * 0.08, 0.0)
		var ct: Vector3 = _bench_data["cam_target"]
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, 0.01, delta * 4.0)
		_cam_pivot.global_position = _cam_pivot.global_position.lerp(cp, clampf(delta * 3.2, 0.0, 1.0))
		_cam.global_position = _cam_pivot.global_position
		var cur_basis := _cam.global_transform.basis.orthonormalized()
		var desired := _cam.global_transform.looking_at(ct, Vector3.UP).basis.orthonormalized()
		_cam.global_transform.basis = cur_basis.slerp(desired, clampf(delta * 2.8, 0.0, 1.0))
		_cam.fov = lerpf(_cam.fov, float(_bench_data["fov"]), clampf(delta * 2.5, 0.0, 1.0))
		return

	# Standard smooth third-person follow (damping 6.0 pos / 8.0 yaw)
	_cam_yaw = lerp_angle(_cam_yaw, _cam_yaw_target, clampf(delta * 8.0, 0.0, 1.0))
	_cam_pitch = lerpf(_cam_pitch, _cam_pitch_target, clampf(delta * 8.0, 0.0, 1.0))
	_cam_dist = lerpf(_cam_dist, _cam_dist_target, clampf(delta * 7.0, 0.0, 1.0))

	var target_pivot: Vector3 = global_position + Vector3(0.0, 1.65, 0.0)
	_cam_pivot.global_position = _cam_pivot.global_position.lerp(target_pivot, clampf(delta * 6.0, 0.0, 1.0))
	_cam_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, _cam_dist, clampf(delta * 6.0, 0.0, 1.0))
	_cam.position = Vector3.ZERO
	_cam.rotation = Vector3.ZERO
	_cam.fov = lerpf(_cam.fov, CAM_FOV_DEFAULT, clampf(delta * 4.0, 0.0, 1.0))


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m
