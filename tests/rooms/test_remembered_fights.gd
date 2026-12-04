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


## The guards below the first hall (the Cave's and the first lock's) tire from Álvar's first fall there
## (`Room.tires_from_fall`); every other room keeps the game's own rule, from the second
## (`Main.TIRING_FROM_FALL`).
func test_only_the_caves_guards_tire_from_the_first_fall() -> void:
	for room_id: StringName in Main.ROOMS:
		var room: Room = Main.room_scene(room_id).instantiate()
		assert_eq(room.tires_from_fall, 1 if room_id in [&"flooded_gallery", &"hall_of_locks", &"first_lock"] else 0, String(room_id))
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


## Each member's health and Blood, by member id.
func _vitals() -> Dictionary:
	var found: Dictionary = {}
	for member: Unit in main.party:
		found[member.member_id] = Vector2i(member.stats.health if member.is_alive() else 0, member.stats.blood)
	return found


## Every member on their feet with full health, and the Blood of `blood` (by member id).
func _assert_whole_with(blood: Dictionary, what: String) -> void:
	assert_eq(main.party.size(), 3, what)
	for member: Unit in main.party:
		assert_true(member.is_alive(), "%s: %s on their feet" % [what, member.member_id])
		assert_eq(member.stats.health, member.stats.max_health, "%s: %s whole" % [what, member.member_id])
		assert_eq(member.stats.blood, (blood[member.member_id] as Vector2i).y, "%s: %s with the checkpoint's Blood" % [what, member.member_id])


## The party catches its breath on arriving in the hall: a fall at the doorway, with Álvar hurt and a
## companion down, restarts the fight with everyone whole and the Blood they came in with.
func test_a_fall_at_the_doorway_restarts_it_whole_with_the_arrivals_blood() -> void:
	var state: GameState = CaveWay.below(&"hall_of_locks")
	state.set_vitals(&"alvar", 50, 70)
	state.set_vitals(&"zahra", 30, 40)
	state.set_vitals(&"gonzalo", 0, 20)
	main = Story.boot(self, state)
	await wait_physics_frames(5)
	var arrived: Dictionary = _vitals()
	_assert_whole_with(arrived, "on arriving")
	assert_eq((arrived[&"alvar"] as Vector2i).y, 70)
	assert_gt(_awake().size(), 0, "the doorway's guard is awake")
	main.player.stats.spend_blood(30)
	for member: Unit in main.party:
		if member != main.player:
			member.take_hit(member.stats.health + 10)
	await _fall()
	assert_eq(main.room.room_id, &"hall_of_locks")
	_assert_whole_with(arrived, "after a fall at the doorway")


## A fall in the wardens' fight restarts that fight from the checkpoint the opening of the lock left:
## the party caught its breath there, so everyone is whole, with the Blood they had then; the wardens
## awake again, tired from this first fall (the Cave's rule), the doorway's fight still won.
func test_a_fall_in_the_wardens_fight_restarts_it_from_its_checkpoint() -> void:
	await _boot_in(&"hall_of_locks")
	main.player.take_hit(40)
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	assert_true(main.is_cleared(), "the doorway is won")
	assert_lt(main.player.stats.health, main.player.stats.max_health, "Álvar is hurt after the doorway")
	main.player.stats.spend_blood(25)
	await _opened_lock()
	assert_eq(_awake().size(), 4, "the wardens are woken")
	var opened: Dictionary = _vitals()
	_assert_whole_with(opened, "the opening catches the party's breath")
	main.player.stats.spend_blood(20)
	for member: Unit in main.party:
		if member != main.player:
			member.take_hit(member.stats.health + 10)
	await _fall()
	assert_eq(main.room.room_id, &"hall_of_locks")
	_assert_whole_with(opened, "after a fall at the wardens")
	var awake: Array[Unit] = _awake()
	assert_eq(awake.size(), 4, "only the wardens come back, awake: the doorway stays won")
	for warden: Unit in awake:
		assert_true(warden in _wardens(), "%s is a warden" % warden.name)
		assert_eq(warden.stats.max_health, roundi(WARDEN_HEALTH * (1.0 - Main.TIRING_STEP)), "the first fall tires them")
	await _fall()
	for warden: Unit in _awake():
		assert_eq(warden.stats.max_health, roundi(WARDEN_HEALTH * (1.0 - 2 * Main.TIRING_STEP)), "a second fall tires them more")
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
## the doorway's fight still won; arriving in the hall, the party catches its breath (whole again).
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
	assert_lt(health, main.player.stats.max_health, "hurt in the gallery")
	assert_eq(main.player.stats.health, main.player.stats.max_health, "the hall's arrival catches his breath")


