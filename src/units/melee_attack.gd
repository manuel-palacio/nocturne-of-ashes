class_name MeleeAttack
extends Node
## A close-range weapon on a `Unit`: hits a target within reach, then waits out its cooldown. A heavy
## weapon is wound up first (`windup`): the blow is begun (`swung`), seen coming, and lands only after
## the windup, on a target still within reach then (`attack_range` and `WINDUP_REACH`); one who walked
## away takes nothing, and a striker stilled or fallen meanwhile strikes nothing. Either way the
## cooldown runs from then. A blow wound up for a fight that is over is dropped (`cancel()`): it never
## lands.

## The blow landed: `amount` is the damage dealt.
signal hit(target: Unit, amount: int)
## A wound-up blow was begun at `target`.
signal swung(target: Unit)
## A blow came down at `target`, landing or not: at once for a plain blow, after its wind-up for a
## heavy one (not when its striker was stilled or fell meanwhile, who strikes nothing). For its sound.
signal struck(target: Unit)

## How much further than `attack_range`, flat, in metres, a wound-up blow still catches its target.
const WINDUP_REACH: float = 0.3

@export var damage: int = 12
@export var attack_range: float = 1.6
@export var cooldown: float = 1.0
## Seconds between beginning a blow and its landing; 0 for a blow that lands as it is struck.
@export var windup: float = 0.0
## Whether the striker stands where it is while it winds a blow (`Orders` holds its chase): a fast
## striker's blow can then be stepped out of, as it is seen coming.
@export var plants: bool = false

var _cooldown_left: float = 0.0
## The blow being wound up: its target and the seconds left; none while `_winding` is false.
var _winding: bool = false
var _windup_left: float = 0.0
var _winding_at: Unit

@onready var _unit: Unit = get_parent()


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _winding:
		_windup_left -= delta
		if _windup_left <= 0.0:
			_land()


## Whether a blow is being wound up.
func is_winding() -> bool:
	return _winding


## Whom the blow being wound up is aimed at; null while none is.
func winding_at() -> Unit:
	return _winding_at if _winding and is_instance_valid(_winding_at) else null


## Drops the blow being wound up, if any: it never lands. Called when the striker's fight is over for
## good (a fight won, a figure sent away or staged), so nobody is struck after it.
func cancel() -> void:
	_winding = false
	_windup_left = 0.0
	_winding_at = null


## True when `target` is within `attack_range`, measured flat on the ground plane.
func in_range(target: Unit) -> bool:
	var offset: Vector3 = target.global_position - _unit.global_position
	return Vector2(offset.x, offset.z).length() <= attack_range


func ready_to_swing() -> bool:
	return _cooldown_left <= 0.0 and not _winding


## Strikes `target` if both are alive, its own unit is not stunned, the target is in range and the
## cooldown has run out. Returns whether it hit; `hit` carries the damage dealt. With a `windup`, the
## blow is begun instead (`swung`) and lands later, as `MeleeAttack` describes: false then.
func try_hit(target: Unit) -> bool:
	if not _unit.is_alive() or _unit.is_stunned():
		return false
	if not is_instance_valid(target) or not target.is_alive():
		return false
	if not ready_to_swing() or not in_range(target):
		return false
	if windup > 0.0:
		_winding = true
		_windup_left = windup
		_winding_at = target
		swung.emit(target)
		return false
	_strike(target)
	return true


## The wound-up blow comes down: on its target if it is still there to be struck.
func _land() -> void:
	_winding = false
	var target: Unit = _winding_at
	_winding_at = null
	_cooldown_left = cooldown
	if not _unit.is_alive() or _unit.is_stunned():
		return
	if not is_instance_valid(target) or not target.is_alive():
		struck.emit(null)
		return
	var offset: Vector3 = target.global_position - _unit.global_position
	if Vector2(offset.x, offset.z).length() > attack_range + WINDUP_REACH:
		struck.emit(target)
		return
	_strike(target)
	_cooldown_left = cooldown


func _strike(target: Unit) -> void:
	struck.emit(target)
	var dealt: int = target.take_hit(roundi(damage * _unit.damage_dealt_multiplier()), _unit)
	_cooldown_left = cooldown
	hit.emit(target, dealt)
