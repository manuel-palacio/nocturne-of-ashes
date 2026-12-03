# tests/units/test_rite_enemy.gd
extends GutTest
## A named enemy who fights with Rites of her own (`RiteBrain`), in the flat room: she casts the party's
## own Rite classes without Blood (`GiftUser.pays_blood`), each announced a moment before it lands
## (`GiftUser.announce()`); her Baleful Eye stills a party member until it runs out or an ally of the
## stilled strikes her, never a member fallen, raging or already stilled, never the last free one, and
## ends at once if everyone is stilled; her Iron Sinew makes her blows heavier while it lasts.

const RITE_ENEMY: PackedScene = preload("res://tests/fixtures/units/rite_enemy.tscn")

var arena: Arena
var alvar: Unit
var zahra: Unit
var her: Unit


func before_each() -> void:
	arena = Arena.new(self)


## Álvar at the origin, Zahra beside him unless `with_zahra` is false, and her `at` from them, her brain
## on and alerted.
func _set_up(with_zahra: bool = true, at: Vector3 = Vector3(0, 0, 5), scene: PackedScene = RITE_ENEMY) -> void:
	alvar = arena.spawn(Arena.ALVAR, Vector3.ZERO)
	if with_zahra:
		zahra = arena.spawn(Arena.ZAHRA, Vector3(1.5, 0, 0))
	her = arena.spawn(scene, at, true)
	_brain().alerted = true
	await wait_physics_frames(3)


func _brain() -> RiteBrain:
	return her.get_node("Brain") as RiteBrain


func _gifts() -> GiftUser:
	return her.get_node("Gifts") as GiftUser


func _eye() -> int:
	return _brain().eye_index()


func _sinew() -> int:
	return _brain().sinew_index()


## Who of the party carries her Eye's stun.
func _stilled() -> Array[Unit]:
	var found: Array[Unit] = []
	for member: Unit in [alvar, zahra]:
		if member != null and member.has_effect(&"baleful_eye"):
			found.append(member)
	return found


## Keeps her from casting the Sinew, so the Eye alone is watched.
func _sinew_spent() -> void:
	_gifts()._cooldowns[_sinew()] = 999.0


func _eye_spent() -> void:
	_gifts()._cooldowns[_eye()] = 999.0


# --- Rites without Blood ---

func test_she_casts_a_rite_with_no_blood_and_pays_nothing() -> void:
	await _set_up()
	her.get_node("Brain").enabled = false
	assert_false(_gifts().pays_blood)
	her.stats.spend_blood(her.stats.blood)
	assert_eq(her.stats.blood, 0, "she has no Blood")
	assert_true(_gifts().is_ready(_eye()), "ready all the same")
	assert_true(_gifts().use(_eye(), alvar))
	assert_eq(her.stats.blood, 0, "nothing paid")
	assert_true(alvar.is_stunned())
	assert_almost_eq(_gifts().cooldown_left(_eye()), _gifts().gift(_eye()).cooldown, 0.05, "her cooldown holds her back")
	assert_false(_gifts().is_ready(_eye()))


func test_the_partys_rites_still_cost_blood() -> void:
	await _set_up()
	var gifts: GiftUser = alvar.get_node("Gifts")
	assert_true(gifts.pays_blood, "a party member pays")
	var before: int = alvar.stats.blood
	assert_true(gifts.use(0))
	assert_eq(alvar.stats.blood, before - gifts.gift(0).blood_cost)
	alvar.stats.spend_blood(alvar.stats.blood)
	alvar.remove_effect(&"fury")
	assert_false(gifts.is_ready(1), "without the Blood, not ready")


# --- The Eye, announced ---

