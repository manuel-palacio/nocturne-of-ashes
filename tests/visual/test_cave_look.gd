# tests/visual/test_cave_look.gd
extends GutTest
## The two rooms below the first hall, built from the stone kit by `tools/rooms/build_cave.gd`: the
## flooded gallery and the hall of the locks. Each builds from its generator byte for byte; has every
## marker the story is staged by, on the floor where the fights need it; is drawn with kit pieces only,
## within its light and triangle budgets, with its light baked for browsers; keeps the camera's focus in
## it at every turn. The gallery's water lies where its map says, joins the floor, and has its piers and
## fallen arches standing in it, not walkable; the ledge across it is reached by wading and by the long
## dry way round. The hall's doorway is 2 m wide and 3 m deep; its three wheels stand before the last
## door, which the camera sees from in front of it.

const ENVIRONMENT: String = "res://resources/environment/cellar.tres"
const MAX_LIGHTS: int = 6
const MAX_SHADOWED_LIGHTS: int = 2
const MAX_PARTICLES: int = 200
const MAX_TRIANGLES: int = 150000
const LOSSLESS: int = 0
const UNIT_MASK: int = 0b101
const UNIT_RADIUS: float = 0.35
const UNIT_HEIGHT: float = 1.8
const WALLS_LAYER: int = 0b100
## A path among the wheels keeps at least this far from a plinth's middle, flat: its base's reach (the
## generator's `PLINTH_RADIUS`, 0.75 m), less a hair for the path's corners.
const PLINTH_CLEAR: float = 0.7

## Each room: its scene, its doors, and every marker the later tasks name (the story is staged by them).
const ROOMS: Dictionary = {
	&"flooded_gallery": {
		"scene": "res://scenes/rooms/flooded_gallery.tscn",
		"doors": ["StairUp", "OnDoor"],
		"markers": ["Entry_start", "Entry_start/Companion1", "Entry_start/Companion2",
			"Entry_from_vault", "Entry_from_vault/Companion1", "Entry_from_vault/Companion2",
			"Entry_from_hall", "Entry_from_hall/Companion1", "Entry_from_hall/Companion2",
			"EnemySpawnArcher1", "EnemySpawnArcher2", "EnemySpawnMan1", "EnemySpawnMan2", "EnemySpawnMan3",
			"EnemySpawnSergeantWounded", "Mark_Candle", "Mark_Sergeant", "Mark_Talk2",
			"Mark_Talk3"],
		"enemies": ["EnemySpawnArcher1", "EnemySpawnArcher2", "EnemySpawnMan1", "EnemySpawnMan2", "EnemySpawnMan3",
			"EnemySpawnSergeantWounded"],
		"staged": [&"EnemySpawnSergeantWounded"],
		"kinds": {&"EnemySpawnArcher1": &"crossbowman", &"EnemySpawnArcher2": &"crossbowman",
			&"EnemySpawnMan1": &"crusader", &"EnemySpawnMan2": &"crusader", &"EnemySpawnMan3": &"crusader",
			&"EnemySpawnSergeantWounded": &"sergeant_wounded"},
	},
	&"hall_of_locks": {
		"scene": "res://scenes/rooms/hall_of_locks.tscn",
		"doors": ["BackDoor", "LastDoor"],
		"markers": ["Entry_start", "Entry_start/Companion1", "Entry_start/Companion2",
			"Entry_from_gallery", "Entry_from_gallery/Companion1", "Entry_from_gallery/Companion2",
			"EnemySpawnCaptain", "EnemySpawnMan1", "EnemySpawnMan2", "EnemySpawnMan3", "EnemySpawnMan4",
			"Mark_Doorway", "Mark_Wheels", "Mark_Gonzalo", "Mark_Door", "Mark_Talk2", "Mark_Talk3"],
		"enemies": ["EnemySpawnCaptain", "EnemySpawnMan1", "EnemySpawnMan2", "EnemySpawnMan3", "EnemySpawnMan4",
			"EnemySpawnWarden1", "EnemySpawnWarden2", "EnemySpawnWarden3", "EnemySpawnWarden4"],
		"staged": [&"EnemySpawnCaptain", &"EnemySpawnMan1", &"EnemySpawnMan2", &"EnemySpawnMan3", &"EnemySpawnMan4",
			&"EnemySpawnWarden1", &"EnemySpawnWarden2", &"EnemySpawnWarden3", &"EnemySpawnWarden4"],
		"kinds": {&"EnemySpawnCaptain": &"captain", &"EnemySpawnMan1": &"crusader", &"EnemySpawnMan2": &"crusader",
			&"EnemySpawnMan3": &"crusader", &"EnemySpawnMan4": &"crusader", &"EnemySpawnWarden1": &"warden",
			&"EnemySpawnWarden2": &"warden", &"EnemySpawnWarden3": &"warden", &"EnemySpawnWarden4": &"warden"},
	},
}
## The wardens stand in niches, as statues, out of the walkable floor but within a step of it.
const WARDENS: Array[String] = ["EnemySpawnWarden1", "EnemySpawnWarden2", "EnemySpawnWarden3", "EnemySpawnWarden4"]
## The gallery's water, as its map has it (x, z), and what stands in it: the piers' and the fallen
## arches' stumps.
const WATER: Rect2 = Rect2(-12, -2, 20, 4)
const IN_THE_WATER: Array[Vector3] = [Vector3(-10, 0, 0), Vector3(-6, 0, 0), Vector3(-2, 0, 0), Vector3(2, 0, 0),
	Vector3(6, 0, 0), Vector3(-4, 0, 0), Vector3(4, 0, 0)]

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _room(room_id: StringName) -> Room:
	var room: Room = add_child_autofree(Main.room_scene(room_id).instantiate())
	var map: RID = room.get_world_3d().navigation_map
	var region: RID = (room.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	await wait_until(func() -> bool: return NavigationServer3D.region_get_iteration_id(region) > 0, 2.0)
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > before, 2.0)
	await wait_physics_frames(2)
	return room


