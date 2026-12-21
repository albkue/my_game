extends Node
## The graphics setting: each level sets the lighting features it promises, the choice is saved in its own
## file, the pause menu cycles it and a district applies it to its live environment.

const GraphicsQuality := preload("res://scenes/world/graphics_quality.gd")

var _passed := 0
var _failed := 0


func _ready() -> void:
	await get_tree().process_frame
	GraphicsQuality.path = "user://graphics_test.cfg"  # never touch the player's own setting
	GraphicsQuality._level = -1
	DirAccess.remove_absolute(GraphicsQuality.path)
	_check(GraphicsQuality.level() == GraphicsQuality.DEFAULT_LEVEL, "with no file the level is the default (Medium)")

	var env := Environment.new()
	GraphicsQuality.apply(env, 0)
	_check(not env.sdfgi_enabled and not env.volumetric_fog_enabled and not env.ssil_enabled and not env.ssr_enabled, "Low adds no lighting features")
	GraphicsQuality.apply(env, 1)
	_check(env.sdfgi_enabled and env.volumetric_fog_enabled and not env.ssil_enabled and not env.ssr_enabled, "Medium adds bounced light and light-shaft fog only")
	_check(env.sdfgi_cascades == 3 and not env.sdfgi_use_occlusion, "Medium keeps SDFGI to 3 cascades without occlusion")
	GraphicsQuality.apply(env, 2)
	_check(env.sdfgi_enabled and env.volumetric_fog_enabled and env.ssil_enabled and env.ssr_enabled and env.adjustment_enabled, "High adds screen-space bounce, reflections and the colour grade")
	_check(env.sdfgi_cascades == 4 and env.sdfgi_use_occlusion, "High uses 4 cascades with occlusion")
	GraphicsQuality.apply(env, 0)
	_check(not env.sdfgi_enabled and not env.ssr_enabled and not env.adjustment_enabled, "going back to Low switches everything off again")

	GraphicsQuality.set_level(2)
	GraphicsQuality._level = -1  # as after a restart
	_check(GraphicsQuality.level() == 2 and GraphicsQuality.level_name() == "High", "the level is saved and read back")
	GraphicsQuality.set_level(9)
	_check(GraphicsQuality.level() == 2, "a level out of range is clamped")
	_check(GraphicsQuality.cycle() == 0 and GraphicsQuality.cycle() == 1, "cycle goes High, Low, Medium")

	# A real district takes the level and follows the pause menu button.
	GameState.reset()
	GameState.start_act(1)
	GraphicsQuality.set_level(0)
	var district: Node3D = load("res://scenes/world/canal_district.tscn").instantiate()
	get_tree().root.add_child(district)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not district.environment.sdfgi_enabled, "a district built on Low has no SDFGI")
	var pause: CanvasLayer = district.pause_panel
	pause.open()
	_check(pause.graphics_button.text == "Graphics: Low", "the pause menu shows the level")
	pause.graphics_button.pressed.emit()
	_check(GraphicsQuality.level() == 1 and district.environment.sdfgi_enabled and district.environment.volumetric_fog_enabled, "the button moves to Medium and the live map follows at once")
	_check(pause.graphics_button.text == "Graphics: Medium", "the button shows the new level")
	pause.graphics_button.pressed.emit()
	pause.graphics_button.pressed.emit()
	_check(not district.environment.sdfgi_enabled and GraphicsQuality.level() == 0, "three presses come back round to Low")
	pause.close()
	district.queue_free()
	await get_tree().process_frame

	DirAccess.remove_absolute(GraphicsQuality.path)
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)
