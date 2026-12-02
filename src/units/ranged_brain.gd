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
## - out of range, or with a wall in the way, it walks towards the foe until it has him in range and
##   in sight;
## - otherwise it stands, faces him and shoots when the weapon is ready.
## A blow does not send it chasing (`_on_unit_hit()`); it does nothing while stunned (the Baleful Eye),
## as no brain does. Without a `Ranged` node it thinks as a `CombatBrain`.

## How much nearer than `keep_distance` a foe may come before it backs away, in metres.
const KEEP_SLACK: float = 1.5
## A walk to give ground is aimed again only once the place has moved this far, in metres.
const RETARGET: float = 1.0
## A place to back away to must take it at least this much farther from the foe, in metres.
const GAIN: float = 0.75
## The turns, in radians from straight away from the foe, at which a place to back away to is looked
## for: straight back first, then ever more to the sides.
const BACK_TURNS: Array[float] = [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, 3.0 * PI / 4.0, -3.0 * PI / 4.0]

## Where the last walk the brain ordered was aimed; INF when none is under way.
var _walking_to: Vector3 = Vector3.INF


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
	if distance < weapon.keep_distance - KEEP_SLACK and _give_ground(foe, weapon):
		return
	if not weapon.in_range(foe) or not weapon.has_line(foe):
		_walk(foe.global_position)
		return
	if _unit.current_order() == Unit.Order.MOVE:
		_unit.stop()
		_walking_to = Vector3.INF
	_unit.face(foe.global_position)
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


## Walks to `spot`, unless a walk of its own is already aimed near it.
func _walk(spot: Vector3) -> void:
	var own_walk: bool = _unit.current_order() == Unit.Order.MOVE and _unit.order_issuer() == Unit.Issuer.BRAIN
	if own_walk and _walking_to != Vector3.INF and _flat(spot, _walking_to) <= RETARGET:
		return
	_walking_to = spot
	_unit.order_move(spot, Unit.Issuer.BRAIN)
