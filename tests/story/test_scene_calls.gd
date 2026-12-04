# tests/story/test_scene_calls.gd
extends GutTest
## The calls a conversation makes to stage a scene, in the stage room: each does what it says and the
## conversation waits for it (past the runner's watchdog), its box stepped aside meanwhile; and each is
## safe when the conversation is interrupted: a reload mid-walk, mid-fade or mid-card, or a call that
## goes wrong, leaves nothing faded, held or half-moved, and the next conversation starts clean.

const SCENE := preload("res://tests/fixtures/test_scene.dialogue")
const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")

var main: Main


func after_each() -> void:
	Story.finish(main)


func _boot(following: bool = true) -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	if following:
		state.follow(&"elena")
	main = Story.boot(self, state, false, {&"stage": STAGE})
	await wait_physics_frames(5)


func _elena() -> Follower:
	return main.followers()[0]


func _box() -> DialogueBox:
	return main.find_child("DialogueBox") as DialogueBox


func _mark(name: String) -> Node3D:
	return main.room.find_child(name) as Node3D


func _talk(cue: String) -> void:
	main.talk(SCENE, cue)
	await wait_physics_frames(2)


## Goes on from the line on show.
func _advance() -> void:
	main.dialogue.advance()
	await wait_physics_frames(2)


func _flat(a: Vector3, b: Vector3) -> float:
	return Arena.flat(a, b)


## Nothing is left of a scene: no fade, no card, no figure let go, the world and input free.
func _assert_clean() -> void:
	assert_eq(main.hud.fade(), 0.0, "not faded")
	assert_false(main.hud.is_story_card_open(), "no card")
	assert_false(main.is_talking())
	assert_false(main.find_child("WorldHold").is_held(), "the world is free")
	for unit: Node in main.find_child("Units").get_children():
		assert_eq(unit.process_mode, Node.PROCESS_MODE_INHERIT, "%s is held with the world" % unit.name)
	assert_true(main.input.enabled)
	assert_false(main.input.suspended)


func test_walk_moves_her_to_the_mark_while_the_world_is_held_and_the_line_waits() -> void:
	await _boot()
	await _talk("walk")
	await _advance()
	await wait_physics_frames(5)
	assert_true(main.is_talking())
	assert_false(_box().visible, "the box steps aside while she walks")
	assert_false(main.state.has_flag(&"walked"), "the line waits for her")
	assert_eq(main.find_child("Units").process_mode, Node.PROCESS_MODE_DISABLED, "the world is held")
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 5.0)
	assert_lt(_flat(_elena().global_position, _mark("Mark_B").global_position), SceneRunner.ARRIVED + 0.1)
	await wait_physics_frames(3)
	assert_true(_box().visible)
	assert_eq(main.dialogue.line_text(), "There she is.")
	assert_eq(_elena().process_mode, Node.PROCESS_MODE_INHERIT, "held with the world again")


func test_a_walk_longer_than_the_watchdog_does_not_end_the_conversation() -> void:
	await _boot()
	await _talk("walk_far")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 8.0)
	await wait_physics_frames(3)
	assert_true(main.is_talking())
	assert_eq(main.dialogue.line_text(), "There.")


func test_an_enemy_can_be_walked_too_and_stays_staged() -> void:
	await _boot()
	await _talk("walk_enemy")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 8.0)
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
	assert_lt(_flat(enemy.global_position, _mark("Mark_B").global_position), SceneRunner.ARRIVED + 0.1)
	assert_true(main.find_child("Encounter").is_staged(enemy))


func test_linger_waits_its_time() -> void:
	await _boot()
	await _talk("linger")
	await _advance()
	var started: int = Time.get_ticks_msec()
	await wait_until(func() -> bool: return main.state.has_flag(&"lingered"), 5.0)
	assert_gte(Time.get_ticks_msec() - started, 2300)
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "Done.")


## A wait counts game time, not the clock: a long gap with no frames (a browser tab hidden, then shown
## again) does not end it at once on return.
func test_a_wait_outlasts_a_long_gap_with_no_frames() -> void:
	await _boot()
	await _talk("linger")
	await _advance()
	await wait_physics_frames(2)
	OS.delay_msec(3000)
	await wait_physics_frames(3)
	assert_false(main.state.has_flag(&"lingered"), "three seconds with no frames are not three seconds of the wait")
	await wait_until(func() -> bool: return main.state.has_flag(&"lingered"), 5.0)
	assert_true(main.state.has_flag(&"lingered"), "it ends in its own time")


