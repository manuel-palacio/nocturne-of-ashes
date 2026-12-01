# tests/visual/test_quarter_look.gd
extends GutTest
## The two streets of the burning quarter, built from the stone kit: the quarter's street, from its
## start to the School's side door, and the way from that door to the Tagus gate. Each has its markers
## on the navmesh, is drawn with kit pieces only, takes a unit from its start to its far door and never
## out of the street, keeps within its light, particle and triangle budgets, answers a click on its
## cobbles, holds the camera's focus inside it at every turn, and cuts the row of fronts nearest the
## camera. Its people are the night's: the characters to talk to (the man-at-arms, Elena) and the
## enemies at its markers, no one else.

const MAIN: PackedScene = preload("res://scenes/main.tscn")
const ENVIRONMENT: String = "res://resources/environment/cellar.tres"
const MAX_LIGHTS: int = 6
const MAX_SHADOWED_LIGHTS: int = 2
const MAX_PARTICLES: int = 200
const MAX_TRIANGLES: int = 150000
const LOSSLESS: int = 0
## What a unit bumps into (`unit_base.tscn`), and the size of one.
const UNIT_MASK: int = 0b101
const UNIT_RADIUS: float = 0.35
const UNIT_HEIGHT: float = 1.8

## Each street: its scene, its far door (the one the party walks to from its start), the markers the
## story places its people and enemies by, its doors, and the ends of its walls' cuts.
const STREETS: Dictionary = {
	&"quarter_street": {
		"scene": "res://scenes/rooms/quarter_street.tscn",
		"far_door": "SchoolDoor",
		"doors": ["SchoolDoor"],
		"markers": ["Entry_start", "Entry_start/Companion1", "Entry_start/Companion2", "Entry_start/Follower",
			"EnemySpawnLooter1", "EnemySpawnLooter2", "EnemySpawnLooter3",
			"Mark_Looter1", "Mark_Pair", "Mark_Boy", "Mark_Well", "Mark_SchoolDoor"],
	},
	&"gate_way": {
		"scene": "res://scenes/rooms/gate_way.tscn",
		"far_door": "TagusGate",
		"doors": ["SchoolDoor", "TagusGate"],
		"markers": ["Entry_start", "Entry_start/Companion1", "Entry_start/Companion2", "Entry_start/Follower",
			"Entry_from_school", "Entry_from_school/Companion1", "Entry_from_school/Companion2", "Entry_from_school/Follower",
			"EnemySpawnLooter1", "EnemySpawnLooter2", "EnemySpawnLooter3", "EnemySpawnLooter4", "EnemySpawnLooter5", "EnemySpawnForged1", "EnemySpawnForged2",
			"Mark_SchoolDoor", "Mark_Fight1", "Mark_Fight2", "Mark_Gate", "Mark_Ambush1", "Mark_Ambush2", "Mark_Ambush3"],
	},
}

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


## Ends the story begun by `_story_in()` and takes it out of the world, so the next street is alone in it.
func _end_story() -> void:
	Story.finish(main)
	main.queue_free()
	main = null
	await wait_physics_frames(3)


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _room(room_id: StringName) -> Room:
	var room: Room = add_child_autofree((load(STREETS[room_id]["scene"]) as PackedScene).instantiate())
	var map: RID = room.get_world_3d().navigation_map
	var region: RID = (room.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	# Until the region has taken its navmesh in, and the map the region after that.
	await wait_until(func() -> bool: return NavigationServer3D.region_get_iteration_id(region) > 0, 2.0)
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > before, 2.0)
	await wait_physics_frames(1)
	return room


## Where a street's waking enemies are put, stilled, out of the tests' way.
const ASIDE: Dictionary = {
	&"quarter_street": [Vector3(14.5, 0, 2.0)],
	&"gate_way": [Vector3(0.5, 0, 2.2), Vector3(1.8, 0, 2.2)],
}


