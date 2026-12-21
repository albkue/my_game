extends RefCounted
## Runs one dialogue (a data/dialogue/*.json file). Logic only, no UI, so it can be tested headless.
##
## File format:
##   "entries": optional list of {"if": condition, "node": id}; the first match is the start node,
##              otherwise "start".
##   "nodes":   {id: {"speaker", "text", "inner" (thought, shown in italics), "set" (actions run when
##              the line is shown), "next" (id; absent = end), "choices" (up to 3)}}
##   choice:    {"text", "tag" (e.g. "Honest"), "if" (hides the choice when false), "set", "next"}
##   "time" on a node or choice: phases it uses up (an int), or "sleep" (until next morning).
##              Time is applied by the caller after the dialogue ends, never mid-conversation.
##   "branch" on a node without choices: [{"if", "next"}]; the first true one picks the next line,
##              otherwise "next" is used.
##   "read" on a node: {"inner": a thought, "set": actions, "card": id}. The player may read the speaker's
##              face once per conversation, on a node that has this block (can_read, read_face). A choice
##              with "needs": "read" stays hidden until then (only on the node that was read).
##   "card" on a node or choice: a clue card id (data/clues/*.json) Rith gets right away.
##   Conditions may also read "day", "phase" (Morning ... Night) and "card.<id>".
## Conditions and actions use GameState.check / GameState.apply, e.g. "watched >= 3", "trust_crew += 2".

var finished := true
var speaker := ""
var text := ""
var inner := false
var choices: Array = []  # visible choices: {"text": String, "tag": String, "index": int}
var time_spent := 0
var sleeps := false
var read_text := ""  # what reading this node's face showed ("" before it was read)
var read_used := false  # the one reading of this conversation has been spent

var _node_id := ""
var _nodes: Dictionary = {}
var _node: Dictionary = {}


func start(data: Dictionary) -> void:
	time_spent = 0
	sleeps = false
	read_used = false
	read_text = ""
	_nodes = data["nodes"]
	var node_id := "start"
	for entry in data.get("entries", []):
		if not entry.has("if") or GameState.check(entry["if"]):
			node_id = entry["node"]
			break
	_enter(node_id)


## Move past a line that has no choices.
func advance() -> void:
	if not finished and choices.is_empty():
		_enter(_next_id())


func _next_id() -> String:
	for branch in _node.get("branch", []):
		if GameState.check(branch["if"]):
			return branch["next"]
	return _node.get("next", "")


## True when the face of the current line can be read: it has a "read" block and the reading is unspent.
func can_read() -> bool:
	return not finished and not read_used and _node.has("read")


## Reads the face: spends the conversation's one reading, runs the block's actions and shows its hidden choices.
func read_face() -> void:
	if not can_read():
		return
	read_used = true
	var block: Dictionary = _node["read"]
	read_text = block.get("inner", "")
	_apply(block.get("set", []))
	if block.has("card"):
		GameState.add_card(block["card"])
	_build_choices()


func choose(index: int) -> void:
	if finished or index < 0 or index >= choices.size():
		return
	var choice: Dictionary = _node["choices"][choices[index]["index"]]
	_apply(choice.get("set", []))
	_add_time(choice.get("time"))
	if choice.has("card"):
		GameState.add_card(choice["card"])
	_enter(choice.get("next", ""))


func _enter(node_id: String) -> void:
	choices = []
	read_text = ""
	if node_id.is_empty():
		finished = true
		speaker = ""
		text = ""
		inner = false
		return
	assert(_nodes.has(node_id), "Unknown dialogue node: %s" % node_id)
	_node = _nodes[node_id]
	_node_id = node_id
	finished = false
	speaker = _node.get("speaker", "")
	text = _node["text"]
	inner = _node.get("inner", false)
	_apply(_node.get("set", []))
	_add_time(_node.get("time"))
	if _node.has("card"):
		GameState.add_card(_node["card"])
	_build_choices()


## The choices the player can see now: the condition holds and, if it needs a reading, the face was read.
func _build_choices() -> void:
	choices = []
	var all: Array = _node.get("choices", [])
	for i in all.size():
		var choice: Dictionary = all[i]
		if choice.has("if") and not GameState.check(choice["if"]):
			continue
		var needs_read: bool = choice.get("needs", "") == "read"
		if needs_read and read_text == "":
			continue  # read_text is set only on the node that was read
		choices.append({"text": choice["text"], "tag": choice.get("tag", ""), "index": i, "read": needs_read})


func _apply(actions: Array) -> void:
	for action in actions:
		GameState.apply(action)


func _add_time(value: Variant) -> void:
	if value == null:
		return
	if value is String:
		sleeps = sleeps or value == "sleep"
	else:
		time_spent += int(value)
