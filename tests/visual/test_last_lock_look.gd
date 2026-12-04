# tests/visual/test_last_lock_look.gd
extends GutTest
## The well of the first lock (`first_lock`), built from the stone kit by `tools/rooms/build_lock.gd`:
## it builds byte for byte; it is loaded on demand and warmed last; every marker and named piece the
## last lock is staged by is there, where the fight and the ending need it; inside the seals' ring
## nothing is walkable (its inviolable place carved out), round it a band at least 4 m wide is clear
## fight's ground, walked by a real body round the ring both ways and over every join; no body standing
## on the floor has navmesh under it; it keeps its lights, particles and triangles within the budget,
## draws only with shaders the warm-up drew, and has its light baked; from the fight's ground the camera
## sees the ring, the way in and the arch at every turn, and those meant to be unseen are not.

const ENVIRONMENT: String = "res://resources/environment/cellar.tres"
const SCENE: String = "res://scenes/rooms/first_lock.tscn"
const MAX_LIGHTS: int = 6
const MAX_SHADOWED_LIGHTS: int = 2
const MAX_PARTICLES: int = 200
const MAX_TRIANGLES: int = 150000
const LOSSLESS: int = 0
const UNIT_MASK: int = 0b101
const UNIT_RADIUS: float = 0.35
const UNIT_HEIGHT: float = 1.8
## The fight's ground: a band round the ring this wide at least, from the navmesh's hole round the ring
## (`PLACE`'s radius and the agents' margin) toward the walls.
const BAND: float = 4.0
const HOLE: float = 3.9
const PLACE: String = "Place_Seal"

## Markers on the floor one walks, each reached from the way in.
const WALKED: Array[String] = ["Entry_start", "Entry_start/Companion1", "Entry_start/Companion2", "Entry_start/Follower",
	"Mark_Talk1", "Mark_Talk2", "Mark_Talk3", "Mark_Ring", "Mark_Conduit", "Mark_Arch", "Mark_ElenaWait", "Mark_ElenaBack",
	"Mark_GonzaloAside", "EnemySpawnSancha",
	"EnemySpawnForged1", "EnemySpawnForged2", "EnemySpawnForged3", "EnemySpawnForged4", "BackDoor"]
## Walked markers in the conduit's first length, beyond the arch (Elena turned back to Álvar there).
const IN_THE_CONDUIT: Array[String] = ["Mark_ElenaBack"]
## Markers inside the ring (Elena's, the casket's on the kerb) and beyond every view (the conduit's far
## end, the stair's top): off the floor one walks.
const OFF_THE_FLOOR: Array[String] = ["Mark_Elena", "Mark_Casket", "Mark_Out", "Mark_StairOut", "Mark_ArchJamb"]
const ENEMIES: Array[String] = ["EnemySpawnSancha", "EnemySpawnForged1", "EnemySpawnForged2", "EnemySpawnForged3", "EnemySpawnForged4"]
## The named pieces of the collapse, each with its landing or twin, and the dust's sources.
const FALLS: int = 6
const ARCH_STONES: int = 5
const KERB_STONES: int = 8
const DUST: Array[String] = ["Dust_Kerb", "Dust_Vault", "Dust_Arch"]
## The camera turns at which the arch's side of the vault, with its stones, is cut away.
const ARCH_CUT_AT: Array[int] = [2]
## How far to either side of the open seal, on the fight's south band, it stays on screen.
const SIDEWAYS_SEEN: float = 4.2

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _room() -> Room:
	var room: Room = add_child_autofree(Main.room_scene(&"first_lock").instantiate())
	var map: RID = room.get_world_3d().navigation_map
	var region: RID = (room.get_node("NavigationRegion3D") as NavigationRegion3D).get_rid()
	await wait_until(func() -> bool: return NavigationServer3D.region_get_iteration_id(region) > 0, 2.0)
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > before, 2.0)
	await wait_physics_frames(2)
	return room


