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


## The place to hold back at: `follow_distance` behind the leader on the side away from the hostiles'
## middle, then pushed out from any hostile nearer than `KEEP_AWAY` and `MARGIN`; on the navmesh.
func _hold_back_spot(hostiles: Array[Unit]) -> Vector3:
	var middle := Vector3.ZERO
	for other: Unit in hostiles:
		middle += other.global_position
	middle /= hostiles.size()
	var anchor: Vector3 = leader.global_position if leader != null and is_instance_valid(leader) and leader.is_alive() else _unit.global_position
	var away: Vector3 = anchor - middle
	away.y = 0.0
	if away.length() < 0.01:
		away = _unit.global_position - middle
		away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	var spot: Vector3 = anchor + away * follow_distance
	for pass_index: int in 3:
		for other: Unit in hostiles:
			var gap: Vector3 = spot - other.global_position
			gap.y = 0.0
			if gap.length() < KEEP_AWAY + MARGIN:
				spot = other.global_position + (gap.normalized() if gap.length() > 0.01 else away) * (KEEP_AWAY + MARGIN)
				spot.y = anchor.y
	var map: RID = _unit.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		spot = NavigationServer3D.map_get_closest_point(map, spot)
	return spot


## The flat distance from `point` to the nearest of `hostiles`.
func _clearance(point: Vector3, hostiles: Array[Unit]) -> float:
	var nearest: float = INF
	for other: Unit in hostiles:
		nearest = minf(nearest, _flat(point, other.global_position))
	return nearest
