class_name Chapters
extends RefCounted
## The story's chapters, in order: the burning quarter (the prologue, played as a mortal), then the
## Fragua (Álvar's waking, the haven and the vault). A new game begins at the first; `GameState.chapter`
## records which one the party is in. Each chapter begins in a room at an entry, and the quarter as a
## mortal (`GameState.mortal`). A chapter whose room is empty is not written yet: it hands straight
## over to the next (`hand_over()`), so the game plays as if it began there.

const QUARTER: StringName = &"quarter"
const FRAGUA: StringName = &"fragua"
## Every chapter, in the order they are played.
const ORDER: Array[StringName] = [QUARTER, FRAGUA]
## Where each chapter begins: its room (empty for a chapter not written yet) and entry.
const STARTS: Dictionary = {
	QUARTER: [&"quarter_street", &"start"],
	FRAGUA: [&"haven", &"start"],
}
## The chapter that is the prologue: finishing it is recorded on this browser (`SaveStore`).
const PROLOGUE: StringName = QUARTER


## The chapter a new game begins at.
static func first() -> StringName:
	return ORDER[0]


## The chapter after `chapter`; empty after the last and for an unknown one.
static func next(chapter: StringName) -> StringName:
	var at: int = ORDER.find(chapter)
	return ORDER[at + 1] if at >= 0 and at + 1 < ORDER.size() else &""


static func has(chapter: StringName) -> bool:
	return ORDER.has(chapter)


## Whether `chapter` has a room to begin in: it is written.
static func is_written(chapter: StringName) -> bool:
	return has(chapter) and not (STARTS[chapter][0] as StringName).is_empty()


## Whether the leader plays `chapter` as a mortal: only before the Turning, in the prologue.
static func is_mortal(chapter: StringName) -> bool:
	return chapter == QUARTER


## A new game's state at the start of `chapter` (the first one for an unknown name): Álvar alone, the
## companions' Rites known, Alma at its start, mortal in the quarter. For a chapter not written yet
## the room is empty: whoever plays it hands it over first (`Main`).
static func beginning(chapter: StringName) -> GameState:
	var state := GameState.new_game()
	state.chapter = chapter if has(chapter) else first()
	state.mortal = is_mortal(state.chapter)
	_place_at_start(state)
	return state


## `state` moved on to the next chapter, at its start: what it carries (Alma, flags, who has joined,
## Rites) is kept, and leaving the mortal chapter turns Álvar (`GameState.turn()`). Its followers stay
## behind unless `keep_followers`: Elena does not walk into the Fragua. Unchanged after the last
## chapter.
static func hand_over(state: GameState, keep_followers: bool = false) -> GameState:
	var after: StringName = next(state.chapter)
	if after.is_empty():
		return state
	state.chapter = after
	if not keep_followers:
		for follower: StringName in state.following():
			state.unfollow(follower)
	if state.mortal and not is_mortal(after):
		state.turn()
	_place_at_start(state)
	return state


static func _place_at_start(state: GameState) -> void:
	var start: Array = STARTS[state.chapter]
	state.room = start[0]
	state.entry = start[1]