func _path(room: Room, from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(room.get_world_3d().navigation_map, from, to, true)


func _length(path: PackedVector3Array) -> float:
	var length: float = 0.0
	for i: int in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


func _wades(path: PackedVector3Array) -> bool:
	for i: int in range(1, path.size()):
		for step: int in 21:
			if Water.is_wet(path[i - 1].lerp(path[i], step / 20.0)):
				return true
	return false


func _unit_blocked(room: Node3D, at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = UNIT_RADIUS
	shape.height = UNIT_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = UNIT_MASK
	query.transform = Transform3D(Basis(), at + Vector3(0, UNIT_HEIGHT / 2 + 0.05, 0))
	return not room.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _box_hits(room: Node3D, at: Vector3, size: Vector3, mask: int = UNIT_MASK) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = mask
	query.transform = Transform3D(Basis(), Vector3(at.x, 0.3 + size.y / 2, at.z))
	return not room.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _stand_point(node: Node3D) -> Vector3:
	if node is Door:
		return node.global_transform * (node as Door).use_mark_position()
	return node.global_position


## Boots the story in `room_id` with `state`, the conversations of arriving there taken as heard (their
## scenes shift the view, `CaveWay.quiet()`), the brains off.
func _story_in(room_id: StringName, state: GameState = PageBoot.haven_finished()) -> void:
	CaveWay.quiet(state)
	state.set_flag(&"vault_cleared")
	state.room = room_id
	state.entry = Room.START
	main = Story.boot(self, state)
	await wait_physics_frames(4)
	for unit: Node in get_tree().get_nodes_in_group(&"units"):
		var brain: Node = unit.get_node_or_null(^"Brain")
		if brain != null:
			brain.set(&"enabled", false)
	await wait_physics_frames(2)


func test_both_rooms_are_registered_by_path_and_warm_after_the_four() -> void:
	for room_id: StringName in ROOMS:
		assert_eq(Main.ROOMS[room_id], ROOMS[room_id]["scene"], "%s is given by path, loaded on demand" % room_id)
		var room: Room = Main.room_scene(room_id).instantiate()
		assert_eq(room.room_id, room_id)
		room.free()
	var warmed: Array[StringName] = Chapters.warmed_rooms()
	# Warmed last but for the first lock beyond the hall's last door, which comes after them.
	assert_eq(warmed.slice(warmed.find(&"flooded_gallery"), warmed.find(&"flooded_gallery") + 2), [&"flooded_gallery", &"hall_of_locks"] as Array[StringName],
			"warmed after the four")
	assert_eq(warmed[-1], &"first_lock")
	for room_id: StringName in [&"quarter_street", &"gate_way", &"haven", &"vault"]:
		assert_lt(warmed.find(room_id), warmed.find(&"flooded_gallery"), "%s before the rooms below" % room_id)


## The generator writes both rooms again byte for byte (run into a directory of its own).
func test_each_room_builds_from_its_generator_byte_for_byte() -> void:
	var out: String = ProjectSettings.globalize_path("user://cave_build_%d" % randi())
	DirAccess.make_dir_recursive_absolute(out)
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tools/rooms/build_cave.gd", "--", "both", "out=" + out], output, true)
	assert_eq(code, 0, "the generator ran: %s" % "".join(output).right(400))
	for room_id: StringName in ROOMS:
		var scene: String = ROOMS[room_id]["scene"]
		var built: String = out.path_join(scene.get_file())
		assert_true(FileAccess.file_exists(built), "%s written" % built.get_file())
		assert_eq(FileAccess.get_md5(built), FileAccess.get_md5(scene), "%s as committed" % scene.get_file())
		DirAccess.remove_absolute(built)
	DirAccess.remove_absolute(out)


func test_every_marker_and_door_is_there_and_walkable_from_the_start() -> void:
	for room_id: StringName in ROOMS:
		var room: Room = await _room(room_id)
		var map: RID = room.get_world_3d().navigation_map
		var start: Vector3 = room.entry(Room.START).global_position
		for path: String in ROOMS[room_id]["markers"] + ROOMS[room_id]["doors"]:
			var node := room.get_node_or_null(path) as Node3D
			assert_not_null(node, "%s: %s" % [room_id, path])
			if node == null:
				continue
			var stand: Vector3 = _stand_point(node)
			assert_true(room.floor_rect.has_point(_flat(stand)), "%s: %s is inside the floor" % [room_id, path])
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, stand)
			assert_lt(_flat(closest).distance_to(_flat(stand)), 0.05, "%s: %s stands on the navmesh" % [room_id, path])
			var route: PackedVector3Array = _path(room, start, stand)
			var end: Vector3 = route[route.size() - 1] if route.size() > 0 else start
			assert_lt(_flat(end).distance_to(_flat(stand)), 0.1, "%s: a path from the start to %s" % [room_id, path])
		room.free()
		await wait_physics_frames(1)


## Each warden stands in his niche as a statue, off the walkable floor but a step from it.
func test_the_wardens_stand_in_niches_a_step_from_the_floor() -> void:
	var room: Room = await _room(&"hall_of_locks")
	assert_eq(room.niche_spawns, WARDENS.map(func(path: String) -> StringName: return StringName(path)) as Array[StringName],
			"they, and only they, are declared to stand in niches")
	var map: RID = room.get_world_3d().navigation_map
	for path: String in WARDENS:
		var marker := room.get_node(path) as Node3D
		var off: float = _flat(NavigationServer3D.map_get_closest_point(map, marker.global_position)).distance_to(_flat(marker.global_position))
		assert_between(off, 0.05, 1.0, "%s stands in a niche, %.2f m from the floor" % [path, off])
		assert_false(_unit_blocked(room, marker.global_position - Vector3(0, 0.3, 0)), "%s has room to stand" % path)
		assert_lt(marker.global_position.z, -1.0, "%s flanks the door's side of the hall" % path)


func test_the_enemy_markers_are_named_for_who_stands_there_with_their_kinds() -> void:
	for room_id: StringName in ROOMS:
		var room: Room = Main.room_scene(room_id).instantiate()
		var names: Array = room.enemy_markers().map(func(marker: Marker3D) -> String: return String(marker.name))
		assert_eq(names, ROOMS[room_id]["enemies"], String(room_id))
		assert_eq(room.staged_spawns, ROOMS[room_id]["staged"] as Array[StringName], "%s: who waits for the story" % room_id)
		assert_eq(room.spawn_kinds, ROOMS[room_id]["kinds"], "%s: the kinds" % room_id)
		for kind: Variant in room.spawn_kinds.values():
			assert_true(Encounter.KINDS.has(kind), "%s: %s is a kind" % [room_id, kind])
		room.free()


## Every archer can be reached from the party's floor (wading allowed), and so can the wounded sergeant.
func test_every_archer_can_be_reached_from_the_party_s_floor() -> void:
	var room: Room = await _room(&"flooded_gallery")
	var start: Vector3 = room.entry(Room.START).global_position
	for path: String in ["EnemySpawnArcher1", "EnemySpawnArcher2", "EnemySpawnSergeantWounded"]:
		var at: Vector3 = (room.get_node(path) as Node3D).global_position
		var route: PackedVector3Array = _path(room, start, at)
		assert_gt(route.size(), 1, path)
		if route.size() > 1:
			assert_lt(_flat(route[route.size() - 1]).distance_to(_flat(at)), 0.1, "%s is reached" % path)


## The ledge across the water is reached two ways: wading across from the walk, and the long dry way
## round by the east end.
func test_the_ledge_is_reached_by_wading_and_by_the_long_way_round() -> void:
	var room: Room = await _room(&"flooded_gallery")
	var walk := Vector3(-3, 0, 4)
	var ledge: Vector3 = (room.get_node("EnemySpawnArcher1") as Node3D).global_position
	var water := room.get_node("Water") as Water
	var straight: PackedVector3Array = _path(room, walk, ledge)
	assert_true(_wades(straight), "from the walk straight across, wading")
	assert_lt(_length(straight), 12.0, "a short way")
	NavigationServer3D.region_set_enabled(water.region().get_rid(), false)
	var map: RID = room.get_world_3d().navigation_map
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > before, 2.0)
	var dry: PackedVector3Array = _path(room, walk, ledge)
	assert_gt(dry.size(), 1)
	if dry.size() > 1:
		assert_lt(_flat(dry[dry.size() - 1]).distance_to(_flat(ledge)), 0.1, "the ledge is reached dry")
	assert_false(_wades(dry), "without wading")
	assert_gt(_length(dry), _length(straight) * 2.0, "the long way round by the east end, more than twice the wade")
	NavigationServer3D.region_set_enabled(water.region().get_rid(), true)


