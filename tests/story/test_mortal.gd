# tests/story/test_mortal.gd
extends GutTest
## Mortal mode, Álvar before the Turning: nothing of the Blood shows or acts. His panel has no Blood
## bar, there is no Rite bar and the Rite keys do nothing (even with a Rite known), no enemy is marked
## to feed on and a click on a weakened one strikes it, no Fury, and none of the hints about Rites,
## feeding, running dry or the Fury. `turn()` ends it: the Blood at its waking value, and everything
## works as before.

var main: Main


func before_each() -> void:
	# On game time, faster than the clock (`VaultFight.speed_up()`): every wait here is of game
	# seconds, each physics tick still a sixtieth of one.
	VaultFight.speed_up()


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)


## Álvar alone at the vault's door, mortal, knowing both his Rites; every hint unseen but the pause's.
func _boot_mortal() -> void:
	var state: GameState = Chapters.beginning(Chapters.FRAGUA)
	state.mortal = true
	state.learn(&"alvar", &"iron_sinew")
	state.learn(&"alvar", &"baleful_eye")
	state.set_flag(&"met_malakor")
	state.set_flag(Hints.flag(&"pause"))
	state.room = &"vault"
	state.entry = &"from_haven"
	main = Story.boot(self, state)
	await wait_physics_frames(3)


func _panel() -> PartyMemberPanel:
	return main.hud.panels()[0]


func _crusader() -> Unit:
	for enemy: Unit in main.enemies:
		if not Encounter.is_sergeant(enemy):
			return enemy
	return null


## A crusader standing still beside Álvar, weak enough to be fed on by a drinker of Blood.
func _weak_crusader_beside() -> Unit:
	var meal: Unit = _crusader()
	meal.get_node("Brain").queue_free()
	meal.global_position = main.player.global_position + Vector3(1.5, 0.0, 0.0)
	Arena.weaken(meal, 0.3)
	main.rig.snap_to_target()
	return meal


func _screen_point(unit: Unit) -> Vector2:
	return main.rig.camera().unproject_position(unit.global_position + Vector3.UP * 0.9)


func _turn() -> void:
	StoryHooks.new(main.state, func() -> Unit: return main.player).turn()
	await wait_physics_frames(2)


func test_a_mortal_alvar_has_no_blood_bar_no_rite_bar_and_no_blood() -> void:
	await _boot_mortal()
	assert_true(main.player.mortal)
	assert_eq(main.player.stats.blood, 0)
	assert_false(_panel().find_child("BloodBar").visible, "no Blood bar")
	assert_false(main.hud.find_child("GiftBar").visible, "no Rite bar")
	assert_false(_panel().is_short_of_blood(), "no emptied drop by his name")
	assert_true(_panel().find_child("HealthBar").visible, "health only")


func test_the_rite_keys_do_nothing() -> void:
	await _boot_mortal()
	var used: Array[int] = []
	(main.player.get_node("Gifts") as GiftUser).gift_used.connect(
			func(index: int, _target: Unit) -> void: used.append(index))
	for action: StringName in [&"gift_1", &"gift_2"]:
		Input.action_press(action)
		await wait_physics_frames(2)
		Input.action_release(action)
		await wait_physics_frames(2)
	main.input.press_gift(0)
	assert_eq(used, [] as Array[int])
	assert_eq(main.input.targeting_gift(), -1)


func test_no_enemy_is_marked_and_a_click_strikes() -> void:
	await _boot_mortal()
	var meal: Unit = _weak_crusader_beside()
	await wait_physics_frames(3)
	assert_false(meal.has_feed_mark())
	assert_false(main.player.can_feed_on(meal))
	assert_eq(main.input.intent_at(_screen_point(meal)).action, ClickIntent.Action.ATTACK)
	main.input.click_at(_screen_point(meal))
	await wait_physics_frames(2)
	assert_eq(main.player.current_order(), Unit.Order.ATTACK)
	assert_null(main.player.feed_target())


func test_no_fury_comes_however_the_blood_moves() -> void:
	await _boot_mortal()
	StoryHooks.new(main.state, func() -> Unit: return main.player).give_blood(50)
	main.player.stats.gain_blood(50)
	main.player.stats.spend_blood(main.player.stats.blood)
	await wait_physics_frames(3)
	assert_false(main.player.is_in_fury())
	assert_eq(StoryHooks.new(main.state, func() -> Unit: return main.player).blood(), 0)


func test_no_hint_of_the_blood_shows_in_a_fight() -> void:
	await _boot_mortal()
	var shown: Array[StringName] = []
	(main.find_child("Hints") as Hints).shown.connect(func(id: StringName) -> void: shown.append(id))
	var meal: Unit = _weak_crusader_beside()
	_crusader().take_hit(1)
	main.player.stats.take_damage(main.player.stats.max_health / 2 + 5)
	await wait_seconds(Hints.RITE_DELAY + 2.0)
	for id: StringName in [&"rites", &"feed", &"dry", &"fury", &"sergeant"]:
		assert_false(shown.has(id), "no %s hint" % id)
	assert_true(meal.is_alive())


