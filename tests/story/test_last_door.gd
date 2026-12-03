# tests/story/test_last_door.gd
extends GutTest
## The hall of the locks' last door opens for real: its two leaves hang by their hinges and swing (the
## scene's `swing`), and once the story has opened it (`CaveDescent.LAST_DOOR_OPEN`) it stands open on
## every return and leads on to the first lock. Until the voice behind it is heard it stays shut, says
## what it says, and no party gets through it, by its use or on foot; once heard, it opens from within
## (`LastLock`, tested in `test_last_lock.gd`) and the story no longer rests at it.

var main: Main


func after_each() -> void:
	Story.finish(main)


## The party at the last door; with `heard`, the voice behind it heard (where the story rested in the
## last build); with `opened`, the door opened by the story. The chapter's script is held
## (`ChapterScript.enabled`), so the door is seen alone, without the moments at it (the voice, the door
## opening and the party taken through).
func _at_the_door(opened: bool = false, heard: bool = true) -> void:
	var state: GameState = CaveWay.quiet(PageBoot.at_the_last_door())
	if not heard:
		state.set_flag(CaveDescent.DOOR_HEARD, false)
	if opened:
		state.set_flag(CaveDescent.LAST_DOOR_OPEN)
	main = Story.boot(self, state)
	(main.get_node("Chapter_fragua") as ChapterScript).enabled = false
	await wait_physics_frames(5)
	main.player.global_position = (main.room.find_child("Mark_Door") as Node3D).global_position
	await wait_physics_frames(3)


func _leaf(leaf_name: String) -> Node3D:
	return main.room.find_child(leaf_name, true, false) as Node3D


func _use_the_door() -> void:
	var door := main.room.find_child("LastDoor") as Door
	main.player.global_position = door.global_transform * door.use_mark_position()
	await wait_physics_frames(2)
	door.use(main.player)
	await wait_physics_frames(8)


func test_until_the_story_opens_it_the_door_stays_shut_and_nobody_gets_through() -> void:
	await _at_the_door(false, false)
	assert_eq(_leaf("LastDoorLeafWest").rotation.y, 0.0, "shut")
	assert_eq(_leaf("LastDoorLeafEast").rotation.y, 0.0, "shut")
	await _use_the_door()
	assert_eq(main.room.room_id, &"hall_of_locks", "used, it does not open")
	assert_string_contains(main.hud.notice(), "Barred", "it says what it says")
	# On foot: sent beyond it, Álvar stops before its leaves.
	main.player.order_move(Vector3(0, 0, -9.5))
	await wait_seconds(3.0)
	assert_gt(main.player.global_position.z, -7.0, "nobody walks through it")
	assert_eq(main.room.room_id, &"hall_of_locks")


func test_the_story_rests_at_it_no_more() -> void:
	await _at_the_door()
	await wait_physics_frames(5)
	assert_false(main.hud.is_closing_open(), "no closing card at the last door")
	assert_false(main.room.story_rests)


func test_opened_by_the_story_it_stands_open_and_leads_to_the_first_lock() -> void:
	await _at_the_door(true)
	assert_almost_eq(_leaf("LastDoorLeafWest").rotation_degrees.y, 95.0, 0.01, "the west leaf open, away from the hall")
	assert_almost_eq(_leaf("LastDoorLeafEast").rotation_degrees.y, -95.0, 0.01, "and the east")
	await _use_the_door()
	assert_eq(main.room.room_id, &"first_lock", "through it to the first lock")
	assert_eq(main.state.entry, &"start", "at its way in")


## A scene swings a leaf open about its hinge (`do swing("LastDoorLeafWest", 95, 1.5)`): it turns away
## from the hall, into the dark beyond, and the bars drawn on the east jamb are not in its way.
func test_a_scene_swings_the_leaves_open_away_from_the_hall() -> void:
	await _at_the_door()
	var runner := main.find_child("SceneRunner", true, false) as SceneRunner
	var leaf: Node3D = _leaf("LastDoorLeafWest")
	var edge_before: Vector3 = leaf.global_transform * Vector3(1.49, 1.0, 0)
	await runner.swing("LastDoorLeafWest", 95.0, 0.5)
	var edge: Vector3 = leaf.global_transform * Vector3(1.49, 1.0, 0)
	assert_lt(edge.z, edge_before.z - 1.2, "its free edge swung away from the hall")
	var east: Node3D = _leaf("LastDoorLeafEast")
	await runner.swing("LastDoorLeafEast", -95.0, 0.5)
	assert_lt((east.global_transform * Vector3(-1.49, 1.0, 0)).z, edge_before.z - 1.2, "and the east's")