## The water lies where the map says, below the walk, its face of the water material, and joins the
## floor; what stands in it is not walkable. The hall has none.
func test_the_water_lies_where_the_map_says_and_joins_the_floor() -> void:
	var room: Room = await _room(&"flooded_gallery")
	var waters: Array[Node] = room.find_children("*", "Water", true, false)
	assert_eq(waters.size(), 1, "one water")
	var water := waters[0] as Water
	assert_eq(Rect2(water.global_position.x - water.size.x / 2, water.global_position.z - water.size.z / 2, water.size.x, water.size.z),
			WATER)
	assert_true(water.bake_problem().is_empty(), "a box the bake takes")
	assert_not_null(water.navigation_mesh, "its region baked from the room")
	for surface: Node in water.find_children("*", "MeshInstance3D", true, false):
		var face := surface as MeshInstance3D
		assert_lt(face.global_position.y, -0.1, "%s lies below the walk" % face.get_parent().name)
		assert_eq(face.get_active_material(0).resource_path, "res://resources/materials/water.tres")
	WaterCheck.check(self, room, IN_THE_WATER, [Vector3(1, 0, 0)] as Array[Vector3])
	assert_true(Water.is_wet(Vector3(0, 0, -1.2)), "wet in the middle of the water")
	assert_false(Water.is_wet(Vector3(0, 0, 4)), "dry on the walk")
	assert_false(Water.is_wet(Vector3(0, 0, -3)), "dry on the ledge")
	room.free()
	await wait_physics_frames(1)
	var hall: Room = await _room(&"hall_of_locks")
	assert_eq(hall.find_children("*", "Water", true, false).size(), 0, "no water in the hall")