## A story begun in `room_id`, Álvar alone, its enemies stilled: those waiting for the story where
## they stand, the others aside.
func _story_in(room_id: StringName) -> Main:
	var state := GameState.fragua_beginning()
	state.room = room_id
	state.entry = Room.START
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	var aside: Array = ASIDE[room_id].duplicate()
	for enemy: Unit in main.enemies:
		var brain: Node = enemy.get_node_or_null("Brain")
		if brain != null:
			brain.free()
		if enemy.is_in_group(&"units") and not aside.is_empty():
			enemy.global_position = aside.pop_front()
	await wait_physics_frames(2)
	return main


## Whether a unit standing at `at` touches anything it would bump into.
func _unit_blocked(room: Node3D, at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = UNIT_RADIUS
	shape.height = UNIT_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = UNIT_MASK
	query.transform = Transform3D(Basis(), at + Vector3(0, UNIT_HEIGHT / 2 + 0.05, 0))
	return not room.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Whether a unit walking straight from `from` to `to` (5 cm steps) is stopped on the way.
func _walk_blocked(room: Node3D, from: Vector3, to: Vector3) -> bool:
	var steps: int = ceili(from.distance_to(to) / 0.05)
	for i: int in steps + 1:
		if _unit_blocked(room, from.lerp(to, float(i) / steps)):
			return true
	return false


func _stand_point(node: Node3D) -> Vector3:
	if node is Door:
		return node.global_transform * (node as Door).use_mark_position()
	return node.global_position


func test_both_streets_are_registered_and_a_new_game_opens_in_the_first() -> void:
	for room_id: StringName in STREETS:
		assert_true(Main.ROOMS.has(room_id), "%s can be entered" % room_id)
		assert_eq((Main.ROOMS[room_id] as PackedScene).resource_path, STREETS[room_id]["scene"])
		var room: Room = (Main.ROOMS[room_id] as PackedScene).instantiate()
		assert_eq(room.room_id, room_id)
		room.free()
	assert_eq(Chapters.beginning(Chapters.first()).room, &"quarter_street", "a new game opens in the quarter's street")


func test_every_marker_and_door_stands_on_the_navmesh() -> void:
	for room_id: StringName in STREETS:
		var room: Room = await _room(room_id)
		var map: RID = room.get_world_3d().navigation_map
		var paths: Array = STREETS[room_id]["markers"] + STREETS[room_id]["doors"]
		for path: String in paths:
			var node := room.get_node_or_null(path) as Node3D
			assert_not_null(node, "%s: %s" % [room_id, path])
			if node == null:
				continue
			var stand: Vector3 = _stand_point(node)
			assert_true(room.floor_rect.has_point(_flat(stand)), "%s: %s is inside the floor" % [room_id, path])
			var closest: Vector3 = NavigationServer3D.map_get_closest_point(map, stand)
			assert_lt(_flat(closest).distance_to(_flat(stand)), 0.05, "%s: %s stands on the navmesh" % [room_id, path])
		room.free()
		await wait_physics_frames(1)


func test_the_navmesh_is_baked_for_the_units_radius() -> void:
	for room_id: StringName in STREETS:
		var room: Node = autofree((load(STREETS[room_id]["scene"]) as PackedScene).instantiate())
		var regions: Array[Node] = room.find_children("*", "NavigationRegion3D", true, false)
		assert_eq(regions.size(), 1, room_id)
		var navmesh: NavigationMesh = (regions[0] as NavigationRegion3D).navigation_mesh
		assert_almost_eq(navmesh.agent_radius, 0.4, 0.0001, "%s: the units' radius" % room_id)
		assert_almost_eq(navmesh.cell_size, 0.2, 0.0001, "%s: 0.2 m cells" % room_id)
		assert_gt(navmesh.get_polygon_count(), 0, "%s: baked" % room_id)


func test_each_street_is_drawn_with_kit_pieces_only() -> void:
	for room_id: StringName in STREETS:
		var room: Node = autofree((load(STREETS[room_id]["scene"]) as PackedScene).instantiate())
		for node: Node in room.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (node as MeshInstance3D).mesh
			var where: String = "%s: %s" % [room_id, room.get_path_to(node)]
			for kind: String in ["BoxMesh", "CapsuleMesh", "QuadMesh", "PlaneMesh", "CylinderMesh", "PrismMesh"]:
				assert_false(mesh.is_class(kind), "%s is a %s" % [where, kind])
			# A piece of the kit, or the small flame of a torch or the sparks of a fire.
			var from_kit: bool = false
			var parent: Node = node
			while parent != null and parent != room:
				if parent.scene_file_path.begins_with("res://assets/kit/"):
					from_kit = true
				parent = parent.get_parent()
			assert_true(from_kit or mesh is SphereMesh, "%s is a kit piece or a flame" % where)


## The night's characters to talk to, by street: their labels.
const PEOPLE: Dictionary = {&"quarter_street": ["The man-at-arms"], &"gate_way": ["Elena"]}


func test_only_the_nights_people_stand_in_each_street() -> void:
	for room_id: StringName in STREETS:
		var room: Node = autofree((load(STREETS[room_id]["scene"]) as PackedScene).instantiate())
		var labels: Array = (room as Room).npcs().map(func(npc: Npc) -> String: return npc.label)
		assert_eq(labels, PEOPLE[room_id], "%s: who there is to talk to" % room_id)
		var units: Array = room.find_children("*", "", true, false).filter(
				func(node: Node) -> bool: return node.get_script() != null and (node.get_script() as Script).get_global_name() == "Unit")
		assert_eq(units.size(), 0, "%s: no fighter is placed in it; the enemies stand at its markers" % room_id)
		var text: String = FileAccess.get_file_as_string(STREETS[room_id]["scene"])
		assert_false(text.contains("res://scenes/units/"), "%s: no fighter is placed in it" % room_id)


func test_a_unit_walks_from_the_start_to_the_far_door() -> void:
	for room_id: StringName in STREETS:
		var room: Room = await _room(room_id)
		var map: RID = room.get_world_3d().navigation_map
		var start: Vector3 = room.entry(Room.START).global_position
		var door := room.get_node(STREETS[room_id]["far_door"]) as Door
		var goal: Vector3 = _stand_point(door)
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, start, goal, true)
		assert_gt(path.size(), 1, "%s: a path to %s" % [room_id, door.name])
		if path.size() < 2:
			continue
		assert_lt(_flat(path[path.size() - 1]).distance_to(_flat(goal)), 0.1, "%s: it reaches %s" % [room_id, door.name])
		var length: float = 0.0
		for i: int in path.size() - 1:
			length += path[i].distance_to(path[i + 1])
			var a := Vector3(path[i].x, 0, path[i].z)
			var b := Vector3(path[i + 1].x, 0, path[i + 1].z)
			assert_false(_walk_blocked(room, a, b), "%s: the leg %s to %s is clear" % [room_id, a, b])
		gut.p("%s: %.1f m from the start to %s" % [room_id, length, door.name])
		assert_gt(length, 24.0, "%s: the far door is at the far end" % room_id)
		room.free()
		await wait_physics_frames(1)


