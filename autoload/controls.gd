extends Node
## Registers input actions in code: WASD as extra movement keys, E to interact, J for the journal.

func _ready() -> void:
	_add_keys({"ui_left": KEY_A, "ui_right": KEY_D, "ui_up": KEY_W, "ui_down": KEY_S})
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
	_add_keys({"interact": KEY_E})
	if not InputMap.has_action("journal"):
		InputMap.add_action("journal")
	_add_keys({"journal": KEY_J})


func _add_keys(keys: Dictionary) -> void:
	for action in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
