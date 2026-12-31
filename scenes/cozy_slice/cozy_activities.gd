extends Node
class_name CozyActivities

## Phase 2 Relaxing Activity Loops:
## 1) Manual Canoe Paddling (WASD on canal, wake ripples, oar splash, [E] board/disembark)
## 2) Anytime Sluice Gate Wheel ([E] at gate house OR [G] shortcut)
## 3) One-Button Fishing ([F] on pier or in canoe; Space/F to reel bite)
## 4) Floating Lotus Lantern Release ([E] at Shrine Lotus Steps)

signal toast_emitted(message: String)
signal stats_changed()

enum FishState { IDLE, WAITING, BITE }

const FISH_TABLE: Array[Dictionary] = [
	{"name": "Silver Carp", "note": "Bright scales catching the light."},
	{"name": "Lotus Gourami", "note": "Small, calm, fond of quiet reeds."},
	{"name": "Golden Rasbora", "note": "A lucky shimmer for Mae Srey's pot."},
	{"name": "Striped Snakehead", "note": "Good supper after a long paddle."},
	{"name": "Mekong Catfish", "note": "A hefty pull! The crew would cheer."},
	{"name": "Old Woven Sandal", "note": "...Chenda was looking for this."},
]

var world: CozyWorldBuilder
var player: CozyPlayer
var ambience: CozyAmbience

var is_paddling: bool = false
var active_canoe: Node3D = null
var fish_state: int = FishState.IDLE
var fish_count: int = 0
var basket: Array[String] = [] # Catches still carried, oldest first
var lanterns_count: int = 0
var prompt_text: String = ""

var _canoe_speed: float = 0.0
var _canoe_yaw: float = 0.0
var _wake_timer: float = 0.0
var _nearby_action: String = ""
var _nearby_canoe: Node3D = null

# Fishing visuals
var _rod_root: Node3D
var _bobber: MeshInstance3D
var _line_mesh: MeshInstance3D
var _line_im: ImmediateMesh
var _bobber_pos: Vector3 = Vector3.ZERO
var _fish_timer: float = 0.0
var _bite_ripple_t: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(w: CozyWorldBuilder, p: CozyPlayer, a: CozyAmbience) -> void:
	world = w
	player = p
	ambience = a
	_rng.seed = 9012
	_build_fishing_visuals()


func _build_fishing_visuals() -> void:
	_rod_root = Node3D.new()
	_rod_root.name = "FishingRod"
	_rod_root.visible = false
	var rod_m := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.018
	rc.bottom_radius = 0.036
	rc.height = 2.65
	rod_m.mesh = rc
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#C4A15B")
	rmat.roughness = 0.72
	rod_m.material_override = rmat
	rod_m.position = Vector3(0.0, 0.9, 1.0)
	rod_m.rotation.x = 1.02
	_rod_root.add_child(rod_m)
	player.add_child(_rod_root)

	_bobber = MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.11
	bs.height = 0.18
	_bobber.mesh = bs
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#E86144")
	bmat.emission_enabled = true
	bmat.emission = Color("#FF9C66")
	bmat.emission_energy_multiplier = 0.65
	_bobber.material_override = bmat
	_bobber.visible = false
	world.add_child(_bobber)

	_line_im = ImmediateMesh.new()
	_line_mesh = MeshInstance3D.new()
	_line_mesh.mesh = _line_im
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.96, 0.94, 0.88, 0.82)
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mesh.material_override = lmat
	_line_mesh.visible = false
	world.add_child(_line_mesh)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return

	if ke.keycode == KEY_E:
		if fish_state != FishState.IDLE:
			_cancel_fishing()
			return
		if is_paddling:
			_try_disembark()
		elif _nearby_action == "canoe" and _nearby_canoe:
			_board_canoe(_nearby_canoe)
		elif _nearby_action == "sluice":
			_use_sluice()
		elif _nearby_action == "lantern":
			_release_lantern()
	elif ke.keycode == KEY_G:
		_use_sluice()
	elif ke.keycode == KEY_F:
		if fish_state == FishState.IDLE:
			_try_cast_line()
		elif fish_state == FishState.BITE:
			_reel_in_fish()
		else:
			_cancel_fishing()
	elif ke.keycode == KEY_SPACE and fish_state == FishState.BITE:
		_reel_in_fish()


func _physics_process(delta: float) -> void:
	if not world or not player:
		return

	if is_paddling:
		_update_canoe(delta)
	_update_fishing(delta)
	_update_prompts()


# --- 1) Manual Canoe Paddling ---

func _board_canoe(canoe: Node3D) -> void:
	if not world.is_water_full():
		emit_signal("toast_emitted", "Water is too low to paddle — open the sluice gate first [E/G]")
		return
	if player.is_sitting:
		player.is_sitting = false
	is_paddling = true
	active_canoe = canoe
	_canoe_speed = 0.0
	_canoe_yaw = canoe.rotation.y
	player.external_control = true
	world.set_canoe_bobbing(canoe, false)
	if ambience:
		ambience.play_splash(0.65)
	world.spawn_ripple(canoe.global_position, 2.8)
	emit_signal("toast_emitted", "Paddling — WASD steer · F fish · E hop ashore")