func test_a_unit_cannot_leave_the_street() -> void:
	for room_id: StringName in STREETS:
		var room: Room = await _room(room_id)
		var bounds: Rect2 = room.floor_rect
		var x: float = bounds.position.x + 1.0
		while x < bounds.end.x:
			for z: float in [bounds.position.y - 8.0, bounds.end.y + 8.0]:
				assert_true(_walk_blocked(room, Vector3(x, 0, 0), Vector3(x, 0, z)), "%s: not out from x = %.0f toward z = %.0f" % [room_id, x, z])
			x += 2.0
		for end: float in [bounds.position.x - 8.0, bounds.end.x + 8.0]:
			var from := Vector3(clampf(end, bounds.position.x + 1.0, bounds.end.x - 1.0), 0, 0)
			assert_true(_walk_blocked(room, from, Vector3(end, 0, 0)), "%s: not out past the end at x = %.0f" % [room_id, end])
		room.free()
		await wait_physics_frames(1)


## Elena goes out by `walk_out`: through the passage as far as the floor goes, then on beyond it to
## `Mark_ElenaGone`, off the floor in the dark north of the gate. A unit walks into the passage but no
## further.
func test_through_the_gate_a_unit_walks_into_the_passage_and_elenas_mark_lies_beyond_the_floor() -> void:
	var room: Room = await _room(&"gate_way")
	var gone: Vector3 = room.get_node("Mark_ElenaGone").global_position
	var gate: Vector3 = room.get_node("Mark_Gate").global_position
	var passage_end: Vector3 = NavigationServer3D.map_get_closest_point(room.get_world_3d().navigation_map, gone)
	assert_lt(passage_end.z, room.get_node("TagusGate").global_position.z, "the floor runs into the passage")
	assert_false(_walk_blocked(room, Vector3(gone.x, 0, gate.z), Vector3(gone.x, 0, passage_end.z)), "into the gate, to the passage's end")
	assert_true(_walk_blocked(room, Vector3(gone.x, 0, gate.z), Vector3(gone.x, 0, gone.z)), "not out to where she goes")
	assert_gt(_flat(gone).distance_to(_flat(passage_end)), 3.0, "her mark lies well beyond the floor")


