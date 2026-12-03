# tests/ui/test_rite_marks.gd
extends GutTest
## How a named enemy with Rites of her own is read in the vault's skirmish (`FightMarks`): her bar
## wider than a sergeant's, drawn while she is whole, her name over it always; the name of a Rite she
## announces under her bar while it is seen coming, and of her Iron Sinew while it lasts; a party
## member she stills marked as the party's Eye marks anyone, "Stilled"; and a stilled Álvar can still
## hand the orders to a companion, by Tab and by his panel.

const MAIN := preload("res://scenes/main.tscn")
const RITE_ENEMY: PackedScene = preload("res://tests/fixtures/units/rite_enemy.tscn")

var main: Main
var marks: FightMarks
var her: Unit
var _window_size: Vector2i


func before_each() -> void:
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 1280)
	main = add_child_autoqfree(MAIN.instantiate())
	await wait_physics_frames(3)
	marks = main.hud.fight_marks()
	her = RITE_ENEMY.instantiate()
	(her.get_node("Brain") as CombatBrain).enabled = false
	main.find_child("Units").add_child(her)
	her.global_position = main.player.global_position + Vector3(2, 0, -2)
	main.enemies.append(her)
	main.set_paused(true)
	await wait_physics_frames(2)
	await wait_process_frames(2)


func after_each() -> void:
	TranslationServer.set_locale("en")
	get_tree().root.size = _window_size


func _gifts() -> GiftUser:
	return her.get_node("Gifts") as GiftUser


func _sergeant() -> Unit:
	for enemy: Unit in main.enemies:
		if enemy.display_name == "Sergeant":
			return enemy
	return null


func test_her_bar_is_wider_than_a_sergeants_shown_whole_with_her_name() -> void:
	assert_true(marks.has_bar(her), "whole, her bar shows")
	assert_eq(marks.shown_name(her), "Lieutenant", "her name, always")
	assert_true(marks.has_chevron(her))
	var sergeant: Unit = _sergeant()
	sergeant.global_position = main.player.global_position + Vector3(-2, 0, -2)
	sergeant.take_hit(10)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_gt(marks.bar_rect(her).size.x, marks.bar_rect(sergeant).size.x + 8.0, "wider than a sergeant's")


func test_a_rite_she_announces_is_named_under_her_bar_and_her_sinew_while_it_lasts() -> void:
	main.set_paused(false)
	var eye: int = (her.get_node("Brain") as RiteBrain).eye_index()
	var sinew: int = (her.get_node("Brain") as RiteBrain).sinew_index()
	assert_true(_gifts().announce(eye, main.player, 5.0))
	await wait_process_frames(2)
	assert_eq(marks.word(her), "Baleful Eye", "seen coming")
	_gifts()._announced = -1
	_gifts().use(sinew)
	await wait_process_frames(2)
	assert_eq(marks.word(her), "Iron Sinew", "on her")
	TranslationServer.set_locale("es")
	await wait_process_frames(2)
	assert_ne(marks.word(her), "Iron Sinew", "in Spanish")
	assert_false(marks.word(her).is_empty())


func test_alvars_own_sinew_shows_no_word() -> void:
	main.set_paused(false)
	(main.player.get_node("Gifts") as GiftUser).use(0)
	await wait_process_frames(2)
	assert_eq(marks.word(main.player), "", "the party's Rites show as they always did")


## The member her Eye is announced at is marked with the Rite's name for the tell's length, and not after.
func test_the_member_she_is_about_to_still_is_marked_while_it_is_seen_coming() -> void:
	main.set_paused(false)
	var eye: int = (her.get_node("Brain") as RiteBrain).eye_index()
	var zahra: Unit = main.party[1]
	zahra.global_position = main.player.global_position + Vector3(1, 0, 0)
	await wait_physics_frames(1)
	assert_eq(marks.word(zahra), "", "nothing yet")
	assert_true(_gifts().announce(eye, zahra, 5.0))
	await wait_process_frames(2)
	assert_eq(marks.word(zahra), "Baleful Eye", "marked as its target")
	assert_eq(marks.word(main.player), "", "and only she")
	_gifts()._announced = -1
	await wait_process_frames(2)
	assert_eq(marks.word(zahra), "", "the tell over, the mark goes")


func test_a_member_she_stills_is_marked_stilled() -> void:
	main.set_paused(false)
	var eye: int = (her.get_node("Brain") as RiteBrain).eye_index()
	var zahra: Unit = main.party[1]
	zahra.global_position = main.player.global_position + Vector3(1, 0, 0)
	await wait_physics_frames(1)
	assert_true(_gifts().use(eye, zahra))
	main.set_paused(true)
	await wait_process_frames(2)
	assert_eq(marks.word(zahra), "Stilled")


func test_a_stilled_alvar_hands_the_orders_to_a_companion() -> void:
	main.set_paused(false)
	var eye: int = (her.get_node("Brain") as RiteBrain).eye_index()
	assert_true(_gifts().use(eye, main.player))
	assert_true(main.player.is_stunned())
	main.select_next()
	assert_ne(main.selected, main.player, "Tab goes to a companion")
	main.select(main.player)
	main.input.press_member(main.party[2])
	assert_eq(main.selected, main.party[2], "his panel's click too")
	main.selected.order_move(main.selected.global_position + Vector3(2, 0, 0))
	assert_eq(main.selected.current_order(), Unit.Order.MOVE, "and the companion takes orders")