func test_the_screen_fades_out_and_in() -> void:
	await _boot()
	await _talk("fade")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"faded"), 2.0)
	assert_eq(main.hud.fade(), 1.0)
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "In the dark.", "a line shows over the dark")
	assert_true(_box().visible)
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"lit"), 2.0)
	assert_eq(main.hud.fade(), 0.0)


func test_a_conversation_that_ends_dark_lifts_the_dark() -> void:
	await _boot()
	await _talk("fade_and_end")
	await wait_until(func() -> bool: return main.dialogue.line_text() == "It ends dark.", 2.0)
	assert_eq(main.hud.fade(), 1.0)
	await _advance()
	await wait_seconds(SceneRunner.LIFT_TIME + 0.2)
	_assert_clean()


func test_a_card_holds_the_conversation_until_it_is_closed() -> void:
	await _boot()
	await _talk("card")
	await _advance()
	await wait_physics_frames(3)
	assert_true(main.hud.is_story_card_open())
	assert_eq((main.hud.find_child("StoryCard") as StoryCard).text().get_slice("\n", 0), "Here the descent rests")
	assert_false(_box().visible)
	await wait_seconds(StoryCard.ANSWER_DELAY + 0.5)
	assert_false(main.state.has_flag(&"read"), "the line waits for the card")
	Input.action_press("confirm")
	await wait_process_frames(2)
	Input.action_release("confirm")
	await wait_physics_frames(4)
	assert_false(main.hud.is_story_card_open())
	assert_true(main.state.has_flag(&"read"))
	assert_eq(main.dialogue.line_text(), "Read.", "the key that closed the card did not skip the line")


func _in_view(place: Vector3) -> bool:
	return main.rig.camera().is_position_in_frustum(place + Vector3.UP)


func test_bring_in_view_walks_her_to_his_side_within_three_seconds_without_a_jump() -> void:
	await _boot()
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	# Four metres from him, somewhere the camera sees, whatever the window's shape.
	for turn: int in 16:
		var spot: Vector3 = main.player.global_position + Vector3(4, 0, 0).rotated(Vector3.UP, TAU * turn / 16.0)
		if _in_view(spot) and _in_view(spot + Vector3.UP * 0.8):
			_elena().global_position = spot
			break
	await wait_physics_frames(2)
	assert_true(_in_view(_elena().global_position))
	var started: int = Time.get_ticks_msec()
	var longest: Array[float] = [0.0]
	var last: Array[Vector3] = [_elena().global_position]
	var watch := func() -> void:
		longest[0] = maxf(longest[0], _flat(_elena().global_position, last[0]))
		last[0] = _elena().global_position
	get_tree().physics_frame.connect(watch)
	await _talk("bring")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"brought"), 4.0)
	get_tree().physics_frame.disconnect(watch)
	assert_lt(Time.get_ticks_msec() - started, 3000)
	assert_lt(_flat(_elena().global_position, main.player.global_position), 2.2)
	assert_lt(longest[0], 0.3, "she walked; she never jumped")


func test_bring_in_the_dark_sets_her_down_at_once() -> void:
	await _boot()
	_elena().global_position = Vector3(8, 0, 8)
	await _talk("bring_dark")
	var started: int = Time.get_ticks_msec()
	await wait_until(func() -> bool: return main.state.has_flag(&"brought"), 2.0)
	assert_lt(Time.get_ticks_msec() - started, 800)
	assert_lt(_flat(_elena().global_position, main.player.global_position), 2.2)


func test_bring_from_off_screen_walks_her_in_and_she_never_appears_in_view() -> void:
	await _boot()
	_elena().global_position = Vector3(8.5, 0, 8.5)
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	assert_false(_in_view(_elena().global_position), "she starts off screen")
	var jumps_in_view: Array[float] = [0.0]
	var last: Array[Vector3] = [_elena().global_position]
	var watch := func() -> void:
		var now: Vector3 = _elena().global_position
		if _in_view(now) or _in_view(now + Vector3.UP * 0.8):
			jumps_in_view[0] = maxf(jumps_in_view[0], _flat(now, last[0]))
		last[0] = now
	get_tree().physics_frame.connect(watch)
	await _talk("bring")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"brought"), 6.0)
	get_tree().physics_frame.disconnect(watch)
	assert_true(main.state.has_flag(&"brought"))
	assert_lt(_flat(_elena().global_position, main.player.global_position), 2.2)
	assert_lt(jumps_in_view[0], 0.3, "she walked into view; she never appeared in it")


