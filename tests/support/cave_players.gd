class_name CavePlayers
extends RefCounted
## Test helper: the scripted people below the first hall, as rules for a `VaultFight` (its `first`, and
## `watch` for what is reacted to as it happens), each doing what its fight asks, only through the calls
## a person makes: a click on a foe or the ground, a Rite's key, a press on a party panel. What they
## see is what a player sees: who aims at whom (the "Shooting" word and the bolt), a blow wound up (the
## swing), where everyone stands.
##
## - `answerer()` (the archers' fight): the Baleful Eye on an archer aiming at the party, when Álvar can
##   pay and the archer is in its reach; Gonzalo sent at the nearest archer (his panel pressed, the
##   archer clicked, Álvar's panel pressed again) whenever he is not after one; Álvar keeps behind the
##   first fallen arch (`COVER`), out of the crossbows' line, until a man-at-arms comes within
##   `MEN_NEAR`, and fights him there; with the men down, the nearest archer. The kind's own rules
##   (feeding, Iron Sinew) for the rest.
## - `holder()` (the doorway, while its guard stands): at once, Gonzalo sent into the doorway (his
##   panel pressed, the doorway clicked, Álvar's panel pressed again), and sent back there whenever he
##   has been drawn more than `DRAWN_OUT` from it with nobody upon him; Álvar keeps behind him, in the
##   antechamber, striking only at whoever comes within `HOLD_REACH` of him, and keeps his Blood for
##   what is beyond (no Iron Sinew; a meal within `VaultFight.REACH` when he is short); the Baleful Eye
##   on the captain while he is upon one of the party.
## - `careful_in_the_hall()`: the holder at the doorway; against the wardens the kind's own rules
##   (Iron Sinew) while Álvar can pay, else the mover.
## - `mover()` (the wardens), with `mover_watch()` sharing what they have seen (`Seen`): steps back
##   `STEP_BACK` from a warden seen winding up a blow at him, `REACTION` after he saw it begin; strikes
##   the nearest warden whose blow he saw come down a moment ago (sooner than its rhythm, as watched,
##   brings the next: `Seen.spent()`), or one standing further than `READY_NEAR` off; never a Rite. He
##   knows only what is seen: a figure winding up, a blow coming down, the time between two.

const GALLERY_MEN: Array[StringName] = [&"EnemySpawnMan1", &"EnemySpawnMan2", &"EnemySpawnMan3"]
## Behind the first fallen arch on the walk, out of both crossbows' line.
const COVER: Vector3 = Vector3(-5.5, 0.3, 3.0)
## A man-at-arms this near Álvar, flat, is fought where he stands.
const MEN_NEAR: float = 6.0
## Where Gonzalo is sent: the doorway, at the hall's end of it.
const DOORWAY: Vector3 = Vector3(0, 0.3, 7.6)
## Where Álvar keeps, behind the doorway, in the antechamber.
const BEHIND: Vector3 = Vector3(0, 0.3, 11.0)
const DRAWN_OUT: float = 2.5
const HOLD_REACH: float = 3.0
## Seconds a person takes to see a blow coming and move.
const REACTION: float = 0.5
const STEP_BACK: float = 2.5
## A warden this near Álvar, flat, whose blow is not seen spent, is not walked up to.
const READY_NEAR: float = 2.5
## Before he has watched a warden's rhythm (two of its blows begun), a blow seen come down leaves it
## spent this long, in seconds: the moment right after a heavy blow.
const SPENT_AT_FIRST: float = 1.0
## He strikes only while this much of the watched rhythm is left before the next blow is due, in seconds.
const SPENT_MARGIN: float = 1.0
## What Iron Sinew costs (`resources/gifts/iron_sinew.tres`).
const SINEW_COST: int = 20


## The living enemies of `names` (markers) in `fight`'s room.
static func _living(fight: VaultFight, names: Array[StringName]) -> Array[Unit]:
	var encounter := fight.main.find_child("Encounter") as Encounter
	var found: Array[Unit] = []
	for marker: StringName in names:
		var enemy: Unit = encounter.enemy_named(marker)
		if enemy != null and enemy.is_alive() and not encounter.is_staged(enemy):
			found.append(enemy)
	return found


static func _nearest(units: Array[Unit], to: Vector3) -> Unit:
	var best: Unit = null
	for unit: Unit in units:
		if best == null or Arena.flat(unit.global_position, to) < Arena.flat(best.global_position, to):
			best = unit
	return best


