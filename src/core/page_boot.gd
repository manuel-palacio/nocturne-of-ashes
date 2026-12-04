class_name PageBoot
extends RefCounted
## What the page's parameters do to how `Main` starts; applied before `Main` is ready. Off the web
## there are none, and `Main` starts as it was set up.
##
## - `skirmish=1`: the vault skirmish, with no title and no save, whatever scene holds `Main`.
## - `probe=1`: in a story, the title is skipped, unless `title=1`: the game goes on from a usable
##   save, else starts new. The parameters below take effect only with it, and only where `ProbeGate`
##   allows the probe: in the public build `probe=1` and they are all ignored.
## - `fresh=1`: the save is cleared before anything reads it. Without `probe=1` it is ignored, so a
##   shared or bookmarked link cannot wipe a player's progress.
## - `at=vault`, with `probe=1` and `fresh=1`: the story starts as `haven_finished()`, with no opening.
## - `at=flooded_gallery` or `at=hall_of_locks`, with them: the story starts at that room's start, the
##   first hall cleared (`below()`); `at=last_door`: in the hall of the locks as its end leaves it, its
##   fight over and its lock open, where the story rests (`at_the_last_door()`).

## The rooms below the first hall a probe may start in (`at=`).
const BELOW: Array[StringName] = [&"flooded_gallery", &"hall_of_locks"]
## The hall's lock of wheels, by its id, and their order.
const HALL_LOCK: StringName = &"hall_of_locks_wheels"
const HALL_ORDER: Array[StringName] = [&"goth", &"moor", &"castile"]

## The story flags set by the gallery below the first hall once it is behind the party.
const GALLERY_BEHIND: Array[StringName] = [&"flooded_gallery_cleared", &"cave_stair_spoken", &"cave_wall_read",
	&"sergeant_fed", &"sergeant_answered", &"zahra_asked_of_faith", &"zahra_asked_gonzalo"]
## The story flags set in the hall of the locks by its last door.
const HALL_ENDED: Array[StringName] = [&"captain_spoke", &"zahra_spoke_of_his_men", &"hall_of_locks_wardens_woken",
	&"nothing_bled_spoken", &"gonzalo_spoke", &"last_door_heard"]

## The story flags set by the end of the haven.
const HAVEN_FLAGS: Array[StringName] = [
	&"met_malakor", &"zahra_joined", &"gonzalo_joined", &"captive_done", &"order_given",
]


## Sets up `main` by `params`, the page's parameters by name (as `PageParams.all()` gives them), in a
## build whose features `has_feature` answers for (by default this build's own).
static func configure(
		main: Main, params: Dictionary = PageParams.all(), has_feature: Callable = Callable(OS, "has_feature")
) -> void:
	if params.get("skirmish") == "1":
		main.boot = Main.Boot.SKIRMISH
		main.state = GameState.skirmish()
		main.store = null
		return
	if main.boot != Main.Boot.STORY:
		return
	if not ProbeGate.allows(params, has_feature):
		return
	var fresh: bool = params.get("fresh") == "1"
	if fresh:
		_store(main).clear()
	main.show_title = params.get("title") == "1"
	var at: String = params.get("at", "")
	if fresh and at == "vault":
		main.state = haven_finished()
		main.opening_enabled = false
	elif fresh and StringName(at) in BELOW:
		main.state = below(StringName(at))
		main.opening_enabled = false
	elif fresh and at == "last_door":
		main.state = at_the_last_door()
		main.opening_enabled = false
	elif fresh and at == "wardens":
		main.state = wardens_awake()
		main.opening_enabled = false
	elif main.state == null:
		main.state = _store(main).load_state()


## A story state as if the haven were finished: everyone has joined, Álvar knows both his Gifts, the
## haven's flags are set, and the party is entering the vault from the haven.
static func haven_finished() -> GameState:
	var state := GameState.fragua_beginning()
	for member: StringName in GameState.MEMBERS:
		state.join(member)
		for gift: StringName in GameState.ALL_GIFTS[member]:
			state.learn(member, gift)
	for flag: StringName in HAVEN_FLAGS:
		state.set_flag(flag)
	state.room = &"vault"
	state.entry = &"from_haven"
	return state


## The store of `main`, made now if it has none yet.
static func _store(main: Main) -> SaveStore:
	if main.store == null:
		main.store = SaveStore.new()
	return main.store


## A story state below the first hall: the haven finished, the vault cleared, the party at the start of
## `room_id`; in the hall of the locks, the gallery behind it, its fight won, the wall read and the
## sergeant left living with a drink taken.
static func below(room_id: StringName) -> GameState:
	var state := haven_finished()
	state.set_flag(&"vault_cleared")
	state.room = room_id
	state.entry = &"start"
	if room_id == CaveDescent.HALL_OF_LOCKS:
		for flag: StringName in GALLERY_BEHIND:
			state.set_flag(flag)
		for marker: StringName in CaveDescent.GALLERY_FIGHT:
			state.set_flag(Encounter.fallen_flag(CaveDescent.FLOODED_GALLERY, marker))
	return state


## A story state in the hall of the locks with its four wardens awake: its doorway won, its wheels
## turned, the lock open and the opening heard, the party back in the middle of the hall where the
## opening left it; the wardens' fight on from the start (a frame rate measured with them, `at=wardens`).
static func wardens_awake() -> GameState:
	var state := below(&"hall_of_locks")
	for flag: StringName in [&"captain_spoke", &"zahra_spoke_of_his_men", &"hall_of_locks_cleared",
			CaveDescent.WARDENS_WOKEN]:
		state.set_flag(flag)
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(&"hall_of_locks", marker))
	for wheel: StringName in HALL_ORDER:
		state.set_flag(WheelLock.turned_flag(HALL_LOCK, wheel))
	state.set_flag(WheelLock.open_flag(HALL_LOCK))
	for marker: StringName in CaveDescent.WARDENS:
		state.set_flag(Encounter.woken_flag(&"hall_of_locks", marker))
	return state


## A story state at the last door: in the hall of the locks, its fights over (the wardens' too), its
## wheels turned, the lock open, and the voice behind the door heard: where the last published build's
## story rested, and where this one's door opens from within.
static func at_the_last_door() -> GameState:
	var state := below(&"hall_of_locks")
	state.set_flag(&"hall_of_locks_cleared")
	for flag: StringName in HALL_ENDED:
		state.set_flag(flag)
	for wheel: StringName in HALL_ORDER:
		state.set_flag(WheelLock.turned_flag(HALL_LOCK, wheel))
	state.set_flag(WheelLock.open_flag(HALL_LOCK))
	for warden: int in 4:
		state.set_flag(Encounter.fallen_flag(&"hall_of_locks", StringName("EnemySpawnWarden%d" % (warden + 1))))
	# The doorway's fight is over too: its five, who stand held until the captain's word, are not there.
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(&"hall_of_locks", marker))
	return state