func _path(room: Room, from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(room.get_world_3d().navigation_map, from, to, true)


func _on_mesh(room: Room, at: Vector3, within: float = 0.05) -> bool:
	return _flat(NavigationServer3D.map_get_closest_point(room.get_world_3d().navigation_map, at)).distance_to(_flat(at)) < within


func _unit_blocked(room: Node3D, at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = UNIT_RADIUS
	shape.height = UNIT_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = UNIT_MASK
	query.transform = Transform3D(Basis(), Vector3(at.x, UNIT_HEIGHT / 2 + 0.05, at.z))
	return not room.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _stand_point(node: Node3D) -> Vector3:
	if node is Door:
		return node.global_transform * (node as Door).use_mark_position()
	return node.global_position


## A point of the band round the ring, `r` from the middle at `degrees`.
static func _band(r: float, degrees: float) -> Vector3:
	return Vector3(cos(deg_to_rad(degrees)), 0, sin(deg_to_rad(degrees))) * r


## Boots the story in the room, everyone's brain off.
func _story_in() -> void:
	var state: GameState = CaveWay.quiet(PageBoot.haven_finished())
	state.set_flag(&"vault_cleared")
	# The room and its camera alone: its talk taken as said (a first lock entered without Elena has her
	# follow again and her talk begin), the fight not woken.
	state.set_flag(LastLock.WELL_SPOKEN)
	state.set_flag(LastLock.SANCHA_SPOKE)
	state.room = &"first_lock"
	state.entry = Room.START
	main = Story.boot(self, state)
	await wait_physics_frames(4)
	for unit: Node in get_tree().get_nodes_in_group(&"units"):
		var brain: Node = unit.get_node_or_null(^"Brain")
		if brain != null:
			brain.set(&"enabled", false)
	await wait_physics_frames(2)


func _on_screen(at: Vector3) -> bool:
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	var camera: Camera3D = main.rig.camera()
	return camera.is_position_in_frustum(at) and view.has_point(camera.unproject_position(at))


func test_the_room_is_loaded_on_demand_and_warmed_last() -> void:
	assert_eq(Main.ROOMS[&"first_lock"], SCENE, "given by path")
	var room: Room = Main.room_scene(&"first_lock").instantiate()
	assert_eq(room.room_id, &"first_lock")
	room.free()
	var warmed: Array[StringName] = Chapters.warmed_rooms()
	assert_eq(warmed[-1], &"first_lock", "warmed last")
	assert_eq(warmed.slice(warmed.size() - 3, warmed.size() - 1), [&"flooded_gallery", &"hall_of_locks"] as Array[StringName],
			"after the Cave's two")


func test_it_builds_from_its_generator_byte_for_byte() -> void:
	var out: String = ProjectSettings.globalize_path("user://lock_build_%d" % randi())
	DirAccess.make_dir_recursive_absolute(out)
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "res://tools/rooms/build_lock.gd", "--", "out=" + out], output, true)
	assert_eq(code, 0, "the generator ran: %s" % "".join(output).right(400))
	var built: String = out.path_join(SCENE.get_file())
	assert_true(FileAccess.file_exists(built), "written")
	assert_eq(FileAccess.get_md5(built), FileAccess.get_md5(SCENE), "as committed")
	DirAccess.remove_absolute(built)
	DirAccess.remove_absolute(out)


func test_every_marker_and_named_piece_is_there() -> void:
	var room: Room = autofree(Main.room_scene(&"first_lock").instantiate())
	var names: Array[String] = []
	names.append_array(WALKED + OFF_THE_FLOOR + DUST + [PLACE, "Seal9Fill"])
	for k: int in 9:
		names.append("Seals/Seal%d" % (k + 1))
		names.append("Seals/Seal%d/Glow" % (k + 1))
	for k: int in KERB_STONES:
		names.append("Kerb%d" % (k + 1))
		names.append("Kerb%dCracked" % (k + 1))
	for k: int in FALLS:
		names.append("Fall%d" % (k + 1))
		names.append("Landing_Fall%d" % (k + 1))
	for k: int in ARCH_STONES:
		names.append("ArchStone%d" % (k + 1))
		names.append("Landing_ArchStone%d" % (k + 1))
	for path: String in names:
		var found: Node = room.get_node_or_null(path) if path.contains("/") else room.find_child(path, true, false)
		assert_not_null(found, path)
	for k: int in KERB_STONES:
		assert_true((room.find_child("Kerb%d" % (k + 1), true, false) as Node3D).visible, "kerb %d whole" % (k + 1))
		assert_false((room.find_child("Kerb%dCracked" % (k + 1), true, false) as Node3D).visible, "its crack hidden")
		assert_eq((room.find_child("Kerb%d" % (k + 1), true, false) as Node3D).get_meta(SceneRunner.CRACKS_WITH, &""),
				StringName("Kerb%d" % (k % KERB_STONES + 2 if k + 1 < KERB_STONES else 1)), "kerb %d cracks with the next" % (k + 1))
	assert_eq(room.find_children("*", "InviolablePlace", true, false).size(), 1, "one inviolable place")
	assert_between(room.fight_clock, 75.0, 105.0, "the fight's clock, within the plan's range (tuned by the balance rows)")
	assert_eq(room.fight_centre, &"EnemySpawnSancha", "its centre")
	assert_false(room.remembers_fallen, "a reload restarts the fight whole")
	assert_eq(room.tires_from_fall, 1, "its guard tires from the first fall")
	assert_false(room.story_rests, "the story's resting place is still the hall's (Task 4 moves it)")


