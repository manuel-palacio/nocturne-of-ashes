# tests/player/test_camera_rig.gd
extends GutTest

var rig: CameraRig
var target: Node3D

func before_each() -> void:
	target = add_child_autofree(Node3D.new())
	rig = CameraRig.new()
	rig.add_child(Camera3D.new())
	rig.get_child(0).name = "Camera"
	add_child_autofree(rig)
	rig.target = target
	rig.snap_to_target()

func test_camera_sits_at_the_set_distance_and_pitch() -> void:
	var offset := rig.camera().global_position - rig.global_position
	assert_almost_eq(offset.length(), 12.0, 0.01)
	assert_almost_eq(rad_to_deg(asin(offset.y / offset.length())), 50.0, 0.1)

func test_zoom_is_clamped() -> void:
	rig.zoom_by(50)
	assert_almost_eq(rig.distance, 18.0, 0.001)
	rig.zoom_by(-50)
	assert_almost_eq(rig.distance, 8.0, 0.001)

func test_rotation_keeps_the_distance() -> void:
	rig.rotate_by(PI / 2)
	var offset := rig.camera().global_position - rig.global_position
	assert_almost_eq(offset.length(), 12.0, 0.01)
	assert_almost_eq(rig.rotation.y, PI / 2, 0.001)

func test_snap_follows_the_target() -> void:
	target.global_position = Vector3(7, 0, -3)
	rig.snap_to_target()
	assert_almost_eq(rig.global_position, Vector3(7, 0, -3), Vector3.ONE * 0.001)

## The four margins: to the walls at -x, +x, -z and +z.
func _margins() -> Array[float]:
	return [rig.margin_toward(Vector2.LEFT), rig.margin_toward(Vector2.RIGHT), rig.margin_toward(Vector2.UP), rig.margin_toward(Vector2.DOWN)]

func _inside(floor_rect: Rect2, at: Vector3) -> bool:
	var m: Array[float] = _margins()
	var inner := Rect2(floor_rect.position + Vector2(m[0], m[2]), floor_rect.size - Vector2(m[0] + m[1], m[2] + m[3]))
	return inner.grow(0.001).has_point(Vector2(at.x, at.z))

func test_at_a_room_corner_the_focus_stays_inside_the_room() -> void:
	rig.camera().fov = 25.0
	var floor_rect := Rect2(-12, -8, 24, 16)
	rig.set_bounds(floor_rect)
	for corner: Vector3 in [Vector3(-12, 0, -8), Vector3(12, 0, 8), Vector3(-15, 0, 9)]:
		rig.rotate_by(PI / 3)
		target.global_position = corner
		rig.snap_to_target()
		assert_gt(_margins().min(), 0.5, "the focus keeps away from the walls")
		assert_true(_inside(floor_rect, rig.global_position), "focus %s for a target at %s" % [rig.global_position, corner])
		# It also stays there while following.
		await wait_process_frames(10)
		assert_true(_inside(floor_rect, rig.global_position), "following, focus %s for a target at %s" % [rig.global_position, corner])

func test_in_the_middle_of_a_room_the_focus_is_the_target() -> void:
	rig.camera().fov = 25.0
	rig.set_bounds(Rect2(-12, -8, 24, 16))
	target.global_position = Vector3(1.5, 0, -2)
	for turn: int in 4:
		rig.rotate_by(PI / 2)
		rig.snap_to_target()
		assert_almost_eq(rig.global_position, target.global_position, Vector3.ONE * 0.001)

func test_the_margins_follow_the_view_as_it_turns_and_zooms() -> void:
	# Unturned the camera looks toward -z: the wall at -z is ahead, the one at +z behind it.
	var unturned: Array[float] = _margins()
	assert_almost_eq(unturned[0], unturned[1], 0.001, "the side walls alike")
	assert_gt(unturned[0], unturned[3], "the screen is wider than it is deep")
	assert_gt(unturned[3], unturned[2], "the wall ahead is held less far off than the one behind")
	rig.rotate_by(PI / 2)
	var turned: Array[float] = _margins()
	assert_almost_eq(turned[2], unturned[0], 0.001, "a quarter turn makes -z a side wall")
	assert_almost_eq(turned[0], unturned[2], 0.001, "and -x the wall ahead")
	rig.zoom_by(3)
	assert_gt(rig.margin_toward(Vector2.UP), turned[2], "zoomed out, the walls are held further off")

