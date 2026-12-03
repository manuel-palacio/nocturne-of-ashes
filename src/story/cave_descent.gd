class_name CaveDescent
extends ChapterScript
## The Fragua's own script (`ChapterScript`), for the rooms below the first hall: the descent into the
## Cave of Hercules, the flooded gallery (`FLOODED_GALLERY`) and the hall of the locks
## (`HALL_OF_LOCKS`). The haven and the vault are not its own: they play by their rooms and characters
## alone. Each moment is a conversation of `DIALOGUE`, started once its time has come and nothing holds
## the screen; what a conversation sets (its flags, at its end a checkpoint) is what keeps it from
## coming again, so a fall, a reload or a return finds each moment done or still to come, never half.
##
## The gallery: Gonzalo's word at the foot of the stair on arriving (`STAIR_SPOKEN`), the party's breath
## caught on the way down (`_catch_breath()`); the archers' fight
## is the room's own (its enemies awake from the start). Past it, east of `Mark_Talk2`, Zahra on Álvar's
## faith (`FAITH_ASKED`); once the leader is east of `Mark_Talk3` with the world quiet and the gallery's
## fight won, the wall and its candle (`WALL_READ`), then the wounded sergeant's choice
## (`SERGEANT_ANSWERED`): lines across the way
## (`PlaceLine.past`), so no route misses them; the way on to the hall waits for that answer (its door's
## `needs_flags`). Coming north out of the sergeant's bay, Zahra asks Gonzalo how long he has served
## (`GONZALO_ASKED`).
##
## The hall: the captain's word on arriving, while he stands; he and his four stand held in the doorway
## (staged) until it has been said, then wake into the room's own fight (`_wake_the_doorway()`), so the
## word is never lost to a first blow.
## Once it is over and the leader stands in the doorway (`Mark_Doorway`), its fallen before him, Zahra on
## the sergeant's men (`HIS_MEN`, coloured by the sergeant's answer). The wheels (`WheelLock`) are the player's: after two
## wrong orders, with the world quiet, Zahra works the order out aloud (`ORDER_SAID`); once the lock is
## open, with the world quiet, two of the door's bars draw and the four wardens set to guard the wheels
## wake (`WARDENS_WOKEN`, a plain fight the conversation asks for, so their waking is in the state). With
## them fallen, past `Mark_Talk2`, Álvar on the stone that did not bleed (`NOTHING_BLED`), then Gonzalo's
## word (`GONZALO_SPOKE`), and at the door the last bar and the
## voice behind it (`DOOR_HEARD`), after which the door opens from within (`LastLock`, this script's
## sequel for the room beyond). The door's bars are drawn as those flags have them whenever the hall is
## entered (`begin_room()`).
##
## Its rooms' own hints (`Hints.declare()`), declared as each is entered: the archers, once a bolt has
## been shot at the party; the doorway, once the captain of the hall's mouth is awake and standing; and
## the scarce Blood, once the party's Blood (`Party.blood_share()`) first falls under a third, in a fight
## or out of one.

const DIALOGUE: Resource = preload("res://dialogue/cave.dialogue")
const FLOODED_GALLERY: StringName = &"flooded_gallery"
const HALL_OF_LOCKS: StringName = &"hall_of_locks"
## The rooms below the first hall, where the Blood is scarce.
const BELOW: Array[StringName] = [FLOODED_GALLERY, HALL_OF_LOCKS]
## The hall's lock of wheels, by its node's name.
const WHEELS: StringName = &"Wheels"
## The gallery's fight (the archers on the ledge, the men-at-arms on the walk), by markers.
const ARCHERS: Array[StringName] = [&"EnemySpawnArcher1", &"EnemySpawnArcher2"]
const GALLERY_FIGHT: Array[StringName] = [&"EnemySpawnArcher1", &"EnemySpawnArcher2", &"EnemySpawnMan1",
	&"EnemySpawnMan2", &"EnemySpawnMan3"]
