class_name RangedAttack
extends Node
## A weapon that shoots, on a `Unit`, beside its `MeleeAttack`: loosed at a target within
## `attack_range` that it can see (no wall between them), it sends a `Bolt` flying at `bolt_speed`
## towards where the target stood, at chest height, then waits out its cooldown. The bolt hurts the
## first of the shooter's foes in its way, or none if the target has stepped out of its line. A
## stunned unit (stilled by the Baleful Eye) does not shoot; a bolt already loosed flies on.
## Its brain (`RangedBrain`) keeps the unit at `keep_distance` from its foes and gives ground once one
## comes within `reached_distance`. Every number is exported, to be set per kind.

## A bolt was loosed at `target`.
signal shot(bolt: Bolt, target: Unit)
## A bolt of this weapon landed on `target`, dealing `amount`.
signal hit(target: Unit, amount: int)

## Bolts fly and look at this height over the feet, in metres: a man's chest.
const AIM_HEIGHT: float = 1.3
## The layers that stop a bolt and hide a target: the world's walls and floors (layer 1), and the
## interact layer (4), where of all things only a shut door (`Door.blocks_sight()`) does.
const SIGHT_MASK: int = 0b1001
## How many interactables in a row a line is seen past (`obstacle()`); the next thing hides the rest.
const SEEN_PAST: int = 8

@export var damage: int = 22
## How far it shoots, flat, in metres.
@export var attack_range: float = 14.0
## Seconds between two bolts.
@export var cooldown: float = 4.5
## Metres a second; at `attack_range`, about a second in flight.
@export var bolt_speed: float = 14.0
## A bolt flies on this far past `attack_range` before it falls, if it hits nothing.
@export var overshoot: float = 4.0
## The distance its brain keeps from the nearest foe, flat, in metres.
@export var keep_distance: float = 9.0
## A foe this near, flat, has reached it: it fights in melee, badly, and gives ground.
@export var reached_distance: float = 2.5
## Seconds its brain takes aim from first seeing a foe it can shoot before the first bolt (`take_aim()`).
@export var aim_time: float = 0.0
## Seconds after an ally still taking aim that it looses its own first bolt, so a pair's first bolts do
## not land as one.
@export var volley_stagger: float = 0.0

## The unit the last bolt was loosed at; null before the first.
var last_target: Unit
## The foe its brain is dealing with now (keeping its distance from him, closing on him, aiming at
## him); null when it has none. Set by the brain each think (`RangedBrain`).
var aiming_at: Unit
## Whether it can do something about `aiming_at` from where it is: shoot him (in range, in sight), walk
## to where it can, or fight him off once reached. Set by the brain each think; false when it holds with
## no line and no place to shoot from.
var aim_open: bool = false

var _cooldown_left: float = 0.0
var _since_shot: float = INF
## Whether it has begun taking aim (`take_aim()`), and the seconds of aiming left.
var _aiming: bool = false
var _aim_left: float = 0.0

@onready var _unit: Unit = get_parent()


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_aim_left = maxf(_aim_left - delta, 0.0)
	_since_shot += delta


## Called by its brain each time it would shoot: the first call begins its aim, `aim_time`, or, while
## an ally of its faction is still taking aim, until `volley_stagger` after that ally's. Whether the aim
## is taken, so it may shoot. A stunned unit's aim goes on.
func take_aim() -> bool:
	if not _aiming:
		_aiming = true
		_aim_left = aim_time
		for node: Node in _unit.get_tree().get_nodes_in_group(&"units"):
			var ally: Unit = node as Unit
			if ally == null or ally == _unit or not ally.is_alive() or ally.faction != _unit.faction:
				continue
			var weapon := ally.get_node_or_null(^"Ranged") as RangedAttack
			if weapon != null and weapon._aiming and weapon._aim_left > 0.0:
				_aim_left = maxf(_aim_left, weapon._aim_left + volley_stagger)
	return _aim_left <= 0.0


## True when `target` is within `attack_range`, flat.
func in_range(target: Unit) -> bool:
	var offset: Vector3 = target.global_position - _unit.global_position
	return Vector2(offset.x, offset.z).length() <= attack_range


## True when nothing stands between the unit's chest and `target`'s (`obstacle()`).
func has_line(target: Unit) -> bool:
	var from: Vector3 = _unit.global_position + Vector3.UP * AIM_HEIGHT
	var to: Vector3 = target.global_position + Vector3.UP * AIM_HEIGHT
	return obstacle(_unit.get_world_3d().direct_space_state, from, to).is_empty()


## The first thing between `from` and `to` that hides one from the other and stops a bolt, as
## `intersect_ray()` gives it: a wall or floor (layer 1), or a shut door; empty for none. Anything else
## on the interact layer (an open door, a person to talk to, a wheel) is seen past.
static func obstacle(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, SIGHT_MASK)
	for attempt: int in SEEN_PAST:
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			return hit
		var thing := hit.collider as Interactable
		if thing == null or (thing is Door and (thing as Door).blocks_sight()):
			return hit
		var past: Array[RID] = query.exclude
		past.append(hit.rid)
		query.exclude = past
	# Past as many as it looks through, whatever stands next hides the rest.
	return space.intersect_ray(query)


## Whether it is shooting at someone: its brain is dealing with a living foe it can do something
## about (`aim_open`: in range and in sight, on its way to where it will be, or reached), or a bolt was
## loosed at a living target within its cooldown and a second. An enemy so engaged is in the room's
## fight (`Encounter.fight_is_on()`), as one with an attack order is; one that holds with no line and
## no place to shoot from is not.
func engaged() -> bool:
	if not _unit.is_alive():
		return false
	if is_instance_valid(aiming_at) and aiming_at.is_alive() and aim_open:
		return true
	return is_instance_valid(last_target) and last_target.is_alive() and _since_shot <= cooldown + 1.0


func ready_to_shoot() -> bool:
	return _cooldown_left <= 0.0


## Seconds since the last bolt was loosed; INF before the first.
func since_shot() -> float:
	return _since_shot


## Looses a bolt at `target` if both are alive, its own unit is not stunned, the cooldown has run out
## and the target is in range and in sight. The unit turns to face it. Returns whether it shot.
func try_shoot(target: Unit) -> bool:
	if not _unit.is_alive() or _unit.is_stunned():
		return false
	if not is_instance_valid(target) or not target.is_alive():
		return false
	if not ready_to_shoot() or not in_range(target) or not has_line(target):
		return false
	_unit.face(target.global_position)
	var from: Vector3 = _unit.global_position + Vector3.UP * AIM_HEIGHT
	var toward: Vector3 = target.global_position + Vector3.UP * AIM_HEIGHT
	var bolt := Bolt.new()
	bolt.loose(_unit, from, toward, bolt_speed, attack_range + overshoot,
			roundi(damage * _unit.damage_dealt_multiplier()))
	bolt.landed.connect(func(on: Unit, amount: int) -> void: hit.emit(on, amount))
	_unit.get_parent().add_child(bolt)
	bolt.global_position = from
	_cooldown_left = cooldown
	_since_shot = 0.0
	last_target = target
	shot.emit(bolt, target)
	return true
