extends Node
## Slice 2 verification for Act 5 ("Ashes"): acts.json entry, data file loading in autoloads,
## D13 CRLF-safe map loading in district_base.gd, and Chenda's wrong_link voice.

const DistrictBase := preload("res://scenes/world/district_base.gd")

var _passed := 0
var _failed := 0


func _ready() -> void:
	_test_acts_entry()
	_test_autoload_files()
	_test_crlf_map_loading()
	print("SUMMARY pass=%d fail=%d" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS %s" % label)
	else:
		_failed += 1
		print("FAIL %s" % label)


func _test_acts_entry() -> void:
	GameState.reset()
	GameState.start_act(5)
	_check(GameState.act == 5, "started act 5")
	_check(GameState.act_name() == "Ashes", "act 5 name is Ashes")
	_check(GameState.hero_name() == "Chenda", "act 5 hero is Chenda")
	_check(GameState.days_in_act() == 10, "act 5 has 10 days")
	var info := GameState.act_info()
	_check(info.get("wrong_link", "").begins_with("That doesn't fit"), "act 5 has Chenda wrong_link text")
	_check(info.get("risk_meter", {}).get("flag", "") == "chenda_anger", "act 5 risk meter tracks chenda_anger")
	_check(info.get("risk_meter", {}).get("show", true) == false, "act 5 risk meter hidden by default")
	_check(info.get("summary", []).size() == 8, "act 5 summary has 8 lines")


func _test_autoload_files() -> void:
	_check(GameState.act_data_files("clues").has(5), "clues/act5.json discovered")
	_check(GameState.act_data_files("journal").has(5), "journal/act5.json discovered")
	_check(GameState.act_data_files("events").has(5), "events/act5.json discovered")
	_check(Board.card("a5_ledger_copy")["kind"] == "clue", "Board loaded a5_ledger_copy")
	_check(Board.card("a5_virendra_plan")["kind"] == "clue", "Board loaded a5_virendra_plan")
	_check(Board.clue_count().y == 7, "Act 5 defines 7 clue cards")
	GameState.set_flag("chenda_anger", 4)
	_check(Journal.tips().any(func(g: Dictionary) -> bool: return g["id"] == "a5_tip_anger_high"), "high anger tip appears at chenda_anger >= 4")
	GameState.set_flag("chenda_anger", 0)
	_check(not Journal.tips().any(func(g: Dictionary) -> bool: return g["id"] == "a5_tip_anger_high"), "high anger tip hidden at chenda_anger == 0")
	_check(Journal.current_goal().get("id", "") == "a5_find_camp", "day 1 goal is a5_find_camp")


func _test_crlf_map_loading() -> void:
	var tmp_path := "user://test_crlf_map.txt"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string("# header\r\n.=ground\r\n....\r\n....\r\n")
	f.close()
	var base := DistrictBase.new()
	base.load_map(tmp_path)
	_check(base.map_size == Vector2i(4, 2), "load_map strips CRLF so map_size is 4x2")
	_check(base.map_rows[0] == "....", "first row contains no carriage return")
	base.free()
	DirAccess.remove_absolute(tmp_path)
