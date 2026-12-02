# tests/rooms/test_remembered_fights.gd
extends GutTest
## Rooms that remember who fell (`Room.remembers_fallen`, the Cave's two): when such a room goes quiet
## after a fight (no enemy awake; those waiting for the story do not count), each fallen enemy's marker
## is kept in the save (`Encounter.fallen_flag()`) with a checkpoint, and does not come back: a fight
## won stays won through leaving and returning, a reload, and a fall in a later fight of the same room.
## The room says it is quiet, and the party arriving in it is healed. The vault and the streets keep
## their own rule (their whole guard, until the room is cleared).

## A warden's health as tuned (`scenes/units/warden.tscn`).
const WARDEN_HEALTH: int = 120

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


## Boots below the first hall at the start of `room_id`, the conversations of arriving taken as heard.
func _boot_in(room_id: StringName) -> void:
	main = Story.boot(self, CaveWay.below(room_id))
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
	# The way on waits for the sergeant's answer, at the gallery's east end: taken as given.
	main.state.set_flag(CaveDescent.SERGEANT_ANSWERED)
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
	await CaveWay.open_the_lock(self, main)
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


## Álvar falls for real (killed, the fallen prompt answered), as a player falls.
func _fall() -> void:
	main.player.health_floor = 0
	main.player.take_hit(99999)
	await wait_physics_frames(3)
	assert_false(main.player.is_alive(), "Álvar is down")
	main.hud.fallen_pressed.emit()
	await wait_physics_frames(6)


func _opened_lock() -> void:
	await CaveWay.open_the_lock(self, main)


func _wardens() -> Array[Unit]:
	var found: Array[Unit] = []
	for marker: StringName in CaveDescent.WARDENS:
		var warden: Unit = _encounter().enemy_named(marker)
		if warden != null:
			found.append(warden)
	return found


## A fall in the wardens' fight restarts that fight from the checkpoint the doorway's won fight left:
## the party with the health it had then (not healed as on arriving in a quiet room), the wardens
## awake again, tired by the guard's rule after a second fall, the doorway's fight still won.
func test_a_fall_in_the_wardens_fight_restarts_it_from_its_checkpoint() -> void:
	await _boot_in(&"hall_of_locks")
	main.player.take_hit(40)
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	assert_true(main.is_cleared(), "the doorway is won")
	var health: int = main.player.stats.health
	assert_lt(health, main.player.stats.max_health, "Álvar is hurt at the checkpoint")
	await _opened_lock()
	assert_eq(_awake().size(), 4, "the wardens are woken")
	await _fall()
	assert_eq(main.room.room_id, &"hall_of_locks")
	assert_eq(main.player.stats.health, health, "the checkpoint's health, not healed")
	var awake: Array[Unit] = _awake()
	assert_eq(awake.size(), 4, "only the wardens come back, awake: the doorway stays won")
	for warden: Unit in awake:
		assert_true(warden in _wardens(), "%s is a warden" % warden.name)
		assert_eq(warden.stats.max_health, WARDEN_HEALTH, "the first fall does not tire them")
	await _fall()
	for warden: Unit in _awake():
		assert_lt(warden.stats.max_health, WARDEN_HEALTH, "after a second fall the guard is tired")
	assert_eq(_awake().size(), 4)


## A fall in the gallery's fight restarts it as the party entered: the health it came in with, the
## guard back, the sergeant still sitting staged.
func test_a_fall_in_the_gallerys_fight_restarts_it_from_its_checkpoint() -> void:
	await _boot_in(&"flooded_gallery")
	var health: int = main.player.stats.health
	var guard: int = _awake().size()
	assert_gt(guard, 0)
	main.player.take_hit(25)
	await _fall()
	assert_eq(main.room.room_id, &"flooded_gallery")
	assert_eq(main.player.stats.health, health, "the health it came in with")
	assert_eq(_awake().size(), guard, "the guard is back")
	assert_true(_encounter().is_staged(_encounter().enemy_named(&"EnemySpawnSergeantWounded")), "he still sits")


## Leaving the hall in the middle of the wardens' fight and coming back, the wardens are still awake and
## the doorway's fight still won; nobody is healed on arriving, as the hall is not quiet.
func test_leaving_mid_wardens_fight_and_coming_back_finds_them_awake() -> void:
	await _boot_in(&"hall_of_locks")
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	await _opened_lock()
	await _go("BackDoor", &"flooded_gallery")
	# The gallery behind is quiet, and arriving there heals: Álvar is hurt there, before going back.
	main.player.health_floor = 0
	main.player.take_hit(30)
	var health: int = main.player.stats.health
	await _go("OnDoor", &"hall_of_locks")
	var awake: Array[Unit] = _awake()
	assert_eq(awake.size(), 4, "the wardens, awake")
	for warden: Unit in awake:
		assert_true(warden in _wardens())
		assert_false((warden.get_node(^"Visual") as UnitVisual).frozen, "not statues")
	assert_false(main.is_cleared())
	assert_eq(main.player.stats.health, health, "not healed on arriving")
