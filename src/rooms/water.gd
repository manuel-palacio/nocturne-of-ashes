class_name Water
extends Node3D
## Water standing on a room's floor, deep enough to wade: a box, `size` metres across in its own x and
## z (turned with the node about Y only), from its origin's height down by `size.y`. Everything that
## walks (the party, enemies, a follower) walks in it at `speed_factor` of its speed (`Unit.walk_speed()`),
## and the pathfinding takes it as costly, not blocked: the water makes its own navigation region,
## whose `NavigationRegion3D.travel_cost` is 1 / `speed_factor`, so a path through it is weighed by the
## time it takes. The region's mesh is `navigation_mesh`, which a room's generator bakes from the room's
## own geometry clipped to the box (`bake()`: piers and pillars standing in the water are left out, with
## the agents' margin round them, and nothing wide standing in it is walkable on top; a box turned
## otherwise than by right angles, or with an edge off the cells, is refused with an error); unset, it
## is the box's flat rectangle at its origin's height. The room's own navmesh must leave the box out,
## its edges meeting the box's: the generator bakes the floor with the box as a carving obstruction
## (`carve()`), so the two regions join along them. Tests check
## the join with `tests/support/water_check.gd`. Baking needs the box unturned, or turned by a right
## angle, and its edges on the 0.2 m cells. A click whose walk would wade says so
## before it is made (`path_wades()`, the pointer's "Wade").
##
## Deterministic: a point is in the water by its place alone, not by any physics overlap.

## How far apart, in metres, the points looked at along a path are (`path_wades()`).
const STEP: float = 0.5
## The edge of the water, this wide in metres, is its bank: one stands there dry. A path round the water
## runs along its edge and a walker cuts its corners by a little; that is not wading.
const BANK: float = 0.3

## The fraction of its speed a unit walks at in the water.
@export_range(0.05, 1.0) var speed_factor: float = 0.5
## Its extent: across in x and z, and how deep below its origin in y, in metres.
@export var size: Vector3 = Vector3(4.0, 0.6, 4.0)
## The mesh of its navigation region, in its own frame, baked by `bake()`; null for the box's rectangle.
@export var navigation_mesh: NavigationMesh

## The water's region holds no ground higher than this above its origin, in metres: the bed and the
## steps up to the floor (whose baked surface lies some 0.3 m over the stone), not the top of anything
## wide standing in it (a fallen arch's rubble), which nobody could climb to.
const HIGHEST_WALK: float = 0.75
## The agents' radius and the cells the rooms are baked with.
const AGENT_RADIUS: float = 0.4
const CELL_SIZE: float = 0.2

## Every water in the tree, so a unit asks without a group lookup each frame.
static var _all: Array[Water] = []

var _region: NavigationRegion3D


func _enter_tree() -> void:
	if not _all.has(self):
		_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


func _ready() -> void:
	_region = NavigationRegion3D.new()
	_region.name = &"Region"
	_region.travel_cost = 1.0 / maxf(speed_factor, 0.05)
	_region.navigation_mesh = navigation_mesh if navigation_mesh != null else _rectangle()
	add_child(_region)


## The water's own navigation region, made at `_ready()`.
func region() -> NavigationRegion3D:
	return _region


## Whether `point` lies in this water: more than `BANK` inside its box across, and no higher than a
## metre above its surface nor lower than its depth.
func holds(point: Vector3) -> bool:
	var local: Vector3 = global_transform.affine_inverse() * point
	return (absf(local.x) < size.x * 0.5 - BANK and absf(local.z) < size.z * 0.5 - BANK
			and local.y <= 1.0 and local.y >= -size.y - 0.5)


## The fraction of its speed a unit at `point` walks at: the lowest `speed_factor` of the waters that
## hold it, 1 on dry ground.
static func speed_at(point: Vector3) -> float:
	var factor: float = 1.0
	for water: Water in _all:
		if water.is_inside_tree() and water.holds(point):
			factor = minf(factor, water.speed_factor)
	return factor


## Whether any water holds `point`.
static func is_wet(point: Vector3) -> bool:
	return speed_at(point) < 1.0


## Whether a walk of `unit` to `to` would wade: `to` lies in water, or the path the unit's navigation
## would take there crosses some, looked at every `STEP` metres along it.
static func path_wades(unit: Unit, to: Vector3) -> bool:
	if _all.is_empty() or unit == null:
		return false
	if is_wet(to):
		return true
	var map: RID = unit.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var agent := unit.get_node_or_null(^"Agent") as NavigationAgent3D
	var layers: int = agent.navigation_layers if agent != null else 1
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, unit.global_position, to, true, layers)
	for index: int in range(1, path.size()):
		var from: Vector3 = path[index - 1]
		var length: float = from.distance_to(path[index])
		var steps: int = maxi(ceili(length / STEP), 1)
		for step: int in steps + 1:
			if is_wet(from.lerp(path[index], float(step) / steps)):
				return true
	return false


