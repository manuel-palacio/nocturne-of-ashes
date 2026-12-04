class_name ChapterContext
extends RefCounted
## What `Main` gives a chapter's script (`ChapterScript.setup()`): the parts of the game it works with.

var party: Party
var encounter: Encounter
## Stages what a conversation asks for, answers what is in view (`SceneRunner.in_view()`) and carries a
## figure off the floor one can walk (`SceneRunner.carry()`).
var scene: SceneRunner
## Answers the state `Main` holds, and the room the party is in.
var state: Callable
var room: Callable
## Starts a conversation, as `Main.talk()`.
var talk: Callable
## Whether a conversation may start now and nothing holds the screen or the world.
var free: Callable
## Teaches the fight's rules; a script declares its rooms' own hints there (`Hints.declare()`).
var hints: Hints
## Takes a checkpoint, as `Main.checkpoint()`.
var checkpoint: Callable
## Makes a change (called with a `GameState`) in the state and in the last checkpoint, as `Main.keep()`.
var keep: Callable
## Takes the party on to a room at an entry, as a door does (`Main.enter_room()`), at the end of the
## frame: the hall of the locks' last door, once the story has opened it, leads the party through.
var enter: Callable
## Has the warm-up draw a room next, while the world is held, as `Main.warm_next()`: the room the party
## is about to enter (the first lock, as the last door's moment plays).
var warm_next: Callable
