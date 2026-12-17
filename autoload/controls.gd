extends Node
## Registers input actions in code: WASD as extra movement keys, E to interact, J for the journal,
## and the camera: Q / R or the right stick turn it, the right stick zooms it. (The mouse camera,
## right-button drag and wheel, is read directly by the player.)

func _ready() -> void:
	_add_keys({"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S})
	_add_keys({"interact": KEY_E, "journal": KEY_J, "camera_left": KEY_Q, "camera_right": KEY_R})
	_add_axis("camera_left", JOY_AXIS_RIGHT_X, -1.0)
	_add_axis("camera_right", JOY_AXIS_RIGHT_X, 1.0)
	_add_axis("camera_zoom_in", JOY_AXIS_RIGHT_Y, -1.0)
	_add_axis("camera_zoom_out", JOY_AXIS_RIGHT_Y, 1.0)


func _add_keys(keys: Dictionary) -> void:
	for action in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		_add_event(action, event)


func _add_axis(action: String, axis: JoyAxis, direction: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	_add_event(action, event)


func _add_event(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
