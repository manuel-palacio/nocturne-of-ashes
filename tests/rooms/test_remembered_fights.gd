# tests/rooms/test_remembered_fights.gd
extends GutTest
## Rooms that remember who fell (`Room.remembers_fallen`, the Cave's two): when such a room goes quiet
## after a fight (no enemy awake; those waiting for the story do not count), each fallen enemy's marker
## is kept in the save (`Encounter.fallen_flag()`) with a checkpoint, and does not come back: a fight
## won stays won through leaving and returning, a reload, and a fall in a later fight of the same room.
## The room says it is quiet, and the party arriving in it is healed. The vault and the streets keep
## their own rule (their whole guard, until the room is cleared).

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


func _door(node_name: String) -> Door:
	return main.room.find_child(node_name) as Door


func _awake() -> Array[Unit]:
	var found: Array[Unit] = []
	for enemy: Unit in main.enemies:
		if enemy.is_alive() and not _encounter().is_staged(enemy):
			found.append(enemy)
	return found


func _boot_in(room_id: StringName) -> void:
	main = Story.boot(self, PageBoot.below(room_id))
	await wait_physics_frames(5)
	main.player.health_floor = 1


func _go(door: String, room_id: StringName) -> void:
	_door(door).use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, room_id)


func test_only_the_caves_rooms_remember_who_fell() -> void:
	for room_id: StringName in Main.ROOMS:
		var room: Room = Main.room_scene(room_id).instantiate()
		assert_eq(room.remembers_fallen, room_id in [&"flooded_gallery", &"hall_of_locks"], String(room_id))
		room.free()


func test_the_gallerys_fight_won_stays_won_and_its_sergeant_still_sits() -> void:
	await _boot_in(&"flooded_gallery")
	assert_gt(_awake().size(), 0, "a guard to fight")
	main.player.take_hit(30)
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	assert_true(main.is_cleared(), "the gallery is quiet with its sergeant still sitting")
	assert_eq(main.hud._cleared_text, "The gallery is quiet", "it says so")
	var saved: GameState = main.store.load_state()
	for marker: StringName in [&"EnemySpawnArcher1", &"EnemySpawnArcher2", &"EnemySpawnMan1", &"EnemySpawnMan2", &"EnemySpawnMan3"]:
		assert_true(saved.has_flag(Encounter.fallen_flag(&"flooded_gallery", marker)), "%s kept fallen in the save" % marker)
	assert_false(saved.has_flag(Encounter.fallen_flag(&"flooded_gallery", &"EnemySpawnSergeantWounded")))
	await _go("OnDoor", &"hall_of_locks")
	await _go("BackDoor", &"flooded_gallery")
	assert_eq(_awake().size(), 0, "nobody comes back")
	assert_not_null(_encounter().enemy_named(&"EnemySpawnSergeantWounded"), "the sergeant still sits in his bay")
	assert_true(main.is_cleared())
	assert_eq(main.player.stats.health, main.player.stats.max_health, "arriving in a quiet room heals")
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_eq(_awake().size(), 0, "nor after a reload")
	assert_not_null(_encounter().enemy_named(&"EnemySpawnSergeantWounded"))


func test_the_doorways_fight_won_stays_won_and_the_wardens_still_stand() -> void:
	await _boot_in(&"hall_of_locks")
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	assert_true(main.is_cleared(), "the hall is quiet, its wardens standing as statues")
	await _go("BackDoor", &"flooded_gallery")
	await _go("OnDoor", &"hall_of_locks")
	assert_eq(_awake().size(), 0, "the doorway's guard does not come back")
	for marker: StringName in CaveDescent.WARDENS:
		var warden: Unit = _encounter().enemy_named(marker)
		assert_not_null(warden, "%s stands" % marker)
		assert_true(_encounter().is_staged(warden), "%s still a statue" % marker)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_eq(_awake().size(), 0, "nor after a reload")


func test_a_fall_in_the_wardens_fight_keeps_the_doorways_won() -> void:
	await _boot_in(&"hall_of_locks")
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	var lock := main.room.get_node("Wheels") as WheelLock
	for wheel_id: StringName in CaveWay.ORDER:
		lock.turn(lock.wheel(wheel_id), main.player)
	await wait_physics_frames(3)
	assert_eq(_awake().size(), 4, "the wardens woke")
	assert_false(main.is_cleared(), "a second fight in the same room")
	main.reload_checkpoint()
	await wait_physics_frames(5)
	var awake: Array[Unit] = _awake()
	assert_eq(awake.size(), 4, "the fall restarts only the wardens' fight")
	assert_false(main.is_closing_open(), "the story does not rest while they are awake")
	for enemy: Unit in awake:
		assert_true(CaveDescent.WARDENS.has(enemy.get_meta(&"marker")), "%s is a warden" % enemy.get_meta(&"marker"))
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	assert_true(main.is_cleared())
	assert_true(main.store.load_state().has_flag(Encounter.fallen_flag(&"hall_of_locks", &"EnemySpawnWarden1")))


func test_the_vault_still_brings_its_whole_guard_back_until_it_is_cleared() -> void:
	main = Story.boot(self, PageBoot.haven_finished())
	await wait_physics_frames(5)
	var count: int = main.enemies.size()
	main.enemies[0].take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_eq(main.enemies.size(), count, "the vault's whole guard")
	assert_eq(main.enemies_alive(), count)