func test_the_eye_is_announced_then_lands_on_a_party_member() -> void:
	await _set_up()
	_sinew_spent()
	watch_signals(_gifts())
	await wait_until(func() -> bool: return _gifts().announced() == _eye(), 3.0)
	assert_signal_emitted(_gifts(), "gift_announced")
	var target: Unit = _gifts().announced_target()
	assert_true(target == alvar or target == zahra)
	assert_true(_stilled().is_empty(), "seen coming: not yet")
	assert_eq(her.current_order(), Unit.Order.NONE, "she stands for it")
	await wait_seconds(_brain().tell_time + 0.15)
	assert_eq(_stilled(), [target] as Array[Unit], "then it lands")
	assert_eq(_gifts().announced(), -1)


func test_her_eye_lasts_its_time() -> void:
	await _set_up()
	_sinew_spent()
	_gifts().use(_eye(), alvar)
	await wait_seconds(_gifts().gift(_eye()).get("duration") - 0.3)
	assert_true(alvar.is_stunned(), "held most of its time")
	await wait_seconds(0.5)
	assert_false(alvar.is_stunned(), "then it runs out")


func test_an_allys_blow_on_her_frees_the_stilled() -> void:
	await _set_up()
	_sinew_spent()
	_gifts().use(_eye(), alvar)
	assert_true(alvar.is_stunned())
	her.take_hit(5, zahra)
	assert_false(alvar.is_stunned(), "struck by an ally, she lets him go")
	assert_eq(_brain().holding(), [] as Array[Unit])


func test_a_blow_on_the_stilled_himself_does_not_free_him() -> void:
	await _set_up()
	_sinew_spent()
	var other: Unit = arena.spawn(Arena.CRUSADER, Vector3(-2, 0, 0))
	await wait_physics_frames(2)
	_gifts().use(_eye(), alvar)
	alvar.take_hit(3, other)
	assert_true(alvar.is_stunned(), "only a blow on her breaks her hold")


func test_her_hold_ends_when_she_falls() -> void:
	await _set_up()
	_sinew_spent()
	_gifts().use(_eye(), alvar)
	her.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_false(alvar.is_stunned())


# --- Whom she never stills ---

func test_she_never_stills_the_fallen_the_raging_or_the_stilled() -> void:
	await _set_up()
	_sinew_spent()
	var third: Unit = arena.spawn(Arena.GONZALO, Vector3(-1.5, 0, 0))
	await wait_physics_frames(2)
	third.take_hit(Arena.LETHAL)
	zahra.stats.spend_blood(zahra.stats.blood - 2)
	assert_true(zahra.is_in_fury())
	var stun := StatusEffect.new()
	stun.id = &"other_stun"
	stun.duration = 30.0
	stun.stuns = true
	alvar.add_effect(stun)
	var eye: Gift = _gifts().gift(_eye())
	assert_null(_brain().eye_target(), "nobody she may still")
	assert_false(_brain().may_still(third), "fallen")
	assert_false(_brain().may_still(zahra), "raging")
	assert_false(_brain().may_still(alvar), "already stilled")
	assert_true(eye.can_target(her, zahra), "the Rite itself could; she does not")
	await wait_seconds(2.0)
	assert_eq(_gifts().announced(), -1)
	assert_false(zahra.has_effect(&"baleful_eye"))


func test_she_never_stills_the_last_member_free_to_act() -> void:
	await _set_up(false)
	_sinew_spent()
	assert_null(_brain().eye_target(), "Álvar alone: never")
	await wait_seconds(2.5)
	assert_false(alvar.is_stunned(), "the game always has someone to act")


func test_a_mortal_is_stilled_as_anyone() -> void:
	await _set_up()
	_sinew_spent()
	alvar.mortal = true
	_gifts().use(_eye(), alvar)
	assert_true(alvar.is_stunned())
	assert_false(_brain().may_still(zahra), "and with him stilled, Zahra is the last free: never her")


func test_if_everyone_is_stilled_her_eye_ends_at_once() -> void:
	await _set_up()
	_sinew_spent()
	_gifts().use(_eye(), alvar)
	var stun := StatusEffect.new()
	stun.id = &"other_stun"
	stun.duration = 30.0
	stun.stuns = true
	zahra.add_effect(stun)
	await wait_physics_frames(2)
	assert_false(alvar.has_effect(&"baleful_eye"), "nobody else free: he is let go")