## A walk its mover drops once on the way (a stall, someone in the way for a moment) is taken up again,
## not ended as an error: she gets there.
func test_a_walk_dropped_once_on_the_way_is_taken_up_again() -> void:
	await _boot()
	main.rig.snap_to_target()
	await _talk("walk_far")
	await _advance()
	await wait_physics_frames(10)
	_elena().stop()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 8.0)
	assert_true(main.state.has_flag(&"walked"), "she got there")
	assert_lt(_flat(_elena().global_position, _mark("Mark_A").global_position), SceneRunner.ENDED_NEAR + 0.1)


## A companion's walk that cannot end in view (here she is too slow to get anywhere) leaves her standing
## where she is, with a warning, and the conversation goes on: a cosmetic walk never costs the
## checkpoint. She is never set down at the mark in view.
func test_a_walk_that_cannot_end_in_view_leaves_her_standing_and_the_conversation_goes_on() -> void:
	await _boot()
	main.rig.snap_to_target()
	_elena().move_speed = 0.05
	var failed: Array[int] = [0]
	(main.find_child("Conversation") as Conversation).failed.connect(func() -> void: failed[0] += 1)
	await _talk("walk")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 12.0)
	assert_true(main.state.has_flag(&"walked"), "the conversation went on past the walk")
	assert_eq(failed[0], 0, "it did not end in an error")
	assert_gt(_flat(_elena().global_position, _mark("Mark_B").global_position), 2.0, "she was not set down at the mark")
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "There she is.")
	assert_eq(_elena().process_mode, Node.PROCESS_MODE_INHERIT, "held with the world again")


## Álvar's own walk is what a scene goes on from: one that cannot end in view is still an error, not a
## jump.
func test_alvars_walk_that_cannot_end_in_view_is_an_error_not_a_jump() -> void:
	await _boot()
	main.rig.snap_to_target()
	main.player.move_speed = 0.05
	await _talk("walk_alvar")
	await _advance()
	await wait_until(func() -> bool: return not main.is_talking(), 12.0)
	assert_push_error("could not walk")
	assert_gt(_flat(main.player.global_position, _mark("Mark_B").global_position), 2.0, "he was not set down at the mark")
	_assert_clean()


## A walk its mover drops in view with no progress (a lip it cannot climb) is taken up again after a
## step back, at most `SceneRunner.STALL_RETRIES` times, quietly: no warning from the mover while the
## runner takes it up.
func test_a_walk_dropped_with_no_progress_steps_back_and_goes_on() -> void:
	await _boot()
	main.rig.snap_to_target()
	await _talk("walk_far")
	await _advance()
	await wait_physics_frames(2)
	var mover: Mover = _elena().get_node("Mover")
	assert_false(mover.warns_on_stall, "the scene judges its walk's stalls")
	# Dropped at once, with no progress since it was ordered: a stall.
	var before: Vector3 = _elena().global_position
	_elena().stop()
	await wait_physics_frames(2)
	assert_eq(_elena().current_order(), Unit.Order.MOVE, "ordered again: the step back")
	var mark_a: Vector3 = _mark("Mark_A").global_position
	assert_lt(_flat(mover.destination(), before), SceneRunner.STEP_BACK + 0.3, "a short step")
	assert_gt(_flat(mover.destination(), mark_a), _flat(before, mark_a), "back, away from the mark")
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 10.0)
	assert_true(main.state.has_flag(&"walked"), "she got there in the end")
	assert_lt(_flat(_elena().global_position, _mark("Mark_A").global_position), SceneRunner.ENDED_NEAR + 0.1)
	assert_true(mover.warns_on_stall, "her mover warns again once the scene is done with her")


func test_end_scene_clears_the_screen_at_once() -> void:
	await _boot()
	await _talk("end_scene")
	await wait_until(func() -> bool: return main.dialogue.line_text() == "Clear again.", 2.0)
	assert_eq(main.hud.fade(), 0.0)


func test_end_chapter_waits_for_the_end_of_the_conversation() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	state.room = &"stage"
	main = Story.boot(self, state, true, {&"stage": STAGE})
	await wait_physics_frames(5)
	await _talk("chapter")
	assert_eq(main.room.room_id, &"stage")
	await _advance()
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_true(main.store.has_finished(Chapters.PROLOGUE))


# --- Interrupted ---

func test_a_reload_mid_walk_leaves_nothing_half_moved() -> void:
	await _boot()
	await _talk("walk_far")
	await _advance()
	await wait_seconds(0.6)
	assert_false(main.state.has_flag(&"walked"))
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()
	assert_false(main.state.has_flag(&"walked"))
	assert_lt(_flat(_elena().global_position, main.room.entry(&"start").get_node("Follower").global_position), 0.5,
			"she is back at her place")
	await wait_seconds(3.0)
	assert_false(main.state.has_flag(&"walked"), "nothing of the old walk goes on")
	await _talk("walk")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 5.0)
	assert_true(main.state.has_flag(&"walked"), "the next scene plays clean")


