# tests/rooms/test_water_drift.gd
extends GutTest
## The water moves: a `WaterDrift` among the room's lights slides the water material's texture slowly,
## so its ripples drift; it stops while the world is held (a pause), as the flames' flicker does. A room
## without water has none.

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


func test_the_gallerys_water_drifts_and_stops_under_a_hold() -> void:
	main = Story.boot(self, PageBoot.below(&"flooded_gallery"))
	await wait_physics_frames(4)
	var drifts: Array[Node] = main.room.air().find_children("*", "WaterDrift", true, false)
	assert_eq(drifts.size(), 1, "one drift, among the lights")
	var water: StandardMaterial3D = drifts[0].get(&"material")
	assert_eq(water.resource_path, "res://resources/materials/water.tres", "the water's own material")
	var start: Vector3 = water.uv1_offset
	await wait_seconds(0.5)
	assert_ne(water.uv1_offset, start, "it moves")
	main.player.health_floor = 1
	main.set_paused(true)
	await wait_process_frames(2)
	var held: Vector3 = water.uv1_offset
	await wait_seconds(0.5)
	assert_eq(water.uv1_offset, held, "held with the world")
	main.set_paused(false)
	await wait_seconds(0.3)
	assert_ne(water.uv1_offset, held, "and moves again")


func test_rooms_without_water_have_no_drift() -> void:
	for room_id: StringName in Main.ROOMS:
		var room: Room = Main.room_scene(room_id).instantiate()
		var has_water: bool = room.find_children("*", "Water", true, false).size() > 0
		assert_eq(room.find_children("*", "WaterDrift", true, false).size(), 1 if has_water else 0, String(room_id))
		room.free()