## Every way between the gallery's dry floor and its water, walked by a real body both ways, as a click
## sends one (`WaterCheck.walk_problems()`): down each step of the walk's flight and of the ledge's,
## up and down the open ends of both flights from the water beside them, and between the walk's
## flight's top by the east end and the east end's floor (no lip to stall on there: the way goes by
## the walk), the two spots where the browser runs found a companion stuck included.
func test_a_body_walks_every_join_of_the_water_and_the_floor_both_ways() -> void:
	var room: Room = await _room(&"flooded_gallery")
	var joins: Array = []
	for x: float in [-5.0, -3.0, -1.0, 1.0, 2.0, 3.0, 5.0, 7.0]:
		joins.append([Vector3(x, 0, 2.8), Vector3(x, -0.55, 0.7)])
	for x: float in [-1.0, 1.0, 3.0, 5.0]:
		joins.append([Vector3(x, 0, -2.8), Vector3(x, -0.55, -0.7)])
	# The flights' open ends, from the water beside them.
	joins.append([Vector3(-2.0, 0, -2.8), Vector3(-2.6, -0.55, -1.2)])
	joins.append([Vector3(6.0, 0, -2.8), Vector3(6.6, -0.55, -1.2)])
	joins.append([Vector3(6.0, 0, -2.8), Vector3(6.24, -0.55, -1.1)])
	joins.append([Vector3(-6.0, 0, 2.8), Vector3(-6.6, -0.55, 1.2)])
	# The walk's flight's top by the east end, and the east end's floor beyond it.
	joins.append([Vector3(9.0, 0, 1.0), Vector3(7.74, -0.11, 1.71)])
	joins.append([Vector3(9.0, 0, -1.0), Vector3(7.0, -0.3, 1.5)])
	VaultFight.speed_up()
	var found: PackedStringArray = await WaterCheck.walk_problems(self, room, joins)
	VaultFight.slow_down()
	assert_eq(found, PackedStringArray(), "a body walks every join both ways")


## The hall's doorway: 2 m wide and 3 m deep, room on the gallery's side for three in a line and on
## the hall's for five to press.
func test_the_doorway_is_two_metres_wide_and_three_deep() -> void:
	var room: Room = await _room(&"hall_of_locks")
	for z: float in [7.2, 8.5, 9.8]:
		assert_false(_unit_blocked(room, Vector3(0.6, 0, z)), "a unit fits at x = 0.6, z = %.1f" % z)
		assert_false(_unit_blocked(room, Vector3(-0.6, 0, z)), "and at x = -0.6")
		assert_true(_unit_blocked(room, Vector3(0.7, 0, z)), "not at x = 0.7: the doorway is 2 m wide")
		assert_true(_unit_blocked(room, Vector3(-0.7, 0, z)))
	assert_true(_unit_blocked(room, Vector3(1.2, 0, 6.8)), "the wall starts at the hall's face")
	assert_false(_unit_blocked(room, Vector3(1.2, 0, 10.6)), "the antechamber opens at its far end")
	assert_false(_box_hits(room, Vector3(0, 0, 11.5), Vector3(4.6, 2.0, 2.6), WALLS_LAYER), "three in a line behind it")
	assert_false(_box_hits(room, Vector3(0, 0, 4.5), Vector3(6.0, 2.0, 3.0), WALLS_LAYER), "five to press it")


## The fights' squares are clear of walls: the gallery's walk between the fallen arches (pinched to
## under 3 m by them), its east end; the hall's floor between the mouth and the wheels.
func test_the_fight_squares_are_clear() -> void:
	var room: Room = await _room(&"flooded_gallery")
	assert_false(_box_hits(room, Vector3(0, 0, 4.0), Vector3(5.8, 2.0, 3.8)), "the walk between the fallen arches")
	assert_false(_box_hits(room, Vector3(-4, 0, 4.7), Vector3(2.0, 2.0, 2.4)), "past the first fallen arch")
	assert_true(_box_hits(room, Vector3(-4, 0, 4.0), Vector3(2.0, 2.0, 3.8)), "which pinches the walk")
	assert_false(_box_hits(room, Vector3(12, 0, -1), Vector3(5.6, 2.0, 5.6)), "the east end")
	room.free()
	await wait_physics_frames(1)
	var hall: Room = await _room(&"hall_of_locks")
	assert_false(_box_hits(hall, Vector3(0, 0, 0.5), Vector3(8.0, 2.0, 7.0)), "the hall's floor")


func test_each_room_is_drawn_with_kit_pieces_only_and_holds_no_fighter() -> void:
	for room_id: StringName in ROOMS:
		var room: Node = autofree(Main.room_scene(room_id).instantiate())
		for node: Node in room.find_children("*", "MeshInstance3D", true, false):
			var where: String = "%s: %s" % [room_id, room.get_path_to(node)]
			var from_kit: bool = false
			var parent: Node = node
			while parent != null and parent != room:
				if parent.scene_file_path.begins_with("res://assets/kit/"):
					from_kit = true
				parent = parent.get_parent()
			assert_true(from_kit or (node as MeshInstance3D).mesh is SphereMesh, "%s is a kit piece or a flame" % where)
		var text: String = FileAccess.get_file_as_string(ROOMS[room_id]["scene"])
		assert_false(text.contains("res://scenes/units/"), "%s: no fighter is placed in it" % room_id)


func test_each_room_keeps_its_lights_particles_and_triangles_within_the_budget() -> void:
	for room_id: StringName in ROOMS:
		var room: Room = await _room(room_id)
		var lights: Array[Node] = room.find_children("*", "Light3D", true, false)
		var drawn: Array[Node] = lights.filter(func(light: Light3D) -> bool: return light.light_bake_mode != Light3D.BAKE_STATIC)
		var shadowed: int = drawn.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		assert_between(drawn.size(), 1, MAX_LIGHTS, "%s: real-time lights" % room_id)
		assert_between(shadowed, 1, MAX_SHADOWED_LIGHTS, "%s: lights with shadows" % room_id)
		for light: Node in lights:
			assert_true(room.air().is_ancestor_of(light), "%s: %s moves under Lights" % [room_id, light.name])
		var particles: int = 0
		for emitter: Node in room.find_children("*", "CPUParticles3D", true, false):
			particles += (emitter as CPUParticles3D).amount
		assert_eq(room.find_children("*", "GPUParticles3D", true, false).size(), 0, "%s: no GPU particles" % room_id)
		assert_lte(particles, MAX_PARTICLES, "%s: embers" % room_id)
		var triangles: int = 0
		for node: Node in room.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			if instance.mesh != null:
				triangles += instance.mesh.get_faces().size() / 3
		gut.p("%s draws at most %d triangles with %d real-time lights (%d with shadows) and %d particles"
				% [room_id, triangles, drawn.size(), shadowed, particles])
		assert_lt(triangles, MAX_TRIANGLES, room_id)
		room.free()
		await wait_physics_frames(1)


