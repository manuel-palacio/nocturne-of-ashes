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
	## While true it is busy with other moments and does not say lines.
	var busy: bool = false

	func tick(state_now: GameState, room_now: Room, _delta: float) -> void:
		if not busy:
			say_by_place(state_now, room_now)


func after_each() -> void:
	Story.finish(main)
	main = null


func _boot(declare: Callable, configure: Callable = Callable(), following: bool = false) -> void:
	var state: GameState = PageBoot.haven_finished()
	if following:
		state.follow(&"elena")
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


## Lines declared with `past` hold the ones after them: their order is kept.
func test_lines_across_the_way_come_in_their_order() -> void:
	await _boot(func(script: Lines) -> void:
		var first: PlaceLine = _line("Mark_Line1", "first", &"said_first")
		first.past = Vector3.RIGHT
		var second: PlaceLine = _line("Mark_Line2", "second", &"said_second")
		second.past = Vector3.RIGHT
		script.place_lines = [first, second])
	# Past both marks at once: the first is said first, then the second.
	var heard: Array[String] = []
	main.dialogue.line_shown.connect(func(_speaker: String, text: String, _choices: Array[String]) -> void:
		heard.append(text))
	await _stand(Vector3(-4, 0, 0))
	assert_true(main.is_talking())
	for round: int in 2:
		await _talk_through()
		await wait_until(func() -> bool: return main.is_talking() or main.state.has_flag(&"said_second"), 3.0)
	assert_eq(heard, ["Here is the first place.", "And here the second."] as Array[String])


## A radius line never holds the ones after it.
func test_a_radius_line_not_reached_holds_nothing() -> void:
	await _boot(func(script: Lines) -> void:
		var beyond: PlaceLine = _line("Mark_Line2", "beyond", &"said_beyond")
		beyond.past = Vector3.RIGHT
		script.place_lines = [_line("Mark_Line1", "first", &"said_first"), beyond])
	await _stand(Vector3(-4, 0, -8))
	assert_true(main.is_talking(), "the line across the way, the radius line before it unreached")
	assert_eq(main.dialogue.line_text(), "Past the line now.")


## A radius line that falls due after the leader has passed its mark is said at the next quiet moment,
## wherever he is.
func test_a_radius_line_due_after_its_mark_was_passed_is_said_wherever_he_is() -> void:
	await _boot(func(script: Lines) -> void:
		var line: PlaceLine = _line("Mark_Line1", "first", &"said_first")
		line.needs_flags = [&"some_deed"]
		script.place_lines = [line])
	await _stand(_mark("Mark_Line1"))
	assert_false(main.is_talking(), "not due yet")
	await _stand(Vector3(-13, 0, -9))
	main.state.set_flag(&"some_deed")
	await wait_physics_frames(4)
	assert_true(main.is_talking(), "said where he is")


func test_a_radius_line_never_reached_waits_for_its_mark() -> void:
	await _boot(func(script: Lines) -> void:
		script.place_lines = [_line("Mark_Line1", "first", &"said_first")])
	await _stand(Vector3(-13, 0, -9))
	assert_false(main.is_talking())
	await _stand(_mark("Mark_Line1"))
	assert_true(main.is_talking())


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


## A line across the way is said too when a companion of the party has gone past it with the leader
## near (within `ChapterScript.PAST_WITH_LEADER`), as a player who walks a companion ahead and follows
## behind; not when the leader is far off; and a follower walking with the party, who is no member of it,
## does not take its place.
func test_a_line_across_the_way_is_said_when_a_companion_passes_it_with_the_leader_near() -> void:
	var across: Callable = func(script: Lines) -> void:
		var line: PlaceLine = _line("Mark_Line2", "beyond", &"said_beyond")
		line.past = Vector3.RIGHT
		script.place_lines = [line]
	for case: String in ["near", "far", "follower"]:
		await _boot(across, Callable(), case == "follower")
		var mark: Vector3 = _mark("Mark_Line2")
		var behind: float = 3.0 if case != "far" else ChapterScript.PAST_WITH_LEADER + 3.0
		for member: Unit in main.party:
			if member != main.player:
				(member.get_node("Brain") as CombatBrain).enabled = false
				# Past the line, or, with a follower ahead, behind the leader.
				member.global_position = Vector3(mark.x + 1.5, 0, 0) if case != "follower" else Vector3(mark.x - behind - 1.0, 0, 1.0)
		if case == "follower":
			assert_eq(main.followers().size(), 1, "a follower")
			var elena: Follower = main.followers()[0]
			(elena.get_node("Brain") as CombatBrain).enabled = false
			elena.global_position = Vector3(mark.x + 1.5, 0, 0)
		await _stand(Vector3(mark.x - behind, 0, 0))
		await wait_physics_frames(4)
		assert_eq(main.is_talking(), case == "near", "%s: said only with a companion past and the leader near" % case)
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