func test_each_street_keeps_its_lights_particles_and_triangles_within_the_budget() -> void:
	for room_id: StringName in STREETS:
		var room: Room = await _room(room_id)
		var lights: Array[Node] = room.find_children("*", "Light3D", true, false)
		var shadowed: int = lights.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
		assert_between(lights.size(), 1, MAX_LIGHTS, "%s: real-time lights" % room_id)
		assert_between(shadowed, 1, MAX_SHADOWED_LIGHTS, "%s: lights with shadows, the fires'" % room_id)
		var particles: int = 0
		for emitter: Node in room.find_children("*", "CPUParticles3D", true, false):
			particles += (emitter as CPUParticles3D).amount
		assert_eq(room.find_children("*", "GPUParticles3D", true, false).size(), 0, "%s: no GPU particles" % room_id)
		assert_between(particles, 1, MAX_PARTICLES, "%s: embers" % room_id)
		assert_not_null(room.air(), "%s: its lights move under Lights" % room_id)
		if room.air() != null:
			assert_gt(room.air().find_children("*", "AnimationPlayer", true, false).size(), 0, "%s: the fires flicker" % room_id)
		var triangles: int = 0
		for node: Node in room.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			if instance.is_visible_in_tree() and instance.mesh != null:
				triangles += instance.mesh.get_faces().size() / 3
		gut.p("%s draws %d triangles with %d lights and %d particles" % [room_id, triangles, lights.size(), particles])
		assert_lt(triangles, MAX_TRIANGLES, room_id)
		room.free()
		await wait_physics_frames(1)


func test_each_street_shares_the_environment_and_bakes_its_light_for_browsers() -> void:
	var environment := load(ENVIRONMENT) as Environment
	for room_id: StringName in STREETS:
		var room: Node = autofree((load(STREETS[room_id]["scene"]) as PackedScene).instantiate())
		var worlds: Array[Node] = room.find_children("*", "WorldEnvironment", true, false)
		assert_eq(worlds.size(), 1, room_id)
		if not worlds.is_empty():
			assert_eq((worlds[0] as WorldEnvironment).environment.resource_path, ENVIRONMENT, "%s: the shared environment" % room_id)
		var bakes: Array[Node] = room.find_children("*", "LightmapGI", true, false)
		assert_eq(bakes.size(), 1, room_id)
		if bakes.is_empty():
			continue
		var bake := bakes[0] as LightmapGI
		assert_eq(bake.environment_mode, LightmapGI.ENVIRONMENT_MODE_CUSTOM_COLOR, room_id)
		assert_eq(bake.environment_custom_color, environment.ambient_light_color, "%s: the fill's colour" % room_id)
		assert_almost_eq(bake.environment_custom_energy, environment.ambient_light_energy, 0.0001, "%s: the fill's energy" % room_id)
		var data: LightmapGIData = bake.light_data
		assert_not_null(data, "%s: baked" % room_id)
		if data == null:
			continue
		assert_eq(data.resource_path, String(STREETS[room_id]["scene"]).get_basename() + ".lmbake", room_id)
		var textures: Array[TextureLayered] = data.get_lightmap_textures()
		assert_gt(textures.size(), 0, "%s: the bake has its lightmap" % room_id)
		for texture: TextureLayered in textures:
			var import := ConfigFile.new()
			assert_eq(import.load(texture.resource_path + ".import"), OK, texture.resource_path)
			assert_eq(import.get_value("params", "compress/mode", -1), LOSSLESS, "%s is stored lossless" % texture.resource_path)


