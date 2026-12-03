# tests/rooms/test_inviolable_place.gd
extends GutTest
## The inviolable place (`InviolablePlace`), in the last lock's test room: the scene sets a follower in
## it at a task (`SceneRunner.keep_in_place()`), holding a clip for as long as the scene says; no enemy
## walks into it, is pushed into it or reaches her there; a bolt aimed past her flies over her; the
## party's own walking and following never take a member into it; a reload, or the scene letting her
## go, leaves nothing kept.

const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const CROSSBOWMAN: String = "res://scenes/units/crossbowman.tscn"
const NAMES: Array[StringName] = [&"EnemySpawnCentre", &"EnemySpawnGuard"]

var main: Main
var encounter: Encounter
var runner: SceneRunner
var place: InviolablePlace


func after_each() -> void:
	Story.finish(main)


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.join(&"gonzalo")
	state.follow(&"elena")
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	encounter = main.find_child("Encounter") as Encounter
	runner = main.find_child("SceneRunner", true, false) as SceneRunner
	place = main.room.find_child("Place_Seal") as InviolablePlace


func _elena() -> Follower:
	return main.followers()[0]


func _flat(a: Vector3, b: Vector3) -> float:
	return Arena.flat(a, b)


## Sets her at the seal, kneeling.
func _kneel() -> void:
	await runner.keep_in_place("elena", "Place_Seal", "sit")
	# Off the runner's own tick before anything else.
	await wait_physics_frames(1)


func test_the_scene_sets_her_at_her_task_inside_and_she_stays() -> void:
	await _boot()
	await _kneel()
	assert_lt(_flat(_elena().global_position, place.global_position), 0.3, "at the place's heart")
	assert_eq(place.keeper, _elena())
	var visual: UnitVisual = _elena().get_node("Visual")
	assert_eq(visual.posed, &"sit", "holding the clip the scene named")
	assert_false((_elena().get_node("Brain") as CombatBrain).enabled, "she follows nobody now")
	encounter.wake(NAMES)
	await wait_seconds(3.0)
	assert_lt(_flat(_elena().global_position, place.global_position), 0.3, "through the fight")
	assert_eq(visual.posed, &"sit")


## A place wider than her task sets her at its seat (`InviolablePlace.seat`), not its middle; a fall or a
## reload sets her there again.
func test_she_is_set_at_the_places_seat() -> void:
	await _boot()
	place.seat = Vector3(0.6, 0, -0.5)
	await _kneel()
	assert_lt(_flat(_elena().global_position, place.global_position + place.seat), 0.1, "at its seat")
	assert_eq(place.keeper, _elena())


func test_her_task_outlasts_a_conversation() -> void:
	await _boot()
	await _kneel()
	runner.conversation_ended()
	await wait_physics_frames(3)
	assert_eq((_elena().get_node("Visual") as UnitVisual).posed, &"sit", "a scene's end does not lift her")
	assert_eq(place.keeper, _elena())


func test_letting_her_go_ends_her_task() -> void:
	await _boot()
	await _kneel()
	runner.release_place("elena")
	await wait_physics_frames(2)
	assert_eq((_elena().get_node("Visual") as UnitVisual).posed, &"")
	assert_true((_elena().get_node("Brain") as CombatBrain).enabled, "she follows again")


## A fall mid-fight restarts the fight with her kneeling in the place again (the state keeps it:
## `GameState.kept_flag()`), its keeper, her brain off.
func test_a_fall_mid_fight_restarts_with_her_kneeling_in_the_place() -> void:
	await _boot()
	await _kneel()
	for marker: StringName in NAMES:
		main.state.set_flag(Encounter.woken_flag(&"lock_test", marker))
	main.checkpoint()
	encounter.wake(NAMES)
	main.player.take_hit(99999)
	await wait_physics_frames(3)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	place = main.room.find_child("Place_Seal") as InviolablePlace
	assert_eq(place.keeper, _elena(), "kept again")
	assert_lt(_flat(_elena().global_position, place.global_position), 0.3, "at the place's heart")
	assert_eq((_elena().get_node("Visual") as UnitVisual).posed, &"sit", "kneeling again")
	assert_false((_elena().get_node("Brain") as CombatBrain).enabled, "she follows nobody")
	await wait_seconds(1.0)
	assert_lt(_flat(_elena().global_position, place.global_position), 0.3, "and stays")


