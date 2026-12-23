extends Node
## Registers input actions in code: WASD as extra movement keys, E to interact, J for the journal,
## and the camera: Q / R or the right stick turn it, the right stick zooms it. (The mouse camera,
## right-button drag and wheel, is read directly by the player.) On a gamepad A interacts and Y opens
## the journal. It also remembers which device was used last, so prompts can show the right glyph.

signal device_changed(device: String)

## "keyboard" or "pad": the device of the last input. Prompts follow it (vault: Act 0 Prompt Policy).
var last_device := "keyboard"
## Keys the player rebound (action -> physical keycode), kept in a settings file of their own.
var config_path := "user://controls.cfg"

const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}


func _ready() -> void:
	_add_keys({"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S})
	_add_keys({"interact": KEY_E, "journal": KEY_J, "camera_left": KEY_Q, "camera_right": KEY_R})
	_add_keys({"run": KEY_SHIFT, "read_face": KEY_F})  # Act 2: running at court, reading a face
	_add_button("run", JOY_BUTTON_B)
	_add_button("read_face", JOY_BUTTON_X)
	_add_button("interact", JOY_BUTTON_A)
	_add_button("journal", JOY_BUTTON_Y)
	_add_axis("camera_left", JOY_AXIS_RIGHT_X, -1.0)
	_add_axis("camera_right", JOY_AXIS_RIGHT_X, 1.0)
	_add_axis("camera_zoom_in", JOY_AXIS_RIGHT_Y, -1.0)
	_add_axis("camera_zoom_out", JOY_AXIS_RIGHT_Y, 1.0)
	_load_rebinds()


func _input(event: InputEvent) -> void:
	var device := ""
	if event is InputEventKey or event is InputEventMouseButton:
		device = "keyboard"
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		device = "pad"
	if device != "" and device != last_device:
		last_device = device
		device_changed.emit(device)


## The name of the key or button an action is bound to on the device in use, read from the InputMap
## (never a literal "E"): "E", "J", "A" (pad) ...
func glyph(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if last_device == "pad" and event is InputEventJoypadButton:
			return PAD_NAMES.get(event.button_index, "Button %d" % event.button_index)
		if last_device == "keyboard" and event is InputEventKey:
			return OS.get_keycode_string(event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)
	return action


## Replaces the keyboard key of an action (a pad button stays) and remembers it.
func rebind(action: String, keycode: Key) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	InputMap.action_add_event(action, key)
	var config := ConfigFile.new()
	config.load(config_path)
	config.set_value("keys", action, int(keycode))
	config.save(config_path)


## Replaces the pad button of an action (the key stays) and remembers it.
func rebind_button(action: String, button: JoyButton) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			InputMap.action_erase_event(action, event)
	var pad := InputEventJoypadButton.new()
	pad.button_index = button
	InputMap.action_add_event(action, pad)
	var config := ConfigFile.new()
	config.load(config_path)
	config.set_value("buttons", action, int(button))
	config.save(config_path)


func _load_rebinds() -> void:
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return
	for action in config.get_section_keys("buttons"):
		if InputMap.has_action(action):
			rebind_button(action, config.get_value("buttons", action))
	for action in config.get_section_keys("keys"):
		if InputMap.has_action(action):
			rebind(action, config.get_value("keys", action))


func _add_keys(keys: Dictionary) -> void:
	for action in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		_add_event(action, event)


func _add_button(action: String, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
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