func test_a_reload_mid_fade_leaves_the_screen_clear() -> void:
	await _boot()
	await _talk("fade")
	await _advance()
	await wait_seconds(0.25)
	assert_between(main.hud.fade(), 0.01, 0.99)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()
	await wait_seconds(0.6)
	assert_eq(main.hud.fade(), 0.0, "the old fade does not come back")


func test_a_reload_mid_card_puts_it_away_and_frees_the_world() -> void:
	await _boot()
	await _talk("card")
	await _advance()
	await wait_physics_frames(3)
	assert_true(main.hud.is_story_card_open())
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()
	assert_false(main.state.has_flag(&"read"))


func test_a_call_that_goes_wrong_ends_the_conversation_and_reloads_clean() -> void:
	await _boot()
	await _talk("broken_walk")
	await _advance()
	await wait_physics_frames(8)
	assert_push_error("there is no such mark")
	_assert_clean()


func test_the_page_hidden_mid_walk_pauses_nothing_and_the_walk_ends() -> void:
	await _boot()
	await _talk("walk")
	await _advance()
	main.page_hidden()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 5.0)
	assert_false(main.is_paused())


## Plays the conversation at `cue` to its end, then waits for the screen to be lifted.
func _play_to_end(cue: String) -> void:
	await _talk(cue)
	var guard: int = 0
	while main.is_talking() and guard < 30:
		guard += 1
		await wait_physics_frames(6)
		main.dialogue.advance()
	await wait_seconds(SceneRunner.LIFT_TIME + 0.3)


func test_the_end_of_the_chapter_in_the_last_chapter_leaves_the_screen_clear() -> void:
	await _boot()
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	await _play_to_end("fade_chapter")
	assert_eq(main.room.room_id, &"stage", "there is no chapter after the last")
	_assert_clean()


func test_the_end_of_the_chapter_in_the_skirmish_leaves_the_screen_clear() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_physics_frames(5)
	await _play_to_end("fade_chapter")
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.fade(), 0.0)
	assert_false(main.is_talking())


func test_a_new_fade_soon_after_a_dark_ending_is_not_undone_by_the_lifting() -> void:
	await _boot()
	await _talk("fade_twice")
	await wait_until(func() -> bool: return main.dialogue.line_text() == "Dark, then the end.", 2.0)
	await _advance()
	assert_false(main.is_talking())
	await _talk("fade_again")
	await wait_until(func() -> bool: return main.state.has_flag(&"dark_again"), 2.0)
	await wait_seconds(SceneRunner.LIFT_TIME + 0.2)
	assert_eq(main.hud.fade(), 1.0, "the new dark holds")


func test_a_reload_mid_linger_leaves_nothing_waiting() -> void:
	await _boot()
	await _talk("linger")
	await _advance()
	await wait_seconds(0.5)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()
	await wait_seconds(2.5)
	assert_false(main.state.has_flag(&"lingered"), "the old wait goes on nowhere")


func test_a_reload_mid_bring_leaves_her_at_her_place() -> void:
	await _boot()
	main.rig.snap_to_target()
	for turn: int in 16:
		var spot: Vector3 = main.player.global_position + Vector3(4, 0, 0).rotated(Vector3.UP, TAU * turn / 16.0)
		if _in_view(spot) and _in_view(spot + Vector3.UP * 0.8):
			_elena().global_position = spot
			break
	await wait_physics_frames(2)
	await _talk("bring")
	await _advance()
	await wait_seconds(0.1)
	assert_false(main.state.has_flag(&"brought"))
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()
	assert_lt(_flat(_elena().global_position, main.room.entry(&"start").get_node("Follower").global_position), 0.5)
	await wait_seconds(2.0)
	assert_false(main.state.has_flag(&"brought"))


func test_a_fight_asked_for_by_a_conversation_interrupted_never_starts() -> void:
	await _boot()
	await _talk("walk_then_fight")
	await _advance()
	await wait_seconds(0.4)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	await wait_seconds(0.5)
	var encounter: Encounter = main.find_child("Encounter")
	assert_true(encounter.is_staged(encounter.enemy_named(&"EnemySpawnAmbush1")))
	assert_false(main.fight_is_on())


func test_the_end_of_a_chapter_asked_for_by_a_conversation_interrupted_never_comes() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	state.room = &"stage"
	main = Story.boot(self, state, true, {&"stage": STAGE})
	await wait_physics_frames(5)
	await _talk("chapter_late")
	await _advance()
	await wait_seconds(0.5)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	await wait_seconds(2.0)
	assert_eq(main.room.room_id, &"stage")
	assert_eq(main.state.chapter, Chapters.QUARTER)
	assert_false(main.store.has_finished(Chapters.PROLOGUE))


