class_name GiftUser
extends Node
## The Gifts of its parent `Unit` and their cooldowns. A unit uses a Gift when it is free to act, the
## cooldown is over, it has the Blood and the target suits the Gift. A caster without Blood (an enemy
## with Rites of her own, `RiteBrain`) pays nothing (`pays_blood` off): her cooldowns alone hold her back.
##
## A Gift can be announced before it is cast (`announce()`), as an enemy's Rite is seen coming: for its
## seconds the Gift waits, `announced()` names it, and then it is used on its target if it still can be;
## if not (the target fallen or gone out of reach, or the caster stilled or fallen meanwhile), it is
## lost all the same, its cooldown begun. The party's Gifts are never announced: they are used at once.

signal gift_used(index: int, target: Unit)
## A Gift was announced, to be used on `target` once its moment has passed (`announce()`).
signal gift_announced(index: int, target: Unit)
## A cooldown started, reached zero or was reset. Read `cooldown_left` for the time remaining.
signal cooldowns_changed

@export var gifts: Array[Gift] = []:
	set(value):
		gifts = value
		_cooldowns.resize(gifts.size())
		_cooldowns.fill(0.0)

## Whether using a Gift costs the unit its Blood. Off for an enemy that casts Rites without having any
## Blood (`RiteBrain`): she pays nothing, and her Gifts are ready whatever her Blood.
@export var pays_blood: bool = true

## Seconds left on each Gift's cooldown, by index.
var _cooldowns: PackedFloat32Array = PackedFloat32Array()
## The Gift announced, its target and the seconds until it is used; -1 while none is.
## Asked, with the Gift's index and its target, as an announced Gift lands; unless it is unset or answers
## true the Gift lands on nothing, its cooldown spent (`RiteBrain`: the Eye's target is asked again
## whether she may still him).
var landing_check: Callable = Callable()

var _announced: int = -1
var _announced_target: Unit
var _announced_left: float = 0.0

@onready var _unit: Unit = get_parent()


func _physics_process(delta: float) -> void:
	if _announced >= 0:
		_announced_left -= delta
		if not _unit.can_act():
			_spend_announced()
		elif _announced_left <= 0.0:
			var index: int = _announced
			var target: Unit = _announced_target
			_announced = -1
			_announced_target = null
			# Asked again as it lands (`landing_check`): a target who may no longer be reached by it (fallen,
			# raging, set aside during the tell) spends the Gift for nothing.
			if landing_check.is_valid() and not landing_check.call(index, target if is_instance_valid(target) else null):
				_spend(index)
			elif not use(index, target if is_instance_valid(target) else null):
				_spend(index)
	var ended: bool = false
	for i: int in _cooldowns.size():
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(_cooldowns[i] - delta, 0.0)
			ended = ended or _cooldowns[i] == 0.0
	if ended:
		cooldowns_changed.emit()


func count() -> int:
	return gifts.size()


## The Gift at `index`, or null when out of range.
func gift(index: int) -> Gift:
	return gifts[index] if index >= 0 and index < gifts.size() else null


func cooldown_left(index: int) -> float:
	return _cooldowns[index] if index >= 0 and index < _cooldowns.size() else 0.0


## Whether the Gift at `index` could be used now, apart from its target: it exists, the unit is free
## to act, the cooldown is over and the unit has the Blood.
func is_ready(index: int) -> bool:
	var used: Gift = gift(index)
	return (used != null and _unit.can_act() and cooldown_left(index) <= 0.0
			and (not pays_blood or _unit.stats.blood >= used.blood_cost))


func can_use(index: int, target: Unit = null) -> bool:
	return is_ready(index) and gifts[index].can_target(_unit, target)


## Uses the Gift at `index` on `target` if `can_use`; returns whether it was used. The Blood is spent
## first, so a Gift that takes Blood under the Fury threshold takes effect, then the Fury begins.
func use(index: int, target: Unit = null) -> bool:
	if not can_use(index, target):
		return false
	var used: Gift = gifts[index]
	if pays_blood:
		_unit.stats.spend_blood(used.blood_cost)
	_cooldowns[index] = used.cooldown
	cooldowns_changed.emit()
	used.apply(_unit, target)
	gift_used.emit(index, target)
	return true


## Announces the Gift at `index` for `target`, to be used `seconds` from now (`GiftUser`); returns
## whether it was announced: only a Gift that could be used now, while none other is announced.
func announce(index: int, target: Unit, seconds: float) -> bool:
	if _announced >= 0 or not can_use(index, target):
		return false
	_announced = index
	_announced_target = target
	_announced_left = maxf(seconds, 0.0)
	gift_announced.emit(index, target)
	return true


## The Gift announced and waiting to be used; -1 for none.
func announced() -> int:
	return _announced


## The target of the Gift announced; null for none, or for a Gift on its caster.
func announced_target() -> Unit:
	return _announced_target if _announced >= 0 and is_instance_valid(_announced_target) else null


## The announced Gift is lost: its cooldown begins as if it had been used.
func _spend_announced() -> void:
	var index: int = _announced
	_announced = -1
	_announced_target = null
	_spend(index)


func _spend(index: int) -> void:
	_cooldowns[index] = gifts[index].cooldown
	cooldowns_changed.emit()


## Replaces the Gifts with `value`, carrying over by Gift id the cooldown of each Gift it had before;
## a Gift new to it starts ready. Unlike setting `gifts`, which ends every cooldown.
func replace_gifts(value: Array[Gift]) -> void:
	var left: Dictionary = {}  # StringName id -> float
	for i: int in gifts.size():
		left[gifts[i].id] = _cooldowns[i]
	gifts = value
	for i: int in gifts.size():
		_cooldowns[i] = left.get(gifts[i].id, 0.0)


## Ends every cooldown at once; emits `cooldowns_changed` only if one was running.
func reset_cooldowns() -> void:
	for left: float in _cooldowns:
		if left > 0.0:
			_cooldowns.fill(0.0)
			cooldowns_changed.emit()
			return