func test_each_room_shares_the_environment_and_bakes_its_light_for_browsers() -> void:
	var environment := load(ENVIRONMENT) as Environment
	for room_id: StringName in ROOMS:
		var room: Node = autofree(Main.room_scene(room_id).instantiate())
		var worlds: Array[Node] = room.find_children("*", "WorldEnvironment", true, false)
		assert_eq(worlds.size(), 1, room_id)
		if not worlds.is_empty():
			assert_eq((worlds[0] as WorldEnvironment).environment.resource_path, ENVIRONMENT, room_id)
		var bake := room.find_children("*", "LightmapGI", true, false)[0] as LightmapGI
		assert_eq(bake.environment_custom_color, environment.ambient_light_color, room_id)
		var data: LightmapGIData = bake.light_data
		assert_not_null(data, "%s: baked" % room_id)
		if data == null:
			continue
		assert_eq(data.resource_path, String(ROOMS[room_id]["scene"]).get_basename() + ".lmbake", room_id)
		var textures: Array[TextureLayered] = data.get_lightmap_textures()
		assert_gt(textures.size(), 0, "%s: the bake has its lightmap" % room_id)
		for texture: TextureLayered in textures:
			var import := ConfigFile.new()
			assert_eq(import.load(texture.resource_path + ".import"), OK, texture.resource_path)
			assert_eq(import.get_value("params", "compress/mode", -1), LOSSLESS, "%s is stored lossless" % texture.resource_path)


## What draws in the rooms draws with shaders the warm-up has compiled before the party gets there:
## every material of every drawn thing, hidden or not (a turned wheel's glow), shares its shader's
## features with something the warm-up shows (the first four rooms, and these rooms' own shown pieces).
func test_nothing_in_the_rooms_needs_a_shader_the_warm_up_did_not_draw() -> void:
	var shown: Dictionary = {}
	for room_id: StringName in [&"quarter_street", &"gate_way", &"haven", &"vault", &"flooded_gallery", &"hall_of_locks"]:
		var room: Node = autofree(Main.room_scene(room_id).instantiate())
		for node: Node in room.find_children("*", "GeometryInstance3D", true, false):
			if (node as Node3D).visible:
				for key: Array in _shader_keys(node as GeometryInstance3D):
					shown[key] = true
	for room_id: StringName in ROOMS:
		var room: Node = autofree(Main.room_scene(room_id).instantiate())
		for node: Node in room.find_children("*", "GeometryInstance3D", true, false):
			for key: Array in _shader_keys(node as GeometryInstance3D):
				assert_true(shown.has(key), "%s: %s draws with a shader the warm-up drew" % [room_id, room.get_path_to(node)])


func _shader_keys(thing: GeometryInstance3D) -> Array:
	var keys: Array = []
	var instance := thing as MeshInstance3D
	if instance == null or instance.mesh == null:
		return keys
	for surface: int in instance.mesh.get_surface_count():
		var material := instance.get_active_material(surface) as StandardMaterial3D
		if material != null:
			keys.append([material.shading_mode, material.transparency, material.cull_mode, material.texture_filter,
				material.emission_enabled, material.emission_operator, material.normal_enabled, material.albedo_texture != null,
				material.emission_texture != null, material.vertex_color_use_as_albedo, material.billboard_mode])
	return keys


func test_the_doors_lead_where_the_way_goes() -> void:
	var gallery: Node = autofree(Main.room_scene(&"flooded_gallery").instantiate())
	var stair := gallery.get_node("StairUp") as Door
	assert_eq([stair.to_room, stair.to_entry], [&"haven", &"from_vault"], "the stair up: back to the Fragua")
	var on := gallery.get_node("OnDoor") as Door
	assert_eq([on.to_room, on.to_entry], [&"hall_of_locks", &"from_gallery"], "on to the hall")
	var hall: Node = autofree(Main.room_scene(&"hall_of_locks").instantiate())
	var back := hall.get_node("BackDoor") as Door
	assert_eq([back.to_room, back.to_entry], [&"flooded_gallery", &"from_hall"], "back to the gallery")
	var last := hall.get_node("LastDoor") as Door
	assert_eq([last.to_room, last.to_entry], [&"first_lock", &"start"], "the last door leads on to the first lock")
	assert_eq(last.needs_flags, [CaveDescent.LAST_DOOR_OPEN] as Array[StringName], "once the story has opened it")
	assert_ne(last.locked_text, "")
	assert_false(last.shows_leaf, "its leaves are its own pieces")
	for k: int in 3:
		assert_not_null(hall.get_node_or_null("LastDoorBars/Bar%d" % (k + 1)), "bar %d, to be drawn back" % (k + 1))
	assert_true(last.drawn_also.has(hall.get_node("LastDoorBars")), "the bars are cut with the door")
	for leaf: String in ["LastDoorLeafWest", "LastDoorLeafEast"]:
		var node := hall.find_child(leaf, true, false) as Node3D
		assert_true(last.drawn_also.has(node), "%s is cut with the door" % leaf)
		assert_eq(node.rotation.y, 0.0, "%s shut" % leaf)
	assert_not_null(hall.find_child("LocksWest", true, false), "the locks hung on the west leaf")
	assert_not_null(hall.find_child("LocksEast", true, false), "and on the east")