func test_the_enemies_wait_staged_with_their_kinds() -> void:
	var room: Room = autofree(Main.room_scene(&"first_lock").instantiate())
	var names: Array = room.enemy_markers().map(func(marker: Marker3D) -> String: return String(marker.name))
	assert_eq(names, ENEMIES)
	assert_eq(room.staged_spawns, ENEMIES.map(func(n: String) -> StringName: return StringName(n)) as Array[StringName])
	for kind: Variant in room.spawn_kinds.values():
		assert_true(Encounter.KINDS.has(kind), "%s is a kind" % kind)
	assert_eq(room.spawn_kinds[&"EnemySpawnForged1"], &"blood_forged")
	assert_true(FileAccess.get_file_as_string(SCENE).find("res://scenes/units/") < 0, "no fighter placed in it")


func test_every_walked_marker_is_on_the_floor_and_reached_from_the_way_in() -> void:
	var room: Room = await _room()
	var start: Vector3 = room.entry(Room.START).global_position
	for path: String in WALKED:
		var node := room.get_node_or_null(path) as Node3D
		if node == null:
			node = room.find_child(path, true, false) as Node3D
		var stand: Vector3 = _stand_point(node)
		# The conduit's first length, beyond the arch, is walked but lies past the floor the camera keeps to.
		if not IN_THE_CONDUIT.has(path):
			assert_true(room.floor_rect.has_point(_flat(stand)), "%s inside the floor" % path)
		assert_true(_on_mesh(room, stand), "%s on the navmesh" % path)
		var route: PackedVector3Array = _path(room, start, stand)
		assert_gt(route.size(), 1, "a path to %s" % path)
		if route.size() > 0:
			assert_lt(_flat(route[route.size() - 1]).distance_to(_flat(stand)), 0.1, "it reaches %s" % path)
	for path: String in OFF_THE_FLOOR:
		assert_false(_on_mesh(room, (room.find_child(path, true, false) as Node3D).global_position, 0.3), "%s is off the floor" % path)


## Inside the ring nothing is walkable: the place covers the ring and its seals; the navmesh's nearest
## point to every seal and to the place's middle lies outside the place.
func test_nothing_inside_the_ring_is_walkable() -> void:
	var room: Room = await _room()
	var place := room.find_child(PLACE, true, false) as InviolablePlace
	var map: RID = room.get_world_3d().navigation_map
	for k: int in 9:
		var seal := room.find_child("Seal%d" % (k + 1), true, false) as Node3D
		assert_true(place.has_point(seal.global_position), "seal %d inside the place" % (k + 1))
		assert_false(place.has_point(NavigationServer3D.map_get_closest_point(map, seal.global_position)),
				"no walking at seal %d" % (k + 1))
	var elena: Vector3 = (room.find_child("Mark_Elena", true, false) as Node3D).global_position
	assert_true(place.has_point(elena), "Elena's mark inside")
	assert_lt(_flat(place.seat_point()).distance_to(_flat(elena)), 0.05, "the scene sets her there, at the ninth seal, not in the well")
	for degrees: float in range(0, 360, 15):
		assert_false(_on_mesh(room, _band(place.radius - 0.1, degrees), 0.05), "nothing walkable at the place's edge, %d°" % degrees)


