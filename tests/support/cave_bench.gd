class_name CaveBench
extends RefCounted
## Test helper: the test room for what the Cave needs (`ROOM_ID`), built in code: a flat floor 30 m by
## 20 m (x from -15 to 15, z from -10 to 10) at height 0, split by a strip of water 4 m wide across it
## (x from -2 to 2) from its south edge to z = 6, with a dry way over its north end (z from 6 to 10);
## a low wall block west of the far east edge to stand between a shooter and his mark; the entry
## `Entry_start` west of the water; the enemy markers named in `MARKERS`; marks for lines by place;
## and, in the west half, three wheels in a lock (`Wheel_Goth`, `Wheel_Moor`, `Wheel_Castile`, turned
## in that order). Both navmeshes are baked as a room generator bakes them: the floor's with the water
## carved out along its edges (`Water.carve()`), the water's from the room's geometry clipped to its box
## (`Water.bake()`), a pier standing in it (`PIER_AT`) left out.

const ROOM_ID: StringName = &"cave_bench"
## Where the water lies, in x and z, and the dry way at its north end.
const WATER: Rect2 = Rect2(-2.0, -10.0, 4.0, 16.0)
## The enemy markers and where they stand, all east of the water.
const MARKERS: Dictionary = {
	&"EnemySpawnArcher1": Vector3(10.0, 0.0, 0.0),
	&"EnemySpawnArcher2": Vector3(12.0, 0.0, -4.0),
	&"EnemySpawnGuard1": Vector3(8.0, 0.0, 4.0),
}
## A pier standing in the water, centred, and its size: not walkable.
const PIER_AT: Vector3 = Vector3(0.0, 1.0, -6.0)
const PIER_SIZE: Vector3 = Vector3(1.0, 2.0, 1.0)
## The wall block, centred, and its size.
const WALL_AT: Vector3 = Vector3(8.0, 1.0, -7.0)
const WALL_SIZE: Vector3 = Vector3(1.0, 2.0, 2.0)
## The marks, by name.
const MARKS: Dictionary = {
	&"Mark_Line1": Vector3(-9.0, 0.0, 3.0),
	&"Mark_Line2": Vector3(-5.0, 0.0, -6.0),
	&"Mark_Wet": Vector3(1.0, 0.0, -3.0),
}
## The wheels, by node name, with their ids and places; the lock's order is the ids' order here.
const WHEELS: Array[Array] = [
	[&"Wheel_Goth", &"goth", Vector3(-12.0, 0.0, -7.0)],
	[&"Wheel_Moor", &"moor", Vector3(-10.0, 0.0, -7.0)],
	[&"Wheel_Castile", &"castile", Vector3(-8.0, 0.0, -7.0)],
]

const STONE: Material = preload("res://resources/materials/stone.tres")
const IRON: Material = preload("res://resources/materials/iron.tres")


## Adds the room to `test` (freed after the test) and waits until the navigation map holds its
## regions: the map is the root's, whose syncs a test before may still be making, so it waits until a
## point of the floor and one of the water answer with this room's regions.
static func add_to(test: GutTest) -> Room:
	var map: RID = test.get_tree().root.world_3d.navigation_map
	var room: Room = test.add_child_autofree(build())
	var floor: RID = (room.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	var water: Water = room.get_node("Water")
	await test.wait_until(func() -> bool:
		return (NavigationServer3D.map_get_iteration_id(map) > 0
				and NavigationServer3D.map_get_closest_point_owner(map, Vector3(-10, 0, 0)) == floor
				and NavigationServer3D.map_get_closest_point_owner(map, Vector3(0, 0, -2)) == water.region().get_rid()), 3.0)
	await test.wait_physics_frames(2)
	return room


## The room as a scene, as `Main.rooms` takes rooms, with `configure` called on the room before it is
## packed (to set its exports).
static func scene(configure: Callable = Callable()) -> PackedScene:
	var room: Room = build()
	if configure.is_valid():
		configure.call(room)
	var packed := PackedScene.new()
	packed.pack(room)
	room.free()
	return packed


## The room, not in the tree, every node owned by it, its water's region baked from the room's geometry
## (`Water.bake()`, put in the tree for it a moment).
static func build() -> Room:
	var room: Room = _lay_out()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	root.add_child(room)
	var water := room.get_node("Water") as Water
	water.bake(room)
	# The floor's own navmesh, baked as a room generator bakes it: the water carved out along its edges.
	var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
	var mesh := NavigationMesh.new()
	mesh.cell_size = Water.CELL_SIZE
	mesh.agent_radius = Water.AGENT_RADIUS
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, data, region)
	water.carve(data)
	NavigationServer3D.bake_from_source_geometry_data(mesh, data)
	region.navigation_mesh = mesh
	root.remove_child(room)
	return room


