class_name WaterCheck
extends RefCounted
## Test helper: checks that each `Water` of a room joins the room's navigation as its own costly region,
## for any room's tests (the test room's here; the Cave's rooms' look tests in their turn). For each
## water: a point just inside the middle of each of its four edges belongs to the water's region, and one
## just outside it, where floor runs on beyond, to another region (the floor's); a walk from dry ground just outside an edge into the water, and from the water out over the opposite
## edge, is found and ends where it was aimed; and no point of `obstacles` (things standing in the
## water, such as piers, by their middles) is walkable. The room must be in the tree, its navigation
## map synced.

## How far inside an edge a point is looked at, and how far outside it the dry ground is: beyond the
## agents' margin, within the bank.
const INSIDE: float = 0.45
const OUTSIDE: float = 0.6
## A walk ends where it was aimed when its last point is this near, in metres.
const ARRIVED: float = 0.3


## Runs the checks on every water of `room` with `test`'s asserts; `obstacles` in world space.
static func check(test: GutTest, room: Node3D, obstacles: Array[Vector3] = []) -> void:
	var map: RID = room.get_world_3d().navigation_map
	var waters: Array[Node] = room.find_children("*", "Water", true, false)
	test.assert_gt(waters.size(), 0, "the room has water")
	for node: Node in waters:
		var water := node as Water
		var region: RID = water.region().get_rid()
		var half := Vector2(water.size.x * 0.5, water.size.z * 0.5)
		var edges: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
		for edge: Vector3 in edges:
			var reach: float = half.x if edge.x != 0.0 else half.y
			var inside: Vector3 = water.global_transform * (edge * (reach - INSIDE))
			var owner: RID = NavigationServer3D.map_get_closest_point_owner(map, inside)
			test.assert_eq(owner, region, "%s: just inside its %s edge is the water's region" % [water.name, edge])
			var outside: Vector3 = water.global_transform * (edge * (reach + OUTSIDE))
			if NavigationServer3D.map_get_closest_point(map, outside).distance_to(outside) > ARRIVED:
				# No floor beyond this edge (a wall): nothing to walk in from.
				continue
			test.assert_ne(NavigationServer3D.map_get_closest_point_owner(map, outside), region,
					"%s: just outside its %s edge is not the water's region" % [water.name, edge])
			var opposite: Vector3 = water.global_transform * (-edge * (reach + OUTSIDE))
			_walks(test, map, outside, inside, "%s: dry to wet over its %s edge" % [water.name, edge])
			if NavigationServer3D.map_get_closest_point(map, opposite).distance_to(opposite) <= ARRIVED:
				_walks(test, map, inside, opposite, "%s: wet to dry over the opposite edge" % water.name)
		for obstacle: Vector3 in obstacles:
			var on_mesh: Vector3 = NavigationServer3D.map_get_closest_point(map, obstacle)
			test.assert_gt(Vector2(on_mesh.x - obstacle.x, on_mesh.z - obstacle.z).length(), 0.5,
					"%s: nothing walks through what stands in it at %s" % [water.name, obstacle])


static func _walks(test: GutTest, map: RID, from: Vector3, to: Vector3, what: String) -> void:
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, to, true)
	test.assert_false(path.is_empty(), what)
	if not path.is_empty():
		test.assert_lt(path[path.size() - 1].distance_to(to), ARRIVED, what)