## What the state keeps of her at her task belongs to the room of the place: in another room she follows
## as ever, posed in nothing.
func test_her_task_is_kept_only_in_its_room() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.follow(&"elena")
	state.set_flag(GameState.kept_flag(&"elena", &"lock_test", &"Place_Seal", &"sit"))
	main = Story.boot(self, state)
	await wait_physics_frames(5)
	assert_eq(main.followers().size(), 1)
	var elena: Follower = _elena()
	assert_eq((elena.get_node("Visual") as UnitVisual).posed, &"", "she kneels at nothing here")
	assert_true((elena.get_node("Brain") as CombatBrain).enabled, "she follows")


## Let go, nothing is kept for a reload.
func test_a_reload_after_she_is_let_go_keeps_nothing() -> void:
	await _boot()
	await _kneel()
	runner.release_place("elena")
	main.checkpoint()
	main.reload_checkpoint()
	await wait_physics_frames(5)
	place = main.room.find_child("Place_Seal") as InviolablePlace
	assert_null(place.keeper)
	assert_eq((_elena().get_node("Visual") as UnitVisual).posed, &"")
	assert_eq(main.state.flags_with_prefix(GameState.KEPT_PREFIX).size(), 0)


func test_no_enemy_walks_into_it() -> void:
	await _boot()
	await _kneel()
	encounter.wake(NAMES)
	var guard: Unit = encounter.enemy_named(&"EnemySpawnGuard")
	(guard.get_node("Brain") as CombatBrain).enabled = false
	guard.order_move(place.global_position)
	var nearest: Array[float] = [INF]
	var watch := func() -> void: nearest[0] = minf(nearest[0], _flat(guard.global_position, place.global_position))
	get_tree().physics_frame.connect(watch)
	await wait_seconds(4.0)
	get_tree().physics_frame.disconnect(watch)
	assert_gte(nearest[0], place.radius - 0.01, "never inside")


func test_no_enemy_is_pushed_or_set_into_it() -> void:
	await _boot()
	await _kneel()
	encounter.wake(NAMES)
	var guard: Unit = encounter.enemy_named(&"EnemySpawnGuard")
	(guard.get_node("Brain") as CombatBrain).enabled = false
	guard.global_position = place.global_position + Vector3(0.3, 0, 0)
	await wait_physics_frames(2)
	assert_gte(_flat(guard.global_position, place.global_position), place.radius - 0.01, "put out at once")
	assert_lt(_flat(_elena().global_position, place.global_position), 0.3, "and she is not pushed")


## A wall standing tangent to the place, on its east side, as a room's wall may stand.
## How far the floor of a navmesh keeps from a wall: the agents' radius.
const WALL_MARGIN: float = 0.4


func _tangent_wall() -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 0b100
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 2.0, 4.0)
	shape.shape = box
	wall.add_child(shape)
	main.room.add_child(wall)
	wall.global_position = place.global_position + Vector3(place.radius + 0.3, 1.0, 0)
	# Baked into the room's navmesh as a room's walls are: the floor east of the hole starts clear of it,
	# by an agent's margin (the fixture's mesh is drawn by hand: its east column moves east).
	var region := main.room.find_child("NavigationRegion3D", true, false) as NavigationRegion3D
	var mesh := region.navigation_mesh.duplicate() as NavigationMesh
	var vertices: PackedVector3Array = mesh.get_vertices()
	var clear_x: float = wall.global_position.x + box.size.x / 2.0 + WALL_MARGIN
	for i: int in vertices.size():
		if is_equal_approx(vertices[i].x, place.global_position.x + 1.75):
			vertices[i].x = clear_x
	mesh.set_vertices(vertices)
	region.navigation_mesh = mesh
	return wall


