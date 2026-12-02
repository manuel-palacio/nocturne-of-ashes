class_name Bolt
extends Node3D
## A crossbow bolt in flight, loosed by a `RangedAttack`: it flies straight at its speed along the line
## from the shooter's chest to where its target's chest was, and on past it, and hurts the first living
## foe of its shooter's side whose body it passes through (within `HIT_RADIUS` of its line, flat, at a
## height between his feet and `BODY_HEIGHT` over them), on the fighters' layer (a figure standing as
## scenery, or a follower, is not hit). A wall or a shut door (`RangedAttack.obstacle()`) stops it; so
## does its length of flight. Either way it is gone. It is a thin pale shaft with a dark iron head and
## pale fletching, drawn with the marks' material (`FloorRing.marks_material()`: no new shader), seen coming from the game's camera; the
## fight's marks draw a streak over it as well (`FightMarks`). It moves in the physics step of the node
## it was added under, the room's units: while the world is held, it hangs where it is. It is never
## saved: a room left or reloaded has none.

## A bolt landed on `target`, dealing `amount`.
signal landed(target: Unit, amount: int)
## A bolt hit nothing living: a wall stopped it, or it fell at the end of its flight.
signal missed

## A body this near the bolt's line, flat, is hit: a fighter's half-width and the bolt's.
const HIT_RADIUS: float = 0.45
## The shaft's length and thickness, in metres, and its colour: pale, to be seen in the dark.
const LENGTH: float = 0.7
const THICKNESS: float = 0.07
const COLOUR: Color = Color(0.93, 0.88, 0.74)
## Its iron head at the front, dark, and how long it is; its fletching at the tail, pale like the shaft,
## standing out this far from the middle, over this length.
const HEAD_COLOUR: Color = Color(0.24, 0.24, 0.27)
const HEAD_LENGTH: float = 0.09
const FLETCH_WIDTH: float = 0.07
const FLETCH_LENGTH: float = 0.16
## A fighter's body reaches this high over its feet: the bolt passes over anything lower.
const BODY_HEIGHT: float = 1.9

## The one shaft every bolt shows.
static var _shaft: ArrayMesh

var shooter: Unit
var damage: int = 0
var speed: float = 14.0
## The unit direction it flies in, in 3D.
var direction: Vector3 = Vector3.FORWARD
## How far it flies before it falls, and how far it has flown.
var reach: float = 14.0
var flown: float = 0.0
var _faction: StringName = &""


## Sets the bolt flying from `from` towards `toward`, along the line between them, for `shooter`.
func loose(by: Unit, from: Vector3, toward: Vector3, metres_per_second: float, distance: float, amount: int) -> void:
	shooter = by
	_faction = by.faction
	damage = amount
	speed = metres_per_second
	reach = distance
	var line: Vector3 = toward - from
	direction = line.normalized() if line.length() > 0.01 else -by.global_transform.basis.z
	position = from


func _ready() -> void:
	add_to_group(&"bolts")
	var mesh := MeshInstance3D.new()
	mesh.name = &"Shaft"
	mesh.mesh = shaft()
	mesh.material_override = FloorRing.marks_material()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	_face()


func _physics_process(delta: float) -> void:
	var from: Vector3 = global_position
	var step: float = minf(speed * delta, reach - flown)
	var to: Vector3 = from + direction * step
	var wall: Dictionary = RangedAttack.obstacle(get_world_3d().direct_space_state, from, to)
	if not wall.is_empty():
		to = wall.position
	var struck: Unit = _first_in_the_way(from, to)
	if struck != null:
		var dealt: int = struck.take_hit(damage, shooter if is_instance_valid(shooter) else null)
		landed.emit(struck, dealt)
		queue_free()
		return
	global_position = to
	flown += from.distance_to(to)
	if not wall.is_empty() or flown >= reach - 0.001:
		missed.emit()
		queue_free()


## The living foe of its side, on the fighters' layer, nearest along the stretch from `from` to `to`
## whose body the stretch passes within `HIT_RADIUS` of, flat, at a height within his body; null for
## none.
func _first_in_the_way(from: Vector3, to: Vector3) -> Unit:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var best: Unit = null
	var best_along: float = INF
	for node: Node in get_tree().get_nodes_in_group(&"units"):
		var unit: Unit = node as Unit
		if unit == null or not unit.is_alive() or unit.faction == _faction or unit.collision_layer == 0:
			continue
		var feet: Vector3 = unit.global_position
		var at := Vector2(feet.x, feet.z)
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(at, a, b)
		if nearest.distance_to(at) > HIT_RADIUS:
			continue
		var span: float = a.distance_to(b)
		var height: float = lerpf(from.y, to.y, a.distance_to(nearest) / span) if span > 0.001 else from.y
		if height < feet.y or height > feet.y + BODY_HEIGHT:
			continue
		var along: float = a.distance_to(nearest)
		if along < best_along:
			best_along = along
			best = unit
	return best


## Points the shaft along its flight.
func _face() -> void:
	if direction.length() > 0.01:
		basis = Basis.looking_at(direction, Vector3.UP)


## The shaft: a thin box along its −Z, pale, its colours in its vertices, drawn from both sides.
static func shaft() -> ArrayMesh:
	if _shaft != null:
		return _shaft
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = THICKNESS * 0.5
	var nose: float = -LENGTH * 0.5  # the front, the way it flies
	var tail: float = LENGTH * 0.5
	var neck: float = nose + HEAD_LENGTH
	# The shaft, square, from the tail to the head's neck.
	var corners: Array[Vector3] = []
	for z: float in [tail, neck]:
		for corner: Vector2 in [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]:
			corners.append(Vector3(corner.x, corner.y, z))
	for face: PackedInt32Array in [PackedInt32Array([0, 1, 2, 3]), PackedInt32Array([0, 4, 5, 1]),
			PackedInt32Array([1, 5, 6, 2]), PackedInt32Array([2, 6, 7, 3]), PackedInt32Array([3, 7, 4, 0])]:
		_both_ways(tool, [corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]]], COLOUR)
	# The head: a dark iron point, four-sided, a little wider than the shaft.
	var w: float = h * 1.5
	var base: Array[Vector3] = [Vector3(-w, -w, neck), Vector3(w, -w, neck), Vector3(w, w, neck), Vector3(-w, w, neck)]
	for k: int in 4:
		_both_ways(tool, [base[k], base[(k + 1) % 4], Vector3(0, 0, nose)], HEAD_COLOUR)
	_both_ways(tool, base, HEAD_COLOUR)
	# The fletching: two vanes crossed along the tail, standing out beyond the shaft.
	for across: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		_both_ways(tool, [across * FLETCH_WIDTH + Vector3(0, 0, tail), -across * FLETCH_WIDTH + Vector3(0, 0, tail),
				-across * h + Vector3(0, 0, tail - FLETCH_LENGTH), across * h + Vector3(0, 0, tail - FLETCH_LENGTH)], COLOUR)
	_shaft = tool.commit()
	return _shaft


## Adds the polygon `points` drawn both ways round, so it is seen from any side (the marks' material
## culls back faces), all of `colour`.
static func _both_ways(tool: SurfaceTool, points: Array[Vector3], colour: Color) -> void:
	tool.set_color(colour)
	for k: int in range(1, points.size() - 1):
		for index: int in [0, k, k + 1, k + 1, k, 0]:
			tool.add_vertex(points[index])
