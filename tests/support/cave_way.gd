class_name CaveWay
extends RefCounted
## Test helper: the way below the first hall played to its end without fighting, for tests about what
## lies at its end (the last door, which opens from within, and the first lock beyond it). From the flooded gallery, through its way on to
## the hall of the locks, its doorway's guard felled, the three wheels turned in their order by Álvar,
## the opening talked through and the wardens it wakes felled, Gonzalo's word and the door's moment
## talked through: the hall is quiet, its lock open and the voice behind the door heard; the door's
## moment goes on (`LastLock`) and the party is taken through to the first lock, whose conversations are
## talked through too, as far as its fight.

const HALL: StringName = &"hall_of_locks"
const LOCK: StringName = &"hall_of_locks_wheels"
const ORDER: Array[StringName] = [&"goth", &"moor", &"castile"]
## The conversations of arriving below and of the hall's middle, said: for tests about something else,
## the party below as if they had been heard (`quiet()`).
const SAID: Array[StringName] = [&"cave_stair_spoken", &"captain_spoke", &"zahra_spoke_of_his_men"]


## `state` with the descent's conversations of arriving and of the hall's middle said (`SAID`).
static func quiet(state: GameState) -> GameState:
	for flag: StringName in SAID:
		state.set_flag(flag)
	return state


## A state below the first hall at the start of `room_id`, as `PageBoot.below()`, made `quiet()`.
static func below(room_id: StringName) -> GameState:
	return quiet(PageBoot.below(room_id))


## Fells every enemy of `main`'s room that is awake (not standing as scenery for the story).
static func fell_the_awake(test: GutTest, main: Main) -> void:
	var encounter := main.find_child("Encounter") as Encounter
	for enemy: Unit in main.enemies:
		if enemy.is_alive() and not encounter.is_staged(enemy):
			enemy.take_hit(Arena.LETHAL)
	await test.wait_physics_frames(3)


## Talks through the conversations that come, one after another, taking the first of each choice,
## until none has come for a moment.
static func talk_through(test: GutTest, main: Main) -> void:
	var quiet_frames: int = 0
	while quiet_frames < 10:
		await test.wait_physics_frames(2)
		if not main.is_talking():
			quiet_frames += 1
			continue
		quiet_frames = 0
		var card := main.hud.find_child("StoryCard", true, false) as StoryCard
		if card != null and card.is_open():
			if card.accepts_answer():
				card.close()
			continue
		if main.dialogue.line_text().is_empty():
			continue
		if not main.dialogue.choice_texts().is_empty():
			main.dialogue.choose(0)
		else:
			main.dialogue.advance()


## Turns the hall's wheels in their order by Álvar and talks through the opening: the wardens wake.
static func open_the_lock(test: GutTest, main: Main) -> void:
	var lock := main.room.get_node("Wheels") as WheelLock
	for wheel_id: StringName in ORDER:
		lock.turn(lock.wheel(wheel_id), main.player)
	await talk_through(test, main)


## From the gallery (or anywhere a door named `OnDoor` leads on to the hall), on to the last door: the
## gallery's east end taken as heard (`PageBoot.GALLERY_BEHIND`), then the hall as
## `in_the_hall_to_the_last_door()`. The way is played with the engine sped up (`VaultFight.speed_up()`,
## each tick still 1/60 s of game time), its scenes' walks and waits taking a twelfth of the clock's
## time, until the talk is over: then the engine is back at its own pace.
static func from_the_gallery_to_the_last_door(test: GutTest, main: Main) -> void:
	VaultFight.speed_up()
	await talk_through(test, main)
	for flag: StringName in PageBoot.GALLERY_BEHIND:
		main.state.set_flag(flag)
	(main.room.find_child("OnDoor") as Door).use(main.player)
	await test.wait_physics_frames(5)
	await in_the_hall_to_the_last_door(test, main)
	VaultFight.slow_down()


## In the hall of the locks: the captain heard, his guard felled, Zahra's word on them taken as heard,
## the wheels turned in order by Álvar and the opening talked through, the wardens it wakes felled, and
## at the last door Gonzalo's word and the door's moment talked through.
static func in_the_hall_to_the_last_door(test: GutTest, main: Main) -> void:
	await talk_through(test, main)
	await fell_the_awake(test, main)
	main.state.set_flag(CaveDescent.HIS_MEN)
	await open_the_lock(test, main)
	await fell_the_awake(test, main)
	main.player.global_position = (main.room.find_child("Mark_Door") as Node3D).global_position
	await talk_through(test, main)
	await test.wait_process_frames(3)


## Sets in `state` what the hall's end leaves: its fights over (the doorway's and the wardens fallen), its lock open and
## the door's moment heard, so the party arriving there finds the story resting.
static func rested(state: GameState) -> GameState:
	state.set_flag(&"hall_of_locks_cleared")
	state.set_flag(WheelLock.open_flag(LOCK))
	for wheel_id: StringName in ORDER:
		state.set_flag(WheelLock.turned_flag(LOCK, wheel_id))
	for marker: StringName in CaveDescent.WARDENS + CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(HALL, marker))
	for flag: StringName in PageBoot.HALL_ENDED:
		state.set_flag(flag)
	return state