## The door's bars read against its dark leaves: the two the wheels draw in brass, brighter than the
## leaves' iron bands, the third plain iron, as Gonzalo says. In their
## staples they lie in front of the door's face; drawn back (`CaveDescent.BAR_DRAWN`) each rests
## clear of its last staple, a length of it still in front of the east jamb, where it is seen.
func test_the_bars_are_bright_and_drawn_rest_clear_where_they_are_seen() -> void:
	var hall: Node = autofree(Main.room_scene(&"hall_of_locks").instantiate())
	var brass := load("res://resources/materials/brass.tres") as BaseMaterial3D
	var iron := load("res://resources/materials/iron.tres") as BaseMaterial3D
	assert_gt(brass.albedo_color.get_luminance(), iron.albedo_color.get_luminance() + 0.1, "brighter than iron")
	# The door's face stands on the hall's north wall line, 7 m north of its middle.
	var face_z: float = -7.0
	for k: int in 3:
		var bar := hall.get_node("LastDoorBars/Bar%d" % (k + 1)) as Node3D
		var meshes: Array[Node] = bar.find_children("*", "MeshInstance3D", true, false)
		assert_false(meshes.is_empty())
		for mesh: MeshInstance3D in meshes:
			for surface: int in mesh.mesh.get_surface_count():
				assert_eq((mesh.get_active_material(surface) as Resource).resource_path,
						brass.resource_path if k < 2 else iron.resource_path, "bar %d in %s" % [k + 1, "brass" if k < 2 else "iron"])
		assert_gt(bar.position.z - 0.07, face_z, "bar %d lies in front of the door's face" % (k + 1))
		# Drawn: its west end (it is 3.4 m long) past the east staple's edge (x 1.31), and on the jamb.
		var west_end: float = CaveDescent.BAR_DRAWN - 1.7
		assert_gt(west_end, 1.31 + 0.1, "drawn clear of its staples")
		assert_lt(west_end, 2.0, "with a length of it still in view on the jamb")


func test_three_wheels_stand_before_the_door_each_its_own() -> void:
	var hall: Node = autofree(Main.room_scene(&"hall_of_locks").instantiate())
	var lock := hall.get_node("Wheels") as WheelLock
	assert_eq(lock.order, [&"goth", &"moor", &"castile"] as Array[StringName])
	var pieces: Dictionary = {}
	for wheel: Wheel in lock.wheels():
		assert_eq(String(wheel.name), "Wheel_" + String(wheel.wheel_id).capitalize(), "named for whose it is")
		assert_not_null(wheel.get_node_or_null("Shape"), "%s can be clicked" % wheel.name)
		assert_not_null(wheel.turns, "%s turns" % wheel.name)
		assert_not_null(wheel.shown_turned, "%s shows it is turned" % wheel.name)
		assert_false(wheel.shown_turned.visible, "%s shows unturned at first" % wheel.name)
		var piece: String = (wheel.turns.get_node("Wheel") as Node3D).scene_file_path
		pieces[piece] = true
		assert_lt(wheel.position.z, -3.5, "%s stands before the door" % wheel.name)
	assert_eq(pieces.size(), 3, "three different wheels")


## The flat footprint of `shape` (a collision shape), as a rectangle on the ground, and its height span.
static func _footprint(shape: CollisionShape3D) -> AABB:
	var local: AABB = shape.shape.get_debug_mesh().get_aabb()
	return shape.global_transform * local


## Whether `node` lies under the room's navigation region (what its bake reads).
static func _under_region(node: Node) -> bool:
	var up: Node = node.get_parent()
	while up != null:
		if up is NavigationRegion3D:
			return true
		up = up.get_parent()
	return false


## The navmesh's points within the middle half of `footprint`, flat, sampled every 0.1 m: none where a
## body stands.
static func _navmesh_inside(map: RID, footprint: AABB) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var inner: AABB = footprint.grow(-0.0)
	inner.position += inner.size * 0.25
	inner.size *= 0.5
	var steps_x: int = maxi(ceili(inner.size.x / 0.1), 1)
	var steps_z: int = maxi(ceili(inner.size.z / 0.1), 1)
	for i: int in steps_x + 1:
		for k: int in steps_z + 1:
			var at := Vector3(inner.position.x + inner.size.x * i / steps_x, 0.0, inner.position.z + inner.size.z * k / steps_z)
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, at)
			if Vector2(closest.x - at.x, closest.z - at.z).length() < 0.02:
				found.append(at)
	return found


## No body that stops a unit and stands on the floor outside the region the bake reads has navmesh
## under its middle, in either room: a path never runs into one (the hall's wheel plinths, once).
func test_no_body_standing_outside_the_baked_region_has_navmesh_under_it() -> void:
	for room_id: StringName in ROOMS:
		var room: Room = await _room(room_id)
		var map: RID = room.get_world_3d().navigation_map
		var checked: int = 0
		for node: Node in room.find_children("*", "CollisionShape3D", true, false):
			var shape := node as CollisionShape3D
			var body := shape.get_parent() as StaticBody3D
			if body == null or shape.shape == null or (body.collision_layer & UNIT_MASK) == 0 or _under_region(body):
				continue
			var footprint: AABB = _footprint(shape)
			if footprint.position.y > 0.3 or footprint.end.y < 0.3:
				continue
			checked += 1
			var inside: Array[Vector3] = _navmesh_inside(map, footprint)
			assert_eq(inside.size(), 0, "%s: navmesh under %s, e.g. at %s" % [room_id, body.get_path(), inside.slice(0, 1)])
		gut.p("%s: %d standing bodies outside the bake checked" % [room_id, checked])
		if room_id == &"hall_of_locks":
			assert_gte(checked, 3, "the hall's three plinths are among them")
		room.free()
		await wait_physics_frames(1)