## Round the ring, from the navmesh's hole a band `BAND` wide is clear ground: on the navmesh and with
## nothing a body catches on, at every 15 degrees.
func test_the_fights_ground_is_a_clear_band_round_the_ring() -> void:
	var room: Room = await _room()
	for degrees: float in range(0, 360, 15):
		for r: float in [HOLE + 0.15, HOLE + BAND / 2.0, HOLE + BAND - 0.1]:
			var at: Vector3 = _band(r, degrees)
			assert_true(_on_mesh(room, at), "on the navmesh at r %.1f, %d°" % [r, degrees])
			assert_false(_unit_blocked(room, at), "nothing to catch on at r %.1f, %d°" % [r, degrees])


## A real body walks round the ring both ways, and over every join: in at the way from the stair and
## out up its passage, into the recess, under the arch and into the conduit's first length.
func test_a_body_walks_round_the_ring_and_over_every_join() -> void:
	var room: Room = await _room()
	var joins: Array = []
	for k: int in 8:
		joins.append([_band(5.6, 45.0 * k), _band(5.6, 45.0 * (k + 1))])
	joins.append([Vector3(0, 0, 6.5), Vector3(0, 0, 11.0)])
	joins.append([Vector3(0, 0, 11.0), (room.find_child("BackDoor", true, false) as Node3D).global_position + Vector3(0, 0, -0.9)])
	joins.append([_band(6.5, 135.0), (room.find_child("Mark_GonzaloAside", true, false) as Node3D).global_position])
	joins.append([Vector3(0, 0, -6.5), (room.find_child("Mark_Arch", true, false) as Node3D).global_position])
	joins.append([Vector3(0, 0, -6.5), Vector3(0, 0, -10.6)])
	VaultFight.speed_up()
	var found: PackedStringArray = await WaterCheck.walk_problems(self, room, joins)
	VaultFight.slow_down()
	assert_eq(found, PackedStringArray(), "a body walks every join both ways")


## The flat footprint of `shape`, as a box in the world.
static func _footprint(shape: CollisionShape3D) -> AABB:
	return shape.global_transform * shape.shape.get_debug_mesh().get_aabb()


## No body standing on the floor that stops a unit has navmesh under the middle half of its footprint:
## every prop on walkable floor is carved out, or has no body.
func test_no_body_standing_on_the_floor_has_navmesh_under_it() -> void:
	var room: Room = await _room()
	var map: RID = room.get_world_3d().navigation_map
	var checked: int = 0
	for node: Node in room.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var body := shape.get_parent() as StaticBody3D
		if body == null or shape.shape == null or (body.collision_layer & UNIT_MASK) == 0:
			continue
		var box: AABB = _footprint(shape)
		if box.position.y > 0.3 or box.end.y < 0.3:
			continue
		checked += 1
		# The middle half of the shape's own box, sampled in its own frame (a turned wall's world box would
		# take in the floor beside it).
		var local: AABB = shape.shape.get_debug_mesh().get_aabb()
		var inner := AABB(local.position + local.size * 0.25, local.size * 0.5)
		var found: Array[Vector3] = []
		for i: int in 5:
			for k: int in 5:
				var at: Vector3 = shape.global_transform * Vector3(inner.position.x + inner.size.x * i / 4.0, inner.get_center().y,
						inner.position.z + inner.size.z * k / 4.0)
				if _on_mesh(room, Vector3(at.x, 0, at.z), 0.02):
					found.append(at)
		assert_eq(found.size(), 0, "navmesh under %s, e.g. %s" % [room.get_path_to(body), found.slice(0, 1)])
	gut.p("first_lock: %d standing bodies checked" % checked)
	assert_gte(checked, 16 + 8, "the piers and the kerb's stones at least")


## The way out: from the arch's mark to the conduit's far end the way is open (a scene carries those who
## go by it there: nothing stands in it at a body's height), and the arch's stones land clear of it.
func test_the_way_out_by_the_conduit_is_open() -> void:
	var room: Room = await _room()
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state
	var from: Vector3 = (room.find_child("Mark_Conduit", true, false) as Node3D).global_position
	var to: Vector3 = (room.find_child("Mark_Out", true, false) as Node3D).global_position
	for height: float in [0.5, 1.2, 1.7]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(from.x, height, from.z), Vector3(to.x, height, to.z), UNIT_MASK)
		assert_true(space.intersect_ray(query).is_empty(), "nothing in the way at %.1f m" % height)


