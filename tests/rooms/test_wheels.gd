# tests/rooms/test_wheels.gd
extends GutTest
## A lock of wheels (`WheelLock`, `Wheel`): turned in its order each holds turned and the last opens
## it; out of order the turner loses `bite` Blood (never health; nothing with none), every wheel turns
## back and a wrong try is counted; it can always be opened. The state is kept at once and comes back
## after a reload; a conversation reads it; no wheel turns with an enemy awake upon the one turning;
## the pointer says "Turn the wheel". In the test room (`CaveBench`: Goth, Moor, Castile, in that order).

const ORDER: Array[StringName] = [&"goth", &"moor", &"castile"]
const LOCK: StringName = &"cave_bench_wheels"

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


func _state() -> GameState:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	return state


func _boot(state: GameState = _state(), configure: Callable = Callable()) -> void:
	main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(configure)})
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)


func _lock() -> WheelLock:
	return main.room.get_node("Wheels") as WheelLock


func _wheel(wheel_id: StringName) -> Wheel:
	return _lock().wheel(wheel_id)


## `by` (Álvar by default) turns the wheel `wheel_id` where he stands, as a use.
func _turn(wheel_id: StringName, by: Unit = null) -> void:
	var who: Unit = by if by != null else main.player
	who.global_position = _wheel(wheel_id).global_position + Vector3(0, 0, 1.2)
	_wheel(wheel_id).use(who)
	await wait_physics_frames(1)


## What turning `sequence` from a shut lock with nothing turned leaves: the ids turned and the wrong
## tries, by the rule.
static func _expected(sequence: Array[StringName]) -> Array:
	var done: Array[StringName] = []
	var wrong: int = 0
	for wheel_id: StringName in sequence:
		if done.size() == ORDER.size() or done.has(wheel_id):
			continue
		if ORDER[done.size()] == wheel_id:
			done.append(wheel_id)
		else:
			done.clear()
			wrong += 1
	return [done, wrong]


func test_every_order_of_turning_does_what_the_rule_says_and_can_still_be_opened() -> void:
	var orders: Array = [
		[&"goth", &"moor", &"castile"], [&"goth", &"castile", &"moor"], [&"moor", &"goth", &"castile"],
		[&"moor", &"castile", &"goth"], [&"castile", &"goth", &"moor"], [&"castile", &"moor", &"goth"],
	]
	await _boot()
	for sequence: Array in orders:
		var turned: Array[StringName] = []
		turned.assign(sequence)
		main.state = _state()
		main.enter_room(CaveBench.ROOM_ID)
		await wait_physics_frames(3)
		main.player.stats.blood = 100
		for wheel_id: StringName in turned:
			await _turn(wheel_id)
		var expected: Array = _expected(turned)
		assert_eq(_lock().turned_ids(), expected[0], "after %s" % [turned])
		assert_eq(_lock().wrong_tries(), expected[1], "wrong tries after %s" % [turned])
		assert_eq(main.player.stats.blood, 100 - 15 * expected[1], "bitten for each wrong try")
		assert_eq(_lock().is_open(), turned == ORDER)
		for wheel_id: StringName in ORDER:
			assert_eq(_wheel(wheel_id).is_turned(), _lock().is_open() or _lock().turned_ids().has(wheel_id))
		# Whatever came before, the right order opens it.
		for wheel_id: StringName in ORDER:
			if not _lock().turned_ids().has(wheel_id) and not _lock().is_open():
				await _turn(wheel_id)
		if not _lock().is_open():
			for wheel_id: StringName in ORDER:
				await _turn(wheel_id)
		assert_true(_lock().is_open(), "opened at last after %s" % [turned])
		assert_true(main.state.has_flag(WheelLock.open_flag(LOCK)))


func test_the_bite_takes_blood_never_health_and_nothing_from_one_with_none() -> void:
	await _boot()
	var zahra: Unit = main.party[1]
	zahra.stats.blood = 40
	var health: int = zahra.stats.health
	watch_signals(_lock())
	await _turn(&"moor", zahra)
	assert_eq(zahra.stats.blood, 25, "a companion's Blood pays the bite")
	assert_eq(zahra.stats.health, health)
	assert_signal_emitted_with_parameters(_lock(), "turned_wrong", [_wheel(&"moor"), zahra, 15])
	zahra.stats.blood = 6
	await _turn(&"castile", zahra)
	assert_eq(zahra.stats.blood, 0, "what she had")
	await _turn(&"moor", zahra)
	assert_eq(zahra.stats.blood, 0, "nothing from one with none")
	assert_eq(zahra.stats.health, health, "never health")
	assert_eq(_lock().wrong_tries(), 3)


