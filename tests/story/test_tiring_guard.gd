# tests/story/test_tiring_guard.gd
extends GutTest
## Nobody is walled in by the vault: from the second fall in the same room on, each fall leaves the guard
## there with a fifth less of its tuned strength than the last, down to `Main.TIRING_FLOOR`, and the
## re-entry says the guard is tiring. Its strength is its health and its blow alike: a tired guard
## strikes more weakly by the same share as its health is lowered. The count lives in `Main` for the session: a fall's reload and leaving by a
## door keep it, clearing the room or a new game forgets it, and nothing of it goes into the save.

var main: Main


func after_each() -> void:
	Story.finish(main)


func _boot() -> void:
	main = Story.boot(self, PageBoot.haven_finished())
	await wait_physics_frames(3)


## Álvar falls and the fall prompt is answered: the checkpoint at the vault's entry is reloaded.
func _fall_and_get_up() -> void:
	main.player.take_hit(9999)
	await wait_physics_frames(2)
	assert_false(main.player.is_alive())
	main.reload_checkpoint()
	await wait_physics_frames(3)


## Each enemy's maximum health as a percentage of its scene's, rounded.
func _guard_shares() -> Array[int]:
	var shares: Array[int] = []
	for enemy: Unit in main.enemies:
		var scene: PackedScene = Encounter.SERGEANT if enemy.display_name == "Sergeant" else Encounter.CRUSADER
		var tuned: Unit = scene.instantiate()
		shares.append(roundi(100.0 * enemy.stats.max_health / tuned.stats.max_health))
		tuned.free()
	return shares


## Whether each enemy's blow is its scene's blow scaled by `share`, as its health is: rounded, at least 1.
func _blows_scaled_by(share: float) -> bool:
	for enemy: Unit in main.enemies:
		var scene: PackedScene = Encounter.SERGEANT if Encounter.is_sergeant(enemy) else Encounter.CRUSADER
		var tuned: Unit = scene.instantiate()
		var tuned_blow: int = (tuned.get_node(^"Melee") as MeleeAttack).damage
		var tuned_health: int = tuned.stats.max_health
		tuned.free()
		if (enemy.get_node(^"Melee") as MeleeAttack).damage != maxi(roundi(tuned_blow * share), 1):
			return false
		if enemy.stats.max_health != maxi(roundi(tuned_health * share), 1):
			return false
	return true


func _all(percent: int) -> Array[int]:
	var all: Array[int] = []
	all.resize(6)
	all.fill(percent)
	return all


## `Unit.tire()` derives from the tuned numbers each time: called twice, the second share replaces the
## first rather than compounding it, and the tuned maximum is kept.
func test_tiring_twice_derives_again_from_the_tuned_numbers() -> void:
	var tuned: Unit = Encounter.CRUSADER.instantiate()
	var tuned_blow: int = (tuned.get_node(^"Melee") as MeleeAttack).damage
	var tuned_health: int = tuned.stats.max_health
	tuned.free()
	var unit: Unit = Encounter.CRUSADER.instantiate()
	unit.tire(0.6)
	unit.tire(0.6)
	assert_eq(unit.stats.max_health, maxi(roundi(tuned_health * 0.6), 1), "the same share twice: once")
	assert_eq((unit.get_node(^"Melee") as MeleeAttack).damage, maxi(roundi(tuned_blow * 0.6), 1))
	assert_eq(unit.full_health(), tuned_health, "the tuned maximum kept")
	unit.tire(0.8)
	assert_eq(unit.stats.max_health, maxi(roundi(tuned_health * 0.8), 1), "another share: from the tuned")
	assert_eq((unit.get_node(^"Melee") as MeleeAttack).damage, maxi(roundi(tuned_blow * 0.8), 1))
	assert_eq(unit.full_health(), tuned_health)
	unit.tire(1.0)
	assert_eq(unit.stats.max_health, tuned_health, "a share of 1: as tuned")
	assert_eq((unit.get_node(^"Melee") as MeleeAttack).damage, tuned_blow)
	unit.free()


func test_the_first_fall_leaves_the_guard_whole() -> void:
	await _boot()
	assert_eq(_guard_shares(), _all(100))
	await _fall_and_get_up()
	assert_eq(main.room.room_id, &"vault")
	assert_eq(_guard_shares(), _all(100))
	assert_ne(main.hud.notice(), "The guard is tiring.")
	assert_true(_blows_scaled_by(1.0), "a first attempt's guard strikes as tuned")