## The wounded sergeant in his bay.
const SERGEANT: StringName = &"EnemySpawnSergeantWounded"
## The doorway's fight: the captain and his four.
const CAPTAIN: StringName = &"EnemySpawnCaptain"
const DOORWAY_FIGHT: Array[StringName] = [&"EnemySpawnCaptain", &"EnemySpawnMan1", &"EnemySpawnMan2",
	&"EnemySpawnMan3", &"EnemySpawnMan4"]
## The wardens the wheels wake, by their markers.
const WARDENS: Array[StringName] = [&"EnemySpawnWarden1", &"EnemySpawnWarden2", &"EnemySpawnWarden3", &"EnemySpawnWarden4"]
## The door's three bars, by their nodes' names: the wheels draw the first two, a hand the last.
const BARS_BY_WHEELS: Array[StringName] = [&"Bar1", &"Bar2"]
const LAST_BAR: StringName = &"Bar3"
## Where a drawn bar stands, along its x, in metres: out of its staples, its west end just clear of the
## last, lying across the east jamb into the corner's pier, where it is seen (as the conversations draw
## it, `do slide(...)`).
const BAR_DRAWN: float = 3.25

## The flags the conversations set at their moments.
const STAIR_SPOKEN: StringName = &"cave_stair_spoken"
const FAITH_ASKED: StringName = &"zahra_asked_of_faith"
const WALL_READ: StringName = &"cave_wall_read"
const SERGEANT_ANSWERED: StringName = &"sergeant_answered"
const GONZALO_ASKED: StringName = &"zahra_asked_gonzalo"
const CAPTAIN_SPOKE: StringName = &"captain_spoke"
const HIS_MEN: StringName = &"zahra_spoke_of_his_men"
const ORDER_SAID: StringName = &"zahra_said_the_order"
const WARDENS_WOKEN: StringName = &"hall_of_locks_wardens_woken"
const NOTHING_BLED: StringName = &"nothing_bled_spoken"
const GONZALO_SPOKE: StringName = &"gonzalo_spoke"
const DOOR_HEARD: StringName = &"last_door_heard"
## Set by the story once the last door is opened from within (Task 4's scene): its leaves stand open and
## it leads on to the first lock (`Door.needs_flags` in the hall). Until then it stays shut.
const LAST_DOOR_OPEN: StringName = &"last_door_open"
## The last door's leaves by their nodes' names, and how far each stands turned about its hinge, in
## degrees, once open: away from the hall, into the dark beyond.
const LEAVES_OPEN: Dictionary = {&"LastDoorLeafWest": 95.0, &"LastDoorLeafEast": -95.0}
## The rooms' own hints (`_declare_hints()`): their texts, English source texts.
const ARCHERS_HINT: String = "Crossbowmen hit hard from across the water. Still one with Baleful Eye, or close in on them: wading is slow."
const DOORWAY_HINT: String = "A doorway lets few through at once. Put Gonzalo in it: Tab to him, click the doorway, Tab back."
const SCARCE_HINT: String = "Below the first hall a feed gives less Blood. Spend it where it counts."
## The scene of the hall's captain, whose standing awake brings the doorway hint.
const CAPTAIN_SCENE: String = "res://scenes/units/captain.tscn"
## Wrong orders after which Zahra says the order aloud.
const WRONG_BEFORE_THE_ORDER: int = 2
## The leader this near `Mark_Door`, flat, in metres, hears the door's moment.
const AT_THE_DOOR: float = 2.5


