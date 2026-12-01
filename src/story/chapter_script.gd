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
## Writing one: extend this, override those three, and start the chapter's moments as conversations
## (`_talk`) once `_free` answers true.

## When false nothing happens by itself (the tests that play one fight alone).
var enabled: bool = true
## The chapter this script is for, one of `Chapters.ORDER`.
var chapter: StringName

var _party: Party
var _encounter: Encounter
## Stages what a conversation asks for, answers what is in view (`SceneRunner.in_view()`) and carries a
## figure off the floor one can walk (`SceneRunner.carry()`).
var _scene: SceneRunner
## Answers the state `Main` holds, and the room the party is in.
var _state: Callable
var _room: Callable
## Starts a conversation, as `Main.talk()`.
var _talk: Callable
## Whether a conversation may start now and nothing holds the screen or the world.
var _free: Callable
## Takes a checkpoint, as `Main.checkpoint()`.
var _checkpoint: Callable


## Called once by `Main`, before any room.
func setup(for_chapter: StringName, party: Party, encounter: Encounter, scene: SceneRunner, state: Callable,
		room: Callable, talk: Callable, free: Callable, checkpoint: Callable) -> void:
	chapter = for_chapter
	_party = party
	_encounter = encounter
	_scene = scene
	_state = state
	_room = room
	_talk = talk
	_free = free
	_checkpoint = checkpoint


## The room `room` has just been entered in this chapter with `state`, its enemies in place.
func begin_room(_room_entered: Room, _state_now: GameState) -> void:
	pass


## Whether the chapter's opening is still to come in the room the party is in: nothing may be taught
## (`Hints`) before it.
func opening_due() -> bool:
	return false


## Called each physics tick while the party is in this chapter, with its state and room.
func tick(_state_now: GameState, _room_now: Room) -> void:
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


func _physics_process(_delta: float) -> void:
	var state: GameState = _playing()
	if state != null:
		tick(state, _room.call())
