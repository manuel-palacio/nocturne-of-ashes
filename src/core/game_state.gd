class_name GameState
extends RefCounted
## The story progress that outlives a room: Conscience, story flags, who has joined, the Gifts each
## member knows, each member's health and Blood, and where the party is: the chapter (`Chapters`), the
## room and the entry. Whether Álvar is still mortal (`mortal`, before the Turning), and who walks with
## the party without being in it (`following()`). Plain data; it knows nothing of units, rooms or the
## scene tree. `to_dict()` and `from_dict()` turn it into JSON-safe data and back; the chapter, the
## mortal mode, the followers and the counts are optional there, so saves made before them still load (in the
## Fragua, not mortal, nobody following). So is `replay`, the conversation to play again on entering
## a room: one that staged a scripted fight whose sequel has not run yet. So are the counts (`count()`),
## whole numbers by name, such as a lock's wrong tries. So is `after_the_end`: the story's first part
## has been played to its end, and the save rests there.

signal conscience_changed(value: int)
signal flag_changed(key: StringName)
signal member_joined(member: StringName)
## A member left the party (`leave()`).
signal member_left(member: StringName)
signal gift_learned(member: StringName, gift: StringName)
## The Turning: Álvar is no longer mortal.
signal turned
## A figure began walking with the party (`follow()`), or stopped (`unfollow()`).
signal follower_joined(follower: StringName)
signal follower_left(follower: StringName)

## Format of `to_dict()`; data from any other version is not read.
const VERSION: int = 1
const CONSCIENCE_MAX: int = 10
const CONSCIENCE_START: int = 7
## Everyone who can be in the party, in party order.
const MEMBERS: Array[StringName] = [&"alvar", &"zahra", &"gonzalo"]
## Each member's Gifts, in the order they are listed.
const ALL_GIFTS: Dictionary = {
	&"alvar": [&"iron_sinew", &"baleful_eye"],
	&"zahra": [&"mend_flesh", &"blood_lance"],
	&"gonzalo": [&"stone_hide", &"hammerfall"],
}
## Health and Blood of a member with nothing stored: full health, starting Blood.
const NO_VITALS := Vector2i(-1, -1)
## The largest health or Blood stored; whoever applies vitals clamps them to the unit's real maximum.
const VITALS_MAX: int = 10000
## The member who is always in the party.
const LEADER: StringName = &"alvar"
## The start of the flags that keep a member standing aside, and a figure kept in a place (`aside_flag()`,
## `kept_flag()`).
const ASIDE_PREFIX: String = "stands_aside_"
const KEPT_PREFIX: String = "kept:"
## Everyone who can walk with the party without being in it.
const FOLLOWERS: Array[StringName] = [&"elena"]
## Story flags a published build wrote under names since changed, old name -> new; read under the new
## name. The prologue's streets numbered their enemy markers (`EnemySpawn1`…) until they were named for
## who stands there (`EnemySpawnBoy`…), and a flag that a conversation's fight sets embeds the marker's
## name (`Encounter.woken_flag()`). No live save can hold one of these: the quarter has no plain
## conversation fight (its one conversation fight is scripted and writes a replay), so the saves made
## mid-prologue before the rename (`tests/fixtures/saves/prologue/`) do not exercise this table; only the
## test with a synthetic flag does. It stays as a defence in case a plain fight is ever added.
const RENAMED_FLAGS: Dictionary = {
	&"quarter_street_woken_EnemySpawn1": &"quarter_street_woken_EnemySpawnLooter1",
	&"quarter_street_woken_EnemySpawn2": &"quarter_street_woken_EnemySpawnLooter2",
	&"quarter_street_woken_EnemySpawn3": &"quarter_street_woken_EnemySpawnLooter3",
	&"quarter_street_woken_EnemySpawn4": &"quarter_street_woken_EnemySpawnBoy",
	&"gate_way_woken_EnemySpawn1": &"gate_way_woken_EnemySpawnLooter1",
	&"gate_way_woken_EnemySpawn2": &"gate_way_woken_EnemySpawnLooter2",
	&"gate_way_woken_EnemySpawn3": &"gate_way_woken_EnemySpawnLooter3",
	&"gate_way_woken_EnemySpawn4": &"gate_way_woken_EnemySpawnLooter4",
	&"gate_way_woken_EnemySpawn5": &"gate_way_woken_EnemySpawnLooter5",
	&"gate_way_woken_EnemySpawn6": &"gate_way_woken_EnemySpawnForged1",
	&"gate_way_woken_EnemySpawn7": &"gate_way_woken_EnemySpawnForged2",
	&"gate_way_woken_EnemySpawn8": &"gate_way_woken_EnemySpawnMalakor",
	&"gate_way_woken_EnemySpawn9": &"gate_way_woken_EnemySpawnBoy",
}