## Every piece that falls lands clear of every mark where someone stands (`SceneRunner.DROP_CLEAR`).
func test_the_falling_pieces_land_clear_of_every_mark() -> void:
	var room: Room = autofree(Main.room_scene(&"first_lock").instantiate())
	var marks: Array[Vector3] = []
	for path: String in WALKED + ["Mark_Elena"]:
		var node := room.get_node_or_null(path) as Node3D
		if node == null:
			node = room.find_child(path, true, false) as Node3D
		marks.append(node.position if node.get_parent() == room else node.get_parent().position + node.position)
	for node: Node in room.get_children():
		if not String(node.name).begins_with("Landing_"):
			continue
		for mark: Vector3 in marks:
			assert_gt(_flat((node as Node3D).position).distance_to(_flat(mark)), SceneRunner.DROP_CLEAR,
					"%s clear of %s" % [node.name, mark])


func test_its_lights_particles_and_triangles_keep_within_the_budget() -> void:
	var room: Room = await _room()
	var lights: Array[Node] = room.find_children("*", "Light3D", true, false)
	var drawn: Array[Node] = lights.filter(func(light: Light3D) -> bool: return light.light_bake_mode != Light3D.BAKE_STATIC)
	var shadowed: int = drawn.filter(func(light: Light3D) -> bool: return light.shadow_enabled).size()
	assert_between(drawn.size(), 1, MAX_LIGHTS, "real-time lights")
	assert_between(shadowed, 1, MAX_SHADOWED_LIGHTS, "with shadows")
	for light: Node in lights:
		assert_true(room.air().is_ancestor_of(light), "%s under Lights" % light.name)
	var particles: int = 0
	for emitter: Node in room.find_children("*", "CPUParticles3D", true, false):
		particles += (emitter as CPUParticles3D).amount
	assert_lte(particles, MAX_PARTICLES)
	var triangles: int = 0
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.mesh != null and instance.is_visible_in_tree():
			triangles += instance.mesh.get_faces().size() / 3
	gut.p("first_lock draws at most %d triangles with %d real-time lights (%d with shadows) and %d particles"
			% [triangles, drawn.size(), shadowed, particles])
	assert_lt(triangles, MAX_TRIANGLES)


func test_it_is_drawn_with_kit_pieces_only_and_its_light_is_baked_for_browsers() -> void:
	var room: Node = autofree(Main.room_scene(&"first_lock").instantiate())
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		var from_kit: bool = false
		var parent: Node = node
		while parent != null and parent != room:
			if parent.scene_file_path.begins_with("res://assets/kit/"):
				from_kit = true
			parent = parent.get_parent()
		assert_true(from_kit or (node as MeshInstance3D).mesh is SphereMesh, "%s is a kit piece or a flame" % room.get_path_to(node))
	var environment := load(ENVIRONMENT) as Environment
	var worlds: Array[Node] = room.find_children("*", "WorldEnvironment", true, false)
	assert_eq((worlds[0] as WorldEnvironment).environment.resource_path, ENVIRONMENT)
	var bake := room.find_children("*", "LightmapGI", true, false)[0] as LightmapGI
	assert_eq(bake.environment_custom_color, environment.ambient_light_color)
	var data: LightmapGIData = bake.light_data
	assert_not_null(data, "baked")
	if data == null:
		return
	assert_eq(data.resource_path, SCENE.get_basename() + ".lmbake")
	var textures: Array[TextureLayered] = data.get_lightmap_textures()
	assert_gt(textures.size(), 0, "the bake has its lightmap")
	for texture: TextureLayered in textures:
		var import := ConfigFile.new()
		assert_eq(import.load(texture.resource_path + ".import"), OK, texture.resource_path)
		assert_eq(import.get_value("params", "compress/mode", -1), LOSSLESS, "%s stored lossless" % texture.resource_path)


