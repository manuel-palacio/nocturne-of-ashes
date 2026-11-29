class_name FollowerBrain
extends CombatBrain
## The brain of a `Follower`: the companions' brain, which it is, following the leader by their rules
## (`follow_distance`, the slack), but never fighting. While a living hostile stands within
## `THREAT_RADIUS` of the follower or of the leader, it holds back instead: it walks to a place behind
## the leader, on the side away from the hostiles, and at least `KEEP_AWAY` from the nearest of them,
## and waits there. It answers no blow, feeds on nothing and uses no Rite.

## In a fight the follower keeps at least this far from every living hostile, flat, in metres.
const KEEP_AWAY: float = 5.0
## A living hostile this near the follower or the leader makes it a fight.
const THREAT_RADIUS: float = 12.0
## The follower walks again once its place behind the leader has moved this far.
const RETARGET: float = 1.0
## Where the follower looks for a place to hold back at: rings this far round the leader and round
## herself, a point every `HOLD_STEP` radians.
const HOLD_RINGS: Array[float] = [2.5, 4.0, 6.0, 8.0]
const HOLD_STEP: float = PI / 6.0
## Spare room kept beyond `KEEP_AWAY`, so a hostile's step does not bring it inside at once: the place
## is chosen this much beyond it, and the follower moves again once it has half of it left.
const MARGIN: float = 1.5

## Where the follower was last sent to hold back; INF while it is not holding back.
var _holding_at: Vector3 = Vector3.INF


func _think() -> void:
	var hostiles: Array[Unit] = _threats()
	if hostiles.is_empty():
		_holding_at = Vector3.INF
		_follow()
		return
	_hold_back(hostiles)


## A follower answers no blow.
func _on_unit_hit(_amount: int, _source: Unit) -> void:
	pass


## The living hostiles within `THREAT_RADIUS` of the follower or of the leader.
func _threats() -> Array[Unit]:
	var near: Array[Unit] = []
	var has_leader: bool = leader != null and is_instance_valid(leader)
	for other: Unit in _open_hostiles():
		if _flat_to(other) <= THREAT_RADIUS or (has_leader and _flat(leader.global_position, other.global_position) <= THREAT_RADIUS):
			near.append(other)
	return near


## Walks to the place behind the leader, away from `hostiles`, at least `KEEP_AWAY` and `MARGIN` from
## each, unless it is already there.
func _hold_back(hostiles: Array[Unit]) -> void:
	var spot: Vector3 = _hold_back_spot(hostiles)
	var here: Vector3 = _unit.global_position
	if _clearance(here, hostiles) >= KEEP_AWAY + MARGIN * 0.5 and _flat(here, spot) <= RETARGET:
		if _unit.current_order() == Unit.Order.MOVE:
			_unit.stop()
		return
	if _flat(spot, _holding_at) <= RETARGET * 0.5 and _unit.current_order() == Unit.Order.MOVE:
		return
	_holding_at = spot
	_unit.order_move(spot, Unit.Issuer.BRAIN)


## The place to hold back at: of the points of the navmesh around the leader (at `HOLD_RINGS`, every
## `HOLD_STEP` of a turn) and around the follower herself, the one farthest from the nearest hostile,
## up to `KEEP_AWAY` and `MARGIN` (beyond that, any is as good), the nearer to her the better, and
## behind the leader rather than ahead of him on the side away from the hostiles. Searching rather
## than going straight away from the hostiles' middle keeps her clear when they close round the leader
## on two sides, where their middle is the leader himself.
func _hold_back_spot(hostiles: Array[Unit]) -> Vector3:
	var here: Vector3 = _unit.global_position
	var anchor: Vector3 = leader.global_position if leader != null and is_instance_valid(leader) and leader.is_alive() else here
	var middle := Vector3.ZERO
	for other: Unit in hostiles:
		middle += other.global_position
	middle /= hostiles.size()
	var map: RID = _unit.get_world_3d().navigation_map
	var synced: bool = NavigationServer3D.map_get_iteration_id(map) > 0
	var best: Vector3 = here
	var best_score: float = -INF
	var centres: Array[Vector3] = [anchor, here]
	for centre: Vector3 in centres:
		for ring: float in HOLD_RINGS:
			for step: int in roundi(TAU / HOLD_STEP):
				var angle: float = step * HOLD_STEP
				var point: Vector3 = centre + Vector3(cos(angle), 0.0, sin(angle)) * ring
				if synced:
					point = NavigationServer3D.map_get_closest_point(map, point)
				var score: float = _hold_score(point, here, anchor, middle, hostiles)
				if score > best_score:
					best_score = score
					best = point
	if _hold_score(here, here, anchor, middle, hostiles) >= best_score - 0.25:
		return here
	return best


## How good `point` is to hold back at, as `_hold_back_spot()` weighs it.
func _hold_score(point: Vector3, here: Vector3, anchor: Vector3, middle: Vector3, hostiles: Array[Unit]) -> float:
	var clear: float = minf(_clearance(point, hostiles), KEEP_AWAY + MARGIN)
	var away: float = _flat(point, middle) - _flat(anchor, middle)
	return clear * 4.0 - _flat(point, here) * 0.3 + clampf(away, -3.0, 3.0) * 0.2


## The flat distance from `point` to the nearest of `hostiles`.
func _clearance(point: Vector3, hostiles: Array[Unit]) -> float:
	var nearest: float = INF
	for other: Unit in hostiles:
		nearest = minf(nearest, _flat(point, other.global_position))
	return nearest
