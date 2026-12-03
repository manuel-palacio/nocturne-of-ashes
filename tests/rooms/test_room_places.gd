# tests/rooms/test_room_places.gd
extends GutTest
## Every inviolable place of every room (`InviolablePlace`) is left out of the room's navigation mesh,
## as its generator must carve it: the map's nearest point to the place's middle lies at least its radius
## away, and a path from one side of it to the other goes round it, never inside. The rooms the game
## enters and the last lock's test room.

const TEST_ROOMS: Array[String] = ["res://tests/fixtures/lock_room.tscn"]


func _scenes() -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	for room_id: StringName in Main.ROOMS:
		scenes.append(Main.room_scene(room_id))
	for path: String in TEST_ROOMS:
		scenes.append(load(path) as PackedScene)
	return scenes


func _settled(room: Node3D) -> void:
	var map: RID = room.get_world_3d().navigation_map
	var region: RID = (room.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	await wait_until(func() -> bool: return NavigationServer3D.region_get_iteration_id(region) > 0, 2.0)
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > before, 2.0)
	await wait_physics_frames(2)


func test_every_place_is_carved_out_of_its_rooms_navmesh() -> void:
	var checked: int = 0
	for scene: PackedScene in _scenes():
		var room: Node3D = scene.instantiate()
		var places: Array[Node] = room.find_children("*", "InviolablePlace", true, false)
		if places.is_empty():
			room.free()
			continue
		add_child(room)
		await _settled(room)
		var map: RID = room.get_world_3d().navigation_map
		for node: Node in places:
			var place := node as InviolablePlace
			checked += 1
			var centre: Vector3 = place.global_position
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, centre)
			var where: String = "%s: %s" % [scene.resource_path.get_file(), place.name]
			assert_gte(Vector2(closest.x - centre.x, closest.z - centre.z).length(), place.radius,
					"%s: no navmesh within its radius" % where)
			for across: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3(1, 0, 1).normalized()]:
				var reach: float = place.radius + 1.0
				var from: Vector3 = NavigationServer3D.map_get_closest_point(map, centre - across * reach)
				var to: Vector3 = NavigationServer3D.map_get_closest_point(map, centre + across * reach)
				var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, to, true)
				assert_gt(path.size(), 1, "%s: a path across %s" % [where, across])
				for i: int in range(1, path.size()):
					for step: int in 11:
						var at: Vector3 = path[i - 1].lerp(path[i], step / 10.0)
						assert_false(place.has_point(at), "%s: the path across %s keeps out (at %s)" % [where, across, at])
		room.queue_free()
		await wait_physics_frames(2)
	assert_gt(checked, 0, "at least the test room's place")
