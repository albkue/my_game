extends Node
## The door into Act 4: acts.json names this scene, so "Continue" on the end screen of Act 3 and the title
## screen's Continue both arrive here. It starts the night when it has not begun and opens the scene of the
## current part (scenes/systems/segment_runner.gd).

const SegmentRunner := preload("res://scenes/systems/segment_runner.gd")

var target := ""  # the scene it opened (for tests)


func _ready() -> void:
	if GameState.act != 4:
		GameState.start_act(4)
	if SegmentRunner.night().is_empty():
		SegmentRunner.begin_night()
	target = SegmentRunner.current_scene()
	if SaveSystem.autosave_enabled:
		get_tree().change_scene_to_file.call_deferred(target)
