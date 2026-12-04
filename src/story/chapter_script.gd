class_name ChapterScript
extends Node
## A chapter's own script, for `Main`: what happens in the chapter's rooms when the party gets
## somewhere, beyond what a room and its characters do by themselves. A chapter names its script in
## `Chapters.SCRIPTS` (the burning quarter's `QuarterNight`, the Fragua's `CaveDescent` for its rooms
## below the first hall); a chapter with none, or a room its script does not own (`rooms`), is played by
## its rooms alone.
##
## `Main` makes one of each at its start and gives each the same parts of the game (`setup()`). Only the
## script of the chapter the party is in hears of a room entered (`begin_room()`), is asked whether the
## chapter's opening is still to come (`opening_due()`), and is called each physics tick (`tick()`),
## from its own `_physics_process`, while there is a state, a room and a leader.
## Writing one: extend this, list the rooms it owns in `rooms` (none: all), override those three,
## and start the chapter's moments as conversations (`_talk`) once `_free` answers true: the story
## running, not paused, nothing holding the screen, a conversation allowed, and nobody of the party in
## the Fury.
##
## Lines by place: a script declares them in `place_lines` (`PlaceLine`: a room, a mark, a conversation,
## the flag it sets, what must come first) and calls `say_by_place()` from its `tick()` where they fit
## among its other moments; it says the first one due once the leader has come to its mark with the
## world quiet, never during a fight, once.

## When false nothing happens by itself (the tests that play one fight alone).
## A companion who has gone past a line across the way says it when the leader is this near him, flat,
## in metres (`PlaceLine.past`).
const PAST_WITH_LEADER: float = 6.0

var enabled: bool = true
## The chapter this script is for, one of `Chapters.ORDER`.
var chapter: StringName
## The ids of the rooms this script owns: it hears of those rooms entered and is ticked in them only.
## Empty: every room of its chapter.
var rooms: Array[StringName] = []
## Its lines said by place, in the order they come in each room (`say_by_place()`).
var place_lines: Array[PlaceLine] = []
## The radius lines whose marks the leader has come to in this visit to the room he is in, noted every
## tick whatever the script is doing (`_note_reached()`), and that room (its node's instance id).
var _reached: Dictionary = {}  # PlaceLine -> true
var _reached_in: int = 0

var _party: Party
var _encounter: Encounter
var _scene: SceneRunner
var _state: Callable
var _room: Callable
var _talk: Callable
var _free: Callable
var _checkpoint: Callable
var _keep: Callable
var _enter: Callable
## Where a script declares its rooms' own hints (`Hints.declare()`), as it begins each room; null where
## there is none.
var _hints: Hints


## Called once by `Main`, before any room.
func setup(for_chapter: StringName, context: ChapterContext) -> void:
	chapter = for_chapter
	_party = context.party
	_encounter = context.encounter
	_scene = context.scene
	_state = context.state
	_room = context.room
	_talk = context.talk
	_free = context.free
	_checkpoint = context.checkpoint
	_keep = context.keep
	_enter = context.enter
	_hints = context.hints


## Whether the room `room_id` is one this script owns (`rooms`).
func owns(room_id: StringName) -> bool:
	return rooms.is_empty() or rooms.has(room_id)


## The room `room` has just been entered in this chapter with `state`, its enemies in place. What was
## reached in an earlier visit is forgotten; a script that overrides this calls `super()`.
func begin_room(_room_entered: Room, _state_now: GameState) -> void:
	_reached.clear()
	_reached_in = 0


## The room `room` has just been entered with its fight already won by its clock or its centre's fall
## (`Encounter.won_flag()`): a reload or a page closed after the win, before the story ended. Called
## after `begin_room()`, once the room has started; a script whose room's win is followed by a scene (the
## last lock's collapse) plays that scene again from here. Nothing by default.
func room_begins_won(_room_entered: Room, _state_now: GameState) -> void:
	pass


## The conversation at the cue `cue` of `resource` has just ended in an error, in this chapter; the
## last checkpoint is reloaded next (`Main`). A script whose moment could fail again each time it is
## played (the last lock's collapse) counts it here. Nothing by default.
func conversation_failed(_resource: Resource, _cue: String) -> void:
	pass


## Whether the chapter's opening is still to come in the room the party is in: nothing may be taught
## (`Hints`) before it.
func opening_due() -> bool:
	return false


