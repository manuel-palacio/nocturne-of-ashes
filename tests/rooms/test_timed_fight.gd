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


## A chapter script owning the test room that notes each room begun already won.
class WonListener extends ChapterScript:
	var begun_won: int = 0

	func room_begins_won(_room_entered: Room, _state_now: GameState) -> void:
		begun_won += 1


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


## The clock runs through a member's Fury: the fight is live, nothing holds the world.
func test_the_clock_runs_through_a_members_fury() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	var zahra: Unit = main.party[1]
	zahra.stats.spend_blood(zahra.stats.blood - 2)
	assert_true(zahra.is_in_fury(), "Zahra in the Fury")
	var before: float = encounter.clock_progress()
	await wait_seconds(1.0)
	assert_gt(encounter.clock_progress(), before + 0.2, "the clock ran on")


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


## A blow wound up as the clock runs out never lands: the win drops it (`MeleeAttack.cancel()`), so
## nobody falls after the fight is over.
func test_a_blow_wound_up_as_the_clock_runs_out_never_lands() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	var zahra: Unit = main.party[1]
	var centre: Unit = encounter.enemy_named(&"EnemySpawnCentre")
	var melee := centre.get_node("Melee") as MeleeAttack
	melee.windup = 0.6
	centre.global_position = zahra.global_position + Vector3(0.8, 0, 0)
	zahra.stats.health = 1
	main.player.health_floor = 0
	encounter._clock_run = encounter.room_clock() - 0.1
	await wait_physics_frames(1)
	melee._cooldown_left = 0.0
	melee.try_hit(zahra)
	assert_true(melee.is_winding(), "her blow is wound up")
	await wait_until(func() -> bool: return encounter.is_won(), 1.0)
	assert_true(encounter.is_won(), "won by the clock mid-wind-up")
	assert_false(melee.is_winding(), "the blow is dropped at the win")
	watch_signals(melee)
	await wait_seconds(1.0)
	assert_signal_not_emitted(melee, "hit", "no blow lands after the win")
	assert_true(zahra.is_alive(), "nobody falls")
	assert_gte(zahra.stats.health, 1, "untouched (she may mend, never lose)")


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
	assert_lt(encounter._clock_run, encounter.room_clock() * 0.5, "the clock had not run out")
	assert_eq(encounter.clock_progress(), 1.0, "a won fight reads its clock full")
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


## Won by its centre's fall before the clock ran out, the stone's glow fills to full; a reload of the won
## room shows it full at once.
func test_a_win_completes_the_stones_glow_and_a_won_room_shows_it_full() -> void:
	await _boot()
	var glow: FightClockGlow = main.room.find_child("SealGlow")
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(0.6)
	assert_lt(glow.shown_progress(), 0.5, "part-filled")
	encounter.enemy_named(&"EnemySpawnCentre").take_hit(Arena.LETHAL)
	await wait_seconds(glow.fill_time + 0.3)
	assert_eq(glow.shown_progress(), 1.0, "filled at the win")
	main.reload_checkpoint()
	await wait_process_frames(3)
	glow = main.room.find_child("SealGlow")
	assert_eq(glow.shown_progress(), 1.0, "a won room shows it full")


## A clock fight won says no quiet line of its own (the scene speaks).
func test_a_clock_win_shows_no_quiet_line() -> void:
	await _boot()
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_seconds(3.3)
	assert_true(encounter.is_won())
	assert_false((main.hud.find_child("ClearedLabel", true, false) as Control).visible, "no quiet line")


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


## The test room, remembering who fell or not.
func _room_that_remembers(remembers: bool) -> PackedScene:
	var room: Room = ROOM.instantiate()
	room.remembers_fallen = remembers
	var scene := PackedScene.new()
	scene.pack(room)
	room.free()
	return scene


## A fight won, then a reload (a page closed after the win): the room begins won, nobody stands in it,
## its clock shows run out, and the chapter script is asked to play what follows the win; by the clock
## and by the centre's fall, in a room that remembers who fell and in one that does not.
func test_a_reload_after_a_win_finds_the_fight_won_and_asks_the_script_for_what_follows() -> void:
	for remembers: bool in [false, true]:
		for by_centre: bool in [false, true]:
			var state := GameState.fragua_beginning()
			state.join(&"zahra")
			state.room = &"lock_test"
			main = Story.boot(self, state, false, {&"lock_test": _room_that_remembers(remembers)})
			await wait_physics_frames(5)
			encounter = main.find_child("Encounter") as Encounter
			var listener: WonListener = autofree(WonListener.new())
			listener.chapter = Chapters.FRAGUA
			listener.rooms = [&"lock_test"] as Array[StringName]
			var kept: ChapterScript = main._scripts[Chapters.FRAGUA]
			main._scripts[Chapters.FRAGUA] = listener
			encounter.wake(NAMES)
			main.checkpoint()
			_hold_them_off()
			if by_centre:
				encounter.centre().take_hit(99999, main.player, true)
			else:
				encounter._clock_run = encounter.room_clock() - 0.05
			await wait_seconds(0.4)
			var what: String = "%s, %s" % ["remembering" if remembers else "forgetting", "centre" if by_centre else "clock"]
			assert_true(encounter.is_won(), "%s: won" % what)
			assert_true(main.state.has_flag(Encounter.won_flag(&"lock_test")), "%s: the win kept" % what)
			main.reload_checkpoint()
			await wait_physics_frames(5)
			assert_true(encounter.is_won(), "%s: won after the reload" % what)
			assert_eq(encounter.clock_progress(), 1.0, "%s: a room begun won reads its clock full" % what)
			assert_eq(encounter.enemies.size(), 0, "%s: nobody stands there again" % what)
			assert_false(main.fight_is_on(), "%s: no fight" % what)
			assert_eq(listener.begun_won, 1, "%s: the script asked for what follows, once" % what)
			main._scripts[Chapters.FRAGUA] = kept
			Story.finish(main)
			main.queue_free()
			main = null
			await wait_physics_frames(3)


