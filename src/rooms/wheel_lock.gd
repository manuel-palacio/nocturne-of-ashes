class_name WheelLock
extends Node3D
## A lock of wheels: its `Wheel` children, turned in the order `order` gives (their `wheel_id`s), open
## it. Each wheel turned in order holds turned. A wheel turned out of order bites whoever turned it:
## `bite` of their Blood, or what they have if less (never health; nothing for one with none), every
## wheel turns back, and one more wrong try is counted. The bite never starts the Fury, however low it
## leaves the turner (`Unit.spend_blood_quietly()`). It can always be opened: a wrong order costs
## Blood, never the way on. A wheel is not turned while an enemy awake stands within `quiet_radius` of
## the one turning it (the doors' rule); the refusal is a notice.
##
## Its state lives in the story's state, kept at once (`Main.keep()`) so that neither a fall nor a
## reload undoes a turn: a flag for each wheel turned in order (`turned_flag()`), one for the lock open
## (`open_flag()`), and the count of wrong tries (`wrong_key()`, `GameState.count()`). A conversation
## reads them as any flag or count: `has_flag("hall_of_locks_wheels_turned_goth")`,
## `count("hall_of_locks_wheels_wrong")`. Until whoever runs the rooms binds it (`bind()`) it is
## inert: no wheel can be used.

## A wheel was turned in order by `by`.
signal turned(wheel: Wheel, by: Unit)
## A wheel was turned out of order by `by`, who lost `bitten` Blood; every wheel turned back.
signal turned_wrong(wheel: Wheel, by: Unit, bitten: int)
## The last wheel was turned in order: the lock is open.
signal opened
## A turn was refused: `text` (an English source text) should be shown.
signal refused(text: String)

## The name its flags and count are kept under; unique in the game. Empty: the room's id and the
## node's name, as `hall_of_locks_wheels`.
@export var lock_id: StringName = &""
## The wheels' ids (`Wheel.wheel_id`) in the order that opens it.
@export var order: Array[StringName] = []
## The Blood a wrong turn costs whoever turned it.
@export var bite: int = 15
## No wheel turns while an enemy awake stands this near the one turning it, flat, in metres.
@export var quiet_radius: float = 3.0

var _state: GameState
## Applies a change to the story's state and keeps it (`Main.keep()`): called with a `Callable` that
## takes the `GameState`.
var _keep: Callable
## Called with the unit turning a wheel; answers the notice that refuses it, or empty.
var _refusal: Callable


## Makes the lock usable with `state`, keeping its changes through `keep` and asking `refusal` before
## each turn; shows the wheels as the state has them.
func bind(state: GameState, keep: Callable, refusal: Callable = Callable()) -> void:
	_state = state
	_keep = keep
	_refusal = refusal
	_show()


func is_bound() -> bool:
	return _state != null


## Its `lock_id`, or the id of the room it stands in (the nearest `Room` above it, however deep) and
## its own name in snake case.
func id() -> StringName:
	if not lock_id.is_empty():
		return lock_id
	var room: Room = null
	var above: Node = get_parent()
	while above != null and room == null:
		room = above as Room
		above = above.get_parent()
	var room_id: String = String(room.room_id) if room != null else "room"
	return StringName("%s_%s" % [room_id, String(name).to_snake_case()])


static func turned_flag(lock: StringName, wheel: StringName) -> StringName:
	return StringName("%s_turned_%s" % [lock, wheel])


static func open_flag(lock: StringName) -> StringName:
	return StringName("%s_open" % lock)


static func wrong_key(lock: StringName) -> StringName:
	return StringName("%s_wrong" % lock)


## Its wheels, in scene order.
func wheels() -> Array[Wheel]:
	var found: Array[Wheel] = []
	for child: Node in get_children():
		if child is Wheel:
			found.append(child)
	return found


func wheel(wheel_id: StringName) -> Wheel:
	for found: Wheel in wheels():
		if found.wheel_id == wheel_id:
			return found
	return null


## The wheels turned in order so far, as their ids: always the start of `order`.
func turned_ids() -> Array[StringName]:
	var turned_so_far: Array[StringName] = []
	if _state == null:
		return turned_so_far
	for wheel_id: StringName in order:
		if not _state.has_flag(turned_flag(id(), wheel_id)):
			break
		turned_so_far.append(wheel_id)
	return turned_so_far


func is_open() -> bool:
	return _state != null and _state.has_flag(open_flag(id()))


func wrong_tries() -> int:
	return _state.count(wrong_key(id())) if _state != null else 0


## Whether `which` can be turned now: the lock is bound and shut, and `which` is not turned.
func can_turn(which: Wheel) -> bool:
	return _state != null and not is_open() and not turned_ids().has(which.wheel_id)


## `by` turns `which`, as `WheelLock` describes. Returns whether it turned (in order or not); false
## when it cannot be turned or the turn is refused.
func turn(which: Wheel, by: Unit) -> bool:
	if not can_turn(which) or by == null:
		return false
	var refusal: String = _refusal.call(by) if _refusal.is_valid() else ""
	if not refusal.is_empty():
		refused.emit(refusal)
		return false
	var lock: StringName = id()
	var done: Array[StringName] = turned_ids()
	if order.size() > done.size() and order[done.size()] == which.wheel_id:
		var opens: bool = done.size() + 1 == order.size()
		_keep.call(func(state: GameState) -> void:
			state.set_flag(turned_flag(lock, which.wheel_id))
			if opens:
				state.set_flag(open_flag(lock)))
		_show()
		turned.emit(which, by)
		if opens:
			opened.emit()
		return true
	var bitten: int = 0 if by.mortal else mini(bite, by.stats.blood)
	if bitten > 0:
		by.spend_blood_quietly(bitten)
	var wheel_ids: Array[StringName] = order.duplicate()
	_keep.call(func(state: GameState) -> void:
		for wheel_id: StringName in wheel_ids:
			state.set_flag(turned_flag(lock, wheel_id), false)
		state.set_count(wrong_key(lock), state.count(wrong_key(lock)) + 1))
	_show()
	turned_wrong.emit(which, by, bitten)
	return true


## Shows each wheel turned or not as the state has it.
func _show() -> void:
	var done: Array[StringName] = turned_ids()
	for each: Wheel in wheels():
		each.show_turned(is_open() or done.has(each.wheel_id))
