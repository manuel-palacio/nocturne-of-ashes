class_name ChapterScript
extends Node
## A chapter's own script, for `Main`: what happens in the chapter's rooms when the party gets
## somewhere, beyond what a room and its characters do by themselves. A chapter names its script in
## `Chapters.SCRIPTS`; a chapter with none (the Fragua) is played by its rooms alone.
##
## `Main` makes one of each at its start and gives each the same parts of the game (`setup()`). Only the
## script of the chapter the party is in hears of a room entered (`begin_room()`), is asked whether the
## chapter's opening is still to come (`opening_due()`), and is called each physics tick (`tick()`),
## from its own `_physics_process`, while there is a state, a room and a leader.
## Writing one: extend this, list the rooms it owns in `rooms` (none: all), override those three,
## and start the chapter's moments as conversations (`_talk`) once `_free` answers true.

## When false nothing happens by itself (the tests that play one fight alone).
var enabled: bool = true
## The chapter this script is for, one of `Chapters.ORDER`.
var chapter: StringName
## The ids of the rooms this script owns: it hears of those rooms entered and is ticked in them only.
## Empty: every room of its chapter.
var rooms: Array[StringName] = []

var _party: Party
var _encounter: Encounter
var _scene: SceneRunner
var _state: Callable
var _room: Callable
var _talk: Callable
var _free: Callable
var _checkpoint: Callable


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


## Whether the room `room_id` is one this script owns (`rooms`).
func owns(room_id: StringName) -> bool:
	return rooms.is_empty() or rooms.has(room_id)


## The room `room` has just been entered in this chapter with `state`, its enemies in place.
func begin_room(_room_entered: Room, _state_now: GameState) -> void:
	pass


## Whether the chapter's opening is still to come in the room the party is in: nothing may be taught
## (`Hints`) before it.
func opening_due() -> bool:
	return false


## Called each physics tick while the party is in this chapter, with its state and room, and the
## tick's `delta` in seconds.
func tick(_state_now: GameState, _room_now: Room, _delta: float) -> void:
	pass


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
		tick(state, room, delta)
