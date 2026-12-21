extends RefCounted
## Where a person can walk in a district: a grid of tiles, each blocked if something solid stands on it (a wall,
## a house, a full canal, a closed door, a prop) or if the ground there is not level (a canal bed, a ford). Found
## by asking the physics world once per tile, so it follows whatever the district built, with no second map to keep
## in step. People and the player are left out: they do not block each other's routes. Rebuilt when the time of
## day changes (a gate may have opened, a canal may have run dry).

var astar := AStarGrid2D.new()
var built_for := Vector3i(-1, -1, -1)  # act, day, phase it was built for

static func for_world(world: Node3D) -> RefCounted:
	var key := Vector3i(GameState.act, GameState.day, GameState.phase)
	var nav = world.get_meta("npc_nav") if world.has_meta("npc_nav") else null
	if nav == null or nav.built_for != key:
		nav = (load("res://scenes/characters/npc_nav.gd") as GDScript).new()
		nav.build(world)
		nav.built_for = key
		world.set_meta("npc_nav", nav)
	return nav


func build(world: Node3D) -> void:
	var size: Vector2i = world.map_size
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.0, 0.8)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	var ignore: Array[RID] = []
	for child in world.get_children():
		if child is StaticBody3D and child.get_node_or_null("Brain") != null:
			ignore.append(child.get_rid())
	if world.get("player") != null:
		ignore.append(world.player.get_rid())
	query.exclude = ignore
	for x in size.x:
		for y in size.y:
			var centre: Vector3 = world.tile_center(Vector2i(x, y))
			var ground: Vector2 = world.ground_at(centre)
			var blocked := absf(ground.x) > 0.05 or ground.y < 1.0
			if not blocked:
				query.transform = Transform3D(Basis.IDENTITY, centre + Vector3(0, 0.95, 0))
				blocked = not space.intersect_shape(query, 1).is_empty()
			astar.set_point_solid(Vector2i(x, y), blocked)


func is_walkable(tile: Vector2i) -> bool:
	return astar.region.has_point(tile) and not astar.is_point_solid(tile)


## The tile centres from `from` to `to` (the start and goal tiles are treated as open even when something stands
## on them: a person's own spot). Empty when there is no way.
func path(from: Vector2i, to: Vector2i) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not astar.region.has_point(from) or not astar.region.has_point(to):
		return out
	var was_from := astar.is_point_solid(from)
	var was_to := astar.is_point_solid(to)
	astar.set_point_solid(from, false)
	astar.set_point_solid(to, false)
	for point in astar.get_id_path(from, to):
		out.append(Vector3(point.x + 0.5, 0.0, point.y + 0.5))
	astar.set_point_solid(from, was_from)
	astar.set_point_solid(to, was_to)
	return out
