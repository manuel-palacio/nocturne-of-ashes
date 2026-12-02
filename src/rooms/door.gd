class_name Door
extends Interactable
## A way out of a room: Álvar walks up to it and uses it, and the party goes to the room `to_room`,
## arriving at its entry `to_entry`; once the story flag `then_flag` is set it leads to `then_to_room`
## at `then_to_entry` instead, and is called `then_display_name` (the first hall's west door: the
## retreat to the haven while the hall's fight is on, the stair down once it is cleared). It may be
## barred until story flags are set. A door decides nothing
## else: a use asks for the travel, or, with no room behind it, is refused with `locked_text`; whoever
## answers the signals decides what happens. Until that one sets `use_allowed` the door is inert: no
## use counts and nothing is emitted.

## Álvar used the door, which leads somewhere: the party should go through, if it may.
signal travel_requested(door: Door)
## Álvar used a door that leads nowhere: `text` should be shown.
signal refused(text: String)

## Its use ring lies this far in front of it, on the side facing the middle of its room.
const USE_MARK_AHEAD: float = 0.9

## What it is called, shown to the player by the pointer; translatable.
@export var display_name: String = ""
## The room it leads to; empty for a door that never opens.
@export var to_room: StringName
## The entry of `to_room` the party arrives at.
@export var to_entry: StringName = &"start"
## The story flags that must all be set for it to open.
@export var needs_flags: Array[StringName] = []
## Shown when it is used while barred; translatable.
@export var locked_text: String = ""
## Once this story flag is set, a use while barred shows `later_text` in place of `locked_text`.
@export var later_flag: StringName = &""
## What it says, barred, once `later_flag` is set; translatable.
@export var later_text: String = ""
## When set, the door's leaf and `drawn_also` are drawn exactly while this node is drawn, so a door set
## in a wall that the camera cuts (its frame) goes and comes back with it; unset, they are always drawn.
## Only what is drawn: the door's body, its ring and its use never depend on it.
@export var drawn_with: Node3D
## Whether the door has a leaf to draw at all; a sealed door (the last lock) shows none, cut or not.
@export var shows_leaf: bool = true
## Other things on the door, such as a seal, drawn with `drawn_with` like the leaf.
@export var drawn_also: Array[Node3D] = []
## Once this story flag is set, the door leads to `then_to_room` at `then_to_entry`; empty for never.
@export var then_flag: StringName = &""
@export var then_to_room: StringName = &""
@export var then_to_entry: StringName = &"start"
## What it is called once `then_flag` is set; empty keeps `display_name`. Translatable.
@export var then_display_name: String = ""

## The story's state, set by whoever answers its uses (`Travel`), for what it is called; null in a
## room no story runs.
var state: GameState

## Asked, with no arguments, at each use; unless it is set and answers true, the use is refused and
## does not count.
var use_allowed: Callable = Callable()


func _init() -> void:
	leader_only = true


func _ready() -> void:
	if drawn_with != null:
		# A Node3D's `visibility_changed` also fires when an ancestor (a cut wall) is shown or hidden.
		drawn_with.visibility_changed.connect(_draw_leaf)
	_draw_leaf()


func _draw_leaf() -> void:
	var drawn: bool = drawn_with == null or drawn_with.is_visible_in_tree()
	var leaf := get_node_or_null(^"Leaf") as Node3D
	if leaf != null:
		leaf.visible = drawn and shows_leaf
	for part: Node3D in drawn_also:
		part.visible = drawn


## In front of it, on the floor: on whichever side of it the room's origin lies.
func use_mark_position() -> Vector3:
	var room: Node3D = get_parent_node_3d()
	var side: float = 1.0
	if room != null and to_local(room.global_position).z < 0.0:
		side = -1.0
	return Vector3(0.0, 0.0, USE_MARK_AHEAD * side)


## Its ring shows for Álvar once the door is wired to the travel, barred or not: a barred door still
## says why when used. A door nothing answers (as in the skirmish) shows none.
func offers_use_to(unit: Unit) -> bool:
	return can_be_used_by(unit) and use_allowed.is_valid()


## Whether it hides what is beyond it and stops a bolt: while it shows a shut leaf (`shows_leaf`); a
## doorway without one is open.
func blocks_sight() -> bool:
	return shows_leaf


## Only Álvar opens doors.
func can_be_used_by(unit: Unit) -> bool:
	return unit != null and unit.member_id == GameState.LEADER


func use(by: Unit) -> bool:
	if not use_allowed.is_valid() or not use_allowed.call():
		return false
	if not super(by):
		return false
	if destination(state)[0].is_empty():
		refused.emit(locked_text)
	else:
		travel_requested.emit(self)
	return true


## What it says when used while barred with the flags of `state`: `later_text` once `later_flag` is
## set, else `locked_text`.
func locked_text_for(with_state: GameState) -> String:
	if not later_flag.is_empty() and not later_text.is_empty() and with_state != null and with_state.has_flag(later_flag):
		return later_text
	return locked_text


## Whether it stays shut with the flags of `with_state`: it leads nowhere, or one of `needs_flags` is
## unset.
func is_locked(with_state: GameState) -> bool:
	if destination(with_state)[0].is_empty():
		return true
	for flag: StringName in needs_flags:
		if not with_state.has_flag(flag):
			return true
	return false


## Where it leads with the flags of `with_state`: `[room, entry]`, `then_to_room` and `then_to_entry`
## once `then_flag` is set, else `to_room` and `to_entry`.
func destination(with_state: GameState) -> Array[StringName]:
	if not then_flag.is_empty() and with_state != null and with_state.has_flag(then_flag):
		return [then_to_room, then_to_entry]
	return [to_room, to_entry]


## What it is called now: `then_display_name` once `then_flag` is set in its state, else `display_name`.
## English source text.
func shown_name() -> String:
	if not then_display_name.is_empty() and not then_flag.is_empty() and state != null and state.has_flag(then_flag):
		return then_display_name
	return display_name