var conscience: int = CONSCIENCE_START
## The chapter the party is in, one of `Chapters.ORDER`.
var chapter: StringName = Chapters.FRAGUA
var room: StringName
var entry: StringName
## Whether Álvar is still mortal: he has no Blood, no Rites, no feeding and no Fury, and nothing of
## them shows. Ended by `turn()`.
var mortal: bool = false
## The conversation to play from its start on entering the room it names, until the scripted fight it
## staged has had its sequel: `{"room": …, "dialogue": a dialogue file's path, "cue": …}`, all
## strings; empty for none.
var replay: Dictionary = {}
## Whether the story's first part has been played to its end (`Main.end_story()`): Continue shows the
## closing screen, and nothing is played from this state. Written only once true.
var after_the_end: bool = false

var _flags: Dictionary = {}  # StringName -> true
var _joined: Dictionary = {}  # StringName -> true
var _gifts: Dictionary = {}  # StringName member -> {StringName gift: true}
var _vitals: Dictionary = {}  # StringName member -> Vector2i
var _followers: Dictionary = {}  # StringName follower -> true
var _counts: Dictionary = {}  # StringName -> int


## The Fragua's beginning, as a new game began before the prologue was written: Álvar alone at the
## haven's start, the companions' Rites known, Alma at its start, not mortal. `Chapters.beginning()`
## makes any chapter's beginning from it; a new game begins at `Chapters.first()`.
static func fragua_beginning() -> GameState:
	var state := GameState.new()
	state.room = &"haven"
	state.entry = &"start"
	state._joined[LEADER] = true
	for member: StringName in [&"zahra", &"gonzalo"]:
		for gift: StringName in ALL_GIFTS[member]:
			state._add_gift(member, gift)
	return state


static func skirmish() -> GameState:
	var state := GameState.new()
	state.room = &"vault"
	state.entry = &"start"
	for member: StringName in MEMBERS:
		state._joined[member] = true
		for gift: StringName in ALL_GIFTS[member]:
			state._add_gift(member, gift)
	return state


func change_conscience(delta: int) -> void:
	var value: int = clampi(conscience + delta, 0, CONSCIENCE_MAX)
	if value == conscience:
		return
	conscience = value
	conscience_changed.emit(conscience)


func set_flag(key: StringName, on: bool = true) -> void:
	if has_flag(key) == on:
		return
	if on:
		_flags[key] = true
	else:
		_flags.erase(key)
	flag_changed.emit(key)


## Every flag set whose key begins with `prefix`, in no set order.
func flags_with_prefix(prefix: String) -> Array[StringName]:
	var found: Array[StringName] = []
	for key: StringName in _flags:
		if String(key).begins_with(prefix):
			found.append(key)
	return found


## The flag a member's standing out of the fight of `room` is kept by (`SceneRunner.stand_out()`):
## `stands_aside_<room>:<member>`, set while he stands aside, so a fall or a reload in that room, while
## its fight is woken and not won, finds him aside again; cleared when he stands in or leaves.
static func aside_flag(member: StringName, room: StringName) -> StringName:
	return StringName("%s%s:%s" % [ASIDE_PREFIX, room, member])