## Called each physics tick while the party is in this chapter, with its state and room, and the
## tick's `delta` in seconds.
func tick(_state_now: GameState, _room_now: Room, _delta: float) -> void:
	pass


## Says the lines of `place_lines` due in `room` with `state` (needs met, not yet said), as `PlaceLine`
## describes: a line across the way (`past`) once the leader is beyond it, a radius line once he has
## come to its mark (now, or before it fell due, in this visit to the room), each with the world quiet
## and nothing holding the screen. The first due line across the way holds the lines after it, and the
## caller's moments: the return is whether one is due, said now or not, or whether a line was said now.
## A radius line holds nothing.
func say_by_place(state: GameState, room: Room) -> bool:
	_note_reached(room)
	for line: PlaceLine in place_lines:
		if line.room != room.room_id or not _is_due(line, state):
			continue
		var there: bool = _at_mark(line, room) if line.past != Vector3.ZERO else _reached.has(line)
		var sayable: bool = there and _is_quiet(line) and _has_near(line) and _free.call()
		if sayable:
			_talk.call(line.dialogue, line.cue)
			return true
		if line.past != Vector3.ZERO:
			return true
	return false


## Notes the radius lines of `room` whose marks the leader stands at now; a room entered anew (another
## node) starts with none.
func _note_reached(room: Room) -> void:
	if _reached_in != room.get_instance_id():
		_reached.clear()
		_reached_in = room.get_instance_id()
	for line: PlaceLine in place_lines:
		if line.room == room.room_id and line.past == Vector3.ZERO and _at_mark(line, room):
			_reached[line] = true


## Whether `line` is due with `state`: not said, every flag it needs set, every enemy it needs fallen.
func _is_due(line: PlaceLine, state: GameState) -> bool:
	if state.has_flag(line.said):
		return false
	for flag: StringName in line.needs_flags:
		if not state.has_flag(flag):
			return false
	for marker_name: StringName in line.needs_down:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		if enemy != null and enemy.is_alive():
			return false
	return true


## Whether the leader has come to the mark of `line` in `room` (`PlaceLine`). A line across the way is
## come to too when any member of the party (not a follower: a mortal Álvar's company is no member) has
## gone past it standing in the fight, with the leader within `PAST_WITH_LEADER` of him: a player who
## walks a companion ahead and follows a few steps behind.
func _at_mark(line: PlaceLine, room: Room) -> bool:
	var place := room.get_node_or_null(NodePath(line.mark)) as Node3D
	if place == null:
		return false
	var leader: Vector3 = _party.leader.global_position
	if line.past != Vector3.ZERO:
		var across := Vector3(line.past.x, 0.0, line.past.z)
		if (leader - place.global_position).dot(across) >= 0.0:
			return true
		for member: Unit in _party.members:
			if member == _party.leader or not member.is_alive() or member.standing_out:
				continue
			if (member.global_position - place.global_position).dot(across) >= 0.0 \
					and SceneRunner.flat(member.global_position, leader) <= PAST_WITH_LEADER:
				return true
		return false
	return SceneRunner.flat(leader, place.global_position) <= line.radius


## Whether the world is quiet for `line`: no enemy awake within its `quiet_radius` of the leader, and
## no enemy attacking anyone.
func _is_quiet(line: PlaceLine) -> bool:
	if _encounter.fight_is_on():
		return false
	return not _encounter.awake_enemy_within(_party.leader.global_position, line.quiet_radius)


## Whether whoever `line` needs near the leader walks within its `near_radius` of him.
func _has_near(line: PlaceLine) -> bool:
	if line.near.is_empty():
		return true
	var who: Unit = _party.follower(line.near)
	if who == null:
		for member: Unit in _party.members:
			if member.member_id == line.near and member.is_alive():
				who = member
	return who != null and SceneRunner.flat(who.global_position, _party.leader.global_position) <= line.near_radius


## The state, when the party is in this chapter in a room with its leader; null otherwise.
func _playing() -> GameState:
	if not enabled or not _state.is_valid():
		return null
	var state: GameState = _state.call()
	var room: Room = _room.call()
	if state == null or room == null or state.chapter != chapter or _party.leader == null:
		return null
	return state


func _physics_process(delta: float) -> void:
	var state: GameState = _playing()
	if state == null:
		return
	var room: Room = _room.call()
	if owns(room.room_id):
		# A mark passed while the script is busy (a staged walk, a scripted fight) is reached all the same.
		_note_reached(room)
		tick(state, room, delta)
