class_name PlaceLine
extends RefCounted
## A line said by place, declared by a chapter's script (`ChapterScript.place_lines`): when the party's
## leader comes to a mark of a room with the world quiet, a conversation is said, once. "Once" is the
## flag `said`, which the conversation itself sets (`do set_flag(...)`) and its end keeps in the save:
## a line cut short by a fall or a reload is said again, one said to its end never.
##
## The leader has come to the mark when he stands within `radius` of it, flat, or, when `past` is set
## (a flat direction), when he stands on the far side of the line through the mark across `past`: a
## line across the way that cannot be gone round, for a line that must not be missed whatever route
## is taken; or when a companion of the party has crossed it with the leader near
## (`ChapterScript.PAST_WITH_LEADER`). The world is quiet when no enemy awake stands within `quiet_radius` of him and no enemy is
## attacking or shooting at anyone (`Encounter.fight_is_on()`), and nothing holds the screen. A line is
## due once every flag of `needs_flags` is set and every enemy of `needs_down` (by its marker's name)
## has fallen, and until it is said.
##
## Order: a due line declared with `past` holds every line declared after it in its room, and the
## script's later moments (`ChapterScript.say_by_place()` answers true), until it is said. A radius line
## never holds anything. If the leader has already come to a radius line's mark in this visit to the
## room before the line falls due (whatever the script was doing then), it is said at the next quiet
## moment wherever he is; otherwise it waits for him to come to its mark. That memory lasts the visit,
## not a reload: a line that must be said whatever happens uses `past`.

## The room it is said in, by `Room.room_id`.
var room: StringName
## The name of the room's node it is said at (a `Marker3D`, as `Mark_Candle`).
var mark: String
## Set: said once the leader is beyond the line through the mark across this flat direction. Zero:
## said once he is within `radius` of the mark.
var past: Vector3 = Vector3.ZERO
var radius: float = 3.0
## The conversation and its cue.
var dialogue: Resource
var cue: String
## The flag the conversation sets: the line is said once it is set.
var said: StringName
## The flags that must be set first.
var needs_flags: Array[StringName] = []
## The enemies, by their markers' names, that must have fallen first.
var needs_down: Array[StringName] = []
## Someone who must walk within `near_radius` of the leader for it to be said: a follower's id
## (`&"elena"`) or a party member's (`&"zahra"`); empty for nobody.
var near: StringName = &""
var near_radius: float = 8.0
## No enemy awake may stand this near the leader, flat, in metres.
var quiet_radius: float = 12.0


## A line said in `room_id` at the mark `mark_name`: the cue `cue_name` of `conversation`, said once
## `said_flag` is set.
static func at(room_id: StringName, mark_name: String, conversation: Resource, cue_name: String,
		said_flag: StringName) -> PlaceLine:
	var line := PlaceLine.new()
	line.room = room_id
	line.mark = mark_name
	line.dialogue = conversation
	line.cue = cue_name
	line.said = said_flag
	return line