## While a fight with a clock is on (woken and not won), no door leads away: the first lock's stair is
## refused with a notice, in both languages; once the fight is won the clock refuses it no more (the
## first lock's stair is the story's to open after that).
func test_the_way_out_is_refused_while_the_clock_fight_is_on() -> void:
	var state := CaveWay.quiet(PageBoot.haven_finished())
	state.set_flag(&"vault_cleared")
	state.room = &"first_lock"
	state.entry = Room.START
	# The room's own rules alone: no chapter script plays it (the Fragua's would bring Elena and play the
	# collapse once the fight is won; `test_last_lock.gd` refuses the stair with the story on).
	state.chapter = Chapters.QUARTER
	for marker: StringName in [&"EnemySpawnSancha", &"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnForged3",
			&"EnemySpawnForged4"]:
		state.set_flag(Encounter.woken_flag(&"first_lock", marker))
	main = Story.boot(self, state)
	await wait_physics_frames(5)
	encounter = main.find_child("Encounter") as Encounter
	for enemy: Unit in encounter.enemies:
		(enemy.get_node("Brain") as CombatBrain).enabled = false
		enemy.global_position = Vector3(6, 0, -4)
	var door := main.room.find_child("BackDoor", true, false) as Door
	main.player.global_position = door.global_position + Vector3(0, 0, -1.0)
	await wait_physics_frames(2)
	door.use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), "Not now. Elena is at the well.", "the room's own words")
	assert_eq(main.room.room_id, &"first_lock", "the party stays")
	TranslationServer.set_locale("es")
	assert_eq(TranslationServer.translate(main.room.clock_text), "Ahora no. Elena está junto al pozo.")
	TranslationServer.set_locale("en")
	encounter._clock_run = encounter.room_clock()
	await wait_physics_frames(3)
	assert_true(encounter.is_won())
	# The clock no longer refuses it; this stair is the story's, barred until the collapse has played.
	door.use(main.player)
	await wait_physics_frames(6)
	assert_eq(main.room.room_id, &"first_lock", "the story's stair, still barred once won")
	assert_eq(main.hud.notice(), door.locked_text_for(main.state), "the door's own bar now, not the clock's")
	main.state.set_flag(LastLock.COLLAPSED)
	door.use(main.player)
	await wait_physics_frames(6)
	assert_eq(main.room.room_id, &"hall_of_locks", "up the stair once the clock fight is won and nothing else bars it")


## In a fight with a named centre the camera leans toward her while the fight is live, and not before
## it, nor once she is down (`Encounter.lean_point()`, `CameraRig.lean_toward`).
func test_the_camera_leans_toward_the_centre_only_while_her_fight_is_live() -> void:
	await _boot()
	assert_null(encounter.lean_point(), "waiting for the story: nothing to lean toward")
	encounter.wake(NAMES)
	_hold_them_off()
	await wait_physics_frames(3)
	var centre: Unit = encounter.enemy_named(&"EnemySpawnCentre")
	assert_eq(encounter.lean_point(), centre.global_position, "her place while the fight is live")
	assert_true(main.rig.lean_toward.is_valid(), "the camera reads it")
	await wait_seconds(1.5)
	var toward: Vector3 = centre.global_position - main.rig.target.global_position
	toward.y = 0.0
	assert_gt(main.rig.lean().dot(toward.normalized()), 0.2, "leaning toward her")
	centre.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_null(encounter.lean_point(), "off once she is down")
	await wait_seconds(3.0)
	assert_lt(main.rig.lean().length(), 0.05, "eased back")


## A room's fight without a named centre (every other room) never leans the camera: its focus is the
## selected member's, as before.
func test_a_fight_without_a_centre_never_leans_the_camera() -> void:
	await _boot()
	main.enter_room(&"vault")
	await wait_physics_frames(3)
	for enemy: Unit in encounter.enemies:
		encounter.wake([StringName(enemy.name)])
	for step: int in 60:
		await wait_physics_frames(1)
		assert_null(encounter.lean_point())
		assert_eq(main.rig.lean(), Vector3.ZERO)
	for room_id: StringName in Main.ROOMS:
		if room_id == &"first_lock":
			continue
		var room: Room = Main.room_scene(room_id).instantiate()
		assert_eq(room.fight_centre, &"", "%s has no named centre: its camera is as before" % room_id)
		room.free()