func test_a_mortal_turner_loses_nothing() -> void:
	await _boot()
	main.player.mortal = true
	await _turn(&"castile")
	assert_eq(main.player.stats.blood, 0)
	assert_eq(_lock().wrong_tries(), 1)


func test_no_wheel_turns_with_an_enemy_awake_upon_the_turner_and_a_notice_says_so() -> void:
	await _boot(_state(), func(bench: Room) -> void: bench.spawn_kinds = {&"EnemySpawnGuard1": &"crusader"})
	var enemy: Unit = main.enemies[0]
	main.player.global_position = _wheel(&"goth").global_position + Vector3(0, 0, 1.2)
	enemy.global_position = main.player.global_position + Vector3(2, 0, 0)
	await wait_physics_frames(2)
	assert_false(_lock().turn(_wheel(&"goth"), main.player))
	assert_eq(_lock().turned_ids(), [] as Array[StringName])
	assert_eq(main.hud.notice(), Travel.FIGHT_TEXT)
	enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_true(_lock().turn(_wheel(&"goth"), main.player), "once the fight is over")


## The state after zero, one and two right turns, and after wrong ones, comes back on a reload.
func test_the_lock_comes_back_as_it_was_after_a_reload() -> void:
	await _boot()
	main.player.stats.blood = 100
	for right: int in 3:
		main.reload_checkpoint()
		await wait_physics_frames(3)
		assert_eq(_lock().turned_ids(), ORDER.slice(0, right), "after %d right turns" % right)
		var stored: GameState = main.store.load_state()
		for wheel_id: StringName in ORDER:
			assert_eq(stored.has_flag(WheelLock.turned_flag(LOCK, wheel_id)), ORDER.slice(0, right).has(wheel_id),
					"the stored save after %d right turns: %s" % [right, wheel_id])
		for wheel_id: StringName in ORDER.slice(0, right):
			assert_true(_wheel(wheel_id).is_turned(), "%s shows turned" % wheel_id)
		if right < 2:
			await _turn(ORDER[right])
	main.state = _state()
	main.enter_room(CaveBench.ROOM_ID)
	await wait_physics_frames(3)
	await _turn(&"goth")
	await _turn(&"castile")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(_lock().turned_ids(), [] as Array[StringName], "a wrong turn turned them back")
	assert_eq(_lock().wrong_tries(), 1)
	var saved: GameState = main.store.load_state()
	assert_eq(saved.count(WheelLock.wrong_key(LOCK)), 1, "the count is in the save")


func test_a_conversation_reads_the_count_and_the_wheels() -> void:
	await _boot()
	await _turn(&"goth")
	await _turn(&"castile")
	await _turn(&"goth")
	var hooks := StoryHooks.new(main.state, func() -> Unit: return main.player)
	assert_eq(hooks.count("cave_bench_wheels_wrong"), 1)
	assert_true(hooks.has_flag("cave_bench_wheels_turned_goth"))
	assert_false(hooks.has_flag("cave_bench_wheels_turned_moor"))
	assert_false(hooks.has_flag("cave_bench_wheels_open"))


func test_a_click_on_a_wheel_says_turn_the_wheel_and_sends_whoever_is_selected() -> void:
	await _boot()
	var zahra: Unit = main.party[1]
	main.select(zahra)
	await wait_physics_frames(2)
	main.rig.snap_to_target()
	var at: Vector2 = main.rig.camera().unproject_position(_wheel(&"goth").global_position + Vector3.UP * 0.8)
	main.input.point_at(at)
	await wait_process_frames(2)
	assert_eq(main.hud.fight_marks().hover_text(), "Turn the wheel")
	var intent: ClickIntent = main.input.intent_at(at)
	assert_eq(intent.action, ClickIntent.Action.USE)
	assert_eq(intent.user, zahra)
	TranslationServer.set_locale("es")
	await wait_process_frames(2)
	assert_eq(main.hud.fight_marks().hover_text(), "Girar la rueda")
	TranslationServer.set_locale("en")
	main.input.click_at(at)
	await wait_seconds(3.0)
	assert_eq(_lock().turned_ids(), [&"goth"] as Array[StringName], "she walked up and turned it")


