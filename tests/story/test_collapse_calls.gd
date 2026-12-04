# tests/story/test_collapse_calls.gd
extends GutTest
## The calls a scene stages a collapse with, in the last lock's test room: the camera shaken for a
## while (`SceneRunner.shake()`), a named piece of the room dropped onto its landing with a puff of dust
## (`SceneRunner.drop()`), a figure held in a pose (`pose`) and the dark (`fade_out`). Each is safe when
## the conversation is interrupted: a reload, an error or the conversation's end leaves nothing shaking,
## falling or dark, and the next start is clean; a dropped piece is in nobody's way.

const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const TALK := preload("res://tests/fixtures/test_collapse.dialogue")

var main: Main
var runner: SceneRunner


func after_each() -> void:
	Story.finish(main)


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	runner = main.find_child("SceneRunner", true, false) as SceneRunner


func _camera_offset() -> Vector3:
	return main.rig.shake_offset


func _block() -> Node3D:
	return main.room.find_child("Fall_Block1") as Node3D


func _landing() -> Vector3:
	return (main.room.find_child("Landing_Block1") as Node3D).global_position


func _dust() -> Array[Node]:
	return main.room.find_children("*", "DustPuff", true, false)


func test_a_shake_moves_the_camera_for_its_time_then_rests() -> void:
	await _boot()
	runner.shake(0.4, 1.0)
	var largest: Array[float] = [0.0]
	var watch := func() -> void: largest[0] = maxf(largest[0], _camera_offset().length())
	get_tree().process_frame.connect(watch)
	await wait_seconds(0.5)
	assert_gt(largest[0], 0.05, "it shakes")
	assert_lte(largest[0], 0.4 * 1.8, "no more than its strength")
	await wait_seconds(0.8)
	get_tree().process_frame.disconnect(watch)
	assert_eq(_camera_offset(), Vector3.ZERO, "then rests")


func test_a_piece_falls_onto_its_landing_with_dust_and_blocks_nobody() -> void:
	await _boot()
	var body := _block() as StaticBody3D
	var from: Vector3 = _block().global_position
	var started: float = runner._clock
	runner.drop("Fall_Block1", "Landing_Block1", 1.0)
	await wait_physics_frames(2)
	assert_eq(body.collision_layer, 0, "it stops nobody from the moment it falls")
	assert_true(runner.is_dropping(_block()))
	await wait_seconds(0.5)
	assert_between(_block().global_position.y, _landing().y, from.y, "on its way down")
	await wait_until(func() -> bool: return not runner.is_dropping(_block()), 2.0)
	assert_lt(_block().global_position.distance_to(_landing()), 0.05, "at its landing")
	assert_gte(runner._clock - started, 0.95, "in its time, on the runner's game time")
	assert_eq(_dust().size(), 1, "a puff of dust where it lands")
	assert_lt((_dust()[0] as Node3D).global_position.distance_to(_landing()), 0.6)
	await wait_seconds(DustPuff.LIFETIME + 0.8)
	assert_eq(_dust().size(), 0, "the dust settles and is gone")


func test_a_piece_drops_once() -> void:
	await _boot()
	await runner.drop("Fall_Block1", "Landing_Block1", 0.3)
	await wait_physics_frames(1)
	var at: Vector3 = _block().global_position
	await runner.drop("Fall_Block1", "Landing_Block1", 0.3)
	await wait_physics_frames(1)
	assert_eq(_block().global_position, at)
	assert_eq(_dust().size(), 1)


## A piece dropped where a figure stands is an error: a scene that drops stone on someone fails its test.
func test_a_piece_dropped_over_a_figure_is_an_error() -> void:
	await _boot()
	main.player.global_position = Vector3(_landing().x, 0, _landing().z)
	await wait_physics_frames(2)
	await runner.drop("Fall_Block1", "Landing_Block1", 0.2)
	await wait_physics_frames(1)
	assert_push_error("stands under")


## A fallen body lying under a landing is no error: the dead are not standing there.
func test_a_piece_dropped_over_a_fallen_body_is_no_error() -> void:
	await _boot()
	var zahra: Unit = main.party[1]
	zahra.global_position = Vector3(_landing().x, 0, _landing().z)
	main.calm_time = 10000.0
	zahra.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_false(zahra.is_alive(), "she lies fallen there")
	await runner.drop("Fall_Block1", "Landing_Block1", 0.2)
	await wait_physics_frames(1)
	assert_push_error_count(0, "no error for a body")


func test_a_drop_of_nothing_is_an_error() -> void:
	await _boot()
	await runner.drop("Nothing", "Landing_Block1", 0.2)
	await wait_physics_frames(1)
	assert_push_error("there is no such piece")


# --- Through a conversation ---

func _talk(cue: String) -> void:
	main.talk(TALK, cue)
	await wait_physics_frames(2)


## Nothing is left of the collapse: no shake, no piece falling, no dark, no pose, the world free.
func _assert_clean() -> void:
	assert_eq(_camera_offset(), Vector3.ZERO, "nothing shaking")
	assert_eq(main.hud.fade(), 0.0, "not dark")
	assert_false(runner.is_dropping(_block()), "nothing falling")
	assert_eq((main.player.get_node("Visual") as UnitVisual).posed, &"", "nobody posed")
	assert_false(main.find_child("WorldHold").is_held(), "the world is free")
	assert_false(main.is_talking())


func test_the_collapse_plays_and_the_world_is_held_throughout() -> void:
	await _boot()
	await _talk("collapse")
	main.dialogue.advance()
	await wait_physics_frames(3)
	assert_true(main.find_child("WorldHold").is_held(), "held while it falls")
	assert_ne(_camera_offset(), Vector3.ZERO)
	await wait_until(func() -> bool: return main.state.has_flag(&"dark"), 5.0)
	assert_eq((main.player.get_node("Visual") as UnitVisual).posed, &"stagger", "he holds")
	assert_eq(main.hud.fade(), 1.0, "the dark")
	assert_true(main.find_child("WorldHold").is_held())


