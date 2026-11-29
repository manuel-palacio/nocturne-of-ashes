# tests/player/test_room_camera.gd
extends GutTest
## A room sets how close the camera's focus may come to the wall at the top of the screen: the haven
## lets it come close to its north wall, so the horseshoe arches there are seen whole; the vault keeps
## the rig's own margin.

const MAIN: PackedScene = preload("res://scenes/main.tscn")
## Where Álvar stands against the haven's north wall, in front of its west arch.
const AT_THE_ARCHES: Vector3 = Vector3(-3.6, 0, -5.4)


func test_the_haven_lets_the_focus_come_close_to_its_north_wall() -> void:
	var main: Main = Story.boot(self)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	assert_almost_eq(main.rig.far_fraction, main.room.camera_far_fraction, 0.0001)
	var wall: float = main.room.floor_bounds().position.y
	var focus: Vector3 = main.rig.focus_for(AT_THE_ARCHES)
	assert_lt(focus.z - wall, 1.5, "the focus comes within 1.5 m of the north wall, at %.2f" % focus.z)
	assert_gt(focus.z - wall, 1.0, "but not so near that the dark above the wall fills the screen's top")
	Story.finish(main)


func test_the_vault_keeps_the_rigs_own_margin() -> void:
	var main: Main = add_child_autofree(MAIN.instantiate())
	await wait_physics_frames(3)
	var fresh: CameraRig = autofree(CameraRig.new())
	assert_almost_eq(main.rig.far_fraction, fresh.far_fraction, 0.0001)


## A room may set the camera's distance and carry its focus ahead of Álvar: the streets do, so that the
## row of fronts across the street is seen whole; a room that sets neither returns the camera to its
## own distance, and the wheel still zooms from where a room put it.
func test_a_street_sets_the_cameras_distance_and_look_ahead_and_the_cellars_restore_them() -> void:
	var main: Main = Story.boot(self)
	await wait_physics_frames(3)
	var own: float = main.rig.distance
	assert_eq(main.room.room_id, &"haven")
	main.enter_room(&"quarter_street")
	await wait_physics_frames(3)
	var street: Room = main.room
	assert_gt(street.camera_distance, 0.0, "the street sets a distance")
	assert_almost_eq(main.rig.distance, street.camera_distance, 0.001)
	assert_almost_eq(main.rig.look_ahead, street.camera_look_ahead, 0.001)
	assert_almost_eq(main.rig.camera().position.length(), street.camera_distance, 0.01, "the camera stands there")
	main.rig.zoom_by(-2)
	assert_almost_eq(main.rig.distance, street.camera_distance - 2 * main.rig.zoom_step, 0.001, "the wheel zooms from it")
	main.enter_room(&"haven")
	await wait_physics_frames(3)
	assert_almost_eq(main.rig.distance, own, 0.001, "the haven has the camera's own distance back")
	assert_eq(main.rig.look_ahead, 0.0)
	Story.finish(main)


func test_the_look_ahead_carries_the_focus_up_the_screen_at_every_turn() -> void:
	var rig: CameraRig = CameraRig.new()
	var camera := Camera3D.new()
	camera.name = "Camera"
	rig.add_child(camera)
	add_child_autofree(rig)
	rig.look_ahead = 1.5
	for turn: int in 4:
		var up_the_screen: Vector3 = -rig.camera().global_basis.z
		up_the_screen = Vector3(up_the_screen.x, 0, up_the_screen.z).normalized()
		var focus: Vector3 = rig.focus_for(Vector3(2, 0, 3))
		assert_almost_eq(focus.distance_to(Vector3(2, 0, 3) + up_the_screen * 1.5), 0.0, 0.001, "turn %d" % turn)
		rig.rotate_by(PI / 2)
