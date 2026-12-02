class_name Wheel
extends Interactable
## One wheel of a `WheelLock`, its parent: any party member walks up to it and turns it, and the lock
## decides what the turn does. A click on it says "Turn the wheel", or names it (`display_name`,
## `FightMarks`). It can be used while
## its lock is bound and shut and it is not turned; a turned wheel shows `turns` (the part that turns)
## at `turned_angle` about its Z axis, and `shown_turned` (a glow in its seat), drawn only then.

## Its id in its lock's `order`.
@export var wheel_id: StringName = &""
## What it is called on the pointer's label ("Turn the Goths' wheel"); empty for a plain "Turn the
## wheel". Translatable.
@export var display_name: String = ""
## The part of it that turns, if any.
@export var turns: Node3D
## How far `turns` is turned about its Z axis while the wheel is turned, in radians.
@export var turned_angle: float = PI * 0.5
## What is drawn only while it is turned, if anything.
@export var shown_turned: Node3D

var _turned: bool = false


func lock() -> WheelLock:
	return get_parent() as WheelLock


## Any living party member, while its lock lets it be turned.
func can_be_used_by(unit: Unit) -> bool:
	return (unit != null and unit.is_alive() and not unit.member_id.is_empty() and lock() != null
			and lock().can_turn(self))


func use(by: Unit) -> bool:
	if not super(by):
		return false
	lock().turn(self, by)
	return true


## Whether it shows turned.
func is_turned() -> bool:
	return _turned


## Shows it turned, or back as it was.
func show_turned(on: bool) -> void:
	_turned = on
	if turns != null:
		turns.rotation.z = turned_angle if on else 0.0
	if shown_turned != null:
		shown_turned.visible = on