static func _member(fight: VaultFight, id: StringName) -> Unit:
	for member: Unit in fight.main.party:
		if member.member_id == id:
			return member
	return null


## The archers' fight answered: the Eye, a companion sent to the ledge, the walk taken behind cover.
static func answerer() -> Callable:
	return func(fight: VaultFight) -> bool:
		var main: Main = fight.main
		var alvar: Unit = main.player
		var archers: Array[Unit] = _living(fight, CaveDescent.ARCHERS)
		for archer: Unit in archers:
			var weapon := archer.get_node("Ranged") as RangedAttack
			if archer.is_stunned() or weapon.aiming_at == null or not main.party.has(weapon.aiming_at):
				continue
			if fight.rite_on(&"baleful_eye", archer):
				return true
		var gonzalo: Unit = _member(fight, &"gonzalo")
		if not archers.is_empty() and gonzalo != null and gonzalo.is_alive() and not archers.has(gonzalo.attack_target()):
			main.input.press_member(gonzalo)
			var sent: bool = fight.click_unit(_nearest(archers, gonzalo.global_position))
			main.input.press_member(alvar)
			if sent:
				return true
		if alvar.is_in_fury() or alvar.feed_target() != null:
			return false
		var men: Array[Unit] = _living(fight, GALLERY_MEN)
		var current: Unit = alvar.attack_target()
		if not men.is_empty():
			var man: Unit = _nearest(men, alvar.global_position)
			if Arena.flat(man.global_position, alvar.global_position) <= MEN_NEAR:
				if men.has(current):
					return false
				return fight.click_unit(man) or false
			# Nobody upon him yet: behind the fallen arch, out of the crossbows' line, the men come to him.
			if Arena.flat(alvar.global_position, COVER) > 1.0:
				fight.click_ground(COVER)
			return true
		if archers.is_empty() or archers.has(current):
			return false
		return fight.click_unit(_nearest(archers, alvar.global_position))


## The doorway held with Gonzalo in front.
static func holder() -> Callable:
	return func(fight: VaultFight) -> bool:
		var main: Main = fight.main
		var alvar: Unit = main.player
		if _living(fight, CaveDescent.DOORWAY_FIGHT).is_empty():
			return false
		var gonzalo: Unit = _member(fight, &"gonzalo")
		if gonzalo != null and gonzalo.is_alive() and Arena.flat(gonzalo.global_position, DOORWAY) > DRAWN_OUT \
				and not _upon(fight, gonzalo):
			main.input.press_member(gonzalo)
			fight.click_ground(DOORWAY)
			main.input.press_member(alvar)
			return true
		var captain: Unit = (main.find_child("Encounter") as Encounter).enemy_named(CaveDescent.CAPTAIN)
		if captain != null and captain.is_alive() and not captain.is_stunned():
			var victim: Unit = captain.attack_target()
			if victim != null and main.party.has(victim) and fight.rite_on(&"baleful_eye", captain):
				return true
		if alvar.is_in_fury() or alvar.feed_target() != null:
			return true
		# His Blood is kept for what waits beyond the doorway: no Iron Sinew here; a meal when he is short.
		if alvar.stats.blood * 2 < alvar.stats.max_blood or alvar.stats.health * 2 < alvar.stats.max_health:
			for enemy: Unit in main.enemies:
				if enemy.has_feed_mark() and alvar.can_feed_on(enemy) \
						and Arena.flat(enemy.global_position, alvar.global_position) <= VaultFight.REACH:
					fight.click_unit(enemy)
					return true
		var near: Unit = fight.nearest_enemy(alvar.global_position, false)
		if near != null and Arena.flat(near.global_position, alvar.global_position) <= HOLD_REACH:
			if alvar.attack_target() != near:
				fight.click_unit(near)
			return true
		# Nobody upon him: he keeps behind the doorway.
		if Arena.flat(alvar.global_position, BEHIND) > 1.0:
			fight.click_ground(BEHIND)
		return true