func _visual(unit: Unit) -> UnitVisual:
	return unit.get_node("Visual") as UnitVisual


func test_pose_holds_a_figure_in_a_clip_until_released_and_touches_nothing_else() -> void:
	await _boot()
	var health: int = main.player.stats.health
	await _talk("kneel")
	await wait_physics_frames(3)
	assert_eq(_visual(main.player).clip(), &"death")
	assert_true(main.player.is_alive())
	assert_eq(main.player.stats.health, health)
	await _advance()
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "Up.")
	assert_ne(_visual(main.player).clip(), &"death")


func test_a_pose_ends_with_the_scene_and_on_a_reload() -> void:
	await _boot()
	await _talk("kneel_and_end")
	await wait_physics_frames(3)
	assert_eq(_visual(main.player).clip(), &"stagger")
	await _advance()
	await wait_physics_frames(3)
	assert_ne(_visual(main.player).clip(), &"stagger")
	await _talk("kneel_and_end")
	await wait_physics_frames(3)
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(_visual(main.player).posed, &"")


func test_a_pose_in_no_clip_is_a_refused_call() -> void:
	await _boot()
	await _talk("bad_pose")
	await _advance()
	await wait_physics_frames(6)
	assert_push_error("no such clip")
	_assert_clean()


func test_end_scene_releases_a_pose_on_the_same_figure() -> void:
	await _boot()
	var alvar: Unit = main.player
	await _talk("kneel_then_end_scene")
	await wait_physics_frames(3)
	assert_eq(_visual(alvar).posed, &"death")
	await _advance()
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "The scene is over.")
	assert_same(main.player, alvar, "the same unit, not a rebuilt one")
	assert_eq(_visual(alvar).posed, &"")
	assert_ne(_visual(alvar).clip(), &"death")


func test_a_pose_of_nobody_is_a_refused_call() -> void:
	await _boot()
	await _talk("pose_nobody")
	await _advance()
	await wait_physics_frames(6)
	assert_push_error("no such figure")
	_assert_clean()


func test_a_figure_walked_to_another_stops_beside_it() -> void:
	await _boot()
	await _talk("walk_to_figure")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 10.0)
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
	var gap: float = _flat(enemy.global_position, main.player.global_position)
	assert_between(gap, SceneRunner.WALK_BESIDE - SceneRunner.ARRIVED, SceneRunner.WALK_BESIDE + SceneRunner.ARRIVED,
			"beside him, not on him")


func test_leave_takes_an_enemy_out_of_the_fight_at_once_and_one_unseen_is_gone() -> void:
	await _boot()
	var encounter: Encounter = main.find_child("Encounter")
	var enemy: Unit = encounter.enemy_named(&"EnemySpawnAmbush1")
	await _talk("leave")
	await _advance()
	await wait_physics_frames(3)
	assert_true(main.state.has_flag(&"sent"), "the conversation does not wait for it")
	assert_eq(main.dialogue.line_text(), "Gone.")
	assert_null(encounter.enemy_named(&"EnemySpawnAmbush1"), "out of the room's fight")
	# It stood off screen, so it is gone at once; in view it walks on until nobody sees it.
	await wait_physics_frames(3)
	assert_false(is_instance_valid(enemy) and enemy.is_inside_tree(), "gone once nobody sees it")
	await _advance()
	main.hud.set_fade(0.0)


func test_leave_for_no_mark_is_a_refused_call() -> void:
	await _boot()
	await _talk("leave_nowhere")
	await _advance()
	await wait_physics_frames(6)
	assert_push_error("no such mark")
	assert_false(main.state.has_flag(&"sent"))
	assert_not_null(main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1"), "nothing was sent away")


func test_fall_fells_a_staged_enemy_where_it_stands() -> void:
	await _boot()
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush2")
	var at: Vector3 = enemy.global_position
	await _talk("fall")
	await _advance()
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "Fallen.")
	assert_false(enemy.is_alive())
	assert_lt(_flat(enemy.global_position, at), 0.1, "where it stood")


func test_disarm_stops_drawing_a_figures_weapon() -> void:
	await _boot()
	var visual: UnitVisual = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush2").get_node("Visual")
	assert_true(visual.shows_weapon())
	await _talk("disarm")
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "Unarmed.")
	assert_false(visual.shows_weapon())