## The flag a figure kept at a task in an inviolable place of `room` is kept by
## (`SceneRunner.keep_in_place()`): `kept:<room>:<figure>:<place>:<clip>`, so a fall or a reload in that
## room, while its fight is woken and not won, sets her there again; cleared when she is let go.
static func kept_flag(figure: StringName, room: StringName, place: StringName, clip: StringName) -> StringName:
	return StringName("%s%s:%s:%s:%s" % [KEPT_PREFIX, room, figure, place, clip])


func has_flag(key: StringName) -> bool:
	return _flags.has(key)


func join(member: StringName) -> void:
	if not MEMBERS.has(member) or has_joined(member):
		return
	_joined[member] = true
	member_joined.emit(member)


## `member` leaves the party: he is no longer joined, and his health and Blood are forgotten. The leader
## never leaves; a member who has not joined is ignored.
func leave(member: StringName) -> void:
	if member == LEADER or not has_joined(member):
		return
	_joined.erase(member)
	_vitals.erase(member)
	for key: StringName in flags_with_prefix(ASIDE_PREFIX):
		if String(key).get_slice(":", 1) == String(member):
			set_flag(key, false)
	member_left.emit(member)


func has_joined(member: StringName) -> bool:
	return _joined.has(member)


## Members who have joined, in `MEMBERS` order.
func joined() -> Array[StringName]:
	var result: Array[StringName] = []
	for member: StringName in MEMBERS:
		if has_joined(member):
			result.append(member)
	return result


## The Turning: Álvar is mortal no more, and his Blood is the waking value (his starting Blood). His
## health and everything else are as they were; the Rites are what the story grants him.
func turn() -> void:
	if not mortal:
		return
	mortal = false
	var kept: Vector2i = vitals(LEADER)
	if _vitals.has(LEADER):
		set_vitals(LEADER, kept.x, -1)
	turned.emit()


## `follower` walks with the party from now on. Unknown names are ignored.
func follow(follower: StringName) -> void:
	if not FOLLOWERS.has(follower) or _followers.has(follower):
		return
	_followers[follower] = true
	follower_joined.emit(follower)


func unfollow(follower: StringName) -> void:
	if not _followers.has(follower):
		return
	_followers.erase(follower)
	follower_left.emit(follower)


## Who walks with the party, in `FOLLOWERS` order.
func following() -> Array[StringName]:
	var result: Array[StringName] = []
	for follower: StringName in FOLLOWERS:
		if _followers.has(follower):
			result.append(follower)
	return result


## The count kept under `key` (a lock's wrong tries, `WheelLock`); 0 when none is kept.
func count(key: StringName) -> int:
	return _counts.get(key, 0)


## Keeps `value`, never under 0 nor over `VITALS_MAX`, under `key`; 0 forgets it.
func set_count(key: StringName, value: int) -> void:
	var kept: int = clampi(value, 0, VITALS_MAX)
	if kept == 0:
		_counts.erase(key)
	else:
		_counts[key] = kept


func learn(member: StringName, gift: StringName) -> void:
	if not _is_gift_of(member, gift) or knows(member, gift):
		return
	_add_gift(member, gift)
	gift_learned.emit(member, gift)


func knows(member: StringName, gift: StringName) -> bool:
	return _gifts.has(member) and (_gifts[member] as Dictionary).has(gift)