func _try_disembark() -> void:
	if not active_canoe:
		return
	var cp: Vector3 = active_canoe.global_position
	var water_y: float = world.get_water_y()
	var best_spot := Vector3.ZERO
	var found: bool = false
	var best_d: float = 999.0

	for r in [2.6, 3.6, 4.8]:
		for i in range(12):
			var a: float = float(i) * TAU / 12.0
			var sx: float = cp.x + cos(a) * r
			var sz: float = cp.z + sin(a) * r
			var sy: float = world.sample_ground_height(sx, sz)
			if sy > water_y + 0.22 and sy < 2.2:
				var d: float = Vector2(sx - cp.x, sz - cp.z).length()
				if d < best_d:
					best_d = d
					best_spot = Vector3(sx, sy + 0.15, sz)
					found = true

	if not found:
		emit_signal("toast_emitted", "Paddle closer to a bank or the pier to step ashore")
		return

	_cancel_fishing()
	is_paddling = false
	player.external_control = false
	player.global_position = best_spot
	world.update_canoe_base(active_canoe, cp, _canoe_yaw)
	world.set_canoe_bobbing(active_canoe, true)
	active_canoe = null
	if ambience:
		ambience.play_splash(0.45)


func _update_canoe(delta: float) -> void:
	if not active_canoe:
		return
	var throttle: float = 0.0
	var steer: float = 0.0
	if fish_state == FishState.IDLE:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			throttle += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			throttle -= 0.55
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			steer += 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			steer -= 1.0

	var max_spd: float = 5.4
	if not world.is_water_full():
		max_spd = 1.6

	_canoe_speed = lerpf(_canoe_speed, throttle * max_spd, clampf(delta * 2.4, 0.0, 1.0))
	var turn_rate: float = 1.35 * (0.55 + 0.45 * clampf(absf(_canoe_speed) / 3.0, 0.0, 1.0))
	_canoe_yaw += steer * turn_rate * delta

	var forward := Vector3(cos(_canoe_yaw), 0.0, -sin(_canoe_yaw))
	var next_pos: Vector3 = active_canoe.position + forward * _canoe_speed * delta

	# Slide softly inside canal water boundaries without ever trapping the player
	var min_depth: float = -0.35 if world.is_water_full() else 0.15
	var cur_d: float = world.get_canal_signed_dist(active_canoe.position.x, active_canoe.position.z)
	var next_d: float = world.get_canal_signed_dist(next_pos.x, next_pos.z)
	if next_d > min_depth and next_d > cur_d:
		_canoe_speed *= 0.25
		next_pos = active_canoe.position
	next_pos.y = world.get_water_y() + 0.04

	active_canoe.position = next_pos
	active_canoe.rotation.y = _canoe_yaw
	active_canoe.rotation.z = lerpf(active_canoe.rotation.z, -steer * 0.065, clampf(delta * 5.0, 0.0, 1.0))
	active_canoe.rotation.x = sin(Time.get_ticks_msec() * 0.0022) * 0.018

	# Keep Rith seated snugly inside canoe & facing prow
	player.global_position = active_canoe.global_position + Vector3(0.0, 0.14, 0.0)
	player.set_facing_yaw(_canoe_yaw + PI * 0.5)

	# Wake ripples & rhythmic oar splash
	if absf(_canoe_speed) > 0.65:
		_wake_timer -= delta
		if _wake_timer <= 0.0:
			_wake_timer = lerpf(0.68, 0.38, clampf(absf(_canoe_speed) / max_spd, 0.0, 1.0))
			world.spawn_ripple(active_canoe.global_position - forward * 1.8, 2.4)
			if ambience:
				ambience.play_splash(0.38)


# --- 2) Anytime Sluice Gate ---

func _use_sluice() -> void:
	var full: bool = world.toggle_water_level()
	if ambience:
		ambience.play_gate_rush()
	if full:
		emit_signal("toast_emitted", "Sluice opened — canals filling & paddies turn green")
	else:
		emit_signal("toast_emitted", "Sluice closed — mud beds, stepping stones & culvert revealed")


# --- 3) One-Button Relaxing Fishing ---

func _can_fish_here() -> bool:
	if is_paddling:
		return true
	return player.global_position.distance_to(world.fishing_pier_pos) < 4.5


func _try_cast_line() -> void:
	if not _can_fish_here():
		emit_signal("toast_emitted", "Walk to the Market Pier or board a canoe to fish [F]")
		return
	var cast_dir := Vector3(cos(_canoe_yaw), 0.0, -sin(_canoe_yaw)) if is_paddling else Vector3(0.86, 0.0, -0.5).normalized()
	if not is_paddling:
		player.set_facing_yaw(atan2(cast_dir.x, cast_dir.z))
	_bobber_pos = player.global_position + cast_dir * 4.8
	_bobber_pos.y = world.get_water_y() + 0.02

	# Gently clamp into water if casting from pier edge
	if world.get_canal_signed_dist(_bobber_pos.x, _bobber_pos.z) > -0.2:
		_bobber_pos = Vector3(-20.2, world.get_water_y() + 0.02, -10.8)

	fish_state = FishState.WAITING
	_fish_timer = _rng.randf_range(2.2, 4.6)
	_rod_root.visible = true
	_bobber.visible = true
	_line_mesh.visible = true
	_bobber.position = _bobber_pos
	world.spawn_ripple(_bobber_pos, 1.9)
	if ambience:
		ambience.play_splash(0.55)
	if not is_paddling:
		player.external_control = true
	emit_signal("toast_emitted", "Line cast... listen for the gentle chime")


