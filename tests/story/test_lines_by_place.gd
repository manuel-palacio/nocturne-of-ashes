# tests/story/test_lines_by_place.gd
extends GutTest
## Lines by place (`PlaceLine`, `ChapterScript.say_by_place()`), for any room of any chapter: here a
## script of the Fragua's in the test room (`CaveBench`). A line is said when the leader comes to its
## mark with the world quiet, once; never during a fight; not again after a reload once said, and
## still to come after one if it was not; by any route across a line that cannot be gone round; after
## what it needs; and a room's lines in their order.

const TALK: Resource = preload("res://tests/fixtures/test_place_lines.dialogue")

var main: Main
var lines: Lines


## A script of the Fragua's that says its lines by place in the test room, and does nothing else.
class Lines extends ChapterScript:
	func tick(state_now: GameState, room_now: Room, _delta: float) -> void:
		say_by_place(state_now, room_now)


func after_each() -> void:
	Story.finish(main)
	main = null


func _boot(declare: Callable, configure: Callable = Callable()) -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(configure)})
	await wait_physics_frames(3)
	lines = Lines.new()
	lines.rooms = [CaveBench.ROOM_ID]
	declare.call(lines)
	main.add_child(lines)
	lines.setup(Chapters.FRAGUA, main._context)
	await VaultFight.settle(self, main)


static func _line(mark: String, cue: String, said: StringName) -> PlaceLine:
	return PlaceLine.at(CaveBench.ROOM_ID, mark, TALK, cue, said)


static func _two_lines(script: Lines) -> void:
	script.place_lines = [_line("Mark_Line1", "first", &"said_first"), _line("Mark_Line2", "second", &"said_second")]


## Puts the leader at `at` and gives the script a few ticks.
func _stand(at: Vector3) -> void:
	main.player.global_position = at
	await wait_physics_frames(4)


func _talk_through() -> void:
	var guard: int = 0
	while main.is_talking() and guard < 40:
		guard += 1
		main.dialogue.advance()
		await wait_physics_frames(2)


func _mark(mark_name: String) -> Vector3:
	return (main.room.get_node(mark_name) as Node3D).global_position


func test_a_line_is_said_at_its_mark_once() -> void:
	await _boot(_two_lines)
	await _stand(Vector3(-12, 0, -2))
	assert_false(main.is_talking(), "not yet at the mark")
	await _stand(_mark("Mark_Line1"))
	assert_true(main.is_talking(), "said at the mark")
	await _talk_through()
	assert_true(main.state.has_flag(&"said_first"))
	await _stand(Vector3(-12, 0, -2))
	await _stand(_mark("Mark_Line1"))
	assert_false(main.is_talking(), "once")


func test_a_rooms_lines_come_in_their_order() -> void:
	await _boot(_two_lines)
	await _stand(_mark("Mark_Line2"))
	assert_false(main.is_talking(), "the second waits for the first")
	await _stand(_mark("Mark_Line1"))
	await _talk_through()
	await _stand(_mark("Mark_Line2"))
	assert_true(main.is_talking(), "then it comes")


func test_never_during_a_fight() -> void:
	await _boot(_two_lines, func(bench: Room) -> void: bench.spawn_kinds = {&"EnemySpawnGuard1": &"crusader"})
	var enemy: Unit = main.enemies[0]
	enemy.global_position = _mark("Mark_Line1") + Vector3(3, 0, 0)
	await _stand(_mark("Mark_Line1"))
	assert_false(main.is_talking(), "an enemy awake near him")
	enemy.global_position = Vector3(13, 0, 8)
	enemy.order_attack(main.party[1])
	await wait_physics_frames(4)
	assert_false(main.is_talking(), "an enemy attacking anyone, far off")
	enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(4)
	assert_true(main.is_talking(), "said once the fight is over")


func test_a_line_said_is_not_said_again_after_a_reload_and_one_not_said_still_comes() -> void:
	await _boot(_two_lines)
	await _stand(_mark("Mark_Line1"))
	await _talk_through()
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_true(main.state.has_flag(&"said_first"), "kept in the save")
	await _stand(_mark("Mark_Line1"))
	assert_false(main.is_talking())
	await _stand(_mark("Mark_Line2"))
	assert_true(main.is_talking(), "the one not said comes after the reload")
	# Cut short by a reload, it is said again.
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_false(main.state.has_flag(&"said_second"))
	await _stand(_mark("Mark_Line2"))
	assert_true(main.is_talking(), "said again, not having ended")


func test_a_line_across_the_way_is_said_by_any_route() -> void:
	var across: Callable = func(script: Lines) -> void:
		var line: PlaceLine = _line("Mark_Line2", "beyond", &"said_beyond")
		line.past = Vector3.RIGHT
		script.place_lines = [line]
	for side: float in [-8.0, 8.0]:
		await _boot(across)
		await _stand(Vector3(-7, 0, side))
		assert_false(main.is_talking(), "before the line, at z %s" % side)
		await _stand(Vector3(-4, 0, side))
		assert_true(main.is_talking(), "past it, at z %s" % side)
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)


func test_a_line_waits_for_what_it_needs() -> void:
	await _boot(func(script: Lines) -> void:
		var line: PlaceLine = _line("Mark_Line1", "first", &"said_first")
		line.needs_flags = [&"some_deed"]
		line.near = &"zahra"
		line.near_radius = 4.0
		script.place_lines = [line])
	main.party[1].global_position = _mark("Mark_Line1") + Vector3(2, 0, 0)
	await _stand(_mark("Mark_Line1"))
	assert_false(main.is_talking(), "the deed not done")
	main.state.set_flag(&"some_deed")
	main.party[1].global_position = _mark("Mark_Line1") + Vector3(6, 0, 0)
	main.party[1].get_node("Brain").enabled = false
	await _stand(_mark("Mark_Line1"))
	assert_false(main.is_talking(), "Zahra not near")
	main.party[1].global_position = _mark("Mark_Line1") + Vector3(2, 0, 0)
	await wait_physics_frames(4)
	assert_true(main.is_talking())


## An archer shooting from 13 m (beyond the line's quiet radius, within his range) is a fight: the line
## waits.
func test_a_line_waits_while_an_archer_shoots_from_beyond_its_quiet_radius() -> void:
	await _boot(_two_lines, func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman"}
			bench.spawn_unless = {&"EnemySpawnArcher2": &"never_here", &"EnemySpawnGuard1": &"never_here"})
	main.state.set_flag(&"never_here")
	main.enter_room(CaveBench.ROOM_ID)
	await wait_physics_frames(3)
	var archer: Unit = main.enemies[0]
	main.player.health_floor = 1
	archer.global_position = _mark("Mark_Line1") + Vector3(13, 0, 0)
	(archer.get_node("Brain") as CombatBrain).alerted = true
	(archer.get_node("Brain") as CombatBrain).enabled = true
	await wait_seconds(0.5)
	assert_true((main.find_child("Encounter") as Encounter).fight_is_on(), "he is shooting at them")
	await _stand(_mark("Mark_Line1"))
	await wait_seconds(1.5)
	assert_false(main.is_talking(), "not under fire")