## Whether a unit's body at `at` overlaps `wall`.
func _in_wall(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	query.shape = capsule
	query.collision_mask = 0b100
	query.transform = Transform3D(Basis(), at + Vector3(0, 0.95, 0))
	return not main.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## A unit whose move would end inside the place, beside a wall tangent to it, is put back where it stood
## before the move (it stood there lawfully), not on the circle's edge, which lies in the wall.
func test_a_move_into_it_beside_a_wall_is_undone() -> void:
	await _boot()
	_tangent_wall()
	await wait_physics_frames(2)
	encounter.wake(NAMES)
	var guard: Unit = encounter.enemy_named(&"EnemySpawnGuard")
	(guard.get_node("Brain") as CombatBrain).enabled = false
	var before: Vector3 = place.global_position + Vector3(0.5, 0, place.radius + 0.2)
	assert_false(place.has_point(before), "it stood outside")
	guard.global_position = place.global_position + Vector3(place.radius - 0.1, 0, 0)
	InviolablePlace.keep_out(guard, before)
	assert_almost_eq(_flat(guard.global_position, before), 0.0, 0.001, "back where it stood")
	assert_false(_in_wall(guard.global_position), "not in the wall")


## A unit set down inside (a teleport) beside that wall is put at the edge on the room's floor, never in
## the wall.
func test_a_unit_set_inside_beside_a_wall_is_put_on_the_floor_not_in_it() -> void:
	await _boot()
	_tangent_wall()
	await wait_physics_frames(2)
	encounter.wake(NAMES)
	var guard: Unit = encounter.enemy_named(&"EnemySpawnGuard")
	(guard.get_node("Brain") as CombatBrain).enabled = false
	guard.global_position = place.global_position + Vector3(place.radius - 0.15, 0, 0.05)
	await wait_physics_frames(2)
	assert_gte(_flat(guard.global_position, place.global_position), place.radius - 0.01, "put out")
	var map: RID = main.get_world_3d().navigation_map
	assert_lt(_flat(NavigationServer3D.map_get_closest_point(map, guard.global_position), guard.global_position), 0.1,
			"on the room's floor")
	assert_false(_in_wall(guard.global_position), "not in the wall")
	# Set there by keep_out itself, before any physics step could push the body out of the wall.
	guard.global_position = place.global_position + Vector3(place.radius - 0.15, 0, 0.05)
	InviolablePlace.keep_out(guard)
	assert_false(place.has_point(guard.global_position), "put out at once")
	assert_false(_in_wall(guard.global_position), "and not into the wall")


func test_no_enemy_targets_her() -> void:
	await _boot()
	await _kneel()
	encounter.wake(NAMES)
	await wait_seconds(2.0)
	for enemy: Unit in encounter.enemies:
		assert_ne(enemy.attack_target(), _elena())


func test_a_bolt_aimed_past_her_flies_over_her() -> void:
	await _boot()
	await _kneel()
	var units: Node = main.find_child("Units")
	var xbow: Unit = (load(CROSSBOWMAN) as PackedScene).instantiate()
	units.add_child(xbow)
	xbow.global_position = place.global_position + Vector3(0, 0, 5)
	main.player.global_position = place.global_position + Vector3(0, 0, -3)
	(xbow.get_node("Brain") as CombatBrain).enabled = false
	await wait_physics_frames(3)
	var weapon: RangedAttack = xbow.get_node("Ranged")
	var before: int = main.player.stats.health
	assert_true(weapon.try_shoot(main.player), "the line passes over her")
	await wait_seconds(1.5)
	assert_lt(main.player.stats.health, before, "the bolt reached him")
	assert_lt(_flat(_elena().global_position, place.global_position), 0.3)


func test_the_party_walks_round_it_and_follows_round_it() -> void:
	await _boot()
	await _kneel()
	for member: Unit in main.party:
		member.global_position = place.global_position + Vector3(0, 0, -3.5) + Vector3(member.get_index() * 0.6 - 1.0, 0, 0)
	await wait_physics_frames(3)
	main.player.order_move(place.global_position + Vector3(0.5, 0, 4.0))
	var nearest: Array[float] = [INF]
	var watch := func() -> void:
		for member: Unit in main.party:
			nearest[0] = minf(nearest[0], _flat(member.global_position, place.global_position))
	get_tree().physics_frame.connect(watch)
	await wait_seconds(6.0)
	get_tree().physics_frame.disconnect(watch)
	assert_gte(nearest[0], place.radius - 0.01, "nobody of the party stepped inside")
	assert_lt(_flat(main.player.global_position, place.global_position + Vector3(0.5, 0, 4.0)), 1.5, "he got round")


func test_a_place_outside_a_room_keeps_no_one_out() -> void:
	await _boot()
	assert_null(InviolablePlace.containing(Vector3(50, 0, 50)))
	assert_eq(InviolablePlace.containing(place.global_position), place)


## The room's floor leaves the place out: a path across the room goes round it, not through it.
func test_paths_go_round_it() -> void:
	await _boot()
	var map: RID = main.room.get_world_3d().navigation_map
	var from: Vector3 = place.global_position + Vector3(0.2, 0, -4)
	var to: Vector3 = place.global_position + Vector3(-0.2, 0, 4)
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, to, true)
	assert_gt(path.size(), 2, "a path that bends")
	for index: int in range(1, path.size()):
		var a := Vector2(path[index - 1].x, path[index - 1].z)
		var b := Vector2(path[index].x, path[index].z)
		var centre := Vector2(place.global_position.x, place.global_position.z)
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(centre, a, b)
		assert_gte(nearest.distance_to(centre), place.radius, "the path keeps out")