## The seals: the eight closed glow with the seal material at its own low energy; the ninth's sign is
## driven by the fight's clock (`FightClockGlow`, from dark to plainly gold, beyond the others, with a
## light of its own that pools as theirs do), with the kit's emission, no other shader.
func test_eight_seals_glow_low_and_the_ninth_fills_with_the_clock() -> void:
	var room: Node = autofree(Main.room_scene(&"first_lock").instantiate())
	var seal := load("res://resources/materials/seal.tres") as StandardMaterial3D
	for k: int in 8:
		var glow := (room.find_child("Seal%d" % (k + 1), true, false) as Node3D).get_node("Glow")
		var mesh := glow.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		assert_eq(mesh.get_active_material(0), seal, "seal %d glows with the seal material" % (k + 1))
	var fill := room.find_child("Seal9Fill", true, false) as FightClockGlow
	var ninth := fill.get_node_or_null(fill.mesh) as MeshInstance3D
	assert_not_null(ninth, "the ninth's fill drives its sign")
	if ninth != null:
		assert_true(ninth.get_parent().get_parent().name == "Seal9", "the ninth's own sign")
	assert_between(fill.energy, seal.emission_energy_multiplier * 2.0, seal.emission_energy_multiplier * 4.0,
			"filled, plainly gold, beyond the others")
	# Its own light, which pools on the floor round it as the eight closed seals' baked lights do, brightening
	# as it fills: real-time (the clock drives it), no shadow, about the others' reach.
	var light := fill.get_node_or_null(fill.light) as OmniLight3D
	assert_not_null(light, "the ninth's glow drives a light")
	if light != null:
		var pool := room.find_child("Seal1Light", true, false) as OmniLight3D
		assert_ne(light.light_bake_mode, Light3D.BAKE_STATIC, "drawn, not baked")
		assert_false(light.shadow_enabled)
		assert_between(light.omni_range, 1.5, 2.2)
		assert_lt(_flat(light.position).distance_to(_flat((room.find_child("Seal9", true, false) as Node3D).position)), 0.1)
		assert_gt(fill.light_energy, pool.light_energy, "full, a little beyond the others' pools")
		assert_lt(fill.light_energy, pool.light_energy * 1.6)
	# Open, the stone is a seal unlit, not a hole: its face pale stone, its rim pale, as the others'.
	var open_stone := room.find_child("Seal9", true, false) as Node3D
	for mesh: Node in open_stone.find_children("*", "MeshInstance3D", true, false):
		if open_stone.is_ancestor_of(mesh) and mesh.get_parent().get_parent().name == "Seal9" and mesh.get_parent().name != "Glow":
			for surface: int in (mesh as MeshInstance3D).mesh.get_surface_count():
				var material := (mesh as MeshInstance3D).get_active_material(surface)
				assert_ne(material.resource_path, "res://resources/materials/iron.tres", "no dark iron face")


## The open seal lies at the ring's south, the camera's side at the default turn, with Elena's place beside
## it and the casket's mark on the kerb near her: at the default turn it sits mid-frame seen from the
## fight's south band, and stays on screen from anywhere on that band within `SIDEWAYS_SEEN` of it to
## either side. (The view at the game's camera is about 9.5 m wide: from the band's far east and west
## ends, 5 to 7 m to its side, nothing in the ring's south is on screen; no place on the ring is.)
func test_the_open_seal_is_seen_from_the_south_band_at_the_default_turn() -> void:
	await _story_in()
	var room: Room = main.room
	var ninth: Vector3 = (room.find_child("Seal9", true, false) as Node3D).global_position
	assert_gt(ninth.z, 2.5, "at the ring's south")
	assert_lt(absf(ninth.x), 0.5)
	var elena: Vector3 = (room.find_child("Mark_Elena", true, false) as Node3D).global_position
	assert_lt(_flat(elena).distance_to(_flat(ninth)), 1.2, "Elena beside it")
	assert_lt(elena.z, ninth.z, "north of it, not between it and the camera")
	var casket: Vector3 = (room.find_child("Mark_Casket", true, false) as Node3D).global_position
	assert_lt(_flat(casket).distance_to(_flat(elena)), 1.7, "the casket on the kerb near her")
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	main.player.global_position = (room.find_child("Mark_Talk3", true, false) as Node3D).global_position
	main.rig.snap_to_target()
	await wait_physics_frames(1)
	var middle := Rect2(view.size * 0.25, view.size * 0.5)
	assert_true(middle.has_point(main.rig.camera().unproject_position(ninth)), "mid-frame from the south")
	var seen_from: int = 0
	for r: float in [HOLE + 0.4, HOLE + BAND / 2.0, HOLE + BAND - 0.2]:
		for degrees: float in range(30, 151, 15):
			if absf(_band(r, degrees).x - ninth.x) > SIDEWAYS_SEEN:
				continue
			seen_from += 1
			main.player.global_position = _band(r, degrees)
			main.rig.snap_to_target()
			await wait_physics_frames(1)
			assert_true(_on_screen(ninth), "seen from the band at r %.1f, %d°" % [r, degrees])
	assert_gt(seen_from, 18, "most of the south band")


