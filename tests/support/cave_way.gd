class_name CaveWay
extends RefCounted
## Test helper: the way below the first hall played to its end without fighting, for tests about what
## lies at its end (the closing card at the last door). From the flooded gallery, through its way on to
## the hall of the locks, its doorway's guard felled, the three wheels turned in their order by Álvar,
## and the wardens they wake felled: the hall is quiet and its lock open, where the story rests.

const HALL: StringName = &"hall_of_locks"
const LOCK: StringName = &"hall_of_locks_wheels"
const ORDER: Array[StringName] = [&"goth", &"moor", &"castile"]


## Fells every enemy of `main`'s room that is awake (not standing as scenery for the story).
static func fell_the_awake(test: GutTest, main: Main) -> void:
	var encounter := main.find_child("Encounter") as Encounter
	for enemy: Unit in main.enemies:
		if enemy.is_alive() and not encounter.is_staged(enemy):
			enemy.take_hit(Arena.LETHAL)
	await test.wait_physics_frames(3)


## From the gallery (or anywhere a door named `OnDoor` leads on to the hall), on to the last door: the
## doorway's guard felled, the wheels turned, the wardens felled.
static func from_the_gallery_to_the_last_door(test: GutTest, main: Main) -> void:
	(main.room.find_child("OnDoor") as Door).use(main.player)
	await test.wait_physics_frames(5)
	await in_the_hall_to_the_last_door(test, main)


## In the hall of the locks: its doorway's guard felled, the wheels turned in order by Álvar, and the
## wardens they wake felled.
static func in_the_hall_to_the_last_door(test: GutTest, main: Main) -> void:
	await fell_the_awake(test, main)
	var lock := main.room.get_node("Wheels") as WheelLock
	for wheel_id: StringName in ORDER:
		lock.turn(lock.wheel(wheel_id), main.player)
	await test.wait_physics_frames(3)
	await fell_the_awake(test, main)
	await test.wait_process_frames(3)


## Sets in `state` what the hall's end leaves: its fights over (the wardens fallen) and its lock open, so the party arriving
## there finds the story resting.
static func rested(state: GameState) -> GameState:
	state.set_flag(&"hall_of_locks_cleared")
	state.set_flag(WheelLock.open_flag(LOCK))
	for wheel_id: StringName in ORDER:
		state.set_flag(WheelLock.turned_flag(LOCK, wheel_id))
	for marker: StringName in CaveDescent.WARDENS:
		state.set_flag(Encounter.fallen_flag(HALL, marker))
	return state