## Sheathed for the scene: the figure's weapon is not drawn while the conversation lasts, and drawn again
## once it is over.
func test_sheathe_puts_a_weapon_away_for_the_scene_only() -> void:
	await _boot()
	var visual: UnitVisual = main.player.get_node("Visual")
	assert_true(visual.shows_weapon())
	await _talk("sheathe")
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "At ease.")
	assert_false(visual.shows_weapon(), "put away while the scene lasts")
	await _advance()
	await wait_until(func() -> bool: return not main.is_talking(), 3.0)
	await wait_physics_frames(3)
	assert_true(visual.shows_weapon(), "drawn again once it is over")


func test_swing_turns_a_node_and_the_line_waits_for_it() -> void:
	await _boot()
	await _talk("swing")
	await _advance()
	await wait_physics_frames(3)
	assert_false(main.state.has_flag(&"swung"), "the line waits")
	await wait_until(func() -> bool: return main.state.has_flag(&"swung"), 3.0)
	assert_almost_eq(_mark("Mark_B").rotation_degrees.y, -90.0, 0.01)


func test_slide_draws_a_node_along_its_x_and_the_line_waits_for_it() -> void:
	await _boot()
	var from: Vector3 = _mark("Mark_B").position
	await _talk("slide")
	await _advance()
	await wait_physics_frames(3)
	assert_false(main.state.has_flag(&"slid"), "the line waits")
	await wait_until(func() -> bool: return main.state.has_flag(&"slid"), 3.0)
	assert_almost_eq(_mark("Mark_B").position.x, 2.5, 0.01)
	assert_almost_eq(_mark("Mark_B").position.z, from.z, 0.001, "along its x only")


func test_step_away_walks_a_figure_back_from_another() -> void:
	await _boot()
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
	var before: float = _flat(enemy.global_position, main.player.global_position)
	await _talk("step_away")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"stepped"), 6.0)
	assert_between(_flat(enemy.global_position, main.player.global_position) - before, 1.8, 3.1, "two and a half metres back")


func test_face_turns_a_figure_toward_another() -> void:
	await _boot()
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
	await _talk("face")
	await wait_physics_frames(2)
	var toward: Vector3 = main.player.global_position - enemy.global_position
	toward.y = 0.0
	var facing: Vector3 = -enemy.global_transform.basis.z
	assert_gt(facing.normalized().dot(toward.normalized()), 0.95)


func test_follow_waits_until_she_is_there_so_the_next_call_finds_her() -> void:
	await _boot(false)
	await _talk("follow_and_pose")
	await wait_until(func() -> bool: return main.dialogue.line_text() == "She is here.", 3.0)
	assert_eq(main.dialogue.line_text(), "She is here.", "no refused call")
	assert_eq((_elena().get_node("Visual") as UnitVisual).posed, &"talk")


func test_a_walk_its_mover_ends_a_little_short_has_arrived() -> void:
	await _boot()
	await _talk("walk_far_again")
	await _advance()
	var mark: Vector3 = _mark("Mark_A").global_position
	await wait_until(func() -> bool: return _flat(_elena().global_position, mark) < SceneRunner.ENDED_NEAR - 0.1, 8.0)
	assert_gt(_flat(_elena().global_position, mark), SceneRunner.ARRIVED, "still short of the mark")
	_elena().stop()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 2.0)
	assert_true(main.state.has_flag(&"walked"), "taken as arrived, not as a refused walk")
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "There.")


func test_a_walk_on_a_dark_screen_sets_her_down_at_once() -> void:
	await _boot()
	await _talk("walk_in_the_dark")
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 1.5)
	assert_true(main.state.has_flag(&"walked"), "no walking time in the dark")
	assert_lt(_flat(_elena().global_position, _mark("Mark_A").global_position), SceneRunner.ARRIVED)


## A figure kept from sight is drawn once a scene walks it.
func test_a_hidden_figure_is_seen_once_it_walks() -> void:
	await _boot()
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
	(enemy.get_node("Visual") as Node3D).visible = false
	await _talk("walk_enemy")
	await _advance()
	await wait_physics_frames(3)
	assert_true((enemy.get_node("Visual") as Node3D).visible)


## Walking out: by the floor as far as it goes, then on beyond it towards a mark off the navmesh, until
## nobody sees her; the line after waits for it.
func test_walk_out_takes_her_off_the_floor_and_out_of_view() -> void:
	await _boot()
	var out := Marker3D.new()
	out.name = &"Mark_Out"
	main.room.add_child(out)
	out.global_position = _elena().global_position + Vector3(0.0, 0.0, -40.0)
	var floor_end: Vector3 = NavigationServer3D.map_get_closest_point(main.get_world_3d().navigation_map, out.global_position)
	await _talk("walk_out")
	await _advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked_out"), 20.0)
	assert_true(main.state.has_flag(&"walked_out"), "the line waited for her, and went on")
	var camera: Camera3D = get_viewport().get_camera_3d()
	var at: Vector3 = _elena().global_position
	assert_false(camera.is_position_in_frustum(at) or camera.is_position_in_frustum(at + Vector3.UP * 1.8), "out of view")
	assert_gt(_flat(at, floor_end), 0.5, "beyond the floor's end")
	assert_true(_elena().is_physics_processing(), "her own moving given back")
	await wait_physics_frames(3)
	assert_eq(main.dialogue.line_text(), "Gone.")