## What draws in the room draws with shaders the warm-up has compiled before the party gets there.
func test_nothing_in_the_room_needs_a_shader_the_warm_up_did_not_draw() -> void:
	var shown: Dictionary = {}
	for room_id: StringName in Chapters.warmed_rooms():
		var room: Node = autofree(Main.room_scene(room_id).instantiate())
		for node: Node in room.find_children("*", "GeometryInstance3D", true, false):
			if (node as Node3D).visible:
				for key: Array in _shader_keys(node as GeometryInstance3D):
					shown[key] = true
	var lock: Node = autofree(Main.room_scene(&"first_lock").instantiate())
	for node: Node in lock.find_children("*", "GeometryInstance3D", true, false):
		for key: Array in _shader_keys(node as GeometryInstance3D):
			assert_true(shown.has(key), "%s draws with a shader the warm-up drew" % lock.get_path_to(node))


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


## The camera's focus stays in the room, and Álvar on screen, at every turn at every mark he can stand on.
func test_the_cameras_focus_stays_in_the_room_at_every_turn() -> void:
	await _story_in()
	var bounds: Rect2 = main.room.floor_bounds()
	var view := Rect2(Vector2.ZERO, main.get_viewport().get_visible_rect().size)
	var places: Array[Vector3] = []
	for path: String in ["Entry_start", "Mark_Talk1", "Mark_Talk2", "Mark_Talk3", "Mark_Ring", "Mark_Conduit", "Mark_Arch", "Mark_GonzaloAside"]:
		places.append((main.room.find_child(path, true, false) as Node3D).global_position)
	for turn: int in 4:
		for place: Vector3 in places:
			main.player.global_position = place
			main.rig.snap_to_target()
			assert_true(bounds.grow(0.01).has_point(_flat(main.rig.global_position)), "turn %d: focus in the room at %s" % [turn, place])
			assert_true(view.has_point(main.rig.camera().unproject_position(place)), "turn %d: Álvar on screen at %s" % [turn, place])
		main.rig.rotate_by(PI / 2)


## From the fight's ground, at every turn: the ring (its nine seals and the well), seen whole from the
## ground on the camera's side of it, and the way in, each from the ground before it; the arch too,
## drawn, at every turn but `ARCH_CUT_AT`, where the camera looks at its side's back and that side is cut
## away with its stones (a scene that must show the arch holds the camera at a turn that shows it:
## `SceneRunner.turn_view()`).
func test_from_the_fights_ground_the_ring_the_way_in_and_the_arch_are_seen() -> void:
	await _story_in()
	var room: Room = main.room
	var ninth: Vector3 = (room.find_child("Seal9", true, false) as Node3D).global_position
	var way_in := Vector3(0, 1.2, 9.0)
	var arch: Vector3 = (room.find_child("ArchStone3", true, false) as Node3D).global_position
	for turn: int in 4:
		# The ring seen across from the ground on the camera's side of it, as one sees it fighting there;
		# the way in and the arch from the ground before each.
		var look := Vector3(-sin(main.rig.rotation.y), 0, -cos(main.rig.rotation.y))
		var checks: Array = [[-look * 4.6, [ninth, Vector3(0, 0.6, 0)] + _seals(room)], [Vector3(0, 0, 5.8), [way_in]],
				[Vector3(0, 0, -6.0), [arch]]]
		for check: Array in checks:
			main.player.global_position = check[0]
			main.rig.snap_to_target()
			await wait_physics_frames(1)
			for thing: Vector3 in check[1]:
				if thing == arch and turn in ARCH_CUT_AT:
					continue
				assert_true(_on_screen(thing), "turn %d: from %s, %s is seen" % [turn, check[0], thing])
			if check[1].has(arch):
				# Seen means drawn: its side of the vault is not cut away at that turn, with its stones and
				# the falling pieces in it.
				await wait_physics_frames(2)
				for k: int in ARCH_STONES:
					var stone := room.find_child("ArchStone%d" % (k + 1), true, false) as Node3D
					assert_eq(stone.is_visible_in_tree(), not turn in ARCH_CUT_AT,
							"turn %d: arch stone %d %s" % [turn, k + 1, "cut away" if turn in ARCH_CUT_AT else "drawn"])
		main.rig.rotate_by(PI / 2)


