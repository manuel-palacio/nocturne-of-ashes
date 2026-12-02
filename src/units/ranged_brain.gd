class_name RangedBrain
extends CombatBrain
## The brain of an enemy that shoots (a `RangedAttack` named `Ranged` on its unit, as the crossbowman
## has): it keeps its distance and shoots, slowly and hard, rather than closing in. Each think, once it
## has a foe (the nearest living hostile within `aggro_radius`, or at any distance once `alerted`):
## - a taunt is obeyed, as any brain obeys one;
## - a foe within the weapon's `reached_distance` has reached it: it swings at him when its melee is
##   ready (weakly: its kind's melee is poor) and otherwise gives ground, backing away to
##   `keep_distance` where the floor allows;
## - nearer than `keep_distance` (less `KEEP_SLACK`), it backs away the same way;
## - with a wall in the way, it goes to the nearest reachable place at about `keep_distance` from the
##   foe from which it sees him (`_place_with_a_line()`), or, with none, holds where it is; it gives
##   ground only with a line to him or once reached;
## - out of range, it walks towards the foe;
## - otherwise it stands, faces him and shoots when the weapon is ready, its aim taken first
##   (`RangedAttack.take_aim()`: a moment from first seeing him, a pair one after the other).
## A blow does not send it chasing (`_on_unit_hit()`); it does nothing while stunned (the Baleful Eye),
## as no brain does. Without a `Ranged` node it thinks as a `CombatBrain`.

## How much nearer than `keep_distance` a foe may come before it backs away, in metres.
const KEEP_SLACK: float = 1.5
## A walk to give ground is aimed again only once the place has moved this far, in metres.
const RETARGET: float = 1.0
## A place to back away to must take it at least this much farther from the foe, in metres.
const GAIN: float = 0.75
## Places in sight of a foe are looked for every this many radians round him.
const SIGHT_STEP: float = PI / 8.0
## The turns, in radians from straight away from the foe, at which a place to back away to is looked
## for: straight back first, then ever more to the sides.
const BACK_TURNS: Array[float] = [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, 3.0 * PI / 4.0, -3.0 * PI / 4.0]

## A place found to shoot from is kept until it is reached or its foe has moved this far, flat, in
## metres; then it is looked for again.
const REPLACE_AFTER: float = 2.0
## Standing this near, flat, it has reached the place it was going to, in metres.
const ARRIVED: float = 0.5
## With no place found, it looks again after this many physics ticks, unless its foe moves first.
const NONE_RETRY_TICKS: int = 60

## How many times it has looked for a place to shoot from (`_place_with_a_line()`), for tests.
var place_searches: int = 0

## Where the last walk the brain ordered was aimed; INF when none is under way.
var _walking_to: Vector3 = Vector3.INF
## The place to shoot from last found (null: none was), for whom, where he stood then, and when.
var _place: Variant = null
var _place_for: Unit = null
var _place_foe_at: Vector3 = Vector3.INF
var _place_tick: int = 0


## The weapon it shoots with; null for none.
func ranged() -> RangedAttack:
	return _unit.get_node_or_null(^"Ranged") as RangedAttack


## A blow does not set it chasing: it answers by its distance, at its next think.
func _on_unit_hit(_amount: int, _source: Unit) -> void:
	if ranged() == null:
		super(_amount, _source)


func _think() -> void:
	var weapon: RangedAttack = ranged()
	if weapon == null:
		super()
		return
	weapon.aim_open = false
	var taunter: Unit = _nearest_taunter()
	if taunter != null:
		weapon.aiming_at = null
		if _unit.attack_target() != taunter:
			_attack(taunter)
		return
	var foe: Unit = _nearest_hostile()
	if foe == null or not (alerted or _flat_to(foe) <= aggro_radius):
		weapon.aiming_at = null
		return
	weapon.aiming_at = foe
	var distance: float = _flat_to(foe)
	if distance <= weapon.reached_distance:
		weapon.aim_open = true
		var melee := _unit.get_node_or_null(^"Melee") as MeleeAttack
		if melee != null and melee.ready_to_swing() and melee.in_range(foe):
			if _unit.attack_target() != foe:
				_walking_to = Vector3.INF
				_attack(foe)
			return
		_give_ground(foe, weapon)
		return
	# Its own swing is over once the foe is no longer upon it: it does not chase.
	if _unit.current_order() == Unit.Order.ATTACK:
		_unit.stop()
	if not weapon.has_line(foe):
		# Out of sight: to a place at about his distance from which the foe is seen, or nowhere.
		var place: Variant = _kept_place(foe, weapon)
		if place != null:
			weapon.aim_open = true
			_walk(place as Vector3)
		elif _unit.current_order() == Unit.Order.MOVE:
			_unit.stop()
			_walking_to = Vector3.INF
		return
	_place_for = null
	weapon.aim_open = true
	if distance < weapon.keep_distance - KEEP_SLACK and _give_ground(foe, weapon):
		return
	if not weapon.in_range(foe):
		_walk(foe.global_position)
		return
	if _unit.current_order() == Unit.Order.MOVE:
		_unit.stop()
		_walking_to = Vector3.INF
	_unit.face(foe.global_position)
	if weapon.take_aim():
		weapon.try_shoot(foe)


