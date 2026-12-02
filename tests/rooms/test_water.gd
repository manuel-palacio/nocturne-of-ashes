# tests/rooms/test_water.gd
extends GutTest
## Water (`Water`): everything walks in it at its `speed_factor` of its speed, the party, enemies and a
## follower alike; the pathfinding takes it as costly, not blocked; and the pointer says "Wade" before a
## click that would wade, with a ring where the walk ends. In the test room (`CaveBench`): a strip of
## water across the floor with a dry way over its north end.

const ALVAR: PackedScene = preload("res://scenes/units/alvar.tscn")
const CRUSADER: PackedScene = preload("res://scenes/units/crusader.tscn")
const ELENA: PackedScene = preload("res://scenes/units/elena.tscn")

var room: Room
var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	main = null


func _bench() -> void:
	room = await CaveBench.add_to(self)


func _spawn(scene: PackedScene, at: Vector3) -> Unit:
	var unit: Unit = scene.instantiate()
	var brain: Node = unit.get_node_or_null(^"Brain")
	if brain != null:
		unit.remove_child(brain)
		brain.free()
	room.add_child(unit)
	unit.global_position = at
	return unit


func _path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(room.get_world_3d().navigation_map, from, to, true)


func _wades(path: PackedVector3Array) -> bool:
	for index: int in range(1, path.size()):
		for step: int in 21:
			if Water.is_wet(path[index - 1].lerp(path[index], step / 20.0)):
				return true
	return false


func test_everything_walks_at_half_speed_in_the_water() -> void:
	await _bench()
	var water: Water = room.get_node("Water")
	assert_eq(water.speed_factor, 0.5, "the starting factor")
	for scene: PackedScene in [ALVAR, CRUSADER, ELENA]:
		var dry: Unit = _spawn(scene, Vector3(-6, 0, -4))
		var wet: Unit = _spawn(scene, Vector3(0, 0, -4))
		await wait_physics_frames(2)
		assert_false(dry.is_wading(), "%s on dry ground" % dry.name)
		assert_true(wet.is_wading(), "%s in the water" % wet.name)
		assert_almost_eq(dry.walk_speed(), dry.move_speed, 0.001)
		assert_almost_eq(wet.walk_speed(), wet.move_speed * 0.5, 0.001, "%s wades at half speed" % wet.name)
		dry.queue_free()
		wet.queue_free()
		await wait_physics_frames(1)


func test_a_walk_across_the_water_takes_longer_than_the_same_walk_on_dry_ground() -> void:
	await _bench()
	# Driven straight along the water's length, as a walk drives a unit, so the path's choice of route
	# (which would step out to the dry ground beside it, the quicker way) does not enter into it.
	var wet: Unit = _spawn(ALVAR, Vector3(1.2, 0, -4))
	var dry: Unit = _spawn(ALVAR, Vector3(-12, 0, -4))
	await wait_physics_frames(3)
	for frame: int in 60:
		wet.drive(Vector3.BACK)
		dry.drive(Vector3.BACK)
		await wait_physics_frames(1)
	var wet_went: float = Arena.flat(wet.global_position, Vector3(1.2, 0, -4))
	var dry_went: float = Arena.flat(dry.global_position, Vector3(-12, 0, -4))
	assert_gt(dry_went, 2.0)
	assert_almost_eq(wet_went / dry_went, 0.5, 0.1, "half as far in the same second")


func test_the_path_goes_round_the_water_where_that_is_quicker() -> void:
	await _bench()
	# Straight across is 12 m, 4 of them wading (16 m of dry walking); round by the dry way, 12.9 m.
	var path: PackedVector3Array = _path(Vector3(-6, 0, 4), Vector3(6, 0, 4))
	assert_gt(path.size(), 1)
	assert_false(_wades(path), "round by the dry way: %s" % [path])
	assert_almost_eq(path[path.size() - 1].x, 6.0, 0.3, "and it gets there")


func test_the_path_wades_where_going_round_is_longer() -> void:
	await _bench()
	# Straight across, 12 m (16 of dry walking); round by the dry way, over 25 m. Costly, not blocked.
	var path: PackedVector3Array = _path(Vector3(-6, 0, -6), Vector3(6, 0, -6))
	assert_true(_wades(path), "straight through: %s" % [path])
	assert_almost_eq(path[path.size() - 1].x, 6.0, 0.3)


func test_a_unit_walked_round_by_the_dry_way_never_wades() -> void:
	await _bench()
	var alvar: Unit = _spawn(ALVAR, Vector3(-6, 0, 4))
	await wait_physics_frames(3)
	alvar.order_move(Vector3(6, 0, 4))
	var waded: bool = false
	for frame: int in 600:
		await wait_physics_frames(1)
		waded = waded or alvar.is_wading()
		if not alvar.is_moving():
			break
	assert_false(waded)
	assert_almost_eq(alvar.global_position.x, 6.0, 0.5)


func test_the_water_is_its_own_costly_region() -> void:
	await _bench()
	var water: Water = room.get_node("Water")
	assert_not_null(water.region())
	assert_almost_eq(water.region().travel_cost, 2.0, 0.001)


## The pointer, in the story's game: "Wade" over the water and over dry ground beyond it whose walk
## crosses it, with a ring where the walk ends; the plain label (none) on a dry walk.
func _boot() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene()})
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)