func test_a_click_on_open_cobbles_orders_a_move_there() -> void:
	# Where Álvar stands, and where the click is: in the quarter, along the street and across the square
	# between the well and the cart; in the way to the gate, in each widening and before the gate.
	var walks: Dictionary = {
		&"quarter_street": [[Vector3(-14, 0, 0), Vector3(-11, 0, 1.5)], [Vector3(1, 0, 0), Vector3(4, 0, 3.5)],
			[Vector3(5, 0, 0.5), Vector3(8.5, 0, -2)]],
		&"gate_way": [[Vector3(-14, 0, 0), Vector3(-11, 0, 1.5)], [Vector3(-3, 0, 0), Vector3(-6, 0, -3)],
			[Vector3(4, 0, 0), Vector3(7, 0, 3)], [Vector3(12, 0, 1), Vector3(13, 0, -2.5)]],
	}
	for room_id: StringName in walks:
		await _story_in(room_id)
		for walk: Array in walks[room_id]:
			var spot: Vector3 = walk[1]
			main.player.global_position = walk[0]
			main.rig.snap_to_target()
			await wait_physics_frames(2)
			main.input.click_at(main.rig.camera().unproject_position(spot))
			await wait_for_signal(main.player.arrived, 5.0)
			assert_lt(_flat(main.player.global_position).distance_to(_flat(spot)), 0.5, "%s: walked to %s" % [room_id, spot])
		await _end_story()


func test_the_cameras_focus_stays_in_the_street_at_every_turn() -> void:
	for room_id: StringName in STREETS:
		await _story_in(room_id)
		var bounds: Rect2 = main.room.floor_bounds()
		var view: Rect2 = Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
		var places: Array[Vector3] = [main.room.entry(Room.START).global_position, Vector3(bounds.get_center().x, 0, 0),
				_stand_point(main.room.get_node(STREETS[room_id]["far_door"]))]
		for turn: int in 4:
			for place: Vector3 in places:
				main.player.global_position = place
				main.rig.snap_to_target()
				var focus: Vector2 = _flat(main.rig.global_position)
				assert_true(bounds.has_point(focus), "%s turn %d: the focus %s is in the street" % [room_id, turn, focus])
				var feet: Vector2 = main.rig.camera().unproject_position(place)
				assert_true(view.has_point(feet), "%s turn %d: Álvar at %s is on screen at %s" % [room_id, turn, place, feet])
			main.rig.rotate_by(PI / 2)
		await _end_story()


