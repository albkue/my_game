extends Node
## What the player carries (data/items.json). One thing in both hands at a time ("hands": basket,
## bundle), small things in the bag. State lives in GameState.systems["carry"], so it is saved.
## Story data reads and changes it with conditions and actions: "has.basket == true", "has.cloth = false".

signal changed  # what is carried changed (show_if conditions on "has.<item>" follow it)
signal received(item_id: String)  # a person handed over an item that is announced ("Received: ...")

var _items: Dictionary = {}


func _ready() -> void:
	_items = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))["items"]


func item(item_id: String) -> Dictionary:
	assert(_items.has(item_id), "Unknown item: %s" % item_id)
	return _items[item_id]


func is_item(item_id: String) -> bool:
	return _items.has(item_id)


## The item in both hands, or "".
func held() -> String:
	return state()["held"]


func has(item_id: String) -> bool:
	return held() == item_id or state()["bag"].has(item_id)


## Gives or takes an item (what "has.<item> = true / false" does).
func set_has(item_id: String, on: bool) -> void:
	var s := state()
	changed.emit.call_deferred()
	if on:
		if has(item_id):
			return
		if item(item_id).get("hands", false):
			s["held"] = item_id
		else:
			s["bag"].append(item_id)
		if item(item_id).get("received", false):
			received.emit(item_id)
	else:
		if s["held"] == item_id:
			s["held"] = ""
		s["bag"].erase(item_id)


## Walking speed factor from what is in the hands (1 = nothing).
func speed_factor() -> float:
	var held_id := held()
	return float(item(held_id).get("speed", 1.0)) if held_id != "" else 1.0


func clear() -> void:
	GameState.systems["carry"] = {"held": "", "bag": []}


func state() -> Dictionary:
	return GameState.systems.get_or_add("carry", {"held": "", "bag": []})