func _update_fishing(delta: float) -> void:
	if fish_state == FishState.IDLE:
		return

	_fish_timer -= delta
	var wy: float = world.get_water_y()
	if fish_state == FishState.WAITING:
		_bobber.position = Vector3(_bobber_pos.x, wy + sin(Time.get_ticks_msec() * 0.004) * 0.035, _bobber_pos.z)
		if _fish_timer <= 0.0:
			fish_state = FishState.BITE
			_fish_timer = 3.2 # Generous cozy catch window
			_bite_ripple_t = 0.0
			if ambience:
				ambience.play_chime(1.25)
			world.spawn_ripple(_bobber_pos, 2.5, Color(1.0, 0.85, 0.45, 0.82))
			emit_signal("toast_emitted", "A bite! Press [F] or [Space] to reel in")
	elif fish_state == FishState.BITE:
		_bobber.position = Vector3(_bobber_pos.x, wy - 0.12 + sin(Time.get_ticks_msec() * 0.022) * 0.06, _bobber_pos.z)
		_bite_ripple_t -= delta
		if _bite_ripple_t <= 0.0:
			_bite_ripple_t = 0.55
			world.spawn_ripple(_bobber_pos, 2.1, Color(1.0, 0.85, 0.45, 0.72))
		if _fish_timer <= 0.0:
			emit_signal("toast_emitted", "It slipped away gently. Try again anytime [F]")
			_cancel_fishing()
			return

	# Draw taut curved line from rod tip to bobber
	var tip_world: Vector3 = _rod_root.global_transform * Vector3(0.0, 1.9, 2.2)
	var bob_world: Vector3 = _bobber.global_position
	_line_im.clear_surfaces()
	_line_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(7):
		var t: float = float(i) / 6.0
		var p: Vector3 = tip_world.lerp(bob_world, t)
		p.y -= sin(t * PI) * 0.18
		_line_im.surface_add_vertex(p)
	_line_im.surface_end()


func _reel_in_fish() -> void:
	var catch: Dictionary = FISH_TABLE[_rng.randi() % FISH_TABLE.size()]
	fish_count += 1
	basket.append(catch["name"])
	world.spawn_ripple(_bobber_pos, 2.9, Color(0.95, 0.98, 0.95, 0.75))
	if ambience:
		ambience.play_splash(0.8)
		ambience.play_chime(1.0)
	emit_signal("toast_emitted", "Caught %s! — %s" % [catch["name"], catch["note"]])
	emit_signal("stats_changed")
	_cancel_fishing()


func take_from_basket(item: String) -> void:
	basket.erase(item)
	emit_signal("stats_changed")


func _cancel_fishing() -> void:
	fish_state = FishState.IDLE
	_rod_root.visible = false
	_bobber.visible = false
	_line_mesh.visible = false
	if not is_paddling:
		player.external_control = false


# --- 4) Lotus Lantern Release ---

func _release_lantern() -> void:
	world.spawn_released_lantern()
	lanterns_count += 1
	if ambience:
		ambience.play_chime(1.5)
	emit_signal("toast_emitted", "Lotus lantern released onto the moat")
	emit_signal("stats_changed")


# --- Proximity Prompt Selection ---

func _update_prompts() -> void:
	_nearby_action = ""
	_nearby_canoe = null
	prompt_text = ""

	if fish_state == FishState.BITE:
		prompt_text = "[F] / [Space] Reel in!"
		return
	if fish_state == FishState.WAITING:
		prompt_text = "Waiting for a nibble...  [F] Cancel"
		return
	if is_paddling:
		prompt_text = "[F] Cast line · [E] Step ashore"
		return

	var pp: Vector3 = player.global_position
	# Check canoes first
	for c in world.canoe_nodes:
		if pp.distance_to(c.global_position) < 4.5:
			_nearby_action = "canoe"
			_nearby_canoe = c
			prompt_text = "[E] Board canoe" + (" · [F] Cast line" if _can_fish_here() else "")
			return
	# Sluice gate wheel
	if pp.distance_to(world.sluice_wheel_pos) < 5.2:
		_nearby_action = "sluice"
		var lbl: String = "Close sluice (drain canals)" if world.is_water_full() else "Open sluice (fill canals)"
		prompt_text = "[E] %s" % lbl
		return
	# Shrine lotus lantern steps
	if pp.distance_to(world.shrine_steps_pos) < 4.2:
		_nearby_action = "lantern"
		prompt_text = "[E] Release lotus lantern"
		return
	# Market Pier fishing spot
	if pp.distance_to(world.fishing_pier_pos) < 4.4:
		prompt_text = "[F] Cast fishing line"