func test_the_row_nearest_the_camera_is_cut_at_each_turn_and_the_door_with_its_wall() -> void:
	for room_id: StringName in STREETS:
		await _story_in(room_id)
		var walls: Array[Node3D] = []
		for side: String in ["North", "West", "South", "East"]:
			walls.append(main.room.get_node("NavigationRegion3D/Walls/" + side) as Node3D)
		# Where the street widens or narrows, the short walls across it go with their row, and are cut
		# too when the camera looks at their backs.
		var steps: Dictionary = {}
		for row: String in ["North", "South"]:
			for way: String in ["StepsOutWest", "StepsOutEast"]:
				steps[row + "/" + way] = main.room.get_node("NavigationRegion3D/Walls/%s/%s" % [row, way]) as Node3D
		var school := main.room.get_node("SchoolDoor") as Door
		# Looking north, then west, south and east, a quarter turn at a time.
		for turn: int in 4:
			await wait_process_frames(2)
			for side: int in 4:
				assert_eq(walls[side].visible, side != (turn + 2) % 4, "%s turn %d: %s drawn" % [room_id, turn, walls[side].name])
			for path: String in steps:
				var row_drawn: bool = (path.begins_with("North") and turn != 2) or (path.begins_with("South") and turn != 0)
				var seen_from_behind: bool = (path.ends_with("West") and turn == 3) or (path.ends_with("East") and turn == 1)
				assert_eq((steps[path] as Node3D).is_visible_in_tree(), row_drawn and not seen_from_behind,
						"%s turn %d: %s drawn" % [room_id, turn, path])
			assert_eq((school.get_node("Leaf") as Node3D).is_visible_in_tree(), turn != 2, "%s turn %d: the School's door drawn" % [room_id, turn])
			main.rig.rotate_by(PI / 2)
		await _end_story()


func test_the_school_door_leads_to_the_way_to_the_gate_and_the_gate_nowhere() -> void:
	var quarter: Node = autofree((load(STREETS[&"quarter_street"]["scene"]) as PackedScene).instantiate())
	var school := quarter.get_node("SchoolDoor") as Door
	assert_eq(school.to_room, &"gate_way")
	assert_eq(school.to_entry, &"from_school")
	var way: Node = autofree((load(STREETS[&"gate_way"]["scene"]) as PackedScene).instantiate())
	for door_name: String in ["SchoolDoor", "TagusGate"]:
		var door := way.get_node(door_name) as Door
		assert_eq(door.to_room, &"", "%s leads nowhere a player goes" % door_name)
		assert_ne(door.locked_text, "", "%s says why" % door_name)
	assert_false((way.get_node("TagusGate") as Door).shows_leaf, "the gate stands open")


## The enemies that wait for the story in each street, by marker: the quarter's pair round the corner;
## the second fight on the way and the two at the gate.
const STAGED: Dictionary = {
	&"quarter_street": [&"EnemySpawnLooter2", &"EnemySpawnLooter3", &"EnemySpawnBoy"],
	&"gate_way": [&"EnemySpawnLooter3", &"EnemySpawnLooter4", &"EnemySpawnLooter5", &"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnMalakor", &"EnemySpawnBoy"],
}


func test_which_enemies_wait_for_the_story_is_pinned() -> void:
	for room_id: StringName in STREETS:
		var room: Room = autofree((load(STREETS[room_id]["scene"]) as PackedScene).instantiate())
		assert_eq(room.staged_spawns, STAGED[room_id] as Array[StringName], room_id)


func test_every_marker_and_door_can_be_walked_to_from_the_start() -> void:
	for room_id: StringName in STREETS:
		var room: Room = await _room(room_id)
		var map: RID = room.get_world_3d().navigation_map
		var start: Vector3 = room.entry(Room.START).global_position
		for path: String in STREETS[room_id]["markers"] + STREETS[room_id]["doors"]:
			var goal: Vector3 = _stand_point(room.get_node(path) as Node3D)
			var route: PackedVector3Array = NavigationServer3D.map_get_path(map, start, goal, true)
			var end: Vector3 = route[route.size() - 1] if route.size() > 0 else start
			assert_lt(_flat(end).distance_to(_flat(goal)), 0.1, "%s: a path from the start to %s" % [room_id, path])
		room.free()
		await wait_physics_frames(1)


