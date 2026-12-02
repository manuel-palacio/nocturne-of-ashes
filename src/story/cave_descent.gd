class_name CaveDescent
extends ChapterScript
## The Fragua's own script (`ChapterScript`), for the rooms below the first hall: the descent into the
## Cave of Hercules, the flooded gallery (`FLOODED_GALLERY`) and the hall of the locks
## (`HALL_OF_LOCKS`). The haven and the vault are not its own: they play by their rooms and characters
## alone. The hall holds the closing card (`Room.story_rests`, after its lock is open and its fight
## over). What it does now: opening the hall's wheels (`WheelLock.opened`) wakes the four wardens set to
## guard them, and they are awake again on coming back to a hall whose lock is open.
##
## What it will do: its lines said by place (`place_lines`, `say_by_place()`, said from `tick()`),
## its fights woken, its choices, the wheels' moments read from the lock's flags and count
## (`WheelLock`), all started as conversations once nothing holds the screen.

const FLOODED_GALLERY: StringName = &"flooded_gallery"
const HALL_OF_LOCKS: StringName = &"hall_of_locks"
## The hall's lock of wheels, by its node's name, and the wardens its opening wakes, by their markers.
const WHEELS: StringName = &"Wheels"
const WARDENS: Array[StringName] = [&"EnemySpawnWarden1", &"EnemySpawnWarden2", &"EnemySpawnWarden3", &"EnemySpawnWarden4"]


func _init() -> void:
	rooms = [FLOODED_GALLERY, HALL_OF_LOCKS]


func begin_room(room: Room, state: GameState) -> void:
	super(room, state)
	if room.room_id != HALL_OF_LOCKS:
		return
	var lock := room.get_node_or_null(NodePath(WHEELS)) as WheelLock
	if lock == null:
		return
	if lock.is_open():
		_wake_wardens()
	else:
		lock.opened.connect(_wake_wardens)


## The wardens standing as statues in their niches come for the party, and that they are woken is kept
## in the state and the last checkpoint (`Encounter.woken_flag()`, `Main.keep()`): a fall, a reload or a
## return to the hall finds them awake from the room's start, so the party does not arrive in a quiet
## room (healed) before their fight, and a fall restarts it from that checkpoint.
func _wake_wardens() -> void:
	_encounter.wake(WARDENS)
	if _keep.is_valid():
		_keep.call(func(kept: GameState) -> void:
			for marker: StringName in WARDENS:
				kept.set_flag(Encounter.woken_flag(HALL_OF_LOCKS, marker)))


func tick(state: GameState, room: Room, _delta: float) -> void:
	if _encounter.is_scripted_fight_on() or not _free.call():
		return
	say_by_place(state, room)
