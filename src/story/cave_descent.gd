class_name CaveDescent
extends ChapterScript
## The Fragua's own script (`ChapterScript`), for the rooms below the first hall: the descent into the
## Cave of Hercules, the flooded gallery (`FLOODED_GALLERY`) and the hall of the locks
## (`HALL_OF_LOCKS`). The haven and the vault are not its own: they play by their rooms and characters
## alone. Until those rooms are built, a stand-in of each holds their ids, and the gallery's holds the
## closing card (`Room.story_rests`); nothing is staged here yet.
##
## What it will do: its lines said by place (`place_lines`, `say_by_place()`, said from `tick()`),
## its fights woken, its choices, the wheels' moments read from the lock's flags and count
## (`WheelLock`), all started as conversations once nothing holds the screen.

const FLOODED_GALLERY: StringName = &"flooded_gallery"
const HALL_OF_LOCKS: StringName = &"hall_of_locks"


func _init() -> void:
	rooms = [FLOODED_GALLERY, HALL_OF_LOCKS]


func tick(state: GameState, room: Room, _delta: float) -> void:
	if _encounter.is_scripted_fight_on() or not _free.call():
		return
	say_by_place(state, room)