## Whether a box `size` (x, height, z) standing on the floor at `at` touches a wall or a front.
## Whether a box of `size` about `at` touches a wall. The Tagus gate's leaves, open into the yard's
## corner, are a door that swings, not a wall: they count only when `leaves` is true.
func _box_hits_walls(room: Node3D, at: Vector3, size: Vector3, leaves: bool = true) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 0b100
	query.transform = Transform3D(Basis(), Vector3(at.x, 0.3 + size.y / 2, at.z))
	var hits: Array[Dictionary] = room.get_world_3d().direct_space_state.intersect_shape(query, 16)
	if not leaves:
		hits = hits.filter(func(hit: Dictionary) -> bool: return not String((hit["collider"] as Node).get_parent().name).begins_with("GateLeaf"))
	return not hits.is_empty()


func test_the_streets_are_at_least_6_m_clear_and_the_fights_have_9_m() -> void:
	# Where each street's fights are: its widest open spaces, 9 m by 9 m clear of walls.
	var fights: Dictionary = {
		&"quarter_street": ["Mark_Looter1", "Mark_Pair"],
		&"gate_way": ["Mark_Fight1", "Mark_Fight2"],
	}
	# The way's second fight is in the yard before the gate, at the second widening's east end; its
	# square takes in the corner the open leaves swing into.
	var squares: Dictionary = {&"quarter_street": [Vector3(5, 0, 0)], &"gate_way": [Vector3(-6, 0, 0), Vector3(6, 0, 0), Vector3(12, 0, 0)]}
	for room_id: StringName in STREETS:
		var room: Room = await _room(room_id)
		var bounds: Rect2 = room.floor_rect
		var x: float = bounds.position.x + 0.5
		while x < bounds.end.x - 0.5:
			assert_false(_box_hits_walls(room, Vector3(x, 0, 0), Vector3(0.5, 2.0, 5.98)), "%s: 6 m clear at x = %.1f" % [room_id, x])
			x += 0.5
		for centre: Vector3 in squares[room_id]:
			assert_false(_box_hits_walls(room, centre, Vector3(8.98, 2.0, 8.98), false), "%s: 9 m by 9 m clear about %s" % [room_id, centre])
		for mark: String in fights[room_id]:
			var at: Vector3 = room.get_node(mark).global_position
			var nearest: Vector3 = squares[room_id][0]
			for centre: Vector3 in squares[room_id]:
				if _flat(centre).distance_to(_flat(at)) < _flat(nearest).distance_to(_flat(at)):
					nearest = centre
			if mark != "Mark_Looter1":
				assert_lt(_flat(at).distance_to(_flat(nearest)), 4.5, "%s: %s is in a 9 m fight space" % [room_id, mark])
		room.free()
		await wait_physics_frames(1)


func test_the_pair_cannot_be_seen_from_the_first_looters_door() -> void:
	var room: Room = await _room(&"quarter_street")
	var eye := Vector3(0, 1.6, 0)
	var from: Vector3 = room.get_node("Mark_Looter1").global_position
	for path: String in ["Mark_Pair", "EnemySpawnLooter2", "EnemySpawnLooter3"]:
		var to: Vector3 = room.get_node(path).global_position
		var query := PhysicsRayQueryParameters3D.create(Vector3(from.x, 0, from.z) + eye, Vector3(to.x, 0, to.z) + eye, 0b101)
		assert_false(room.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "%s is round the corner" % path)


func test_elenas_way_through_the_gate_is_clear_of_the_ambush() -> void:
	var room: Room = await _room(&"gate_way")
	var a: Vector2 = _flat(room.get_node("Mark_Gate").global_position)
	var b: Vector2 = _flat(room.get_node("Mark_ElenaGone").global_position)
	for path: String in ["Mark_Ambush1", "Mark_Ambush2", "Mark_Ambush3", "EnemySpawnForged1", "EnemySpawnForged2"]:
		var at: Vector2 = _flat(room.get_node(path).global_position)
		var on_way: Vector2 = Geometry2D.get_closest_point_to_segment(at, a, b)
		assert_gt(at.distance_to(on_way), 1.2, "%s stands clear of her way" % path)
	assert_lt(room.get_node("Mark_Ambush2").global_position.z, room.get_node("Mark_Gate").global_position.z,
			"the Blood-Forged stand between Álvar and the gate")


