class_name Travel
extends Node
## The doors of `Main`'s rooms in a story: takes the doors of each room entered and answers their uses.
## A use while an enemy stands within `BREAK_AWAY` of Álvar, while Álvar is in the Fury or while he
## feeds or walks to a feed shows a notice (in the Fury with no enemy standing, as in the Fragua, one
## naming the Fury); a use of a barred door shows its `Door.locked_text_for()` the state; any other use
## takes the whole party through, wherever its members stand, a fight under way included: the party can
## always break away once nobody is upon Álvar, but for a fight with a clock, held until it is won (the
## room's own words, `Room.clock_text`). A companion's feed does not hold the party: it is called
## off as they go. Doors are his alone, so the distance is his, whoever is selected.
##
## Doors are used from a unit's physics step, and changing room removes every unit and the room at once,
## so the party goes through at the end of the frame, if it still may then. No door is used while player
## input is off (in a conversation, on the title, after Álvar's fall), nor in a room not begun here.
##
## It also binds the room's locks of wheels (`WheelLock`) to the state, kept through `keep`
## (`Main.keep()`), with the doors' rule: no wheel turns in a scripted fight, nor while an enemy awake
## stands within the lock's `quiet_radius` of the one turning it, nor while a fight is on anywhere in
## the room (`Encounter.fight_is_on()`); a refusal is a notice, and so is a wrong turn's bite
## (`BITE_TEXT`).

## The party goes through `door`, the travel asked for: for its sound.
signal went_through(door: Door)

const FIGHT_TEXT: String = "Not while they are upon you"
## A wheel turned while a fight is on in the room, further off.
const WHEEL_FIGHT_TEXT: String = "Not while the fight goes on"
## A wheel turned out of order.
const BITE_TEXT: String = "The lock bites. Every wheel turns back."
## An enemy this near Álvar, flat, in metres, keeps the party from going through a door.
const BREAK_AWAY: float = 3.0
## In the Fury where no enemy lives, as in the Fragua, nobody is upon him: the Fury is named.
const FURY_TEXT: String = "Not while the Fury has you."
## In a scripted fight no door opens: the scene plays to its end.
const NO_WAY_TEXT: String = "There is no way past them."

var _input: PlayerInput
var _party: Party
var _encounter: Encounter
var _hud: Hud
## Takes the party to a room: called with the room and the entry, as `Main.enter_room()`.
var _go: Callable
## Keeps a change to the state at once, as `Main.keep()`.
var _keep: Callable
var _state: GameState
## The room begun here: a door refused in its clock fight says its words (`Room.clock_text`).
var _room: Room


## Called once by `Main`, before any room.
func setup(input: PlayerInput, party: Party, encounter: Encounter, hud: Hud, go: Callable,
		keep: Callable = Callable()) -> void:
	_input = input
	_party = party
	_encounter = encounter
	_hud = hud
	_go = go
	_keep = keep


## Takes over the doors of `room`, just entered, with `state`, the state `Main` now holds. Called at
## each room start of a story, as `Main` may hold a new state object then.
func begin_room(room: Room, state: GameState) -> void:
	_state = state
	_room = room
	for door: Node in room.find_children("*", "Door", true, false):
		_take(door as Door)
	var keep: Callable = _keep if _keep.is_valid() else func(change: Callable) -> void: change.call(state)
	for lock: Node in room.find_children("*", "WheelLock", true, false):
		(lock as WheelLock).bind(state, keep, _wheel_refusal.bind(lock))
		(lock as WheelLock).refused.connect(_hud.show_notice)
		(lock as WheelLock).turned_wrong.connect(func(_wheel: Wheel, _by: Unit, _bitten: int) -> void:
			_hud.show_notice(BITE_TEXT))


## Whether doors may be used now: input is on and Álvar is up.
func doors_usable() -> bool:
	return _state != null and _input.enabled and _party.leader_alive()


func _take(door: Door) -> void:
	door.use_allowed = doors_usable
	door.state = _state
	door.travel_requested.connect(_on_travel_requested)
	door.refused.connect(_on_refused.bind(door))


## The notice for going through `door` now, or empty when the party may go.
func _refusal(door: Door) -> String:
	if _encounter.is_scripted_fight_on():
		return NO_WAY_TEXT
	# While a fight with a clock is on (woken, not won), no door leads away until the clock runs out or its
	# centre falls: the room says why.
	if _encounter.has_clock() and not _encounter.is_won() and _encounter.enemies_awake() > 0:
		return _room.clock_text if is_instance_valid(_room) and not _room.clock_text.is_empty() else FIGHT_TEXT
	if _encounter.enemy_within(_party.leader.global_position, BREAK_AWAY):
		return FIGHT_TEXT
	if _party.leader_in_fury() and _encounter.enemies_alive() == 0:
		return FURY_TEXT
	if _party.is_busy():
		return FIGHT_TEXT
	if door.is_locked(_state):
		return door.locked_text_for(_state)
	return ""


## The notice for `by` turning a wheel of `lock` now, or empty when it may.
func _wheel_refusal(by: Unit, lock: WheelLock) -> String:
	if _encounter.is_scripted_fight_on():
		return NO_WAY_TEXT
	if _encounter.awake_enemy_within(by.global_position, lock.quiet_radius):
		return FIGHT_TEXT
	if _encounter.fight_is_on():
		return WHEEL_FIGHT_TEXT
	return ""


## A door leading nowhere was used: it says what it says with the state's flags.
func _on_refused(_text: String, door: Door) -> void:
	_hud.show_notice(door.locked_text_for(_state))


func _on_travel_requested(door: Door) -> void:
	var refusal: String = _refusal(door)
	if not refusal.is_empty():
		_hud.show_notice(refusal)
		return
	_go_through.call_deferred(door)


## Takes the party through `door` if it still stands in the room and nothing has come to stop them.
func _go_through(door: Door) -> void:
	if not is_instance_valid(door) or not door.is_inside_tree() or not doors_usable():
		return
	if not _refusal(door).is_empty():
		return
	_party.call_off_feeds()
	var leads_to: Array[StringName] = door.destination(_state)
	went_through.emit(door)
	_go.call(leads_to[0], leads_to[1])
