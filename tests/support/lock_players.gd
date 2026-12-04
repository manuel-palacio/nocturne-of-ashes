class_name LockPlayers
extends RefCounted
## Test helper: the scripted person at the last lock, as rules for a `VaultFight` (its `first`, and
## `watch` for what is reacted to as it happens), doing what the named enemy's fight asks, only through
## the calls a person makes: a click on a foe or the ground, a Rite's key, a press on a party panel. What
## they see is what a player sees: her name over her wide bar (`Unit.named`), the words under the bars
## (`FightMarks.word()`: "Stilled" on one of the party, the name of a Rite she announces or bears), a
## blow wound up (the swing), where everyone stands. The balance file's rows L1-L4 play them.
##
## - `answerer()`: who answers her. When one of the party stands stilled, a member free to act strikes
##   her, which frees him (the selected member if he is free; else a free one's panel pressed, she
##   clicked, Álvar's panel pressed again). While her Iron Sinew is on her: if she is after Álvar, he
##   meets it with his own Iron Sinew when he can pay, else keeps away from her (`KEEP_AWAY`); if she is
##   after a companion, his Baleful Eye on her when he can pay. Otherwise the kind's own rules (feeding
##   when short, a companion sent to feed, Iron Sinew, the nearest foe).
## - `answerer_watch()`: steps back `STEP_BACK` from her blow seen wound up at any member of the party,
##   `REACTION` after he saw it begin (the selected member clicked away; another through his panel),
##   into the open ground round the ring (`away_from()`), not into the stair's dead end.
## - `slow_answerer()` and `slow_answerer_watch()`: a decent newcomer, as the browser's player plays
##   (`playTheLastLock` in `e2e/helpers.js`), with a `VaultFight.Kind.SPAM` cadence (a round every 1.2 s):
##   Álvar kept selected; Iron Sinew whenever it is off and he can pay; a marked foe clicked, to feed,
##   while his Blood is short of full; else one of her men not stilled, else her. He steps out of her
##   blow only when it is at Álvar, `SLOW_REACTION` after he saw it begin, and acts again only
##   `SLOW_PAUSE` after; he never frees a stilled companion and never uses the Baleful Eye.

## Seconds a person takes to see a blow coming and move.
const REACTION: float = 0.5
## The slow answerer's: seconds to see her blow at Álvar coming and move, and the pause after the step
## before his next round.
const SLOW_REACTION: float = 0.8
const SLOW_PAUSE: float = 0.8
const STEP_BACK: float = 2.5
## While her Iron Sinew is on her and Álvar cannot pay, he keeps this far from her, flat.
const KEEP_AWAY: float = 4.0
## The fight's open ground in the first lock: the band round the ring of seals, between these distances
## from the well, flat. A step away from her is taken into it (not into the stair's dead end).
const BAND_INNER: float = 4.3
const BAND_OUTER: float = 8.2


## Where `member` steps to get `distance` away from `her`: straight away from her if that is open ground,
## else the nearest turn of it (45 and 90 degrees either way, then back) that is.
static func away_from(member: Unit, her: Unit, distance: float) -> Vector3:
	var away: Vector3 = member.global_position - her.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	for turn: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0]:
		var point: Vector3 = member.global_position + away.rotated(Vector3.UP, deg_to_rad(turn)) * distance
		var from_well: float = Vector2(point.x, point.z).length()
		if from_well >= BAND_INNER and from_well <= BAND_OUTER:
			return point
	return member.global_position + away * distance


## The named enemy standing in the fight (the one whose name shows over her wide bar); null for none.
static func centre(fight: VaultFight) -> Unit:
	var encounter := fight.main.find_child("Encounter") as Encounter
	for enemy: Unit in fight.main.enemies:
		if enemy.named and enemy.is_alive() and not encounter.is_staged(enemy):
			return enemy
	return null


## The word under `unit`'s bar, as the player reads it.
static func word(fight: VaultFight, unit: Unit) -> String:
	return fight.main.hud.fight_marks().word(unit)


## The member of the party a person sees stilled: "Stilled" under his bar; null for none.
static func stilled(fight: VaultFight) -> Unit:
	var shown: String = TranslationServer.translate(FightMarks.STILLED_TEXT)
	for member: Unit in fight.main.party:
		if member.is_alive() and word(fight, member) == shown:
			return member
	return null


## A member free to act, as a person sees one: standing, in the fight, nothing under his bar.
static func _free_member(fight: VaultFight) -> Unit:
	var selected: Unit = fight.main.selected
	if selected != null and selected.is_alive() and not selected.standing_out and word(fight, selected).is_empty():
		return selected
	for member: Unit in fight.main.party:
		if member.is_alive() and not member.standing_out and word(fight, member).is_empty():
			return member
	return null


