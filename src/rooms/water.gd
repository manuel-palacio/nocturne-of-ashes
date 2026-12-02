class_name Water
extends Node3D
## Water standing on a room's floor, deep enough to wade: a box, `size` metres across in its own x and
## z (turned with the node about Y only), from its origin's height down by `size.y`. Everything that
## walks (the party, enemies, a follower) walks in it at `speed_factor` of its speed (`Unit.walk_speed()`),
## and the pathfinding takes it as costly, not blocked: the water makes its own navigation region from
## its box, a rectangle at its origin's height, whose `NavigationRegion3D.travel_cost` is
## 1 / `speed_factor`, so a path through it is weighed by the time it takes. The room's own navmesh
## must leave the box out, its edges meeting the box's (a room generator bakes the floor with the box as
## a carving obstruction), so the two regions join along them. A click whose walk would wade says so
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
	_region.navigation_mesh = _rectangle()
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
