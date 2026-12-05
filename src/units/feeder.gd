class_name Feeder
extends Node
## Feeding for its `Unit`: holds the target and the drinking time. The unit walks into reach and calls
## `start_drinking()`; the feed then completes after the unit's `feed_time`, or is broken when the
## feeder is stunned, the target dies or leaves the tree, or the target's hold is gone. The unit breaks
## it on any new order. A target held by one feed cannot be drunk from by another.

## The feed completed: `target` died of it and the unit gained its Blood, and health in proportion to
## the Blood it took back, never less than half the full heal.
signal finished(target: Unit)
## A feed in progress was given up, with no Blood gained.
signal broken
## The drinking from `target` began (`start_drinking()`), the walk there done. For its sound.
signal began(target: Unit)

## The stunning effect the target carries while it is drunk from.
const FED_ON: StringName = &"fed_on"
## The least share of `Unit.feed_heal` a feed gives, however little Blood it restores: drinking past
## need still mends, by half.
const MIN_HEAL_SHARE: float = 0.5
## The hold outlasts the drinking time by this much, so the two timers can never end it early.
const _HOLD_MARGIN: float = 0.5

var _target: Unit
var _active: bool = false
var _drinking: bool = false
var _time_left: float = 0.0

@onready var _unit: Unit = get_parent()


func _physics_process(delta: float) -> void:
	if not _active:
		return
	if not is_instance_valid(_target) or not _target.is_alive() or _unit.is_stunned():
		cancel()
		return
	# The hold is what keeps the target in reach; without it the feed cannot go on.
	if _drinking and not _target.has_effect(FED_ON):
		cancel()
		return
	if _drinking:
		_time_left -= delta
		if _time_left <= 0.0:
			_complete()


## Takes `target` as the one to feed on; drinking starts with `start_drinking()`.
func begin(target: Unit) -> void:
	cancel()
	_target = target
	_active = true
	_drinking = false


## The target of the feed in progress, or null.
func target() -> Unit:
	return _target if _active and is_instance_valid(_target) else null


func is_drinking() -> bool:
	return _active and _drinking


## The share of the drinking time still to go while drinking, from 1 down to 0; 0 otherwise.
func drink_left() -> float:
	if not is_drinking() or _unit.feed_time <= 0.0:
		return 0.0
	return clampf(_time_left / _unit.feed_time, 0.0, 1.0)


## Starts drinking from the target, which is held stunned until the feed ends. A target already held
## by another feed breaks this one.
func start_drinking() -> void:
	if target() == null or _drinking:
		return
	if is_held(_target):
		cancel()
		return
	_drinking = true
	_time_left = _unit.feed_time
	var hold := StatusEffect.new()
	hold.id = FED_ON
	hold.stuns = true
	hold.duration = _unit.feed_time + _HOLD_MARGIN
	_target.add_effect(hold)
	began.emit(_target)


## Whether `unit` is held by a feed in progress.
static func is_held(unit: Unit) -> bool:
	return unit.has_effect(FED_ON)


## Breaks the feed in progress, if any: the target is let go and `broken` is emitted.
func cancel() -> void:
	if not _active:
		return
	_release()
	broken.emit()


func _complete() -> void:
	var target: Unit = _target
	_release()
	# The heal follows the Blood taken back, from half a feed's heal for a sated drinker (his Blood
	# full, or nearly) to the whole of it for a parched one.
	var blood_before: int = _unit.stats.blood
	# The target's own value when it has one (`Unit.feed_value`), else the drinker's.
	_unit.stats.gain_blood(target.feed_value if target.feed_value >= 0 else _unit.feed_gain)
	var restored: int = _unit.stats.blood - blood_before
	var share: float = float(restored) / _unit.feed_gain if _unit.feed_gain > 0 else 0.0
	_unit.stats.heal(roundi(_unit.feed_heal * maxf(share, MIN_HEAL_SHARE)))
	# Enough that the hit, scaled by the damage the target takes, removes all its remaining health.
	var multiplier: float = maxf(target.damage_taken_multiplier(), 0.01)
	target.take_hit(ceili(target.stats.health / multiplier), _unit)
	finished.emit(target)


func _release() -> void:
	# Only a feed that is drinking put the hold on; one still walking in must not lift another's.
	if _drinking and is_instance_valid(_target):
		_target.remove_effect(FED_ON)
	_target = null
	_active = false
	_drinking = false