func _init() -> void:
	rooms = [FLOODED_GALLERY, HALL_OF_LOCKS]
	# On the walk past the fight, once it is won: Zahra on Álvar's crossing himself. Across the way, west
	# of the east end, so it comes before the wall whatever the route.
	var faith := PlaceLine.at(FLOODED_GALLERY, "Mark_Talk2", DIALOGUE, "faith", FAITH_ASKED)
	faith.past = Vector3.RIGHT
	faith.needs_down = GALLERY_FIGHT
	place_lines.append(faith)
	# The gallery's east end, past its fight: the wall first, then the sergeant; across the way, so no
	# route misses them, and only with the world quiet (the candle's niche is also on the dry way round
	# to the archers).
	# Both wait for the gallery's fight to be won, as faith does: not with the archers alive on the
	# ledge, out of the quiet's reach of the bay.
	var wall := PlaceLine.at(FLOODED_GALLERY, "Mark_Talk3", DIALOGUE, "candle", WALL_READ)
	wall.past = Vector3.RIGHT
	wall.needs_down = GALLERY_FIGHT
	place_lines.append(wall)
	var sergeant := PlaceLine.at(FLOODED_GALLERY, "Mark_Talk3", DIALOGUE, "sergeant", SERGEANT_ANSWERED)
	sergeant.past = Vector3.RIGHT
	sergeant.needs_flags = [WALL_READ]
	sergeant.needs_down = GALLERY_FIGHT
	place_lines.append(sergeant)
	# Out of the sergeant's bay (south of the walk's middle) toward the way on: Zahra asks Gonzalo.
	var asked := PlaceLine.at(FLOODED_GALLERY, "Mark_Talk2", DIALOGUE, "served", GONZALO_ASKED)
	asked.past = Vector3.FORWARD
	asked.needs_flags = [SERGEANT_ANSWERED]
	place_lines.append(asked)
	# In the doorway, its fallen before the party (the way runs north from it): Zahra on the sergeant's
	# men, once they have fallen. Into the hall past its middle: Gonzalo, once the wardens have; then
	# the door's moment at the door.
	var his_men := PlaceLine.at(HALL_OF_LOCKS, "Mark_Doorway", DIALOGUE, "his_men", HIS_MEN)
	his_men.past = Vector3.FORWARD
	his_men.needs_down = DOORWAY_FIGHT
	place_lines.append(his_men)
	var bled := PlaceLine.at(HALL_OF_LOCKS, "Mark_Talk2", DIALOGUE, "bled", NOTHING_BLED)
	bled.past = Vector3.FORWARD
	bled.needs_flags = [WARDENS_WOKEN]
	bled.needs_down = WARDENS
	place_lines.append(bled)
	var gonzalo := PlaceLine.at(HALL_OF_LOCKS, "Mark_Talk2", DIALOGUE, "gonzalo", GONZALO_SPOKE)
	gonzalo.past = Vector3.FORWARD
	gonzalo.needs_flags = [WARDENS_WOKEN, NOTHING_BLED]
	gonzalo.needs_down = WARDENS
	place_lines.append(gonzalo)
	var door := PlaceLine.at(HALL_OF_LOCKS, "Mark_Door", DIALOGUE, "door", DOOR_HEARD)
	door.radius = AT_THE_DOOR
	door.needs_flags = [GONZALO_SPOKE]
	place_lines.append(door)


## The room `room` has just been entered with `state`: in the hall, the door's bars stand as the story
## has drawn them.
func begin_room(room: Room, state: GameState) -> void:
	super(room, state)
	# The Cave's own hints, in the Cave's two rooms only: a room this script comes to own after them
	# declares its own.
	if BELOW.has(room.room_id):
		_declare_hints()
	if room.room_id != HALL_OF_LOCKS:
		return
	# Arriving in the hall, by its door or by a reload, the party has caught its breath: the arrival's
	# checkpoint, where a fall at the doorway begins again, holds it whole.
	_catch_breath()
	_wake_the_doorway(state)
	for bar: StringName in BARS_BY_WHEELS:
		_draw_bar(room, bar, state.has_flag(WARDENS_WOKEN))
	_draw_bar(room, LAST_BAR, state.has_flag(DOOR_HEARD))
	if state.has_flag(LAST_DOOR_OPEN):
		for leaf_name: StringName in LEAVES_OPEN:
			var leaf := room.find_child(String(leaf_name), true, false) as Node3D
			if leaf != null:
				leaf.rotation_degrees.y = LEAVES_OPEN[leaf_name]