## The wardens cannot be ground down by going out and in: one felled and two hurt, the party leaves the
## hall mid-fight and comes back, and all four stand again, whole and awake.
func test_leaving_mid_wardens_fight_brings_all_four_back_whole() -> void:
	await _boot_in(&"hall_of_locks")
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	await _opened_lock()
	var wardens: Array[Unit] = _wardens()
	wardens[0].take_hit(Arena.LETHAL)
	wardens[1].take_hit(40)
	wardens[2].take_hit(40)
	await wait_physics_frames(3)
	await _go("BackDoor", &"flooded_gallery")
	await _go("OnDoor", &"hall_of_locks")
	var awake: Array[Unit] = _awake()
	assert_eq(awake.size(), 4, "all four wardens again")
	for warden: Unit in awake:
		assert_eq(warden.stats.health, warden.stats.max_health, "%s whole" % warden.get_meta(&"marker"))


## A Continue in the middle of the wardens' fight restarts it whole: one felled and two hurt, the page
## left, the game continued from its save, and all four stand again, whole and awake.
func test_a_continue_mid_wardens_fight_restarts_it_whole() -> void:
	await _boot_in(&"hall_of_locks")
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	await _opened_lock()
	var wardens: Array[Unit] = _wardens()
	wardens[0].take_hit(Arena.LETHAL)
	wardens[1].take_hit(40)
	await wait_physics_frames(3)
	var saved: GameState = main.store.load_state()
	Story.finish(main)
	main.queue_free()
	await wait_physics_frames(2)
	main = Story.boot(self, saved)
	await wait_physics_frames(5)
	var awake: Array[Unit] = _awake()
	assert_eq(awake.size(), 4, "all four wardens again")
	for warden: Unit in awake:
		assert_true(CaveDescent.WARDENS.has(warden.get_meta(&"marker")), "%s is a warden" % warden.get_meta(&"marker"))
		assert_eq(warden.stats.health, warden.stats.max_health, "%s whole" % warden.get_meta(&"marker"))


## Booting the gallery, a man-at-arms on the walk has the room's 170 health (`Room.spawn_health`), and
## with the guard tired to the floor (0.4) the tiring is taken from that: 68.
func test_the_gallerys_men_have_their_rooms_health_and_tire_from_it() -> void:
	await _boot_in(&"flooded_gallery")
	var man: Unit = _encounter().enemy_named(&"EnemySpawnMan1")
	assert_eq(man.stats.max_health, 170, "the room's health")
	var falls: Dictionary = main.get(&"_falls")
	while main.guard_strength() > Main.TIRING_FLOOR:
		falls[main.room.room_id] = int(falls.get(main.room.room_id, 0)) + 1
	assert_almost_eq(main.guard_strength(), 0.4, 0.001)
	main.reload_checkpoint()
	await wait_physics_frames(3)
	man = _encounter().enemy_named(&"EnemySpawnMan1")
	assert_eq(man.stats.max_health, 68, "tired from 170")


## Booting the first lock, its Blood-Forged are the ambush's men, mortal now: the room's health and blow
## (`Room.spawn_health`, `Room.spawn_blow`), not their scene's (the prologue's, a fight that cannot be
## won), and a tired guard is tired from those.
func test_the_first_locks_blood_forged_have_their_rooms_health_and_blow_and_tire_from_them() -> void:
	await _boot_in(&"first_lock")
	var room: Room = main.room
	for marker: StringName in LastLock.FORGED:
		var man: Unit = _encounter().enemy_named(marker)
		assert_eq(man.stats.max_health, int(room.spawn_health[marker]), "%s: the room's health" % marker)
		assert_eq((man.get_node("Melee") as MeleeAttack).damage, int(room.spawn_blow[marker]), "%s: the room's blow" % marker)
		assert_lt(man.stats.max_health, 1500, "%s: mortal, not the prologue's" % marker)
	var falls: Dictionary = main.get(&"_falls")
	while main.guard_strength() > Main.TIRING_FLOOR:
		falls[main.room.room_id] = int(falls.get(main.room.room_id, 0)) + 1
	main.reload_checkpoint()
	await wait_physics_frames(3)
	var first: Unit = _encounter().enemy_named(LastLock.FORGED[0])
	assert_eq(first.stats.max_health, roundi(int(main.room.spawn_health[LastLock.FORGED[0]]) * Main.TIRING_FLOOR), "tired health")
	assert_eq((first.get_node("Melee") as MeleeAttack).damage,
			maxi(roundi(int(main.room.spawn_blow[LastLock.FORGED[0]]) * Main.TIRING_FLOOR), 1), "tired blow")
