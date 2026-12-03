# tests/rooms/test_timed_fight.gd
extends GutTest
## A fight that ends by a clock, or by the fall of its centre (`Room.fight_clock`, `Room.fight_centre`,
## `Encounter`), in the last lock's test room: the clock runs only while the fight is live and the world
## is not held, on game time; it ends the fight with enemies standing, who stand down for the scene to
## send away or fell (`SceneRunner.withdraw_remaining()`, `fell_remaining()`); the centre's fall ends it
## first; both in one tick end it once; its progress is read by the room's glow and saved nowhere, so a
## reload restarts the fight and the clock.

const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const NAMES: Array[StringName] = [&"EnemySpawnCentre", &"EnemySpawnGuard"]

var main: Main
var encounter: Encounter


func after_each() -> void:
	Story.finish(main)


## Boots in the test room; with `woken` the fight is on from the start, as after a reload.
func _boot(woken: bool = false) -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.room = &"lock_test"
	if woken:
		for marker: StringName in NAMES:
			state.set_flag(Encounter.woken_flag(&"lock_test", marker))
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	encounter = main.find_child("Encounter") as Encounter


## The enemies are kept from reaching the party, so nothing but the clock ends the fight.
func _hold_them_off() -> void:
	for enemy: Unit in encounter.enemies:
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = false


func test_the_clock_waits_while_its_enemies_wait_for_the_story() -> void:
	await _boot()
	assert_true(encounter.has_clock())
	await wait_seconds(0.6)
	assert_eq(encounter.clock_progress(), 0.0, "no fight yet")


func test_the_clock_runs_once_the_fight_is_live() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(1.5)
	assert_between(encounter.clock_progress(), 0.35, 0.65, "about half of three seconds")
	assert_false(encounter.is_won())


func test_the_clock_stops_while_the_world_is_held() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(0.6)
	main.set_paused(true)
	var held_at: float = encounter.clock_progress()
	await wait_seconds(1.0)
	assert_eq(encounter.clock_progress(), held_at, "the pause holds it")
	main.set_paused(false)
	(main.find_child("WorldHold") as WorldHold).set_held(WorldHold.TALK, true)
	await wait_seconds(0.6)
	assert_eq(encounter.clock_progress(), held_at, "and a conversation")
	(main.find_child("WorldHold") as WorldHold).set_held(WorldHold.TALK, false)
	await wait_seconds(0.4)
	assert_gt(encounter.clock_progress(), held_at, "and it runs on after")


func test_the_clock_stops_while_alvar_is_down() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(0.4)
	main.player.take_hit(Arena.LETHAL)
	var at: float = encounter.clock_progress()
	await wait_seconds(0.8)
	assert_eq(encounter.clock_progress(), at)


func test_a_clock_run_out_wins_the_fight_with_enemies_standing() -> void:
	await _boot()
	watch_signals(encounter)
	encounter.wake(NAMES)
	_hold_them_off()
	var zahra: Unit = main.party[1]
	zahra.take_hit(Arena.LETHAL)
	await wait_seconds(3.3)
	assert_true(encounter.is_won())
	assert_signal_emit_count(encounter, "fight_won", 1)
	assert_signal_emitted_with_parameters(encounter, "fight_won", [Encounter.WON_BY_CLOCK])
	assert_eq(encounter.clock_progress(), 1.0)
	assert_true(encounter.is_cleared(), "the fight is over")
	assert_eq(encounter.remaining().size(), 2, "they still stand")
	for enemy: Unit in encounter.remaining():
		assert_false((enemy.get_node("Brain") as CombatBrain).enabled, "stood down")
		assert_null(enemy.attack_target())
	assert_false(main.fight_is_on())
	assert_true(zahra.is_alive(), "the fallen rise as after any fight won")
	await wait_seconds(0.5)
	assert_signal_emit_count(encounter, "fight_won", 1, "once")


func test_the_centres_fall_wins_it_first() -> void:
	await _boot()
	watch_signals(encounter)
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(0.5)
	encounter.enemy_named(&"EnemySpawnCentre").take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_true(encounter.is_won())
	assert_signal_emitted_with_parameters(encounter, "fight_won", [Encounter.WON_BY_CENTRE])
	assert_lt(encounter.clock_progress(), 0.5, "the clock had not run out")
	assert_eq(encounter.remaining().size(), 1)
	await wait_seconds(3.0)
	assert_signal_emit_count(encounter, "fight_won", 1, "the clock does not end it again")


func test_the_centre_falling_as_the_clock_runs_out_ends_it_once() -> void:
	await _boot()
	watch_signals(encounter)
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_until(func() -> bool: return encounter.clock_progress() > 0.985, 4.0)
	# The same tick: the clock's last step and the blow.
	encounter._clock_run = encounter.room_clock()
	encounter.enemy_named(&"EnemySpawnCentre").take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	assert_signal_emit_count(encounter, "fight_won", 1)
	assert_signal_emitted_with_parameters(encounter, "fight_won", [Encounter.WON_BY_CENTRE])
	assert_signal_emit_count(encounter, "cleared", 1)


func test_the_scene_sends_the_rest_away_by_a_mark() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_until(func() -> bool: return encounter.is_won(), 4.0)
	(main.find_child("SceneRunner", true, false) as SceneRunner).withdraw_remaining("Mark_Withdraw")
	assert_eq(encounter.remaining().size(), 0, "out of the fight at once")
	await wait_physics_frames(10)
	for unit: Node in main.find_child("Units").get_children():
		if unit is Unit and not (unit as Unit).member_id.is_empty():
			continue
		assert_eq((unit as Unit).current_order(), Unit.Order.MOVE, "%s walks off" % unit.name)


func test_the_scene_fells_the_rest() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_until(func() -> bool: return encounter.is_won(), 4.0)
	(main.find_child("SceneRunner", true, false) as SceneRunner).fell_remaining()
	assert_eq(encounter.enemies_alive(), 0)
	assert_eq(encounter.remaining().size(), 0)


func test_the_rooms_stone_glows_with_the_clock() -> void:
	await _boot()
	var stone: MeshInstance3D = main.room.find_child("SealStone")
	var glow: FightClockGlow = main.room.find_child("SealGlow")
	var material := stone.get_active_material(0) as StandardMaterial3D
	await wait_process_frames(2)
	assert_eq(glow.shown_progress(), 0.0)
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(1.5)
	material = stone.get_active_material(0) as StandardMaterial3D
	assert_almost_eq(material.emission_energy_multiplier, glow.energy * encounter.clock_progress(), 0.3)
	assert_true(material.emission_enabled, "the kit's own emission, no other shader")


func test_the_clock_is_saved_nowhere_and_a_reload_restarts_it() -> void:
	await _boot(true)
	_hold_them_off()
	await wait_seconds(1.2)
	assert_gt(encounter.clock_progress(), 0.25, "a fight on from a reload is live at once")
	var saved: Dictionary = main.state.to_dict()
	assert_false(JSON.stringify(saved).contains("clock"), "nothing of it in the save")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	_hold_them_off()
	assert_lt(encounter.clock_progress(), 0.1, "the fight and its clock begin again")
	assert_false(encounter.is_won())


func test_a_room_without_a_clock_has_none() -> void:
	await _boot()
	main.enter_room(&"vault")
	await wait_physics_frames(3)
	assert_false(encounter.has_clock())
	assert_eq(encounter.clock_progress(), 0.0)