func test_the_turning_gives_the_blood_and_everything_works() -> void:
	await _boot_mortal()
	await _turn()
	assert_false(main.player.mortal)
	assert_false(main.state.mortal)
	assert_eq(main.player.stats.blood, 60, "the waking Blood")
	assert_true(_panel().find_child("BloodBar").visible)
	assert_true(main.hud.find_child("GiftBar").visible)
	assert_eq(main.hud.gift_buttons().size(), 2)
	main.input.press_gift(0)
	await wait_physics_frames(2)
	assert_true(main.player.has_effect(&"iron_sinew"), "Iron Sinew answers its key")
	var meal: Unit = _weak_crusader_beside()
	await wait_physics_frames(3)
	assert_true(meal.has_feed_mark())
	assert_eq(main.input.intent_at(_screen_point(meal)).action, ClickIntent.Action.FEED)


func test_a_mortal_save_comes_back_mortal_and_one_after_the_turning_does_not() -> void:
	await _boot_mortal()
	main.checkpoint()
	assert_true(main.store.load_state().mortal)
	await _turn()
	main.checkpoint()
	var saved: GameState = main.store.load_state()
	assert_false(saved.mortal)
	assert_eq(saved.vitals(&"alvar").y, 60)


## Health after `seconds` of game time, the game sped up meanwhile.
func _after(seconds: float) -> int:
	VaultFight.speed_up()
	await wait_physics_frames(roundi(seconds * VaultFight.BASE_TICKS))
	VaultFight.slow_down()
	return main.player.stats.health


## Álvar alone in the haven, where nobody fights, mortal.
func _boot_mortal_at_rest() -> void:
	var state: GameState = Chapters.beginning(Chapters.FRAGUA)
	state.mortal = true
	state.set_flag(&"met_malakor")
	main = Story.boot(self, state)
	await wait_physics_frames(3)


func test_a_mortal_catches_his_breath_slowly_out_of_a_fight() -> void:
	await _boot_mortal_at_rest()
	main.player.take_hit(50)
	var hurt: int = main.player.stats.health
	assert_eq(await _after(Unit.MORTAL_REST_AFTER - 0.3), hurt, "nothing before four seconds unhurt")
	var mended: int = await _after(2.3)
	assert_between(mended - hurt, 3, 5, "then two health a second")
	main.player.take_hit(5)
	var again: int = main.player.stats.health
	assert_eq(await _after(Unit.MORTAL_REST_AFTER - 0.3), again, "a blow starts the four seconds again")
	assert_eq(await _after(200.0), main.player.stats.max_health, "up to his maximum, no further")


func test_neither_the_undead_nor_one_a_floor_holds_up_catches_his_breath() -> void:
	await _boot_mortal_at_rest()
	main.player.take_hit(50)
	main.player.health_floor = 1
	var hurt: int = main.player.stats.health
	assert_eq(await _after(10.0), hurt, "not in a scripted fight")
	main.player.health_floor = 0
	main.state.turn()
	await wait_physics_frames(2)
	assert_false(main.player.mortal)
	hurt = main.player.stats.health
	assert_eq(await _after(10.0), hurt, "not once turned")
	VaultFight.slow_down()


func test_a_mortal_is_taught_to_walk_and_strike_and_to_step_back_but_not_the_door() -> void:
	var state: GameState = Chapters.beginning(Chapters.FRAGUA)
	state.mortal = true
	state.set_flag(&"met_malakor")
	for id: StringName in Hints.ORDER:
		if not id in [&"move", &"breath", &"door"]:
			state.set_flag(Hints.flag(id))
	state.room = &"vault"
	state.entry = &"from_haven"
	main = Story.boot(self, state)
	var hints: Hints = main.find_child("Hints")
	var shown: Array[StringName] = []
	hints.shown.connect(func(id: StringName) -> void: shown.append(id))
	await wait_until(func() -> bool: return shown.has(&"move"), 3.0)
	assert_eq(main.hud.notice(), "Click the ground to walk. Click a foe to strike.")
	# Under half in a fight: stepping back, never the door.
	main.player.take_hit(main.player.stats.max_health / 2 + 10, _crusader())
	main.hud.hide_notice()
	await wait_until(func() -> bool: return shown.has(&"breath"), Hints.GAP + 2.0)
	assert_true(shown.has(&"breath"))
	assert_false(shown.has(&"door"), "the door hint is not a mortal's")


## The controls card ("?") teaches a mortal only what he can do: no feeding, no Rites and no party to
## select; after the Turning those rows are back. In English and in Spanish alike.
func test_the_controls_card_teaches_a_mortal_no_feeding_rites_or_party() -> void:
	await _boot_mortal()
	var card := main.hud.find_child("ControlsCard") as ControlsCard
	var gone: Array[String] = ["Feed on them, when short of Blood", "Select a party member",
			"Use a Rite, then click its target if it needs one; Escape or a right click cancels"]
	for locale: String in ["en", "es"]:
		TranslationServer.set_locale(locale)
		await wait_physics_frames(2)
		var shown: String = card.text()
		for line: String in gone:
			assert_false(shown.contains(tr(line)), "%s: a mortal is not taught \"%s\"" % [locale, line])
		assert_true(shown.contains(tr("Move; on an enemy, attack it")), "%s: moving is still taught" % locale)
		assert_eq(card.rows(), ControlsCard.ROWS.size() - 3, locale)
	TranslationServer.set_locale("en")
	await _turn()
	var after: String = card.text()
	for line: String in gone:
		assert_true(after.contains(line), "after the Turning: \"%s\"" % line)
	assert_eq(card.rows(), ControlsCard.ROWS.size())