## A scene's shift of the view is drawn as it was written for the unturned camera, turned with it as the
## look-ahead is: 3 m toward the screen's bottom stays toward the screen's bottom when the player has
## turned the camera.
func test_a_scenes_shift_turns_with_the_camera() -> void:
	target.global_position = Vector3(2, 0, 1)
	rig.focus_shift = Vector3(0, 0, 3)
	assert_almost_eq(rig.focus_for(target.global_position), Vector3(2, 0, 4), Vector3.ONE * 0.001, "unturned")
	rig.rotate_by(PI / 2)
	# Turned a quarter, the camera looks along -x: the screen's bottom is +x.
	assert_almost_eq(rig.focus_for(target.global_position), Vector3(5, 0, 1), Vector3.ONE * 0.001, "turned a quarter")
	var toward_camera: Vector3 = rig.camera().global_position - rig.global_position
	toward_camera.y = 0.0
	var shifted: Vector3 = rig.focus_for(target.global_position) - target.global_position
	assert_almost_eq(shifted.normalized().dot(toward_camera.normalized()), 1.0, 0.001, "toward the camera, as written")


# --- Leaning toward a fight's named centre (`lean_toward`) ---

## Steps the rig's physics `seconds` long at 60 a second.
func _run_for(seconds: float) -> void:
	for step: int in roundi(seconds * 60.0):
		rig._physics_process(1.0 / 60.0)

func test_with_no_centre_the_focus_is_the_target_as_before() -> void:
	target.global_position = Vector3(2, 0, 1)
	_run_for(2.0)
	assert_almost_eq(rig.global_position, Vector3(2, 0, 1), Vector3.ONE * 0.01)
	assert_almost_eq(rig.lean(), Vector3.ZERO, Vector3.ONE * 0.001)

func test_it_leans_toward_a_far_centre_by_three_metres_at_most() -> void:
	rig.lean_toward = func() -> Variant: return Vector3(0, 0, 10)
	_run_for(4.0)
	assert_almost_eq(rig.lean(), Vector3(0, 0, CameraRig.LEAN_MAX), Vector3.ONE * 0.02, "three metres toward her")
	assert_almost_eq(rig.global_position, Vector3(0, 0, 3), Vector3.ONE * 0.05)

func test_it_never_leans_past_the_midpoint_between_them() -> void:
	rig.lean_toward = func() -> Variant: return Vector3(2, 0, 0)
	_run_for(4.0)
	assert_almost_eq(rig.lean(), Vector3(1, 0, 0), Vector3.ONE * 0.02, "half way to a centre 2 m off")

func test_the_lean_is_smoothed_and_eases_off_when_the_centre_is_gone() -> void:
	var centre: Array = [Vector3(0, 0, 10)]
	rig.lean_toward = func() -> Variant: return centre[0]
	_run_for(0.1)
	assert_between(rig.lean().z, 0.05, 1.5, "not at once")
	_run_for(4.0)
	centre[0] = null
	_run_for(0.1)
	assert_between(rig.lean().z, 0.5, 2.99, "eased off, not cut")
	_run_for(4.0)
	assert_almost_eq(rig.lean(), Vector3.ZERO, Vector3.ONE * 0.02, "gone")

func test_the_players_turn_and_zoom_are_untouched() -> void:
	rig.rotate_by(PI / 2)
	rig.zoom_by(2)
	rig.lean_toward = func() -> Variant: return Vector3(-10, 0, 0)
	_run_for(4.0)
	assert_almost_eq(rig.rotation.y, PI / 2, 0.0001)
	assert_almost_eq(rig.distance, 14.0, 0.0001)
	# The lean is in the world's axes: toward her whatever the turn.
	assert_almost_eq(rig.lean(), Vector3(-CameraRig.LEAN_MAX, 0, 0), Vector3.ONE * 0.02)

func test_the_lean_follows_the_target_and_snaps_with_it() -> void:
	rig.lean_toward = func() -> Variant: return Vector3(0, 0, 10)
	_run_for(4.0)
	target.global_position = Vector3(0, 0, 9)
	rig.snap_to_target()
	assert_almost_eq(rig.global_position, Vector3(0, 0, 9.5), Vector3.ONE * 0.05, "at most half way, snapped")

func test_a_rooms_look_ahead_is_counted_so_the_focus_comes_to_the_midpoint() -> void:
	rig.look_ahead = 2.0
	rig.lean_toward = func() -> Variant: return Vector3(0, 0, 1.5)
	_run_for(4.0)
	assert_almost_eq(rig.lean(), Vector3(0, 0, 2.75), Vector3.ONE * 0.02, "the look-ahead's 2 m back, and half way to her")
	assert_almost_eq(rig.global_position, Vector3(0, 0, 0.75), Vector3.ONE * 0.05, "the focus at the midpoint")