## The hall's wheels: each plinth off the navmesh, and the ways a unit walks among them (from the middle
## of the hall to the last door, and through each gap between two wheels) clear of every plinth.
func test_the_paths_among_the_wheels_keep_clear_of_their_plinths() -> void:
	var hall: Room = await _room(&"hall_of_locks")
	var map: RID = hall.get_world_3d().navigation_map
	var plinths: Array[Vector3] = []
	for wheel: Node in hall.get_node("Wheels").get_children():
		var at: Vector3 = (wheel as Node3D).global_position
		plinths.append(at)
		var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, at)
		assert_gt(_flat(closest).distance_to(_flat(at)), 0.5, "%s's plinth is off the navmesh" % wheel.name)
	assert_eq(plinths.size(), 3)
	plinths.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var ways: Array = [[(hall.get_node("Mark_Talk2") as Node3D).global_position, (hall.get_node("Mark_Door") as Node3D).global_position]]
	for k: int in 2:
		var gap: float = (plinths[k].x + plinths[k + 1].x) / 2.0
		ways.append([Vector3(gap, 0, plinths[k].z + 1.6), Vector3(gap, 0, plinths[k].z - 1.3)])
	for way: Array in ways:
		var path: PackedVector3Array = _path(hall, way[0], way[1])
		assert_gt(path.size(), 1, "a path from %s to %s" % [way[0], way[1]])
		if path.size() < 2:
			continue
		assert_lt(_flat(path[path.size() - 1]).distance_to(_flat(way[1])), 0.2, "it gets there: %s" % [way[1]])
		for i: int in range(1, path.size()):
			for step: int in 11:
				var at: Vector3 = path[i - 1].lerp(path[i], step / 10.0)
				for plinth: Vector3 in plinths:
					assert_gte(_flat(at).distance_to(_flat(plinth)), PLINTH_CLEAR,
							"the way %s to %s keeps clear of the plinth at %s" % [way[0], way[1], plinth])
	hall.free()


## From in front of the last door, at every turn of the camera, the three wheels and the door are on
## screen.
func test_the_camera_sees_the_wheels_and_the_door_from_mark_door() -> void:
	await _story_in(&"hall_of_locks")
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	var mark: Vector3 = (main.room.get_node("Mark_Door") as Node3D).global_position
	var things: Array[Vector3] = [(main.room.get_node("LastDoor") as Node3D).global_position + Vector3(0, 1.8, 0)]
	for wheel: Node in main.room.get_node("Wheels").get_children():
		things.append((wheel as Node3D).global_position + Vector3(0, 1.0, 0))
	for turn: int in 4:
		main.player.global_position = mark
		main.rig.snap_to_target()
		await wait_physics_frames(1)
		for at: Vector3 in things:
			assert_true(view.has_point(main.rig.camera().unproject_position(at)), "turn %d: %s on screen" % [turn, at])
		main.rig.rotate_by(PI / 2)


func test_the_cameras_focus_stays_in_each_room_at_every_turn() -> void:
	for room_id: StringName in ROOMS:
		await _story_in(room_id)
		var bounds: Rect2 = main.room.floor_bounds()
		var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
		var places: Array[Vector3] = []
		for path: String in ROOMS[room_id]["markers"]:
			if path.begins_with("Mark_") or path == "Entry_start":
				places.append((main.room.get_node(path) as Node3D).global_position)
		for turn: int in 4:
			for place: Vector3 in places:
				main.player.global_position = place
				main.rig.snap_to_target()
				var focus: Vector2 = _flat(main.rig.global_position)
				assert_true(bounds.grow(0.01).has_point(focus), "%s turn %d: the focus %s is in the room" % [room_id, turn, focus])
				var feet: Vector2 = main.rig.camera().unproject_position(place)
				assert_true(view.has_point(feet), "%s turn %d: Álvar at %s is on screen" % [room_id, turn, place])
			main.rig.rotate_by(PI / 2)
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(3)


## From the walk across the water from them, the archers on the ledge are on screen at the default turn,
## on a 1280 by 720 frame.
func test_from_the_walk_the_archers_are_seen() -> void:
	var window_size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	await _story_in(&"flooded_gallery")
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	for at: Vector3 in [Vector3(-3, 0, 4.5), Vector3(0, 0, 4.5), Vector3(3, 0, 5)]:
		main.player.global_position = at
		main.rig.snap_to_target()
		await wait_physics_frames(1)
		for path: String in ["EnemySpawnArcher1", "EnemySpawnArcher2"]:
			var archer: Vector3 = (main.room.get_node(path) as Node3D).global_position + Vector3(0, 1.0, 0)
			if absf(archer.x - at.x) > 4.0:
				continue
			var seen: Vector2 = main.rig.camera().unproject_position(archer)
			assert_true(view.has_point(seen), "from %s, %s is seen (at %s)" % [at, path, seen])
	get_tree().root.size = window_size


