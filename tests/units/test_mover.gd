# tests/units/test_mover.gd
extends GutTest
## The Mover on its own: frames in which the unit does not walk never count towards a stall.

var arena: Arena
var alvar: Unit
var mover: Mover

func before_each() -> void:
	arena = Arena.new(self)
	alvar = arena.spawn(Arena.ALVAR, Vector3.ZERO)
	mover = alvar.get_node(^"Mover")
	await wait_physics_frames(3)

func test_frames_without_steering_neither_stall_nor_end_the_walk() -> void:
	alvar.order_move(Vector3(0, 0, 6))
	await wait_physics_frames(5)
	# Frozen: the unit no longer steers or moves, but the Mover still sees every frame.
	alvar.set_physics_process(false)
	var delta: float = 1.0 / Engine.physics_ticks_per_second
	for i: int in range(int(1.5 / delta)):
		mover.after_move(delta, true)
		await wait_physics_frames(1)
	assert_push_warning_count(0)
	assert_true(mover.is_walking())
	alvar.set_physics_process(true)
	await wait_for_signal(alvar.arrived, 4.0)
	assert_lt(Arena.flat(alvar.global_position, Vector3(0, 0, 6)), 0.5)
	assert_false(mover.is_walking())

func _wall_across(z: float) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 2.0, 0.3)
	shape.shape = box
	wall.add_child(shape)
	arena.room.add_child(wall)
	wall.global_position = Vector3(0, 1.0, z)


## A walk held up with nobody about is a fault: it ends with a warning. One held up while others press
## round the walker (men coming down a narrow walk at him) is a fight: it ends quietly.
func test_a_walk_held_up_warns_only_when_nobody_presses_on_the_walker() -> void:
	_wall_across(1.0)
	await wait_physics_frames(2)
	watch_signals(mover)
	alvar.order_move(Vector3(0, 0, 6))
	await wait_seconds(1.6)
	assert_signal_emitted(mover, "stalled")
	assert_push_warning_count(1, "held up by a wall the navmesh does not know: a fault")
	var crusader: Unit = arena.spawn(Arena.CRUSADER, alvar.global_position + Vector3(0.5, 0, 0))
	await wait_physics_frames(2)
	alvar.order_move(Vector3(0, 0, 6))
	await wait_seconds(1.6)
	assert_false(mover.is_walking(), "the walk ended")
	assert_push_warning_count(1, "with a man pressing on him, no new warning")
	crusader.free()


## Only an awake enemy pressing on the walker makes a held-up walk quiet: a companion at his back, or a
## figure standing staged (out of the fight, not on the fighters' layer), does not hide a real stall.
func test_a_companion_or_a_staged_figure_beside_the_walker_does_not_hide_a_stall() -> void:
	_wall_across(1.0)
	var zahra: Unit = arena.spawn(Arena.ZAHRA, Vector3(0.55, 0, 0.4))
	var staged: Unit = arena.spawn(Arena.CRUSADER, Vector3(-0.55, 0, 0.4))
	staged.remove_from_group(&"units")
	staged.collision_layer = 0
	await wait_physics_frames(2)
	watch_signals(mover)
	alvar.order_move(Vector3(0, 0, 6))
	await wait_seconds(1.6)
	assert_signal_emitted(mover, "stalled")
	assert_push_warning_count(1, "a stall beside a companion and a staged figure warns")
	zahra.free()
	staged.free()