## Bakes `navigation_mesh` from the static colliders of `source` (the room, in the tree) on the layers
## of `collision_mask`, clipped to the box grown by `AGENT_RADIUS` across, so that after the margin the
## agents keep from anything standing in the water the walkable edge lies on the box's own edges where
## the floor runs on beyond them. Puts it in the region too, if made. Returns it; null, with an error
## and nothing baked, for a box it cannot bake true (`bake_problem()`). `banks` are the outlines (flat,
## in world space) of the bare drops beside the open ends of its steps, where the floor meets a step's
## side lower than itself: kept out of the walkable with the agents' margin round them (`add_banks()`),
## so that the region never joins over a lip a body cannot climb.
func bake(source: Node, collision_mask: int = 1, banks: Array[PackedVector3Array] = []) -> NavigationMesh:
	var problem: String = bake_problem()
	if not problem.is_empty():
		push_error("Water %s cannot be baked: %s" % [get_path() if is_inside_tree() else NodePath(name), problem])
		return null
	var mesh := NavigationMesh.new()
	mesh.cell_size = CELL_SIZE
	mesh.agent_radius = AGENT_RADIUS
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = collision_mask
	var box: AABB = global_transform * AABB(Vector3(-size.x * 0.5, -size.y - 0.5, -size.z * 0.5),
			Vector3(size.x, size.y + 1.5, size.z))
	mesh.filter_baking_aabb = AABB(box.position - Vector3(AGENT_RADIUS, 0.0, AGENT_RADIUS),
			box.size + Vector3(AGENT_RADIUS * 2.0, 0.0, AGENT_RADIUS * 2.0))
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, data, source)
	add_banks(data, banks)
	NavigationServer3D.bake_from_source_geometry_data(mesh, data)
	var to_local: Transform3D = global_transform.affine_inverse()
	var vertices: PackedVector3Array = mesh.get_vertices()
	for index: int in vertices.size():
		vertices[index] = to_local * vertices[index]
	mesh.set_vertices(vertices)
	drop_high_ground(mesh)
	navigation_mesh = mesh
	if _region != null:
		_region.navigation_mesh = mesh
	return mesh


## Adds each outline of `banks` (flat, in world space) to `data` as an obstruction from below the bed
## to above the floor, with the agents' margin round it (not carved): nothing is walkable on it or
## within the margin, so no navmesh joins across it.
static func add_banks(data: NavigationMeshSourceGeometryData3D, banks: Array[PackedVector3Array]) -> void:
	for bank: PackedVector3Array in banks:
		data.add_projected_obstruction(bank, -1.5, 3.0, false)


## Takes out of `mesh` every polygon lying wholly above `HIGHEST_WALK` (over the water's origin, or a
## room's floor at height 0: the Cave's generator uses it on the rooms' own navmeshes too).
static func drop_high_ground(mesh: NavigationMesh) -> void:
	var vertices: PackedVector3Array = mesh.get_vertices()
	var kept: Array[PackedInt32Array] = []
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		var lowest: float = INF
		for vertex: int in polygon:
			lowest = minf(lowest, vertices[vertex].y)
		if lowest < HIGHEST_WALK:
			kept.append(polygon)
	mesh.clear_polygons()
	for polygon: PackedInt32Array in kept:
		mesh.add_polygon(polygon)


## Why the box cannot be baked true, or empty: it must be turned about Y by a right angle or not at
## all, and each of its edges lie on the 0.2 m cells (`CELL_SIZE`), as the room's own bake lays them.
func bake_problem() -> String:
	var euler: Vector3 = global_basis.get_euler()
	if absf(euler.x) > 0.001 or absf(euler.z) > 0.001:
		return "tilted; only a turn about Y is baked"
	var turned: float = euler.y / (PI * 0.5)
	if absf(turned - roundf(turned)) > 0.001:
		return "turned by %.1f degrees, not a right angle" % rad_to_deg(euler.y)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1)]:
		var at: Vector3 = global_transform * Vector3(corner.x * size.x * 0.5, 0.0, corner.y * size.z * 0.5)
		for value: float in [at.x, at.z]:
			var cells: float = value / CELL_SIZE
			if absf(cells - roundf(cells)) > 0.001:
				return "an edge at %.3f m is off the %.1f m cells" % [value, CELL_SIZE]
	return ""


## Adds the box to `data`, the source of the room's own bake, as an obstruction carved out with no
## margin, so the room's navmesh ends on the box's edges.
func carve(data: NavigationMeshSourceGeometryData3D) -> void:
	var corners := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		corners.append(global_transform * Vector3(corner.x * size.x * 0.5, 0.0, corner.y * size.z * 0.5))
	data.add_projected_obstruction(corners, global_position.y - size.y - 0.5, size.y + 2.0, true)


## The rectangle of its box at its origin's height, as one polygon, in its own frame.
func _rectangle() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	var half := Vector2(size.x * 0.5, size.z * 0.5)
	mesh.vertices = PackedVector3Array([
		Vector3(-half.x, 0.0, -half.y), Vector3(half.x, 0.0, -half.y),
		Vector3(half.x, 0.0, half.y), Vector3(-half.x, 0.0, half.y),
	])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	return mesh