## The foot of the stair is not under fire: at the entries' places (Álvar's, both companions' and the
## follower's), no
## enemy of the gallery stands within its aggro, and no archer has a line to them (either way). The
## stair's screen and the first fallen arch hide the walk's west end: the fight begins once the party
## comes past that arch, some 11 m from the stair.
func test_the_stairs_foot_is_out_of_the_fight() -> void:
	var room: Room = await _room(&"flooded_gallery")
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state
	var chest := Vector3.UP * RangedAttack.AIM_HEIGHT
	var places: Array[Vector3] = []
	for path: String in ["Entry_start", "Entry_start/Companion1", "Entry_start/Companion2", "Entry_start/Follower",
			"Entry_from_vault", "Entry_from_vault/Companion1", "Entry_from_vault/Companion2", "Entry_from_vault/Follower"]:
		places.append((room.get_node(path) as Node3D).global_position)
	for marker: Marker3D in room.enemy_markers():
		if room.staged_spawns.has(StringName(marker.name)):
			continue
		var unit: Unit = Encounter.kind_scene(room.spawn_kinds[StringName(marker.name)]).instantiate()
		var aggro: float = (unit.get_node("Brain") as CombatBrain).aggro_radius
		var shoots: bool = unit.get_node_or_null("Ranged") != null
		unit.free()
		for at: Vector3 in places:
			assert_gt(Arena.flat(at, marker.global_position), aggro, "%s is beyond %s's aggro" % [at, marker.name])
			if not shoots:
				continue
			assert_false(RangedAttack.obstacle(space, at + chest, marker.global_position + chest).is_empty(),
					"%s has no line to %s" % [marker.name, at])
			assert_false(RangedAttack.obstacle(space, marker.global_position + chest, at + chest).is_empty(),
					"nor %s to %s" % [at, marker.name])
	# Past the first pier, on the walk, an archer sees the party and has it in reach.
	var seen: bool = false
	for x: float in [-2.5, -1.5, -0.5]:
		var past := Vector3(x, 0.3, 4.0)
		for path: String in ["EnemySpawnArcher1", "EnemySpawnArcher2"]:
			var archer: Vector3 = (room.get_node(path) as Node3D).global_position
			if Arena.flat(past, archer) <= 14.0 and RangedAttack.obstacle(space, past + chest, archer + chest).is_empty():
				seen = true
	assert_true(seen, "past the first fallen arch the archers have the party in sight and reach")


## From `Mark_Sergeant`, at the default turn, the wounded sergeant is on screen and clear of the hint band
## at the bottom (80 px of a 720 px frame).
func test_the_wounded_sergeant_is_seen_from_his_mark() -> void:
	var window_size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	await _story_in(&"flooded_gallery")
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	main.player.global_position = (main.room.get_node("Mark_Sergeant") as Node3D).global_position
	main.rig.snap_to_target()
	await wait_physics_frames(30)
	var sergeant: Vector3 = (main.room.get_node("EnemySpawnSergeantWounded") as Node3D).global_position + Vector3(0, 0.6, 0)
	var seen: Vector2 = main.rig.camera().unproject_position(sergeant)
	assert_true(view.has_point(seen), "on screen at %s" % seen)
	assert_lt(seen.y, view.size.y - 80.0 * view.size.y / 720.0, "above the hint band")
	get_tree().root.size = window_size


## A turned wheel's glow is on screen, nothing in the way, from `Mark_Door` and `Mark_Wheels` at the
## default turn.
func test_a_turned_wheels_glow_is_seen_from_the_door_and_the_wheels() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.set_flag(WheelLock.turned_flag(&"hall_of_locks_wheels", &"goth"))
	await _story_in(&"hall_of_locks", state)
	var lock := main.room.get_node("Wheels") as WheelLock
	var glow: Node3D = lock.wheel(&"goth").shown_turned
	assert_true(glow.is_visible_in_tree(), "the Goth's wheel shows turned")
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	for mark: String in ["Mark_Door", "Mark_Wheels"]:
		main.player.global_position = (main.room.get_node(mark) as Node3D).global_position
		main.rig.snap_to_target()
		await wait_physics_frames(2)
		var camera: Camera3D = main.rig.camera()
		assert_true(view.has_point(camera.unproject_position(glow.global_position)), "from %s the glow is on screen" % mark)
		var query := PhysicsRayQueryParameters3D.create(camera.global_position, glow.global_position + Vector3.UP * 0.05, 0b101)
		assert_true(main.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "from %s nothing stands before it" % mark)


## The stepping stones lie in one straight line across the water, from the walk's steps to the
## ledge's, a short stride apart, standing about a hand over the water's face.
func test_the_stepping_stones_make_a_line_from_steps_to_steps() -> void:
	var room: Room = autofree(Main.room_scene(&"flooded_gallery").instantiate())
	var stones: Array[Node3D] = []
	for node: Node in room.find_child("InTheWater", true, false).get_children():
		if String(node.name).begins_with("SteppingStone"):
			stones.append(node as Node3D)
	assert_eq(stones.size(), 4)
	stones.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.z > b.position.z)
	for k: int in stones.size():
		assert_almost_eq(stones[k].position.x, stones[0].position.x, 0.01, "in one line")
		if k > 0:
			assert_between(stones[k - 1].position.z - stones[k].position.z, 0.3, 0.6, "a stride apart")
	assert_between(stones[0].position.z, 0.6, 1.0, "the first by the walk's steps")
	assert_between(stones[-1].position.z, -1.0, -0.6, "the last by the ledge's steps")


## The gallery's men-at-arms are sturdier than the kind (170 health, a crusader's 120), and a tired
## guard tires from that.
func test_the_gallerys_men_are_sturdier_and_tire_from_it() -> void:
	var room: Room = await _room(&"flooded_gallery")
	for marker: StringName in [&"EnemySpawnMan1", &"EnemySpawnMan2", &"EnemySpawnMan3"]:
		assert_eq(int(room.spawn_health.get(marker, 0)), 170, "%s at 170" % marker)
	var man: Unit = (Encounter.kind_scene(&"crusader")).instantiate()
	man.toughen(170)
	man.tire(0.5)
	assert_eq(man.stats.max_health, 85, "tired from 170")
	man.free()
	room.free()