func _point(at: Vector3) -> void:
	main.rig.snap_to_target()
	main.input.point_at(main.rig.camera().unproject_position(at))
	await wait_process_frames(2)


func test_the_pointer_says_wade_before_a_click_that_would_wade() -> void:
	await _boot()
	main.player.global_position = Vector3(-4, 0, -4)
	await wait_physics_frames(2)
	var marks: FightMarks = main.hud.fight_marks()
	await _point(Vector3(0, 0, -4))
	assert_true(main.input.intent_at(main.input.pointer_position()).wades, "into the water")
	assert_eq(marks.hover_text(), "Wade")
	assert_not_null(marks.ring_ground(), "a ring where the walk ends")
	await _point(Vector3(4, 0, -5))
	assert_true(main.input.intent_at(main.input.pointer_position()).wades, "across it")
	assert_eq(marks.hover_text(), "Wade")
	await _point(Vector3(-8, 0, -3))
	assert_false(main.input.intent_at(main.input.pointer_position()).wades, "a dry walk")
	assert_eq(marks.hover_text(), "")
	assert_null(marks.ring_ground())


func test_the_wade_label_is_translated() -> void:
	await _boot()
	main.player.global_position = Vector3(-4, 0, -4)
	await wait_physics_frames(2)
	TranslationServer.set_locale("es")
	await _point(Vector3(0, 0, -4))
	assert_eq(main.hud.fight_marks().hover_text(), "Vadear")
	TranslationServer.set_locale("en")
	# The HUD rebuilt for each language frees its old panels at the end of the frame.
	await wait_process_frames(2)


## The water's region, as a room's tests check it (`WaterCheck`): its edges join the floor, a walk goes
## in and out over them, and the pier standing in it is not walkable (the region baked from the room's
## geometry, `Water.bake()`, not the box's flat rectangle).
func test_the_water_joins_the_floor_and_its_pier_is_not_walkable() -> void:
	await _bench()
	var water: Water = room.get_node("Water")
	assert_not_null(water.navigation_mesh, "baked from the room")
	WaterCheck.check(self, room, [CaveBench.PIER_AT] as Array[Vector3])


## A scripted walk (a conversation's `walk`) that starts dry and wades is allowed the time the water
## costs: with the water slow (a tenth of the pace), Álvar still arrives at a mark in it.
func test_a_scripted_walk_into_slow_water_arrives() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			(bench.get_node("Water") as Water).speed_factor = 0.1)})
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	main.player.global_position = Vector3(-6, 0, -3)
	await wait_physics_frames(2)
	var runner: SceneRunner = main._scene
	VaultFight.speed_up()
	await runner.walk("alvar", "Mark_Wet")
	# Out of the runner's tick before the game is freed.
	await wait_physics_frames(2)
	VaultFight.slow_down()
	assert_lt(Arena.flat(main.player.global_position, Vector3(1, 0, -3)), SceneRunner.ARRIVED + 0.1, "he got there")


## `Water.bake()` takes a box unturned, or turned by right angles, whose edges lie on the 0.2 m cells;
## any other it refuses with an error, baking nothing.
func test_a_turned_or_off_grid_water_refuses_to_bake() -> void:
	await _bench()
	for case: Array in [[deg_to_rad(30.0), Vector3(0, 0, 0)], [0.0, Vector3(0.1, 0, 0)]]:
		var water := Water.new()
		water.size = Vector3(4, 0.6, 4)
		room.add_child(water)
		water.rotation.y = case[0]
		water.position = case[1]
		assert_null(water.bake(room), "refused: turned %.2f, at %s" % [case[0], case[1]])
		assert_null(water.navigation_mesh)
		water.free()
	assert_push_error_count(2, "each refusal is an error")
	var square := Water.new()
	square.size = Vector3(4, 0.6, 4)
	room.add_child(square)
	square.rotation.y = PI * 0.5
	square.position = Vector3(-8, 0, -6)
	assert_not_null(square.bake(room), "a right angle on the cells bakes")
	square.free()


## Something wide standing in the water leaves no walkable top in the water's region: the region holds
## only what lies about its own height (the bed, steps up to the floor).
func test_nothing_wide_standing_in_the_water_has_a_walkable_top() -> void:
	await _bench()
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.9, 2.4)
	shape.shape = box
	block.add_child(shape)
	room.add_child(block)
	block.global_position = Vector3(0, 0.45, 1.0)
	var water := room.get_node("Water") as Water
	var mesh: NavigationMesh = water.bake(room)
	for index: int in mesh.get_polygon_count():
		var lowest: float = INF
		for vertex_index: int in mesh.get_polygon(index):
			lowest = minf(lowest, mesh.get_vertices()[vertex_index].y)
		assert_lt(lowest, 0.75, "polygon %d lies about the water's height, not on the block" % index)
	block.free()


## A water moved off where the room's floor was carved for it fails the check.
func test_a_water_off_its_carving_fails_the_check() -> void:
	await _bench()
	assert_eq(WaterCheck.problems(room, [CaveBench.PIER_AT] as Array[Vector3]), PackedStringArray(), "as built, it joins")
	var water := room.get_node("Water") as Water
	water.position.x += 1.0
	var map: RID = room.get_world_3d().navigation_map
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > before, 2.0)
	await wait_physics_frames(2)
	assert_gt(WaterCheck.problems(room).size(), 0, "moved off its carving, it does not")
