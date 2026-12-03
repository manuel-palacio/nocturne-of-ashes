class_name LockPlayers
extends RefCounted
## Test helper: the scripted person at the last lock, as rules for a `VaultFight` (its `first`, and
## `watch` for what is reacted to as it happens), doing what the named enemy's fight asks, only through
## the calls a person makes: a click on a foe or the ground, a Rite's key, a press on a party panel. What
## they see is what a player sees: her name over her wide bar (`Unit.named`), the words under the bars
## (`FightMarks.word()`: "Stilled" on one of the party, the name of a Rite she announces or bears), a
## blow wound up (the swing), where everyone stands. No balance rows are measured with these yet: the
## last lock's rows are Task 4's, which tunes the numbers by them.
##
## - `answerer()`: who answers her. When one of the party stands stilled, a member free to act strikes
##   her, which frees him (the selected member if he is free; else a free one's panel pressed, she
##   clicked, Álvar's panel pressed again). While her Iron Sinew is on her, Álvar spends Blood on it
##   when he can pay (his Baleful Eye on her), else keeps away from her (`KEEP_AWAY`). Otherwise the
##   kind's own rules.
## - `answerer_watch()`: steps back `STEP_BACK` from her blow seen wound up at the selected member,
##   `REACTION` after he saw it begin.

## Seconds a person takes to see a blow coming and move.
const REACTION: float = 0.5
const STEP_BACK: float = 2.5
## While her Iron Sinew is on her and Álvar cannot pay, he keeps this far from her, flat.
const KEEP_AWAY: float = 4.0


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
		if word(fight, her) == sinew and main.selected == alvar and not alvar.is_stunned():
			if fight.rite_on(&"baleful_eye", her):
				return true
			if Arena.flat(alvar.global_position, her.global_position) < KEEP_AWAY:
				var away: Vector3 = alvar.global_position - her.global_position
				away.y = 0.0
				away = away.normalized() if away.length() > 0.01 else Vector3.BACK
				return fight.click_ground(her.global_position + away * (KEEP_AWAY + 1.0))
		return false


## Steps back from her wound-up blow at the selected member, once he has seen it begin.
static func answerer_watch() -> Callable:
	var seen_at: Array[float] = [-1.0]
	return func(fight: VaultFight) -> void:
		var her: Unit = centre(fight)
		var selected: Unit = fight.main.selected
		if her == null or selected == null or not selected.is_alive() or selected.is_stunned():
			seen_at[0] = -1.0
			return
		var melee := her.get_node_or_null(^"Melee") as MeleeAttack
		if melee == null or not melee.is_winding() or her.attack_target() != selected:
			seen_at[0] = -1.0
			return
		if seen_at[0] < 0.0:
			seen_at[0] = fight.clock()
			return
		if fight.clock() - seen_at[0] < REACTION:
			return
		seen_at[0] = -1.0
		var away: Vector3 = selected.global_position - her.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else Vector3.BACK
		fight.click_ground(selected.global_position + away * STEP_BACK)