func test_a_reload_mid_collapse_leaves_a_clean_start() -> void:
	await _boot()
	await _talk("collapse")
	main.dialogue.advance()
	await wait_seconds(0.6)
	assert_true(runner.is_dropping(_block()), "mid-fall")
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()
	assert_eq(_dust().size(), 0)
	assert_almost_eq(_block().global_position.y, 3.5, 0.01, "the room is whole again")
	await wait_seconds(1.5)
	_assert_clean()
	assert_false(main.state.has_flag(&"dropped"))


func test_a_reload_in_the_dark_leaves_a_clean_start() -> void:
	await _boot()
	await _talk("collapse")
	main.dialogue.advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"dark"), 5.0)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	_assert_clean()


func test_a_conversation_ended_mid_shake_stops_it() -> void:
	await _boot()
	await _talk("shaking")
	main.dialogue.advance()
	await wait_physics_frames(5)
	assert_ne(_camera_offset(), Vector3.ZERO)
	main.dialogue.advance()
	await wait_physics_frames(3)
	assert_false(main.is_talking())
	assert_eq(_camera_offset(), Vector3.ZERO, "the scene's end stops it")
	await wait_seconds(0.5)
	assert_eq(_camera_offset(), Vector3.ZERO, "and it does not come back")


func test_an_error_mid_shake_reloads_clean() -> void:
	await _boot()
	await _talk("shaking")
	main.dialogue.advance()
	await wait_physics_frames(5)
	(main.find_child("Conversation") as Conversation).failed.emit()
	await wait_physics_frames(5)
	_assert_clean()


## A whole piece and its cracked twin, hidden, placed in the room as the first lock's kerb has them.
func _kerb() -> Node3D:
	var whole := Node3D.new()
	whole.name = "Kerb1"
	var cracked := Node3D.new()
	cracked.name = "Kerb1Cracked"
	cracked.visible = false
	main.room.add_child(whole)
	main.room.add_child(cracked)
	whole.global_position = Vector3(3, 0, 3)
	cracked.global_position = Vector3(3, 0, 3)
	return whole


## A piece cracks: the whole one is hidden and its cracked twin shown in its place, with a puff of dust;
## once; a piece with no twin is an error; a hook calls it.
func test_a_piece_cracks_into_its_twin_with_dust() -> void:
	await _boot()
	var whole: Node3D = _kerb()
	var cracked: Node3D = main.room.find_child("Kerb1Cracked", true, false)
	runner.crack("Kerb1")
	await wait_physics_frames(1)
	assert_false(whole.visible, "the whole stone gone")
	assert_true(cracked.visible, "the cracked one in its place")
	assert_eq(_dust().size(), 1, "with dust")
	assert_lt((_dust()[0] as Node3D).global_position.distance_to(cracked.global_position + Vector3.UP * 0.2), 0.05,
			"where it stands (a node that draws nothing: at its place)")
	runner.crack("Kerb1")
	await wait_physics_frames(1)
	assert_eq(_dust().size(), 1, "once")
	runner.crack("Fall_Block1")
	assert_push_error("no cracked twin")


## A piece that names a neighbour (`SceneRunner.CRACKS_WITH`, as each of the first lock's kerb stones
## names the next) cracks with it, the two at once, under one puff of dust, larger and longer than a
## landing's: `CRACK_DUST` motes as many, lasting longer.
func test_a_piece_cracks_with_its_neighbour_under_one_large_puff() -> void:
	await _boot()
	var whole: Node3D = _kerb()
	var other := Node3D.new()
	other.name = "Kerb2"
	var other_cracked := Node3D.new()
	other_cracked.name = "Kerb2Cracked"
	other_cracked.visible = false
	main.room.add_child(other)
	main.room.add_child(other_cracked)
	other.global_position = Vector3(4, 0, 3)
	other_cracked.global_position = Vector3(4, 0, 3)
	whole.set_meta(SceneRunner.CRACKS_WITH, &"Kerb2")
	runner.crack("Kerb1")
	await wait_physics_frames(1)
	assert_false(whole.visible)
	assert_false(other.visible, "its neighbour cracks with it")
	assert_true(other_cracked.visible)
	assert_eq(_dust().size(), 1, "under one puff")
	var puff := _dust()[0] as DustPuff
	assert_lt(puff.global_position.distance_to(Vector3(3.5, 0.2, 3)), 0.05, "between the two")
	assert_gte(puff.amount, DustPuff.AMOUNT * 2, "larger")
	assert_gt(puff.lifetime, DustPuff.LIFETIME, "and longer")


## Dust at a named mark of the room, alone: `do dust("Dust_Vault")`.
func test_dust_rises_at_a_mark() -> void:
	await _boot()
	runner.dust("Landing_Block1")
	await wait_physics_frames(1)
	assert_eq(_dust().size(), 1)
	assert_lt((_dust()[0] as Node3D).global_position.distance_to(_landing()), 0.6)
	runner.dust("Nowhere")
	assert_push_error("no such mark")


func test_the_hooks_crack_and_raise_dust() -> void:
	await _boot()
	_kerb()
	var hooks := StoryHooks.new(main.state, func() -> Unit: return main.player, runner)
	hooks.crack("Kerb1")
	hooks.dust("Landing_Block1")
	await wait_physics_frames(1)
	assert_true((main.room.find_child("Kerb1Cracked", true, false) as Node3D).visible)
	assert_eq(_dust().size(), 2)
