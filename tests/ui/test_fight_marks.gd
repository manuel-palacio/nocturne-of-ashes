# tests/ui/test_fight_marks.gd
extends GutTest
## The reading aids drawn over a fight in the HUD (`FightMarks`): the bars over the fighters, the
## sergeants' marks, the drops of those one can drink from, the words under the bars, the pointer's
## label and ring, and the party panels' alarm. The world is held by the pause in most of them, as a
## player holds it to read the fight: the aids stay on through it, and nobody walks.

const MAIN := preload("res://scenes/main.tscn")

var main: Main
var marks: FightMarks


func before_each() -> void:
	main = add_child_autoqfree(MAIN.instantiate())
	await wait_physics_frames(3)
	marks = main.hud.fight_marks()
	main.set_paused(true)


func after_each() -> void:
	TranslationServer.set_locale("en")


func _camera() -> Camera3D:
	return main.rig.camera()


## Where `unit`'s head is drawn on screen: its dress's height over its feet.
func _head(unit: Unit) -> Vector2:
	var height: float = (unit.get_node("Visual") as UnitVisual).dress.height
	return _camera().unproject_position(unit.global_position + Vector3.UP * height)


## A point on `unit`'s body, where a click picks it.
func _body(unit: Unit) -> Vector2:
	return _camera().unproject_position(unit.global_position + Vector3.UP * 1.0)


func _of_kind(display_name: String) -> Array[Unit]:
	var found: Array[Unit] = []
	for enemy: Unit in main.enemies:
		if enemy.display_name == display_name:
			found.append(enemy)
	return found


func _crusader() -> Unit:
	return _of_kind("Crusader")[0]


func _sergeant() -> Unit:
	return _of_kind("Sergeant")[0]


## Puts `unit` `offset` from Álvar, flat, and lets the physics see it there.
func _bring(unit: Unit, offset: Vector3) -> void:
	unit.global_position = main.player.global_position + offset
	await wait_physics_frames(2)
	await wait_process_frames(1)


## Rects of two marks overlap.
func _overlap(a: Rect2, b: Rect2) -> bool:
	return a.intersects(b)


func test_a_struck_enemy_gets_a_bar_ten_pixels_over_its_head() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(2, 0, -1))
	assert_false(marks.has_bar(foe), "whole and unstruck: no bar")
	foe.take_hit(30)
	await wait_process_frames(1)
	assert_true(marks.has_bar(foe))
	var bar: Rect2 = marks.bar_rect(foe)
	var want: Vector2 = _head(foe) - Vector2(0, FightMarks.BAR_ABOVE)
	var bottom_middle := Vector2(bar.get_center().x, bar.end.y)
	assert_lt(bottom_middle.distance_to(want), 6.0, "at %s, want %s" % [bottom_middle, want])
	assert_almost_eq(bar.size.x, FightMarks.BAR_SIZE.x, 4.0, "about 44 px at the default zoom")


func test_the_bar_follows_a_camera_turn_within_a_frame() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(2, 0, -1))
	foe.take_hit(30)
	await wait_process_frames(1)
	main.rig.rotate_by(0.6)
	await wait_process_frames(1)
	var bar: Rect2 = marks.bar_rect(foe)
	var want: Vector2 = _head(foe) - Vector2(0, FightMarks.BAR_ABOVE)
	assert_lt(Vector2(bar.get_center().x, bar.end.y).distance_to(want), 6.0)


func test_the_bar_grows_and_shrinks_gently_with_the_zoom_within_its_bounds() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(1, 0, -1))
	foe.take_hit(30)
	for i: int in 12:
		main.rig.zoom_by(-1)
	await wait_process_frames(1)
	var near: float = marks.bar_rect(foe).size.x
	for i: int in 12:
		main.rig.zoom_by(1)
	await wait_process_frames(1)
	var far: float = marks.bar_rect(foe).size.x
	assert_gt(near, far)
	assert_between(near, FightMarks.BAR_MIN_WIDTH, FightMarks.BAR_MAX_WIDTH)
	assert_between(far, FightMarks.BAR_MIN_WIDTH, FightMarks.BAR_MAX_WIDTH)


func test_party_members_in_a_fight_get_bars_in_their_own_red() -> void:
	var zahra: Unit = main.party[1]
	zahra.take_hit(20)
	await wait_process_frames(1)
	assert_true(marks.has_bar(zahra))
	assert_eq(marks.bar_colour(zahra), FightMarks.PARTY_RED)
	var foe: Unit = _crusader()
	foe.take_hit(30)
	await wait_process_frames(1)
	assert_eq(marks.bar_colour(foe), FightMarks.ENEMY_RED)


func test_no_bar_over_a_fallen_unit_nor_outside_a_fight() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(2, 0, -1))
	foe.take_hit(Arena.LETHAL)
	await wait_process_frames(1)
	assert_false(marks.has_bar(foe), "fallen")
	main.party[1].take_hit(20)
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_false(marks.is_fight_on())
	assert_false(marks.has_bar(main.party[1]), "no fight in the room")