func test_a_turned_wheel_and_an_open_lock_cannot_be_used() -> void:
	await _boot()
	await _turn(&"goth")
	assert_false(_wheel(&"goth").can_be_used_by(main.player))
	assert_true(_wheel(&"moor").can_be_used_by(main.player))
	await _turn(&"moor")
	await _turn(&"castile")
	for wheel_id: StringName in ORDER:
		assert_false(_wheel(wheel_id).can_be_used_by(main.player))


func test_leaving_the_room_and_coming_back_keeps_the_wheels() -> void:
	await _boot()
	await _turn(&"goth")
	await _turn(&"castile")
	await _turn(&"goth")
	main.enter_room(&"haven", &"from_vault")
	await wait_physics_frames(3)
	main.enter_room(CaveBench.ROOM_ID)
	await wait_physics_frames(3)
	assert_eq(_lock().turned_ids(), [&"goth"] as Array[StringName])
	assert_true(_wheel(&"goth").is_turned())
	assert_eq(_lock().wrong_tries(), 1)


## Ruling: a wrong wheel's bite never starts the Fury; the next ordinary spend behaves as usual.
func test_the_bite_never_starts_the_fury() -> void:
	await _boot()
	main.player.stats.blood = 20
	var zahra: Unit = main.party[1]
	var gonzalo: Unit = main.party[2]
	var healths: Array[int] = [zahra.stats.health, gonzalo.stats.health]
	await _turn(&"moor")
	assert_eq(main.player.stats.blood, 5)
	assert_false(main.player.is_in_fury(), "no Fury from the bite")
	await wait_seconds(1.0)
	assert_eq([zahra.stats.health, gonzalo.stats.health], healths, "the companions untouched")
	# Below the line already, an ordinary spend starts no Fury either, as ever; from above it does.
	main.player.stats.spend_blood(2)
	assert_false(main.player.is_in_fury())
	main.player.stats.gain_blood(30)
	main.player.stats.spend_blood(30)
	assert_true(main.player.is_in_fury(), "an ordinary spend across the line still does")


## A lock with no id of its own takes its room's, however deep it is set in the room.
func test_a_lock_nested_deep_in_its_room_takes_the_rooms_id() -> void:
	var room := Room.new()
	room.room_id = &"hall"
	var holder := Node3D.new()
	var lock := WheelLock.new()
	lock.name = &"Wheels"
	holder.add_child(lock)
	room.add_child(holder)
	assert_eq(lock.id(), &"hall_wheels")
	room.free()


func test_no_wheel_turns_during_a_scripted_fight() -> void:
	await _boot(_state(), func(bench: Room) -> void: bench.staged_spawns = [&"EnemySpawnGuard1"] as Array[StringName])
	var encounter := main.find_child("Encounter") as Encounter
	encounter.begin_scripted_fight([&"EnemySpawnGuard1"] as Array[StringName], 30.0)
	assert_true(encounter.is_scripted_fight_on())
	main.player.global_position = _wheel(&"goth").global_position + Vector3(0, 0, 1.2)
	await wait_physics_frames(1)
	assert_false(_lock().turn(_wheel(&"goth"), main.player))
	assert_eq(main.hud.notice(), Travel.NO_WAY_TEXT)


## A wheel shows that it is turned by more than its turning part: what it names in `shown_turned` (the
## glow in its seat) is drawn exactly while it is turned.
func test_what_a_wheel_shows_when_turned_is_drawn_only_then() -> void:
	var wheel := Wheel.new()
	var glow := Node3D.new()
	wheel.add_child(glow)
	wheel.shown_turned = glow
	add_child_autofree(wheel)
	wheel.show_turned(false)
	assert_false(glow.visible, "not turned: hidden")
	wheel.show_turned(true)
	assert_true(glow.visible, "turned: drawn")
	wheel.show_turned(false)
	assert_false(glow.visible)