## The Gifts `member` knows, in `ALL_GIFTS` order.
func known_gifts(member: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for gift: StringName in ALL_GIFTS.get(member, []):
		if knows(member, gift):
			result.append(gift)
	return result


## Stores `member`'s health and Blood, each clamped to -1…`VITALS_MAX`; -1 stands for full health or
## starting Blood.
func set_vitals(member: StringName, health: int, blood: int) -> void:
	if not MEMBERS.has(member):
		return
	_vitals[member] = Vector2i(clampi(health, -1, VITALS_MAX), clampi(blood, -1, VITALS_MAX))


## `member`'s health and Blood; `NO_VITALS` when none are stored.
func vitals(member: StringName) -> Vector2i:
	return _vitals.get(member, NO_VITALS)


func to_dict() -> Dictionary:
	var flags: Array[String] = []
	for key: StringName in _flags:
		flags.append(String(key))
	flags.sort()
	var members: Array[String] = []
	var gifts: Dictionary = {}
	var vitals_data: Dictionary = {}
	for member: StringName in MEMBERS:
		if has_joined(member):
			members.append(String(member))
		var known: Array[String] = []
		for gift: StringName in known_gifts(member):
			known.append(String(gift))
		gifts[String(member)] = known
		if _vitals.has(member):
			var value: Vector2i = _vitals[member]
			vitals_data[String(member)] = [value.x, value.y]
	var followers: Array[String] = []
	for follower: StringName in following():
		followers.append(String(follower))
	var counts: Dictionary = {}
	var keys: Array = _counts.keys()
	keys.sort()
	for key: StringName in keys:
		counts[String(key)] = _counts[key]
	var data: Dictionary = {
		"version": VERSION,
		"conscience": conscience,
		"chapter": String(chapter),
		"room": String(room),
		"entry": String(entry),
		"mortal": mortal,
		"flags": flags,
		"joined": members,
		"following": followers,
		"replay": replay.duplicate(),
		"counts": counts,
		"gifts": gifts,
		"vitals": vitals_data,
	}
	if after_the_end:
		data["after_the_end"] = true
	return data


## The state `data` describes, or null when `data` is not a dictionary from `to_dict()` of this
## `VERSION` with fields of the right types. Numbers may come as floats, names as strings (as JSON
## gives them). A whole number out of its field's range is clamped; a fractional, non-finite or
## non-numeric one makes the data unusable, as does an empty `room` or `entry`. Unknown members and
## Gifts are dropped without looking at their values; `LEADER` is always joined; extra keys are
## ignored. `room` is not checked against the rooms that exist: the caller must, and fall back to a
## new game's room when it does not. The optional fields: a missing `chapter` is the Fragua, as is an
## unknown one; a missing `mortal` is false; a missing `following` is nobody, and unknown followers
## are dropped; a missing `counts` is none, and one not a table of whole numbers by name makes the
## data unusable; a missing `after_the_end` is false; any of them of the wrong type makes the data
## unusable. A flag renamed since
## (`RENAMED_FLAGS`) is read under its new name.
static func from_dict(data: Variant) -> GameState:
	if not data is Dictionary:
		return null
	var d: Dictionary = data
	var version_value: Variant = d.get("version")
	if not _is_whole(version_value) or version_value != VERSION:
		return null
	var conscience_value: Variant = d.get("conscience")
	var room_value: Variant = d.get("room")
	var entry_value: Variant = d.get("entry")
	var flags_value: Variant = d.get("flags")
	var joined_value: Variant = d.get("joined")
	var gifts_value: Variant = d.get("gifts")
	var vitals_value: Variant = d.get("vitals")
	if not _is_whole(conscience_value) or not _is_place(room_value) or not _is_place(entry_value):
		return null
	if not _is_name_list(flags_value) or not _is_name_list(joined_value):
		return null
	if not gifts_value is Dictionary or not vitals_value is Dictionary:
		return null
	var chapter_value: Variant = d.get("chapter", String(Chapters.FRAGUA))
	var mortal_value: Variant = d.get("mortal", false)
	var following_value: Variant = d.get("following", [])
	var replay_value: Variant = d.get("replay", {})
	var counts_value: Variant = d.get("counts", {})
	var end_value: Variant = d.get("after_the_end", false)
	if not end_value is bool:
		return null
	if not counts_value is Dictionary:
		return null
	for key: Variant in counts_value:
		if not _is_name(key) or not _is_whole(counts_value[key]):
			return null
	if not _is_name(chapter_value) or not mortal_value is bool or not _is_name_list(following_value):
		return null
	if not _is_replay(replay_value):
		return null

	var state := GameState.new()
	state.conscience = _clamped_int(conscience_value, 0, CONSCIENCE_MAX)
	state.room = StringName(room_value)
	state.entry = StringName(entry_value)
	state.chapter = StringName(chapter_value) if Chapters.has(StringName(chapter_value)) else Chapters.FRAGUA
	state.mortal = mortal_value
	state.after_the_end = end_value
	for key: String in ["room", "dialogue", "cue"]:
		if not (replay_value as Dictionary).is_empty():
			state.replay[key] = String(replay_value[key])
	for key: Variant in counts_value:
		state.set_count(StringName(key), _clamped_int(counts_value[key], 0, VITALS_MAX))
	for follower: Variant in following_value:
		if FOLLOWERS.has(StringName(follower)):
			state._followers[StringName(follower)] = true
	for key: Variant in flags_value:
		state._flags[StringName(RENAMED_FLAGS.get(StringName(key), StringName(key)))] = true
	state._joined[LEADER] = true
	for member: Variant in joined_value:
		if MEMBERS.has(StringName(member)):
			state._joined[StringName(member)] = true
	for member: Variant in gifts_value:
		if not _is_member(member):
			continue
		var list: Variant = gifts_value[member]
		if not _is_name_list(list):
			return null
		for gift: Variant in list:
			if _is_gift_of(StringName(member), StringName(gift)):
				state._add_gift(StringName(member), StringName(gift))
	for member: Variant in vitals_value:
		if not _is_member(member):
			continue
		var pair: Variant = vitals_value[member]
		if not pair is Array or (pair as Array).size() != 2:
			return null
		if not _is_whole(pair[0]) or not _is_whole(pair[1]):
			return null
		state.set_vitals(StringName(member),
				_clamped_int(pair[0], -1, VITALS_MAX), _clamped_int(pair[1], -1, VITALS_MAX))
	return state


func _add_gift(member: StringName, gift: StringName) -> void:
	if not _gifts.has(member):
		_gifts[member] = {}
	(_gifts[member] as Dictionary)[gift] = true


static func _is_gift_of(member: StringName, gift: StringName) -> bool:
	return (ALL_GIFTS.get(member, []) as Array).has(gift)


## Whether `value` is a whole number: an int, or a finite float with nothing after the point (JSON
## gives every number as a float). Booleans are not numbers.
static func _is_whole(value: Variant) -> bool:
	if value is int:
		return true
	if value is float:
		var number: float = value
		return is_finite(number) and number == floorf(number)
	return false


## The whole number `value` clamped to `low`…`high`, clamped while still a float so that huge values
## cannot overflow.
static func _clamped_int(value: Variant, low: int, high: int) -> int:
	if value is int:
		return clampi(value, low, high)
	return int(clampf(value, low, high))


static func _is_member(value: Variant) -> bool:
	return _is_name(value) and MEMBERS.has(StringName(value))


static func _is_place(value: Variant) -> bool:
	return _is_name(value) and not String(value).is_empty()


static func _is_name(value: Variant) -> bool:
	return value is String or value is StringName


## Whether `value` is an empty dictionary or one with a room, a dialogue and a cue, each a name.
static func _is_replay(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var d: Dictionary = value
	if d.is_empty():
		return true
	for key: String in ["room", "dialogue", "cue"]:
		if not _is_place(d.get(key)):
			return false
	return true


static func _is_name_list(value: Variant) -> bool:
	if not value is Array:
		return false
	for item: Variant in value:
		if not _is_name(item):
			return false
	return true
