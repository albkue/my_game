extends RefCounted
## Reading comfort, kept in its own settings file (not the save): how fast dialogue types out, and how long
## captions and notices stay. It changes no rule of the game.

const SPEEDS: Array[Dictionary] = [
	{"name": "Slow", "chars": 45.0, "hold": 2.0},
	{"name": "Normal", "chars": 90.0, "hold": 1.0},
	{"name": "Fast", "chars": 180.0, "hold": 1.0},
	{"name": "Instant", "chars": 0.0, "hold": 1.0},
]

static var path := "user://access.cfg"


static func level() -> int:
	var config := ConfigFile.new()
	config.load(path)  # a missing file leaves the default
	return clampi(int(config.get_value("text", "speed", 1)), 0, SPEEDS.size() - 1)


static func cycle() -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("text", "speed", (level() + 1) % SPEEDS.size())
	config.save(path)


static func level_name() -> String:
	return SPEEDS[level()]["name"]


## Seconds to type out a line; 0 shows it at once.
static func reveal_seconds(characters: int) -> float:
	var chars: float = SPEEDS[level()]["chars"]
	return characters / chars if chars > 0.0 else 0.0


static func hold(seconds: float) -> float:
	return seconds * float(SPEEDS[level()]["hold"])