func test_if_the_other_falls_her_eye_ends_at_once() -> void:
	await _set_up()
	_sinew_spent()
	_gifts().use(_eye(), zahra)
	alvar.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_false(zahra.is_stunned())


func test_a_stilling_broken_by_her_own_stun_is_spent() -> void:
	await _set_up()
	_sinew_spent()
	await wait_until(func() -> bool: return _gifts().announced() == _eye(), 3.0)
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.duration = 2.0
	stun.stuns = true
	her.add_effect(stun)
	await wait_seconds(_brain().tell_time + 0.15)
	assert_true(_stilled().is_empty(), "stilled herself, her Rite is lost")
	assert_eq(_gifts().announced(), -1)
	assert_gt(_gifts().cooldown_left(_eye()), 1.0, "and spent")


# --- Iron Sinew ---

## The damage of her first blow on `target` landed by her own Melee (`MeleeAttack.hit`), her brain off
## and her ordered at him; 0 if none lands within 6 s.
func _first_blow(target: Unit) -> int:
	_brain().enabled = false
	var dealt: Array[int] = [0]
	var melee: MeleeAttack = her.get_node("Melee")
	var catch := func(hit_target: Unit, amount: int) -> void:
		if hit_target == target and dealt[0] == 0:
			dealt[0] = amount
	melee.hit.connect(catch)
	her.order_attack(target, Unit.Issuer.SYSTEM)
	await wait_until(func() -> bool: return dealt[0] > 0, 6.0)
	melee.hit.disconnect(catch)
	return dealt[0]


func test_iron_sinew_is_announced_and_makes_her_blows_heavier() -> void:
	await _set_up(true, Vector3(0, 0, 2.2))
	_eye_spent()
	watch_signals(_gifts())
	await wait_until(func() -> bool: return _gifts().announced() == _sinew(), 3.0)
	assert_false(her.has_effect(&"iron_sinew"), "seen coming")
	await wait_seconds(_brain().tell_time + 0.15)
	assert_true(her.has_effect(&"iron_sinew"), "then on her")


## Her blows struck with her Iron Sinew on deal more than without it: measured on blows she lands.
func test_her_blows_with_iron_sinew_deal_more_than_without() -> void:
	await _set_up(true, Vector3(0, 0, 1.2))
	_eye_spent()
	_sinew_spent()
	var plain: int = await _first_blow(alvar)
	assert_gt(plain, 0, "a blow landed")
	alvar.stats.health = alvar.stats.max_health
	her.stop()
	await wait_seconds(2.5)
	_gifts()._cooldowns[_sinew()] = 0.0
	assert_true(_gifts().use(_sinew()), "her Sinew on")
	var heavy: int = await _first_blow(alvar)
	assert_gt(heavy, plain, "heavier with it (%d against %d)" % [heavy, plain])


func test_her_heavy_blow_is_wound_up() -> void:
	await _set_up(true, Vector3(0, 0, 1.2))
	_eye_spent()
	_sinew_spent()
	var melee: MeleeAttack = her.get_node("Melee")
	assert_true(her.named, "the fight's centre")
	_brain().enabled = false
	var health: int = alvar.stats.health
	her.order_attack(alvar, Unit.Issuer.SYSTEM)
	await wait_until(func() -> bool: return melee.is_winding(), 3.0)
	assert_true(melee.is_winding(), "her blow is wound up, seen coming")
	assert_eq(alvar.stats.health, health, "nothing has landed while she winds it")
	await wait_until(func() -> bool: return alvar.stats.health < health, 3.0)
	assert_lt(alvar.stats.health, health, "then it lands")


