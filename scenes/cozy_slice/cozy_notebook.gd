extends PanelContainer
class_name CozyNotebook

## One open spread: three observations on the left, a rough map of the waterfront on the right.
## What Rith has not noticed yet is only a faint pencil outline. No counters, titles or instructions.

const PAPER := Color("#E7D6AE")
const INK := Color("#38291B")
const PAGE := Vector2(430.0, 470.0)
const ROW_H: float = 156.0
const MAP_SCALE: float = 4.75 # Pixels per metre
const PENCIL_ALPHA: float = 0.09
const ORDER: Array[String] = ["culvert_tally", "estate_spout", "night_cart"]

var ink: Dictionary = {"culvert_tally": 0.0, "estate_spout": 0.0, "night_cart": 0.0} # 0 = pencil only, 1 = inked

var _world: CozyWorldBuilder
var _activities: CozyActivities
var _mystery: CozyMystery
var _clue_page: Control
var _captions: Dictionary = {}
var _memories: Label
var _tween: Tween


func setup(world: CozyWorldBuilder, activities: CozyActivities, mystery: CozyMystery) -> void:
	_world = world
	_activities = activities
	_mystery = mystery


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = Color("#8A6A3F")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(22.0)
	add_theme_stylebox_override("panel", sb)

	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 40)
	add_child(spread)

	_clue_page = _page(spread, _draw_clues)
	for i in range(ORDER.size()):
		var caption := _ink_label(_clue_page, Rect2(140.0, i * ROW_H + 18.0, PAGE.x - 145.0, ROW_H - 26.0), 17)
		caption.text = CozyMystery.CLUES[ORDER[i]]
		caption.modulate.a = 0.0
		_captions[ORDER[i]] = caption

	var map_page := _page(spread, _draw_map)
	_memories = _ink_label(map_page, Rect2(6.0, 340.0, PAGE.x - 12.0, 125.0), 14)
	refresh()


func set_open(open: bool) -> void:
	visible = open
	refresh()


## Ink appears while the player is looking, so a new observation is seen to be written.
func refresh() -> void:
	if not is_node_ready():
		return
	var lines: Array[String] = []
	if not _mystery.seen_vistas.is_empty():
		lines.append("Views I sat with: %s." % ", ".join(_mystery.seen_vistas))
	if not _mystery.cooked_dishes.is_empty():
		var dishes: Array[String] = []
		for fish in _mystery.cooked_dishes:
			dishes.append(CozyMystery.DISHES[fish]["dish"].to_lower())
		lines.append("Suppers by Mae Srey's fire: %s." % ", ".join(dishes))
	if _activities.fish_count > 0:
		lines.append("Pulled from the river: %d." % _activities.fish_count)
	if _activities.lanterns_count > 0:
		lines.append("Lanterns on the water: %d." % _activities.lanterns_count)
	_memories.text = "\n".join(lines)

	if not visible or (_tween and _tween.is_running()):
		return
	var fresh: Array[String] = []
	for id in _mystery.found_clues:
		if ink[id] < 1.0:
			fresh.append(id)
	if fresh.is_empty():
		return
	_tween = create_tween().set_parallel(true)
	for id in fresh:
		_tween.tween_method(_set_ink.bind(id), float(ink[id]), 1.0, 1.4).set_delay(0.25)
	_tween.chain().tween_callback(refresh) # Picks up anything noticed during the fade


func _set_ink(amount: float, id: String) -> void:
	ink[id] = amount
	_captions[id].modulate.a = amount
	_clue_page.queue_redraw()


func _page(parent: Node, draw_with: Callable) -> Control:
	var page := Control.new()
	page.custom_minimum_size = PAGE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(draw_with.bind(page))
	parent.add_child(page)
	return page


func _ink_label(parent: Control, rect: Rect2, font_size: int) -> Label:
	var l := Label.new()
	l.position = rect.position
	l.size = rect.size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	parent.add_child(l)
	return l


# --- Drawings ---