static func answerer() -> Callable:
	return func(fight: VaultFight) -> bool:
		var main: Main = fight.main
		var her: Unit = centre(fight)
		if her == null:
			return false
		var alvar: Unit = main.player
		if stilled(fight) != null:
			var striker: Unit = _free_member(fight)
			if striker == null or striker.attack_target() == her:
				return false
			if striker == main.selected:
				return fight.click_unit(her)
			main.input.press_member(striker)
			var sent: bool = fight.click_unit(her)
			main.input.press_member(alvar)
			return sent
		var sinew: String = TranslationServer.translate("Iron Sinew")
		if main.selected != alvar or alvar.is_stunned():
			return false
		if word(fight, her) != sinew:
			return _at_the_men(fight, her)
		# Her Sinew on and she is after him: he meets it with his own while he can pay, else keeps away.
		if her.attack_target() == alvar:
			if not alvar.has_effect(&"iron_sinew") and fight.rite_on(&"iron_sinew"):
				return true
			if not alvar.has_effect(&"iron_sinew") and Arena.flat(alvar.global_position, her.global_position) < KEEP_AWAY:
				return fight.click_ground(away_from(alvar, her, KEEP_AWAY))
			return false
		# She is after one of his companions with it: his Baleful Eye on her, while he can pay.
		var victim: Unit = her.attack_target()
		if victim != null and main.party.has(victim) and not her.is_stunned() and fight.rite_on(&"baleful_eye", her):
			return true
		return _at_the_men(fight, her)


## While any of her men stands, Álvar fights them, not her (they are mortal, and a meal; she need not
## fall): with no target, or with her as his target, a click on the nearest of them. Whether he clicked.
static func _at_the_men(fight: VaultFight, her: Unit) -> bool:
	var alvar: Unit = fight.main.player
	if alvar.is_in_fury() or alvar.feed_target() != null or alvar.is_stunned():
		return false
	var current: Unit = alvar.attack_target()
	if current != null and current != her and current.is_alive():
		return false
	var best: Unit = null
	for enemy: Unit in fight.main.enemies:
		if enemy == her or not enemy.is_alive() or Feeder.is_held(enemy):
			continue
		var encounter := fight.main.find_child("Encounter") as Encounter
		if encounter.is_staged(enemy):
			continue
		if best == null or Arena.flat(enemy.global_position, alvar.global_position) < Arena.flat(best.global_position, alvar.global_position):
			best = enemy
	return best != null and fight.click_unit(best)


## Steps back from her wound-up blow at a member of the party, once he has seen it begin: the selected
## member clicked away; another by his panel pressed, the ground clicked, Álvar's panel pressed again.
static func answerer_watch() -> Callable:
	var seen_at: Array[float] = [-1.0]
	return func(fight: VaultFight) -> void:
		var her: Unit = centre(fight)
		var main: Main = fight.main
		var melee := her.get_node_or_null(^"Melee") as MeleeAttack if her != null else null
		var aimed: Unit = her.attack_target() if melee != null and melee.is_winding() else null
		if aimed == null or not main.party.has(aimed) or not aimed.is_alive() or aimed.is_stunned() \
				or aimed.is_in_fury() or aimed.standing_out:
			seen_at[0] = -1.0
			return
		if seen_at[0] < 0.0:
			seen_at[0] = fight.clock()
			return
		if fight.clock() - seen_at[0] < REACTION:
			return
		seen_at[0] = INF
		var selected: Unit = main.selected
		if aimed != selected:
			main.input.press_member(aimed)
		fight.click_ground(away_from(aimed, her, STEP_BACK))
		if aimed != selected and selected != null:
			main.input.press_member(selected)


## The slow answerer's round (`LockPlayers`): always his, so the kind's own rules never act. Whether he
## did anything is not asked: the round is spent.
static func slow_answerer() -> Callable:
	return func(fight: VaultFight) -> bool:
		var main: Main = fight.main
		var alvar: Unit = main.player
		if main.selected != alvar:
			main.input.press_member(alvar)
			return true
		if alvar.is_in_fury() or alvar.is_stunned():
			return true
		if not alvar.has_effect(&"iron_sinew"):
			fight.rite_on(&"iron_sinew")
		var her: Unit = centre(fight)
		var encounter := main.find_child("Encounter") as Encounter
		var meal: Unit = null
		var man: Unit = null
		for enemy: Unit in main.enemies:
			if not enemy.is_alive() or encounter.is_staged(enemy) or Feeder.is_held(enemy):
				continue
			if meal == null and alvar.stats.blood < alvar.stats.max_blood and enemy.has_feed_mark():
				meal = enemy
			if man == null and enemy != her and not enemy.is_stunned():
				man = enemy
		var foe: Unit = meal if meal != null else man if man != null else her
		fight.click_unit(foe)
		return true


## The slow answerer's eye on her blow: at Álvar only, stepped out of `SLOW_REACTION` after it was seen
## begin, with a click on the ground away from her; his next round waits `SLOW_PAUSE`.
static func slow_answerer_watch() -> Callable:
	var seen_at: Array[float] = [-1.0]
	return func(fight: VaultFight) -> void:
		var her: Unit = centre(fight)
		var main: Main = fight.main
		var alvar: Unit = main.player
		var melee := her.get_node_or_null(^"Melee") as MeleeAttack if her != null else null
		if melee == null or melee.winding_at() != alvar or alvar.is_stunned() or alvar.is_in_fury() \
				or main.selected != alvar:
			seen_at[0] = -1.0
			return
		if seen_at[0] < 0.0:
			seen_at[0] = fight.clock()
			return
		if fight.clock() - seen_at[0] < SLOW_REACTION:
			return
		seen_at[0] = INF
		fight.click_ground(away_from(alvar, her, STEP_BACK))
		fight.wait_before_acting(SLOW_PAUSE)
