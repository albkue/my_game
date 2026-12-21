extends Node
## Saves GameState only (not the scene tree) as versioned JSON in user://.
## The district autosaves after every action, but only once a real game was started from the title
## screen: scenes loaded directly (tests, screenshot tools, F6 in the editor) never touch a save.

## 2: Rith's position is stored in tiles (the 3D world) instead of 2D pixels.
const SAVE_VERSION := 2
const PIXELS_PER_TILE := 32.0  # the 2D grey box, for migrating version 1 saves
const SAVE_PATH := "user://save_%d.json"

var autosave_enabled := false
var autosave_slot := 0


func autosave() -> void:
	if autosave_enabled:
		var err := save_game(autosave_slot)
		if err != OK:
			push_error("Autosave failed: %s" % error_string(err))


func save_game(slot := 0) -> Error:
	var path := SAVE_PATH % slot
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": SAVE_VERSION, "state": GameState.to_dict()}))
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		push_error("Could not write temp save %s: %s" % [tmp_path, error_string(write_err)])
		DirAccess.remove_absolute(tmp_path)
		return write_err
	# Write to a temp file first so a crash mid-write never corrupts the existing save. The old save
	# is moved to a .bak (not deleted) until the new one is in place, and put back if the rename fails.
	var bak_path := path + ".bak"
	var had_old := FileAccess.file_exists(path)
	if had_old:
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(bak_path)
		var bak_err := DirAccess.rename_absolute(path, bak_path)
		if bak_err != OK:
			push_error("Could not back up save %s: %s" % [path, error_string(bak_err)])
			return bak_err
	var err := DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		push_error("Could not write save %s: %s" % [path, error_string(err)])
		if had_old:
			DirAccess.rename_absolute(bak_path, path)
		return err
	if had_old:
		DirAccess.remove_absolute(bak_path)
	return OK


## Loads a save into GameState. On any error GameState is left untouched.
func load_game(slot := 0) -> Error:
	var path := SAVE_PATH % slot
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("state") is Dictionary:
		return ERR_PARSE_ERROR
	if int(data.get("version", 0)) > SAVE_VERSION:
		return ERR_INVALID_DATA  # made by a newer version of the game
	GameState.from_dict(_migrate(data["state"], int(data.get("version", 0))))
	return OK


## Brings a saved state from an older version up to SAVE_VERSION, one step per version.
static func _migrate(state: Dictionary, version: int) -> Dictionary:
	if version < 2:
		var pos: Array = state.get("systems", {}).get("player", {}).get("pos", [])
		if pos.size() == 2:
			state["systems"]["player"]["pos"] = [float(pos[0]) / PIXELS_PER_TILE, float(pos[1]) / PIXELS_PER_TILE]
	return state


## The saved state without loading it (act, day, phase...), or {} if there is no readable save.
func peek(slot := 0) -> Dictionary:
	var path := SAVE_PATH % slot
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and data.get("state") is Dictionary:
		return data["state"]
	return {}


func has_save(slot := 0) -> bool:
	return FileAccess.file_exists(SAVE_PATH % slot)


func delete_save(slot := 0) -> void:
	var path := SAVE_PATH % slot
	for suffix in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