func _draw_clues(page: Control) -> void:
	for i in range(ORDER.size()):
		var id: String = ORDER[i]
		var col := INK
		col.a = lerpf(PENCIL_ALPHA, 0.9, ink[id])
		page.draw_set_transform(Vector2(8.0, i * ROW_H + 14.0))
		match id:
			"culvert_tally":
				_stroke(page, [0, 22, 112, 18], col)
				_stroke(page, [0, 34, 112, 30], col)
				_stroke(page, [4, 34, 4, 104, 110, 102, 110, 30], col)
				_stroke(page, [12, 102, 13, 76, 26, 64, 40, 75, 41, 102], col)
				for g in range(2):
					for k in range(4):
						_stroke(page, [54 + g * 28 + k * 5, 58, 53 + g * 28 + k * 5, 80], col)
					_stroke(page, [50 + g * 28, 78, 73 + g * 28, 60], col)
			"estate_spout":
				_stroke(page, [0, 8, 60, 8, 60, 104, 0, 104], col)
				_stroke(page, [0, 40, 60, 40], col)
				_stroke(page, [0, 72, 60, 72], col)
				_stroke(page, [60, 34, 84, 38, 84, 46, 60, 48], col)
				_stroke(page, [82, 47, 85, 66, 84, 88], col)
				_stroke(page, [87, 47, 89, 68, 88, 88], col)
				_stroke(page, [66, 90, 84, 86, 108, 90, 102, 104, 70, 104, 66, 90], col)
				_stroke(page, [76, 94, 87, 91, 99, 94], col)
			"night_cart":
				_stroke(page, [6, 106, 30, 72, 42, 40, 44, 26], col)
				_stroke(page, [34, 108, 54, 74, 62, 42, 63, 26], col)
				_stroke(page, [74, 10, 74, 50, 108, 50, 108, 10, 74, 10], col)
				_stroke(page, [91, 10, 91, 50], col)
				for t in [[38, 20], [50, 14], [60, 18], [46, 8]]:
					_stroke(page, [t[0], t[1], t[0] + 4, t[1] + 2], col)


## The canal comes from the same data as the world. Nothing on the map points at a clue.
func _draw_map(page: Control) -> void:
	var col := INK
	col.a = 0.6
	var soft := INK
	soft.a = 0.3
	var water := PAPER.lerp(Color("#7FA39A"), 0.55) # Opaque, so overlapping dabs stay one even wash
	for s in _world._canal_samples:
		page.draw_circle(_on_map(s.x, s.y), s.z * MAP_SCALE, water, true, -1.0, true)
	page.draw_circle(_on_map(8.5, -18.0), 8.5 * MAP_SCALE, water, true, -1.0, true)
	# Huts, stalls, pier
	for h in [Vector2(-39.0, -7.5), Vector2(-40.5, 3.5), Vector2(-35.5, 11.5), Vector2(-37.0, -17.5)]:
		var p: Vector2 = _on_map(h.x, h.y)
		page.draw_polyline([p + Vector2(-9, 6), p + Vector2(-9, -3), p + Vector2(0, -11), p + Vector2(9, -3), p + Vector2(9, 6), p + Vector2(-9, 6)], col, 1.5, true)
	page.draw_line(_on_map(-30.0, -9.0), _on_map(-23.0, -6.7), col, 3.0, true)
	# Bridge, paddies, sluice, shrine
	page.draw_line(_on_map(-0.8, -7.0), _on_map(-0.8, 7.0), col, 1.5, true)
	page.draw_line(_on_map(0.8, -7.0), _on_map(0.8, 7.0), col, 1.5, true)
	for f in [Vector2(-7.0, 12.2), Vector2(3.2, 11.4), Vector2(8.8, 15.8)]:
		page.draw_arc(_on_map(f.x, f.y), 17.0, 0.0, TAU, 20, soft, 1.5, true)
	page.draw_rect(Rect2(_on_map(-6.0, 22.0) - Vector2(9, 5), Vector2(18, 10)), col, false, 1.5)
	var sh: Vector2 = _on_map(6.0, -31.5)
	page.draw_polyline([sh + Vector2(-13, 9), sh + Vector2(-8, 0), sh + Vector2(0, -13), sh + Vector2(8, 0), sh + Vector2(13, 9), sh + Vector2(-13, 9)], col, 1.5, true)
	# Estate wall
	page.draw_line(_on_map(29.5, -8.5), _on_map(33.0, 13.4), col, 3.0, true)


func _on_map(x: float, z: float) -> Vector2:
	return Vector2(x + 46.0, z + 37.0) * MAP_SCALE


func _stroke(page: Control, xy: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0, xy.size(), 2):
		pts.append(Vector2(xy[i], xy[i + 1]))
	page.draw_polyline(pts, col, 2.0, true)