## A walk out to no mark, or of no figure, is a refused call: nobody moves, and nothing after it runs.
func test_walk_out_to_no_mark_or_of_no_figure_is_a_refused_call() -> void:
	for pair: Array in [["walk_out_nowhere", "no such mark"], ["walk_out_nobody", "no such figure"]]:
		await _boot()
		var at: Vector3 = _elena().global_position
		await _talk(pair[0])
		await _advance()
		await wait_physics_frames(6)
		assert_push_error(pair[1])
		assert_false(main.state.has_flag(&"walked_out"), "%s: nothing after it ran" % pair[0])
		assert_lt(_flat(_elena().global_position, at), 0.3, "%s: she did not move" % pair[0])
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)


## Sending off to no mark, or sending off no figure, is a refused call: nobody moves, and nothing after
## it runs.
func test_run_off_to_no_mark_or_of_no_figure_is_a_refused_call() -> void:
	for pair: Array in [["run_off_nowhere", "no such mark"], ["run_off_nobody", "no such figure"]]:
		await _boot()
		var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
		var at: Vector3 = enemy.global_position
		await _talk(pair[0])
		await _advance()
		await wait_physics_frames(6)
		assert_push_error(pair[1])
		assert_false(main.state.has_flag(&"ran_off"), "%s: nothing after it ran" % pair[0])
		var now: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
		assert_lt(_flat(now.global_position, at), 0.3, "%s: nobody moved" % pair[0])
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)


## A shift of the view lasts while the scene does, and is put back when the conversation ends.
func test_shift_view_moves_the_focus_until_the_scene_is_over() -> void:
	await _boot()
	await _talk("shift_view")
	await wait_physics_frames(2)
	assert_eq(main.rig.focus_shift, Vector3(0, 0, 3))
	await _advance()
	await wait_physics_frames(3)
	assert_false(main.is_talking())
	assert_eq(main.rig.focus_shift, Vector3.ZERO, "put back")


## A nearer view lasts while the scene does: the camera comes in to the distance asked, and goes back to
## the distance it had when the conversation ends, and on a reload.
func test_close_view_brings_the_camera_nearer_until_the_scene_is_over() -> void:
	for how: String in ["end", "reload"]:
		await _boot()
		var before: float = main.rig.distance
		assert_ne(before, 20.0)
		await _talk("close_view")
		await wait_physics_frames(2)
		assert_eq(main.rig.distance, 20.0, how)
		assert_almost_eq(main.rig.camera().position.length(), 20.0, 0.01, "the camera itself nearer")
		if how == "end":
			await _advance()
		else:
			main.reload_checkpoint()
		await wait_physics_frames(3)
		assert_false(main.is_talking())
		assert_eq(main.rig.distance, before, "put back at the %s" % how)
		assert_almost_eq(main.rig.camera().position.length(), before, 0.01, "the camera itself back at the %s" % how)
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)


## A scene can hold the camera at one of its four turns while it lasts (the collapse staged at the default
## turn, whatever turn the player had): the camera turns there and stays, the player's turning keys
## do nothing, and the turn the player had is given back when the conversation ends, and on a reload.
func test_turn_view_holds_the_camera_at_a_turn_until_the_scene_is_over() -> void:
	for how: String in ["end", "reload"]:
		await _boot()
		main.rig.rotate_by(PI / 2.0)
		var before: float = main.rig.rotation.y
		await _talk("turn_view")
		await wait_physics_frames(2)
		assert_almost_eq(main.rig.rotation.y, 0.0, 0.001, "%s: turned to the default turn" % how)
		main.rig.rotate_by(0.5)
		assert_almost_eq(main.rig.rotation.y, 0.0, 0.001, "%s: held there" % how)
		if how == "end":
			await _advance()
		else:
			main.reload_checkpoint()
		await wait_physics_frames(3)
		assert_false(main.is_talking())
		assert_almost_eq(main.rig.rotation.y, before, 0.001, "%s: the player's turn given back" % how)
		main.rig.rotate_by(0.5)
		assert_almost_eq(main.rig.rotation.y, before + 0.5, 0.001, "%s: free to turn again" % how)
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)