## What the person fighting the wardens has seen of them: when each began its last blow, when that
## blow came down, the shortest time between two blows begun by one warden (their rhythm), and the
## blows coming at him and when he saw each begin.
class Seen:
	extends RefCounted
	var began: Dictionary = {}  # Unit -> clock its last blow was seen begun
	var came_down: Dictionary = {}  # Unit -> clock that blow was seen come down
	var rhythm: float = INF
	var coming: Dictionary = {}  # Unit -> clock its blow at him was first seen; -1 once stepped back from

	## Watches each warden at `clock`: a figure winding up is a blow begun; one no longer winding, a blow
	## come down.
	func look(wardens: Array[Unit], clock: float) -> void:
		for warden: Unit in wardens:
			var winding: bool = (warden.get_node("Melee") as MeleeAttack).is_winding()
			var was_winding: bool = began.has(warden) and (not came_down.has(warden) or float(came_down[warden]) < float(began[warden]))
			if winding and not was_winding:
				if began.has(warden):
					rhythm = minf(rhythm, clock - float(began[warden]))
				began[warden] = clock
			elif not winding and was_winding:
				came_down[warden] = clock

	## Whether `warden`'s blow is spent at `clock`, as far as can be seen: it came down a moment ago, and
	## its rhythm, as watched, leaves time for a blow before the next.
	func spent(warden: Unit, clock: float) -> bool:
		if not came_down.has(warden) or float(came_down[warden]) < float(began[warden]):
			return false
		if rhythm == INF:
			return clock - float(came_down[warden]) <= SPENT_AT_FIRST
		return clock - float(began[warden]) <= rhythm - SPENT_MARGIN


## The hall as a careful person plays it: the doorway held (`holder()`); then, against the wardens, Iron
## Sinew and the kind's own rules while Álvar can pay for it, else kept moving (`mover()`, with what
## `seen` holds, as `mover_watch()` fills it).
static func careful_in_the_hall(seen: Seen) -> Callable:
	var hold: Callable = holder()
	var move: Callable = mover(seen)
	return func(fight: VaultFight) -> bool:
		if hold.call(fight) or not _living(fight, CaveDescent.DOORWAY_FIGHT).is_empty():
			return true
		var alvar: Unit = fight.main.player
		if alvar.stats.blood - SINEW_COST >= alvar.fury_threshold:
			return false
		return move.call(fight)


## Whether an enemy is attacking `member`.
static func _upon(fight: VaultFight, member: Unit) -> bool:
	for enemy: Unit in fight.main.enemies:
		if enemy.is_alive() and enemy.attack_target() == member:
			return true
	return false


## The wardens kept moving against: what is reacted to (`VaultFight.watch`), into `seen`: the blows
## watched, and the step back from one coming at him, `REACTION` after he saw it begin.
static func mover_watch(seen: Seen) -> Callable:
	return func(fight: VaultFight) -> void:
		var alvar: Unit = fight.main.player
		var wardens: Array[Unit] = _living(fight, CaveDescent.WARDENS)
		seen.look(wardens, fight.clock())
		for warden: Unit in wardens:
			var melee := warden.get_node("Melee") as MeleeAttack
			if not melee.is_winding() or warden.attack_target() != alvar:
				seen.coming.erase(warden)
				continue
			if not seen.coming.has(warden):
				seen.coming[warden] = fight.clock()
			elif fight.clock() - float(seen.coming[warden]) >= REACTION and seen.coming[warden] >= 0.0:
				var away: Vector3 = alvar.global_position - warden.global_position
				away.y = 0.0
				away = away.normalized() if away.length() > 0.01 else Vector3.BACK
				fight.click_ground(alvar.global_position + away * STEP_BACK)
				seen.coming[warden] = -1.0


## The wardens kept moving against: his moment to act, a blow at the nearest warden not winding up and
## either seen spent or not near him, else nothing (he keeps away).
static func mover(seen: Seen) -> Callable:
	return func(fight: VaultFight) -> bool:
		var alvar: Unit = fight.main.player
		var best: Unit = null
		for warden: Unit in _living(fight, CaveDescent.WARDENS):
			var melee := warden.get_node("Melee") as MeleeAttack
			var near: bool = Arena.flat(warden.global_position, alvar.global_position) <= READY_NEAR
			# A blow coming, or one that may come at him from close by: not now.
			if melee.is_winding() or (near and not seen.spent(warden, fight.clock())):
				continue
			if best == null or Arena.flat(warden.global_position, alvar.global_position) < Arena.flat(best.global_position, alvar.global_position):
				best = warden
		if best != null and alvar.attack_target() != best:
			fight.click_unit(best)
		return true