## Clear of the gift bar (56 px, bottom-anchored) with room for a unit's rings, on a 720 px frame, as in
## the cellars; and right of the party panels or below them by the wall on the screen's left.
const BOTTOM_CLEAR_PX: float = 80.0


func test_a_unit_by_the_walls_stands_clear_of_the_gift_bar_and_the_party_panels_at_each_turn() -> void:
	var window_size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	for room_id: StringName in STREETS:
		await _story_in(room_id)
		var map: RID = main.get_world_3d().navigation_map
		var view: Vector2 = main.get_viewport().get_visible_rect().size
		var lowest: float = view.y - BOTTOM_CLEAR_PX * view.y / 720.0
		var panels: Rect2 = (main.hud.find_child("PartyColumn") as Control).get_global_rect()
		var bounds: Rect2 = main.room.floor_bounds()
		for turn: int in 4:
			# The camera's place, along the floor, behind the focus; the wall nearest it, and the one on
			# the screen's left.
			var back := Vector3(sin(main.rig.rotation.y), 0, cos(main.rig.rotation.y))
			var left := Vector3(-cos(main.rig.rotation.y), 0, sin(main.rig.rotation.y))
			for along: float in [-0.3, 0.0, 0.3]:
				var across: Vector3 = Vector3(bounds.get_center().x, 0, 0) + left * along * bounds.size.x
				var near: Vector3 = NavigationServer3D.map_get_closest_point(map, across + back * 40.0)
				# The gate's passage, past the walls' line, is Elena's alone, and only in a scene: held to
				# the walkable edge along the walls, 0.4 m in.
				var edge: Rect2 = bounds.grow(-0.4)
				if not edge.grow(0.01).has_point(_flat(near)):
					near = NavigationServer3D.map_get_closest_point(map, Vector3(clampf(near.x, edge.position.x, edge.end.x), 0,
							clampf(near.z, edge.position.y, edge.end.y)))
				main.player.global_position = near
				main.rig.snap_to_target()
				var feet: Vector2 = main.rig.camera().unproject_position(near)
				assert_true(Rect2(Vector2.ZERO, view).has_point(feet), "%s turn %d: feet at %s on screen" % [room_id, turn, near])
				assert_lte(feet.y, lowest, "%s turn %d: %s is %.0f px above the bottom" % [room_id, turn, near, view.y - feet.y])
			var by_left: Vector3 = NavigationServer3D.map_get_closest_point(map, main.room.entry(Room.START).global_position + left * 40.0)
			main.player.global_position = by_left
			main.rig.snap_to_target()
			var at: Vector2 = main.rig.camera().unproject_position(by_left)
			assert_true(at.x > panels.end.x or at.y > panels.end.y, "%s turn %d: a unit at %s is drawn at %s, clear of the panels %s"
					% [room_id, turn, by_left, at, panels])
			main.rig.rotate_by(PI / 2)
		await _end_story()
	get_tree().root.size = window_size


## The streets' enemy markers say who stands there (`EnemySpawnBoy`, `EnemySpawnMalakor`…), not a number.
func test_the_streets_enemy_markers_are_named_for_who_stands_there() -> void:
	var expected: Dictionary = {
		&"quarter_street": ["EnemySpawnLooter1", "EnemySpawnLooter2", "EnemySpawnLooter3", "EnemySpawnBoy"],
		&"gate_way": ["EnemySpawnLooter1", "EnemySpawnLooter2", "EnemySpawnLooter3", "EnemySpawnLooter4",
			"EnemySpawnLooter5", "EnemySpawnForged1", "EnemySpawnForged2", "EnemySpawnMalakor", "EnemySpawnBoy"],
	}
	for room_id: StringName in expected:
		var room: Room = (Main.ROOMS[room_id] as PackedScene).instantiate()
		var names: Array = room.enemy_markers().map(func(marker: Marker3D) -> String: return String(marker.name))
		assert_eq(names, expected[room_id], String(room_id))
		room.free()
