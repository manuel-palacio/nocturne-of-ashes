class_name InviolablePlace
extends Marker3D
## A round place of a room, `radius` metres about the node, that nobody enters but the figure the scene
## sets there (`keeper`, as Elena at the ninth seal: `SceneRunner.keep_in_place()`): no enemy walks,
## targets, strikes or shoots into it, and no one of the party is pushed into it.
##
## How it is kept: the room's navigation mesh leaves the place out (the room's generator carves it, as
## an obstruction, at bake; the test room's mesh has the hole), so no path of an enemy's or a party
## member's, nor a following member's place, ends or passes inside it; and, should anything push or set
## a unit inside anyway (the units' own separation, a scene's walk), the unit is put back at its edge
## that same physics frame (`keep_out()`, from `Unit`). The keeper alone may stand inside: she is in no
## fight anyway (a `Follower` is seen by no brain and no bolt), and while she is there she is never
## pushed (`Separation`). A unit put back stands with its feet at the edge.

## A keeper whose feet are this far beyond the edge has left the place.
const BODY: float = 0.4

## Every place in the tree.
static var _all: Array[InviolablePlace] = []

## How far the place reaches from its node, flat, in metres.
@export var radius: float = 1.5
## Where inside it the scene sets its keeper (`SceneRunner.keep_in_place()`), from its node, in the
## room's axes: the place's middle by default; elsewhere when the place is wider than her task (the first
## lock's ring, with the well at its middle and Elena at the ninth seal).
@export var seat: Vector3 = Vector3.ZERO
## What its keeper faces at her task (the ninth seal Elena kneels at); empty: she keeps the way she
## came in facing.
@export var faces: NodePath

## The figure the scene keeps inside; null for none. Cleared once she has left the place, after the scene
## let her go.
var keeper: Unit


func _enter_tree() -> void:
	if not _all.has(self):
		_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## The figures kept in the places of the tree now (Elena at the ninth seal), in no order.
static func keepers() -> Array[Unit]:
	var kept: Array[Unit] = []
	for place: InviolablePlace in _all:
		if is_instance_valid(place.keeper) and place.keeper.is_alive():
			kept.append(place.keeper)
	return kept


## Where the scene sets its keeper, in the world (`seat`).
func seat_point() -> Vector3:
	return global_position + seat


## Whether `point` lies within the place, flat.
func has_point(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() < radius


## The place `point` lies within; null for none.
static func containing(point: Vector3) -> InviolablePlace:
	for place: InviolablePlace in _all:
		if place.has_point(point):
			return place
	return null


## Whether `unit` is kept inside a place by the scene.
static func keeps(unit: Unit) -> bool:
	for place: InviolablePlace in _all:
		if place.keeper == unit:
			return true
	return false


## Puts `unit` back at the edge of every place it stands inside, unless it is that place's keeper; a
## keeper who has left her place (`BODY` beyond its edge) is its keeper no more. Called by every unit
## after it moves, with where it stood before the move (`before`): a unit whose move ended inside is
## put back there, where it stood lawfully; one already inside before it moved (set down by a teleport,
## a scene's walk) is put at the place's edge, at the nearest point of the room's navigation map to it,
## so never into a wall beside the place.
static func keep_out(unit: Unit, before: Vector3 = Vector3(NAN, NAN, NAN)) -> void:
	if _all.is_empty():
		return
	for place: InviolablePlace in _all:
		var centre: Vector3 = place.global_position
		var away := Vector2(unit.global_position.x - centre.x, unit.global_position.z - centre.z)
		var clear: float = place.radius + BODY
		if place.keeper == unit:
			if away.length() >= clear:
				place.keeper = null
			continue
		if away.length() >= place.radius:
			continue
		if not is_nan(before.x) and not place.has_point(before):
			unit.global_position = Vector3(before.x, unit.global_position.y, before.z)
			continue
		var direction: Vector2 = away.normalized() if away.length() > 0.001 else Vector2(0.0, -1.0)
		var edge2: Vector2 = Vector2(centre.x, centre.z) + direction * place.radius
		var edge := Vector3(edge2.x, unit.global_position.y, edge2.y)
		var world: World3D = unit.get_world_3d()
		if world != null and NavigationServer3D.map_get_iteration_id(world.navigation_map) > 0:
			var snapped: Vector3 = NavigationServer3D.map_get_closest_point(world.navigation_map, edge)
			if not place.has_point(snapped) and Vector2(snapped.x - edge.x, snapped.z - edge.z).length() < place.radius * 2.0 + 1.0:
				edge = Vector3(snapped.x, unit.global_position.y, snapped.z)
		unit.global_position = edge