## At each step of the tiring, down to the floor and past it, the guard's blow is scaled by the same
## share as its health; a fresh guard and a cleared room's next fight strike as tuned.
func test_a_tired_guard_strikes_more_weakly_by_the_same_share() -> void:
	await _boot()
	assert_true(_blows_scaled_by(1.0))
	var falls_to_floor: int = Main.TIRING_FROM_FALL + ceili((1.0 - Main.TIRING_FLOOR) / Main.TIRING_STEP)
	for fall: int in falls_to_floor + 1:
		await _fall_and_get_up()
		var share: float = main.guard_strength()
		if fall + 1 >= Main.TIRING_FROM_FALL:
			assert_lt(share, 1.0, "tired after fall %d" % (fall + 1))
		assert_true(_blows_scaled_by(share), "blows at %.2f after fall %d" % [share, fall + 1])
	assert_almost_eq(main.guard_strength(), Main.TIRING_FLOOR, 0.0001, "at the floor")
	main.new_game()
	await wait_physics_frames(3)
	main.enter_room(&"vault")
	await wait_physics_frames(3)
	assert_true(_blows_scaled_by(1.0), "a new game's guard strikes as tuned")


## Leaving by the door keeps the tired arm, as it keeps the tired health.
func test_through_the_door_the_guard_keeps_its_tired_arm() -> void:
	await _boot()
	for fall: int in 2:
		await _fall_and_get_up()
	var share: float = main.guard_strength()
	assert_lt(share, 1.0)
	(main.room.find_child("WestDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	(main.room.find_child("StairDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_true(_blows_scaled_by(share))


## The floor is low enough for the weakest start, a spam clicker with no Blood in the party
## (`test_fight_balance.gd`, row I), and no lower.
func test_from_the_second_fall_the_guard_tires_by_a_fifth_down_to_its_floor() -> void:
	assert_eq(Main.TIRING_STEP, 0.2)
	assert_eq(Main.TIRING_FLOOR, 0.4)
	await _boot()
	var expected: Array[int] = [100, 80, 60, 40, 40, 40]
	for fall: int in expected.size():
		await _fall_and_get_up()
		assert_eq(_guard_shares(), _all(expected[fall]), "after fall %d" % (fall + 1))
		for enemy: Unit in main.enemies:
			assert_eq(enemy.stats.health, enemy.stats.max_health, "whole at its tired strength")
		if expected[fall] < 100:
			assert_eq(main.hud.notice(), "The guard is tiring.", "said on re-entry after fall %d" % (fall + 1))


func test_the_tiring_notice_reads_in_spanish() -> void:
	await _boot()
	for fall: int in 2:
		await _fall_and_get_up()
	Language.apply("es")
	await wait_physics_frames(2)
	assert_eq((main.hud.find_child("NoticeLabel") as Label).text, "La guardia se cansa.")
	TranslationServer.set_locale("en")
	await wait_physics_frames(2)


func test_clearing_the_room_forgets_the_falls() -> void:
	await _boot()
	for fall: int in 2:
		await _fall_and_get_up()
	assert_eq(_guard_shares(), _all(80))
	for enemy: Unit in main.enemies:
		enemy.take_hit(99999)
	await wait_physics_frames(3)
	assert_true(main.is_cleared())
	assert_eq(main.guard_strength(), 1.0, "a cleared room starts its count again")


## Leaving by the west door, as the door hint says, does not undo the falls: the guard is back whole,
## at its tired strength, and says so; the next fall tires it further.
func test_leaving_the_room_keeps_the_falls() -> void:
	await _boot()
	for fall: int in 2:
		await _fall_and_get_up()
	assert_eq(_guard_shares(), _all(80))
	# Nobody near Álvar at the vault's entry: the west door lets the party through.
	(main.room.find_child("WestDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.guard_strength(), 1.0, "the haven has no tired guard")
	(main.room.find_child("StairDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(_guard_shares(), _all(80), "the guard as tired as it was")
	for enemy: Unit in main.enemies:
		assert_eq(enemy.stats.health, enemy.stats.max_health, "whole at its tired strength")
	assert_eq(main.hud.notice(), "The guard has closed ranks, and tires.", "as the door hint said")
	await _fall_and_get_up()
	assert_eq(main.hud.notice(), "The guard is tiring.", "after a fall, as before")
	assert_eq(_guard_shares(), _all(60), "the third fall")


## A guard left mid-fight closes ranks on the way back; tired, one line says both.
func test_leaving_a_tired_guard_mid_fight_says_it_closed_ranks_and_tires() -> void:
	await _boot()
	for fall: int in 2:
		await _fall_and_get_up()
	main.enemies[0].take_hit(1)
	await wait_physics_frames(2)
	(main.room.find_child("WestDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	(main.room.find_child("StairDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	assert_eq(_guard_shares(), _all(80))
	assert_eq(main.hud.notice(), "The guard has closed ranks, and tires.")
	Language.apply("es")
	await wait_physics_frames(2)
	assert_eq((main.hud.find_child("NoticeLabel") as Label).text, "La guardia ha cerrado filas, y se cansa.")
	TranslationServer.set_locale("en")
	await wait_physics_frames(2)


func test_a_new_game_forgets_the_falls() -> void:
	await _boot()
	for fall: int in 2:
		await _fall_and_get_up()
	assert_eq(_guard_shares(), _all(80))
	main.new_game()
	await wait_physics_frames(3)
	main.enter_room(&"vault")
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(_guard_shares(), _all(100), "a new game's guard is whole")


func test_the_count_is_not_saved() -> void:
	await _boot()
	var saved_before: Dictionary = main.store.load_state().to_dict()
	for fall: int in 2:
		await _fall_and_get_up()
	assert_eq(_guard_shares(), _all(80))
	assert_eq(main.store.load_state().to_dict(), saved_before, "the save is the vault's entry, as it was")
	assert_eq(main.state.to_dict().keys(), saved_before.keys(), "no new field in the state")


## The player sees that a tired guard is weaker than before: unstruck, its bar shows, with the share
## lost to tiredness in grey (its tuned maximum is the bar's width), where a fresh guard's whole men show
## none.
func test_a_tired_guard_shows_its_lost_health_over_its_head() -> void:
	await _boot()
	await wait_process_frames(2)
	var marks: FightMarks = main.hud.fight_marks()
	assert_eq(main.enemies.filter(func(enemy: Unit) -> bool: return marks.has_bar(enemy)).size(), 0,
			"a fresh guard's whole men show no bar")
	for fall: int in 2:
		await _fall_and_get_up()
	await wait_process_frames(2)
	for enemy: Unit in main.enemies:
		assert_eq(enemy.full_health(), roundi(enemy.stats.max_health / main.guard_strength()),
				"its maximum as tuned")
	assert_gt(main.enemies.filter(func(enemy: Unit) -> bool: return marks.has_bar(enemy)).size(), 0,
			"a tired guard's men in view show their bars")


## Elsewhere than the vault, the guard that closes ranks again is not called the vault's.
func test_a_guard_that_closes_ranks_outside_the_vault_is_named_plainly() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	main = Story.boot(self, state, false, {&"stage": preload("res://tests/fixtures/stage_room.tscn")})
	await wait_physics_frames(5)
	var encounter: Encounter = main.find_child("Encounter")
	encounter.wake([&"EnemySpawnAmbush1"] as Array[StringName])
	encounter.enemy_named(&"EnemySpawnAmbush1").take_hit(5, main.player)
	main.enter_room(&"stage", &"west")
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), Main.REGROUPED_NOTICE_ELSEWHERE)
	assert_eq(Main.REGROUPED_NOTICE, "The vault's guard has closed ranks again.", "the vault's own line is as it was")


## A room may tire its guard by a larger step a fall (`Room.tiring_step`, the first lock's 0.3), down to
## the same floor; a room that says nothing tires by the game's fifth.
func test_a_room_can_tire_its_guard_a_step_faster() -> void:
	await _boot()
	main.room.tiring_step = 0.3
	main.room.tires_from_fall = 1
	var expected: Array[int] = [70, 40, 40]
	for fall: int in expected.size():
		await _fall_and_get_up()
		main.room.tiring_step = 0.3
		main.room.tires_from_fall = 1
		assert_almost_eq(main.guard_strength(), expected[fall] / 100.0, 0.001, "after fall %d" % (fall + 1))
	var lock: Room = Main.room_scene(&"first_lock").instantiate()
	assert_almost_eq(lock.tiring_step, 0.3, 0.001, "the first lock's guard tires by 0.3 a fall")
	lock.free()
	var vault: Room = Main.room_scene(&"vault").instantiate()
	assert_eq(vault.tiring_step, 0.0, "the vault's by the game's own step")
	vault.free()