func test_two_units_at_one_screen_point_have_bars_that_do_not_overlap() -> void:
	var a: Unit = _of_kind("Crusader")[0]
	var b: Unit = _of_kind("Crusader")[1]
	await _bring(a, Vector3(1, 0, -2))
	await _bring(b, Vector3(1, 0, -2))
	a.take_hit(30)
	b.take_hit(50)
	await wait_process_frames(1)
	assert_true(marks.has_bar(a) and marks.has_bar(b))
	assert_false(_overlap(marks.mark_rect(a), marks.mark_rect(b)), "%s and %s" % [marks.mark_rect(a), marks.mark_rect(b)])


func test_nine_crowded_fighters_all_have_bars_none_overlapping() -> void:
	var everyone: Array[Unit] = []
	everyone.append_array(main.party)
	everyone.append_array(main.enemies)
	for i: int in everyone.size():
		var unit: Unit = everyone[i]
		if unit != main.player:
			unit.global_position = main.player.global_position + Vector3(fmod(i * 0.7, 2.0) - 1.0, 0, -0.5 * (i % 3))
		unit.take_hit(10)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	for i: int in everyone.size():
		assert_true(marks.has_bar(everyone[i]), everyone[i].name)
		for j: int in range(i + 1, everyone.size()):
			assert_false(_overlap(marks.mark_rect(everyone[i]), marks.mark_rect(everyone[j])),
					"%s and %s" % [everyone[i].name, everyone[j].name])


func test_a_mark_under_a_party_panel_or_the_rite_bar_is_hidden() -> void:
	var foe: Unit = _crusader()
	foe.take_hit(30)
	await wait_process_frames(1)
	var panel: Rect2 = main.hud.panels()[0].get_global_rect()
	assert_false(marks.is_drawn_over(panel.get_center()), "nothing drawn over the panel")
	for button: GiftButton in main.hud.gift_buttons():
		assert_false(marks.is_drawn_over(button.get_global_rect().get_center()))


func test_every_aid_lets_the_mouse_through_and_takes_no_focus() -> void:
	assert_eq(marks.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(marks.focus_mode, Control.FOCUS_NONE)
	for child: Node in marks.find_children("*", "Control", true, false):
		assert_eq((child as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, child.name)


func test_a_click_through_a_bar_orders_what_it_ordered_before() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(0.5, 0, -3))
	var other: Unit = _of_kind("Crusader")[1]
	await _bring(other, Vector3(0.5, 0, -1.6))
	other.take_hit(30)
	await wait_process_frames(1)
	var through: Vector2 = marks.bar_rect(other).get_center()
	var meant: Unit = Picker.unit_at(_camera(), through)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = through
	click.global_position = through
	click.pressed = true
	main.hud.get_viewport().push_input(click, true)
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	main.hud.get_viewport().push_input(release, true)
	await wait_process_frames(2)
	if meant != null:
		assert_eq(main.player.attack_target(), meant, "the click picked what lay under the bar")
	else:
		assert_eq(main.player.current_order(), Unit.Order.MOVE, "the click walked to the floor under the bar")


func test_the_aids_hide_while_the_controls_card_is_open() -> void:
	_crusader().take_hit(30)
	await wait_process_frames(1)
	assert_true(marks.is_showing())
	main.hud.find_child("ControlsCard").open()
	await wait_process_frames(1)
	assert_false(marks.is_showing())
	main.hud.find_child("ControlsCard").close()
	await wait_process_frames(1)
	assert_true(marks.is_showing())


func test_the_aids_hide_in_a_conversation() -> void:
	_crusader().take_hit(30)
	main.set_paused(false)
	main.talk(preload("res://tests/fixtures/test_talk.dialogue"), "start")
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_true(main.is_talking())
	assert_false(marks.is_showing())


func test_nine_fighters_cost_under_a_millisecond_a_frame() -> void:
	var everyone: Array[Unit] = []
	everyone.append_array(main.party)
	everyone.append_array(main.enemies)
	for i: int in everyone.size():
		var unit: Unit = everyone[i]
		if unit != main.player:
			unit.global_position = main.player.global_position + Vector3(fmod(i * 0.7, 2.0) - 1.0, 0, -0.5 * (i % 3))
		unit.take_hit(10)
	main.input.point_at(_body(main.enemies[0]))
	await wait_physics_frames(2)
	await wait_process_frames(2)
	marks.reset_cost()
	await wait_process_frames(600)
	var each: float = marks.cost_per_frame_ms()
	gut.p("the fight marks with nine fighters: %.3f ms a frame over %d frames" % [each, marks.frames_measured()])
	assert_gt(marks.frames_measured(), 590)
	assert_lt(each, 1.0)
