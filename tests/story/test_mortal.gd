# tests/story/test_mortal.gd
extends GutTest
## Mortal mode, Álvar before the Turning: nothing of the Blood shows or acts. His panel has no Blood
## bar, there is no Rite bar and the Rite keys do nothing (even with a Rite known), no enemy is marked
## to feed on and a click on a weakened one strikes it, no Fury, and none of the hints about Rites,
## feeding, running dry or the Fury. `turn()` ends it: the Blood at its waking value, and everything
## works as before.

var main: Main


func after_each() -> void:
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