## She plants her feet as she winds her heavy blow: one who sees it coming and steps back out of her
## reach half a second later takes nothing, however fast she is.
func test_she_stands_while_she_winds_her_blow_and_a_step_back_escapes_it() -> void:
	await _set_up(false, Vector3(0, 0, 1.2), load("res://scenes/units/sancha.tscn"))
	_eye_spent()
	_sinew_spent()
	var melee: MeleeAttack = her.get_node("Melee")
	var health: int = alvar.stats.health
	await wait_until(func() -> bool: return melee.is_winding(), 3.0)
	assert_true(melee.is_winding(), "her blow is wound up at him")
	var planted: Vector3 = her.global_position
	await wait_seconds(0.5)
	alvar.order_move(alvar.global_position + Vector3(0, 0, -3.0))
	await wait_until(func() -> bool: return not melee.is_winding(), 3.0)
	assert_eq(alvar.stats.health, health, "a step back escapes it")
	assert_lt(Arena.flat(her.global_position, planted), 0.05, "she did not move while she wound it up")


## A target set aside, fallen or raging during her Eye's tell is not stilled when it lands: the Rite is
## spent for nothing.
func test_her_eye_asks_again_as_it_lands() -> void:
	for change: String in ["aside", "fury", "fallen"]:
		await _set_up()
		_sinew_spent()
		assert_true(_gifts().announce(_eye(), zahra, 0.4), "announced at Zahra")
		match change:
			"aside":
				zahra.standing_out = true
			"fury":
				zahra.stats.spend_blood(zahra.stats.blood - 2)
			"fallen":
				zahra.take_hit(Arena.LETHAL)
		await wait_seconds(0.6)
		assert_false(zahra.has_effect(&"baleful_eye"), "%s: not stilled" % change)
		assert_eq(_gifts().announced(), -1, "%s: the tell over" % change)
		assert_gt(_gifts().cooldown_left(_eye()), 1.0, "%s: and spent" % change)
		for unit: Unit in [alvar, zahra, her]:
			unit.queue_free()
		await wait_physics_frames(2)


## Her brain switched off (a fight won stands her down) frees everyone she holds, that moment.
func test_her_hold_ends_the_moment_her_brain_is_switched_off() -> void:
	await _set_up()
	_sinew_spent()
	_gifts().use(_eye(), alvar)
	assert_true(alvar.is_stunned())
	_brain().enabled = false
	assert_false(alvar.is_stunned(), "free at once")
	assert_eq(_brain().holding(), [] as Array[Unit])


## Kept for her real numbers (Task 3): her Eye on the party member with least health, from full, with
## her Iron Sinew on and her wound-up blows on him the whole of the Eye's hold, does not kill him.
func test_her_eye_sinew_and_heavy_blows_never_kill_within_one_eye() -> void:
	await _never_kills(RITE_ENEMY)


## The same with Doña Sancha's own numbers (`scenes/units/sancha.tscn`), as the game starts her.
func test_sanchas_own_numbers_never_kill_within_one_eye() -> void:
	await _never_kills(load("res://scenes/units/sancha.tscn"))


func _never_kills(scene: PackedScene) -> void:
	await _set_up(true, Vector3(0, 0, 1.2), scene)
	var weakest: Unit = alvar if alvar.stats.max_health <= zahra.stats.max_health else zahra
	weakest.stats.health = weakest.stats.max_health
	_brain().enabled = false
	_gifts()._cooldowns[_eye()] = 0.0
	_gifts()._cooldowns[_sinew()] = 0.0
	assert_true(_gifts().use(_sinew()), "her Sinew on")
	assert_true(_gifts().use(_eye(), weakest), "her Eye on %s" % weakest.name)
	her.order_attack(weakest, Unit.Issuer.SYSTEM)
	await wait_seconds(_gifts().gift(_eye()).get("duration") + 0.2)
	assert_true(weakest.is_alive(), "%s lives through one Eye (%d of %d left)" % [weakest.name, weakest.stats.health,
			weakest.stats.max_health])