## Declares the hints of the rooms below (`CaveDescent`), most urgent first: the archers and the doorway
## before stone, the scarce Blood before the Fury.
func _declare_hints() -> void:
	if _hints == null:
		return
	_hints.declare(HintRule.make(&"archers", ARCHERS_HINT, _encounter.has_shot_at_party, &"stone", false, true))
	_hints.declare(HintRule.make(&"doorway", DOORWAY_HINT, _captain_standing, &"stone", false, true))
	_hints.declare(HintRule.make(&"scarce", SCARCE_HINT,
			func() -> bool: return _party.blood_share() * 3.0 < 1.0, &"fury", true))


## Whether the hall's captain stands awake.
func _captain_standing() -> bool:
	return _encounter.enemies.any(func(enemy: Unit) -> bool:
		return enemy.is_alive() and enemy.scene_file_path == CAPTAIN_SCENE and not _encounter.is_staged(enemy))


func _draw_bar(room: Room, bar_name: StringName, drawn: bool) -> void:
	var bar := room.find_child(String(bar_name), true, false) as Node3D
	if bar != null and drawn:
		bar.position.x = BAR_DRAWN


func tick(state: GameState, room: Room, _delta: float) -> void:
	if room.room_id == HALL_OF_LOCKS:
		_wake_the_doorway(state)
	if _encounter.is_scripted_fight_on() or not _free.call() or not _all_standing():
		return
	if room.room_id == FLOODED_GALLERY:
		if not state.has_flag(STAIR_SPOKEN):
			_catch_breath()
			_talk.call(DIALOGUE, "stair")
			return
		say_by_place(state, room)
	elif room.room_id == HALL_OF_LOCKS:
		_hall(state, room)


## The party has caught its breath: everyone on their feet, with full health, their Blood as it is. On
## the stair down (the gallery's fight is met whole, whatever the first hall left), on arriving in the
## hall (the doorway's), and as the lock opens (the wardens'); each is kept by the checkpoint that
## follows (the stair's and the opening's conversation ends, the arrival's), where a fall begins again.
func _catch_breath() -> void:
	for member: Unit in _party.members:
		if not member.is_alive():
			member.revive()
		member.stats.heal(member.stats.max_health)


## Whether the three of the party are in it and on their feet: the conversations below speak of and to
## all three, and wait for a companion who fell to rise (at once when a fight is won, else after a
## moment's calm).
func _all_standing() -> bool:
	for member: StringName in GameState.MEMBERS:
		var found: bool = false
		for unit: Unit in _party.members:
			if unit.member_id == member:
				found = unit.is_alive()
		if not found:
			return false
	return true


## The captain and his four, held in the doorway until his word, wake into the room's own fight once it
## has been said (or once he has fallen some other way): unalerted, they hold the doorway and come as
## they see the party, as they did standing there from the start.
func _wake_the_doorway(state: GameState) -> void:
	var captain: Unit = _encounter.enemy_named(CAPTAIN)
	if not state.has_flag(CAPTAIN_SPOKE) and captain != null and captain.is_alive():
		return
	var held: Array[StringName] = []
	for marker: StringName in DOORWAY_FIGHT:
		var enemy: Unit = _encounter.enemy_named(marker)
		if enemy != null and enemy.is_alive() and _encounter.is_staged(enemy):
			held.append(marker)
	if not held.is_empty():
		_encounter.wake(held, false)


func _hall(state: GameState, room: Room) -> void:
	var captain: Unit = _encounter.enemy_named(CAPTAIN)
	if not state.has_flag(CAPTAIN_SPOKE) and captain != null and captain.is_alive():
		_talk.call(DIALOGUE, "captain")
		return
	if say_by_place(state, room):
		return
	var lock := room.get_node_or_null(NodePath(WHEELS)) as WheelLock
	if lock == null or _encounter.enemies_awake() > 0 or _encounter.fight_is_on():
		return
	if lock.is_open():
		if not state.has_flag(WARDENS_WOKEN):
			_catch_breath()
			_talk.call(DIALOGUE, "opened")
		return
	if lock.wrong_tries() >= WRONG_BEFORE_THE_ORDER and not state.has_flag(ORDER_SAID):
		_talk.call(DIALOGUE, "order")