## Backs away from `foe` towards `keep_distance`: to the reachable place, straight back or turned
## aside (`BACK_TURNS`), that takes it at least `GAIN` farther from him, the farthest of those, as the
## floor allows. Returns whether it is walking there; false where it has nowhere to go (cornered).
func _give_ground(foe: Unit, weapon: RangedAttack) -> bool:
	var here: Vector3 = _unit.global_position
	var away := Vector3(here.x - foe.global_position.x, 0.0, here.z - foe.global_position.z)
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	var map: RID = _unit.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var now: float = _flat_to(foe)
	var step: float = maxf(weapon.keep_distance - now, GAIN * 2.0)
	var best: Vector3 = Vector3.INF
	var best_gain: float = GAIN
	for turn: float in BACK_TURNS:
		var spot: Vector3 = NavigationServer3D.map_get_closest_point(map, here + away.rotated(Vector3.UP, turn) * step)
		var gain: float = _flat(spot, foe.global_position) - now
		if gain > best_gain + 0.01:
			best_gain = gain
			best = spot
	if best == Vector3.INF:
		return false
	_walk(best)
	return true


## The place to shoot `foe` from, as `_place_with_a_line()` finds it, kept while it stands: until the
## unit reaches it or the foe moves more than `REPLACE_AFTER` from where he stood when it was found
## (with none found, until he moves or `NONE_RETRY_TICKS` pass). Null for none.
func _kept_place(foe: Unit, weapon: RangedAttack) -> Variant:
	if _place_for == foe and _flat(foe.global_position, _place_foe_at) <= REPLACE_AFTER:
		if _place != null and _flat(_unit.global_position, _place as Vector3) > ARRIVED:
			return _place
		if _place == null and Engine.get_physics_frames() - _place_tick < NONE_RETRY_TICKS:
			return null
	_place = _place_with_a_line(foe, weapon)
	_place_for = foe
	_place_foe_at = foe.global_position
	_place_tick = Engine.get_physics_frames()
	return _place


## A reachable place at about `keep_distance` from `foe` (rings at it, a little nearer and a little
## farther, every `SIGHT_STEP` of a turn) from which `foe` is in sight: of those on the floor, the
## nearest to the unit, flat, that passes, a dry one before any in the water; null when none does.
func _place_with_a_line(foe: Unit, weapon: RangedAttack) -> Variant:
	place_searches += 1
	var map: RID = _unit.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return null
	var space: PhysicsDirectSpaceState3D = _unit.get_world_3d().direct_space_state
	var lift := Vector3.UP * RangedAttack.AIM_HEIGHT
	var here: Vector3 = _unit.global_position
	var spots: Array[Vector3] = []
	for ring: float in [weapon.keep_distance, weapon.keep_distance - KEEP_SLACK, weapon.keep_distance + KEEP_SLACK]:
		for step: int in roundi(TAU / SIGHT_STEP):
			var angle: float = step * SIGHT_STEP
			var wanted: Vector3 = foe.global_position + Vector3(cos(angle), 0.0, sin(angle)) * ring
			var spot: Vector3 = NavigationServer3D.map_get_closest_point(map, wanted)
			if _flat(spot, wanted) <= 0.5 and _flat(spot, foe.global_position) <= weapon.attack_range:
				spots.append(spot)
	# Dry ground first, nearest first: he does not shoot from the water while a dry place will do.
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		var wet_a: bool = Water.is_wet(a)
		if wet_a != Water.is_wet(b):
			return not wet_a
		return _flat(a, here) < _flat(b, here))
	for spot: Vector3 in spots:
		if not RangedAttack.obstacle(space, spot + lift, foe.global_position + lift).is_empty():
			continue
		var path: PackedVector3Array = NavigationServer3D.map_get_path(map, here, spot, true)
		if path.is_empty() or path[path.size() - 1].distance_to(spot) > 0.5:
			continue
		return spot
	return null


## Walks to `spot`, unless a walk of its own is already aimed near it.
func _walk(spot: Vector3) -> void:
	var own_walk: bool = _unit.current_order() == Unit.Order.MOVE and _unit.order_issuer() == Unit.Issuer.BRAIN
	if own_walk and _walking_to != Vector3.INF and _flat(spot, _walking_to) <= RETARGET:
		return
	_walking_to = spot
	_unit.order_move(spot, Unit.Issuer.BRAIN)