## An archer awake and alerted who sees nobody and has nowhere to see them from holds no fight: the
## line comes.
func test_a_line_is_said_while_an_archer_holds_with_no_line() -> void:
	await _boot(func(script: Lines) -> void:
		var line: PlaceLine = _line("Mark_Line1", "first", &"said_first")
		line.radius = 0.5
		script.place_lines = [line], func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman"}
			bench.spawn_unless = {&"EnemySpawnArcher2": &"never_here", &"EnemySpawnGuard1": &"never_here"})
	main.state.set_flag(&"never_here")
	main.enter_room(CaveBench.ROOM_ID)
	await wait_physics_frames(3)
	var mark: Vector3 = _mark("Mark_Line1")
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var block := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 2.5, 4.3) if side.x != 0.0 else Vector3(4.3, 2.5, 0.3)
		shape.shape = box
		block.add_child(shape)
		main.room.add_child(block)
		block.global_position = mark + side * 2.0 + Vector3(0, 1.25, 0)
	var aside := mark + Vector3(0, 0, 1.2)
	main.party[1].global_position = mark + Vector3(1.2, 0, -1.2)
	main.party[2].global_position = mark + Vector3(-1.2, 0, -1.2)
	for member: Unit in [main.party[1], main.party[2]]:
		member.get_node(^"Brain").set(&"enabled", false)
	var archer: Unit = main.enemies[0]
	archer.global_position = mark + Vector3(13, 0, 0)
	(archer.get_node("Brain") as CombatBrain).alerted = true
	(archer.get_node("Brain") as CombatBrain).enabled = true
	main.player.health_floor = 1
	main.player.global_position = aside
	await wait_seconds(3.0)
	assert_false(main.is_talking(), "not at the mark yet")
	assert_true(main.party.has((archer.get_node("Ranged") as RangedAttack).aiming_at), "he has the party in mind")
	assert_false((main.find_child("Encounter") as Encounter).fight_is_on(), "he can shoot nobody")
	await _stand(mark)
	assert_true(main.is_talking(), "the line is said")


## A radius mark passed while the script is busy with something else still counts as reached: the
## line is said once it is free, wherever the leader is.
func test_a_radius_mark_passed_while_the_script_is_busy_counts() -> void:
	await _boot(func(script: Lines) -> void:
		script.place_lines = [_line("Mark_Line1", "first", &"said_first")])
	lines.busy = true
	await _stand(_mark("Mark_Line1"))
	await _stand(Vector3(-13, 0, -9))
	assert_false(main.is_talking(), "busy")
	lines.busy = false
	await wait_physics_frames(4)
	assert_true(main.is_talking(), "said where he is, the mark reached while busy")


## What was reached is forgotten when the room is entered again.
func test_a_radius_mark_reached_is_forgotten_on_entering_the_room_again() -> void:
	await _boot(func(script: Lines) -> void:
		var line: PlaceLine = _line("Mark_Line1", "first", &"said_first")
		line.needs_flags = [&"some_deed"]
		script.place_lines = [line])
	await _stand(_mark("Mark_Line1"))
	main.enter_room(CaveBench.ROOM_ID)
	await wait_physics_frames(3)
	await _stand(Vector3(-13, 0, -9))
	main.state.set_flag(&"some_deed")
	await wait_physics_frames(4)
	assert_false(main.is_talking(), "the mark is to be reached again in this visit")
	await _stand(_mark("Mark_Line1"))
	assert_true(main.is_talking())
