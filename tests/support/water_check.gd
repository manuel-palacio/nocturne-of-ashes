class_name WaterCheck
extends RefCounted
## Test helper: checks that each `Water` of a room joins the room's navigation as its own costly region,
## for any room's tests (the test room's here; the Cave's rooms' look tests in their turn). For each
## water: a point just inside the middle of each of its four edges belongs to the water's region, and one
## just outside it, where floor runs on beyond, to another region (the floor's); a walk from dry ground just outside an edge into the water, and from the water out over the opposite
## edge, is found and ends where it was aimed; and no point of `obstacles` (things standing in the
## water, such as piers, by their middles) is walkable; a walk over an edge crosses it rather than going
## round the room. `problems()` gives the same checks as lines, for a test that a broken water fails.
## `walk_problems()` walks a real body over the joins a room's test lists, both ways: a path the
## navmesh offers over a lip the body cannot climb stalls it there.
## The room must be in the tree, its navigation map synced.

## How far inside an edge a point is looked at, and how far outside it the dry ground is: beyond the
## agents' margin, within the bank.
const INSIDE: float = 0.45
const OUTSIDE: float = 0.6
## A walk over an edge is no longer than this many times the straight gap it crosses.
const CROSSING: float = 2.0
## A walk ends where it was aimed when its last point is this near, in metres.
const ARRIVED: float = 0.3
## The body walked over the joins (`walk_problems()`): Álvar's, his brain taken out.
const BODY: PackedScene = preload("res://scenes/units/alvar.tscn")
## A body walked over a join has arrived this near the point it was sent to, flat, in metres (its
## agent's `target_desired_distance` and a little).
const WALKED: float = 0.45
## Physics ticks a walk over a join may take (at 60 a second: 20 s of game time, the water's pace).
const WALK_TICKS: int = 1200


## Runs the checks on every water of `room` with `test`'s asserts; `obstacles` in world space.
static func check(test: GutTest, room: Node3D, obstacles: Array[Vector3] = [], sealed: Array[Vector3] = []) -> void:
	var waters: Array[Node] = room.find_children("*", "Water", true, false)
	test.assert_gt(waters.size(), 0, "the room has water")
	var found: PackedStringArray = problems(room, obstacles, sealed)
	test.assert_eq(found, PackedStringArray(), "the water joins the room")


## What is wrong with the waters of `room`, one line each; empty when all is well. `sealed` names the
## edges (as flat directions from the water's middle) that are a bare drop to floor beyond, not walked
## over: for those only that the floor beyond is not the water's.
static func problems(room: Node3D, obstacles: Array[Vector3] = [], sealed: Array[Vector3] = []) -> PackedStringArray:
	var found := PackedStringArray()
	var map: RID = room.get_world_3d().navigation_map
	for node: Node in room.find_children("*", "Water", true, false):
		var water := node as Water
		var region: RID = water.region().get_rid()
		var half := Vector2(water.size.x * 0.5, water.size.z * 0.5)
		var edges: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
		for edge: Vector3 in edges:
			var reach: float = half.x if edge.x != 0.0 else half.y
			var inside: Vector3 = water.global_transform * (edge * (reach - INSIDE))
			if NavigationServer3D.map_get_closest_point_owner(map, inside) != region:
				found.append("%s: just inside its %s edge is not the water's region" % [water.name, edge])
			var outside: Vector3 = water.global_transform * (edge * (reach + OUTSIDE))
			if NavigationServer3D.map_get_closest_point(map, outside).distance_to(outside) > ARRIVED:
				# No floor beyond this edge (a wall): nothing to walk in from.
				continue
			if NavigationServer3D.map_get_closest_point_owner(map, outside) == region:
				found.append("%s: just outside its %s edge is the water's region" % [water.name, edge])
			if sealed.has(edge):
				continue
			var opposite: Vector3 = water.global_transform * (-edge * (reach + OUTSIDE))
			_walks(found, map, outside, inside, "%s: dry to wet over its %s edge" % [water.name, edge])
			if NavigationServer3D.map_get_closest_point(map, opposite).distance_to(opposite) <= ARRIVED:
				_walks(found, map, inside, opposite, "%s: wet to dry over the opposite edge" % water.name, false)
		for obstacle: Vector3 in obstacles:
			var on_mesh: Vector3 = NavigationServer3D.map_get_closest_point(map, obstacle)
			if Vector2(on_mesh.x - obstacle.x, on_mesh.z - obstacle.z).length() <= 0.5:
				found.append("%s: something walks through what stands in it at %s" % [water.name, obstacle])
	return found


## Walks a real body (`BODY`, a plain walk as a click orders it) over each join of `joins`, each a pair
## [dry, wet] of points in world space, from the dry point to the wet one and back: what went wrong,
## one line each (a walk that stopped short, or took too long); empty when every walk arrived. `room`
## must be in the tree, its navigation map synced. Each walk starts with the body set down at its
## first point, on the navmesh, and landed.
static func walk_problems(test: GutTest, room: Node3D, joins: Array) -> PackedStringArray:
	var found := PackedStringArray()
	var map: RID = room.get_world_3d().navigation_map
	var unit: Unit = BODY.instantiate()
	var brain: Node = unit.get_node_or_null(^"Brain")
	if brain != null:
		unit.remove_child(brain)
		brain.free()
	room.add_child(unit)
	for join: Array in joins:
		for leg: Array in [[join[0], join[1], "dry to wet"], [join[1], join[0], "wet to dry"]]:
			var from: Vector3 = NavigationServer3D.map_get_closest_point(map, leg[0])
			var to: Vector3 = NavigationServer3D.map_get_closest_point(map, leg[1])
			unit.stop()
			unit.velocity = Vector3.ZERO
			unit.global_position = from
			await test.wait_physics_frames(6)
			unit.order_move(to, Unit.Issuer.PLAYER)
			var ticks: int = 0
			while unit.current_order() == Unit.Order.MOVE and ticks < WALK_TICKS:
				await test.wait_physics_frames(1)
				ticks += 1
			var gap: float = Vector2(unit.global_position.x - to.x, unit.global_position.z - to.z).length()
			if gap > WALKED:
				found.append("%s from %s to %s: %s at %s" % [leg[2], from.snapped(Vector3.ONE * 0.01), to.snapped(Vector3.ONE * 0.01),
						"stopped" if ticks < WALK_TICKS else "still walking", unit.global_position.snapped(Vector3.ONE * 0.01)])
	unit.queue_free()
	return found


## Whether a walk from `from` to `to` is found and ends there; when `short`, also that it crosses the
## edge between them (no longer than `CROSSING` times the gap), not round the room.
static func _walks(found: PackedStringArray, map: RID, from: Vector3, to: Vector3, what: String, short: bool = true) -> void:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, to, true)
	if path.is_empty():
		found.append("%s: no path" % what)
		return
	if path[path.size() - 1].distance_to(to) >= ARRIVED:
		found.append("%s: the path ends short" % what)
	var length: float = 0.0
	for index: int in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	var gap: float = Vector2(to.x - from.x, to.z - from.z).length()
	if short and length > gap * CROSSING:
		found.append("%s: the path goes round (%.1f m for a %.1f m gap)" % [what, length, gap])