static func _lay_out() -> Room:
	var room := Room.new()
	room.name = &"CaveBench"
	room.room_id = ROOM_ID
	room.floor_rect = Rect2(-14.0, -9.0, 28.0, 18.0)
	var region := NavigationRegion3D.new()
	region.name = &"NavigationRegion3D"
	region.navigation_mesh = _dry_navmesh()
	_own(region, room)
	var floor := StaticBody3D.new()
	floor.name = &"Floor"
	_own(floor, region)
	_box(floor, Vector3(0.0, -0.1, 0.0), Vector3(30.0, 0.2, 20.0), STONE)
	var wall := StaticBody3D.new()
	wall.name = &"Wall"
	_own(wall, region)
	_box(wall, WALL_AT, WALL_SIZE, STONE)
	var pier := StaticBody3D.new()
	pier.name = &"Pier"
	_own(pier, region)
	_box(pier, PIER_AT, PIER_SIZE, STONE)
	var water := Water.new()
	water.name = &"Water"
	water.size = Vector3(WATER.size.x, 0.6, WATER.size.y)
	water.position = Vector3(WATER.get_center().x, 0.0, WATER.get_center().y)
	_own(water, room)
	var surface := MeshInstance3D.new()
	surface.name = &"Surface"
	var plane := PlaneMesh.new()
	plane.size = WATER.size
	surface.mesh = plane
	surface.material_override = IRON
	surface.position.y = 0.02
	_own(surface, water)
	var entry := _marker(room, &"Entry_start", Vector3(-12.0, 0.0, 2.0))
	_marker(entry, &"Companion1", Vector3(-1.5, 0.0, 1.0))
	_marker(entry, &"Companion2", Vector3(1.5, 0.0, 1.0))
	for marker_name: StringName in MARKERS:
		_marker(room, marker_name, MARKERS[marker_name])
	for mark_name: StringName in MARKS:
		_marker(room, mark_name, MARKS[mark_name])
	var lock := WheelLock.new()
	lock.name = &"Wheels"
	for entry_data: Array in WHEELS:
		lock.order.append(entry_data[1])
	_own(lock, room)
	for entry_data: Array in WHEELS:
		_wheel(lock, entry_data[0], entry_data[1], entry_data[2])
	return room


## A wheel on a post: a cylinder to click, and an iron rim on it that turns.
static func _wheel(lock: WheelLock, node_name: StringName, wheel_id: StringName, at: Vector3) -> Wheel:
	var wheel := Wheel.new()
	wheel.name = node_name
	wheel.wheel_id = wheel_id
	wheel.position = at
	_own(wheel, lock)
	var shape := CollisionShape3D.new()
	shape.name = &"Shape"
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.5
	cylinder.height = 1.4
	shape.shape = cylinder
	shape.position = Vector3(0.0, 0.7, 0.0)
	_own(shape, wheel)
	var post := MeshInstance3D.new()
	post.name = &"Post"
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.3, 1.0, 0.3)
	post.mesh = post_mesh
	post.material_override = STONE
	post.position = Vector3(0.0, 0.5, 0.0)
	_own(post, wheel)
	var rim := MeshInstance3D.new()
	rim.name = &"Rim"
	var rim_mesh := BoxMesh.new()
	# A cross of iron, seen from above as a bar: turned, it lies the other way.
	rim_mesh.size = Vector3(1.0, 0.12, 0.12)
	rim.mesh = rim_mesh
	rim.material_override = IRON
	rim.position = Vector3(0.0, 1.1, 0.0)
	rim.rotation.x = PI * 0.5
	_own(rim, wheel)
	wheel.turns = rim
	return wheel


## The dry floor's navmesh: the floor without the water strip, in convex pieces that meet the water's
## edges and each other at their corners.
static func _dry_navmesh() -> NavigationMesh:
	var west: float = WATER.position.x
	var east: float = WATER.end.x
	var dry_from: float = WATER.end.y
	var mesh := NavigationMesh.new()
	var corners: Array[Vector2] = [
		Vector2(-15.0, -10.0), Vector2(west, -10.0), Vector2(west, dry_from), Vector2(-15.0, dry_from),
		Vector2(west, 10.0), Vector2(-15.0, 10.0), Vector2(east, dry_from), Vector2(east, 10.0),
		Vector2(east, -10.0), Vector2(15.0, -10.0), Vector2(15.0, dry_from), Vector2(15.0, 10.0),
	]
	var vertices := PackedVector3Array()
	for corner: Vector2 in corners:
		vertices.append(Vector3(corner.x, 0.0, corner.y))
	mesh.vertices = vertices
	# West of the water, south and north; the dry way; east of the water, south and north.
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	mesh.add_polygon(PackedInt32Array([3, 2, 4, 5]))
	mesh.add_polygon(PackedInt32Array([2, 6, 7, 4]))
	mesh.add_polygon(PackedInt32Array([8, 9, 10, 6]))
	mesh.add_polygon(PackedInt32Array([6, 10, 11, 7]))
	return mesh


static func _box(body: StaticBody3D, at: Vector3, size: Vector3, material: Material) -> void:
	var shape := CollisionShape3D.new()
	shape.name = &"Shape"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	_own(shape, body)
	var mesh := MeshInstance3D.new()
	mesh.name = &"Mesh"
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = material
	mesh.position = at
	_own(mesh, body)


static func _marker(parent: Node, marker_name: StringName, at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = marker_name
	marker.position = at
	_own(marker, parent)
	return marker


## Adds `node` under `parent`, owned by the room at the top.
static func _own(node: Node, parent: Node) -> void:
	parent.add_child(node)
	var top: Node = parent
	while top.get_parent() != null:
		top = top.get_parent()
	node.owner = top