## A reload or a new game in the middle of a shifted scene leaves the view unshifted.
func test_a_reload_or_a_new_game_puts_the_view_back() -> void:
	for how: String in ["reload", "new game"]:
		await _boot()
		await _talk("shift_view")
		await wait_physics_frames(2)
		assert_eq(main.rig.focus_shift, Vector3(0, 0, 3), how)
		if how == "reload":
			main.reload_checkpoint()
		else:
			main.new_game()
		await wait_physics_frames(3)
		assert_eq(main.rig.focus_shift, Vector3.ZERO, "put back by the %s" % how)
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)


## One helper carries a figure off the floor (`SceneRunner.carry()`): straight at its own pace to the
## point, set down there, waiting while the world holds it, its own moving held meanwhile and given
## back; it ends early when asked to stop and when its life ends. Nothing else moves a body by hand.
func test_carry_takes_a_figure_straight_to_a_point_and_gives_its_moving_back() -> void:
	await _boot()
	var runner: SceneRunner = main.get_node(^"SceneRunner") as SceneRunner
	var enemy: Unit = main.find_child("Encounter").enemy_named(&"EnemySpawnAmbush1")
	var to: Vector3 = enemy.global_position + Vector3(3.0, 0.0, 0.0)
	var done: Array[bool] = []
	var carried := func() -> void: done.append(await runner.carry(enemy, to, func(_u: Unit) -> bool: return false,
			func() -> bool: return true))
	carried.call()
	await wait_physics_frames(2)
	assert_false(enemy.is_physics_processing(), "its own moving held")
	main.set_paused(true)
	var held_at: Vector3 = enemy.global_position
	await wait_physics_frames(10)
	assert_eq(enemy.global_position, held_at, "it waits while the world is held")
	main.set_paused(false)
	await wait_until(func() -> bool: return not done.is_empty(), 10.0)
	assert_eq(done, [true] as Array[bool], "there")
	assert_lt(_flat(enemy.global_position, to), 0.01, "set down at the point")
	assert_true(enemy.is_physics_processing(), "its own moving given back")
	var stopped: Array[bool] = []
	var stop_at: float = enemy.global_position.x - 1.0
	var back := func() -> void: stopped.append(await runner.carry(enemy, to - Vector3(6.0, 0.0, 0.0),
			func(u: Unit) -> bool: return u.global_position.x <= stop_at, func() -> bool: return true))
	back.call()
	await wait_until(func() -> bool: return not stopped.is_empty(), 10.0)
	assert_eq(stopped, [true] as Array[bool], "stopped when asked")
	assert_almost_eq(enemy.global_position.x, stop_at, 0.1)
	var life: Array[bool] = [true]
	var ended: Array[bool] = []
	var cut := func() -> void: ended.append(await runner.carry(enemy, to, func(_u: Unit) -> bool: return false,
			func() -> bool: return life[0]))
	cut.call()
	await wait_physics_frames(3)
	life[0] = false
	await wait_physics_frames(2)
	assert_eq(ended, [false] as Array[bool], "its life ended")
	assert_true(enemy.is_physics_processing())
	for path: String in ["res://src/story/scene_runner.gd", "res://src/story/quarter_night.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		assert_eq(source.count("global_position +="), 1 if path.ends_with("scene_runner.gd") else 0,
				"%s moves bodies by hand only in carry()" % path.get_file())


## A scene can centre the view on a mark from wherever the one followed stands (the ninth seal as the
## last lock's fight is won): the focus comes to the mark, at the turn held, the room's look-ahead
## counted; put back when the conversation ends.
func test_view_on_centres_the_focus_on_a_mark_until_the_scene_is_over() -> void:
	await _boot()
	main.rig.look_ahead = 1.5
	await _talk("view_on")
	await wait_seconds(1.5)
	var mark: Vector3 = _mark("Mark_B").global_position
	assert_almost_eq(_flat(main.rig.global_position, mark), 0.0, 0.15, "the focus on the mark")
	await _advance()
	await wait_physics_frames(3)
	assert_false(main.is_talking())
	assert_eq(main.rig.focus_shift, Vector3.ZERO, "put back")


## A figure can be turned to face a mark as well as a figure.
func test_face_turns_a_figure_toward_a_mark() -> void:
	await _boot()
	await _talk("face_mark")
	await wait_physics_frames(3)
	var toward: Vector3 = _mark("Mark_B").global_position - main.player.global_position
	toward.y = 0.0
	var forward: Vector3 = -main.player.global_transform.basis.z
	forward.y = 0.0
	assert_gt(forward.normalized().dot(toward.normalized()), 0.95, "facing the mark")