func _seals(room: Room) -> Array:
	var found: Array = []
	for k: int in 9:
		found.append((room.find_child("Seal%d" % (k + 1), true, false) as Node3D).global_position)
	return found


## Those meant to be unseen are: the staged Sancha and the Blood-Forged in the stair's passage, from every
## mark where the talk before the fight is said (the north of the ring, the way in, the ninth seal's side
## and Elena's seat beside it), at every turn and on a wide window too: from the south the passage is in
## view, so they are not drawn while staged (`LastLock`, until her entrance walks them in); from the arch,
## the conduit's far end; from the way in, the stair's top: out of view. At every turn.
func test_those_meant_to_be_unseen_are_out_of_view_at_every_turn() -> void:
	await _story_in()
	var room: Room = main.room
	var at := func(path: String) -> Vector3: return (room.find_child(path, true, false) as Node3D).global_position
	var encounter := main.find_child("Encounter") as Encounter
	var checks: Array = []
	for talk: String in ["Mark_Talk1", "Mark_Talk2", "Mark_Talk3", "Mark_Elena", "Entry_start"]:
		checks.append([at.call(talk), ENEMIES])
	checks.append([at.call("Mark_Arch"), ["Mark_Out"]])
	checks.append([at.call("Mark_Conduit"), ["Mark_Out"]])
	checks.append([at.call("Entry_start"), ["Mark_StairOut"]])
	var window: Vector2i = get_tree().root.size
	for size: Vector2i in [window, Vector2i(2560, 1080)]:
		get_tree().root.size = size
		for turn: int in 4:
			for check: Array in checks:
				main.player.global_position = check[0]
				main.rig.snap_to_target()
				await wait_physics_frames(2)
				for path: String in check[1]:
					var enemy: Unit = encounter.enemy_named(StringName(path)) if ENEMIES.has(path) else null
					if enemy != null:
						assert_true(encounter.is_staged(enemy), "%s staged" % path)
						if not (enemy.get_node("Visual") as Node3D).visible:
							continue
					for height: float in [0.0, 1.8]:
						assert_false(_on_screen(at.call(path) + Vector3.UP * height),
								"%s, turn %d: from %s, %s not drawn" % [size, turn, check[0], path])
			main.rig.rotate_by(PI / 2)
	get_tree().root.size = window


## Where a companion stands out of the fight is off its ground and off every way across the room: in the
## recess beyond the walls' line, a metre and more from every path between the room's marks.
func test_where_he_stands_aside_is_clear_of_the_fight_and_every_path() -> void:
	var room: Room = await _room()
	var aside: Vector3 = (room.find_child("Mark_GonzaloAside", true, false) as Node3D).global_position
	assert_gt(_flat(aside).length(), 9.0 + 0.8, "beyond the walls' line")
	var marks: Array[Vector3] = []
	for path: String in WALKED:
		if path != "Mark_GonzaloAside":
			var node := room.find_child(path.get_file(), true, false) as Node3D
			marks.append(_stand_point(node))
	for k: int in 8:
		marks.append(_band(5.6, 45.0 * k))
	var nearest: float = INF
	var worst: String = ""
	for a: Vector3 in marks:
		for b: Vector3 in marks:
			var route: PackedVector3Array = _path(room, a, b)
			for i: int in range(1, route.size()):
				for step: int in 11:
					var gap: float = _flat(route[i - 1].lerp(route[i], step / 10.0)).distance_to(_flat(aside))
					if gap < nearest:
						nearest = gap
						worst = "%s to %s" % [a, b]
	assert_gt(nearest, 1.0, "every way keeps clear of him (nearest %.2f m, %s)" % [nearest, worst])
