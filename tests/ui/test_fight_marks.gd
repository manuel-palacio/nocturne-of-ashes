# tests/ui/test_fight_marks.gd
extends GutTest
## The reading aids drawn over a fight in the HUD (`FightMarks`): the bars over the fighters, the
## sergeants' marks, the drops of those one can drink from, the words under the bars, the pointer's
## label and ring, and the party panels' alarm. The world is held by the pause in most of them, as a
## player holds it to read the fight: the aids stay on through it, and nobody walks.

const MAIN := preload("res://scenes/main.tscn")

var main: Main
var marks: FightMarks


var _window_size: Vector2i


func before_each() -> void:
	_window_size = get_tree().root.size
	# A window as wide as the interface and square, on a screen of one device pixel per CSS pixel: the
	# marks at their base sizes, and the view these tests place the figures in (as tall as the
	# interface is wide: the view of the run without a display, but drawn at full size), whatever
	# window the run has.
	get_tree().root.size = Vector2i(1280, 1280)
	main = add_child_autoqfree(MAIN.instantiate())
	await wait_physics_frames(3)
	marks = main.hud.fight_marks()
	main.set_paused(true)


func after_each() -> void:
	TranslationServer.set_locale("en")
	get_tree().root.size = _window_size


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
	# Well off the focus, so a frame's turn moves its head by several pixels.
	await _bring(foe, Vector3(3, 0, -1))
	foe.take_hit(30)
	await wait_process_frames(1)
	# Turned as the player turns it: a held key, read in `PlayerInput._process()`. The rig holds still
	# otherwise (no target to follow), so the camera is where the turn put it.
	main.rig.target = null
	assert_gt(marks.process_priority, main.input.process_priority, "placed after the turn, by priority")
	assert_gt(marks.process_priority, main.rig.process_priority)
	var turned_from: float = main.rig.rotation.y
	Input.action_press(&"camera_right")
	for frame: int in 3:
		await wait_process_frames(1)
		var bar: Rect2 = marks.bar_rect(foe)
		var want: Vector2 = _head(foe) - Vector2(0, FightMarks.BAR_ABOVE)
		assert_lt(Vector2(bar.get_center().x, bar.end.y).distance_to(want), 0.5, "frame %d of the turn" % frame)
	Input.action_release(&"camera_right")
	assert_ne(main.rig.rotation.y, turned_from, "the key turned the camera")


func test_the_bar_grows_and_shrinks_gently_with_the_zoom_within_its_bounds() -> void:
	var foe: Unit = _crusader()
	# Nearer the camera than Álvar, so that close up the bar is still below the paused line.
	await _bring(foe, Vector3(1, 0, 1))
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


func test_the_aids_hide_at_the_fall_prompt() -> void:
	var foe: Unit = _crusader()
	foe.take_hit(30)
	await wait_process_frames(1)
	assert_true(marks.is_showing())
	main.set_paused(false)
	main.player.take_hit(Arena.LETHAL)
	await wait_process_frames(2)
	assert_true(main.hud.is_fallen_shown(), "Álvar fell: the prompt is up")
	assert_false(marks.is_showing())
	assert_false(marks.has_bar(foe))
	assert_eq(marks.hover_text(), "")


## A tired guard enters whole at its tired strength: its bar shows the share lost to tiredness in grey,
## beyond a notch, and its red full up to the notch. It is not wounded, so it is not marked and shows no
## drop; it can be drunk from once its red is down to half of the red's own span, as for any guard.
func test_a_tired_guards_bar_shows_the_lost_share_in_grey_and_its_red_full() -> void:
	var tired: Unit = (load("res://scenes/units/crusader.tscn") as PackedScene).instantiate()
	tired.tire(0.4)
	main.enemies[0].get_parent().add_child(tired)
	main.enemies.append(tired)
	await _bring(tired, Vector3(2, 0, -1))
	main.player.stats.spend_blood(10)
	await wait_process_frames(1)
	assert_eq(tired.stats.health, tired.stats.max_health, "unstruck")
	assert_true(marks.has_bar(tired), "its bar shows")
	assert_almost_eq(marks.lost_share(tired), 1.0 - float(tired.stats.max_health) / tired.full_health(), 0.001)
	assert_almost_eq(marks.lost_share(tired), 0.6, 0.02, "the lost share, in grey")
	assert_almost_eq(marks.bar_share(tired), 1.0, 0.001, "red full to the notch")
	assert_false(tired.has_feed_mark(), "whole at its tired strength: not marked")
	assert_eq(marks.drop_of(tired), FightMarks.Drop.NONE, "and no drop")
	tired.take_hit(ceili(tired.stats.max_health * 0.5))
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_lte(marks.bar_share(tired), 0.5, "the red at half its span")
	assert_true(tired.has_feed_mark(), "marked")
	assert_eq(marks.drop_of(tired), FightMarks.Drop.PULSING, "and the drop, as before")
	var fresh: Unit = _crusader()
	fresh.take_hit(10)
	await wait_process_frames(1)
	assert_almost_eq(marks.lost_share(fresh), 0.0, 0.001, "an untired crusader's bar has no grey")
	assert_almost_eq(marks.bar_share(fresh), float(fresh.stats.health) / fresh.stats.max_health, 0.001,
			"and its red against its own maximum, as before")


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


func test_a_sergeants_bar_is_wider_and_carries_the_chevron() -> void:
	var sergeant: Unit = _sergeant()
	var crusader: Unit = _crusader()
	await _bring(sergeant, Vector3(-2, 0, -1))
	await _bring(crusader, Vector3(2, 0, -1))
	sergeant.take_hit(100)
	crusader.take_hit(30)
	await wait_process_frames(1)
	assert_almost_eq(marks.bar_rect(sergeant).size.x, marks.bar_rect(crusader).size.x * FightMarks.SERGEANT_WIDTH, 0.5)
	assert_true(marks.has_chevron(sergeant))
	assert_false(marks.has_chevron(crusader))


## Pixels as the eye sees them (CSS pixels, on the web) per pixel of the interface, which scales as a
## whole with the window: the window's device pixels over the interface's, over the screen's device
## pixels per CSS pixel.
func _seen_scale() -> float:
	return float(marks.get_window().size.x) / marks.get_viewport_rect().size.x / maxf(marks.screen_scale, 1.0)


## Sets the window to `size` device pixels on a screen of `screen_scale` device pixels per CSS pixel.
func _window(size: Vector2i, screen_scale: float) -> void:
	marks.screen_scale = screen_scale
	get_tree().root.size = size
	await wait_process_frames(2)


func test_the_sergeants_marks_the_drop_the_bars_and_words_keep_a_floor_as_seen() -> void:
	var sergeant: Unit = _sergeant()
	var foe: Unit = _crusader()
	# Clear of the party panels at 800 × 500 with his name and the word drawn round his bar.
	await _bring(sergeant, Vector3(0.4, 0, -1.5))
	await _bring(foe, Vector3(2, 0, -1))
	sergeant.take_hit(100)
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.stuns = true
	stun.duration = 30.0
	sergeant.add_effect(stun)
	Arena.weaken(foe, 0.15)
	await wait_physics_frames(2)
	# 1280 × 720 and 800 × 500 on a screen of one device pixel per CSS pixel and on one of two.
	var windows: Array[Array] = [[Vector2i(1280, 720), 1.0], [Vector2i(800, 500), 1.0],
			[Vector2i(2560, 1440), 2.0], [Vector2i(1600, 1000), 2.0]]
	for window: Array in windows:
		await _window(window[0], window[1])
		var scale: float = _seen_scale()
		var what: String = "at %s on a %.0f× screen (%.3f seen px each)" % [window[0], window[1], scale]
		assert_gte(marks.chevron_rect(sergeant).size.y * scale, 13.9, "the chevron %s" % what)
		assert_gte(marks.frame_width(sergeant) * scale, 1.99, "the sergeant's frame %s" % what)
		assert_true(marks.drop_of(foe) != FightMarks.Drop.NONE, what)
		assert_gte(marks.drop_rect(foe).size.y * scale, 13.9, "the drop %s" % what)
		for unit: Unit in [sergeant, foe]:
			assert_gte(marks.bar_rect(unit).size.y * scale, 3.99, "%s's bar %s" % [unit.name, what])
		var inner: float = marks.bar_rect(sergeant).size.y - 2.0 * marks.frame_width(sergeant)
		assert_gte(inner * scale, 2.0, "the sergeant's fill still shows inside its frame %s" % what)
		assert_eq(marks.word(sergeant), "Stilled")
		assert_eq(marks.shown_name(sergeant), "Sergeant")
		assert_gte(marks.word_font_size() * scale, 10.9, "the word under his bar %s" % what)
		assert_gte(marks.name_font_size() * scale, 10.9, "his name %s" % what)
	await _window(Vector2i(800, 500), 1.0)
	assert_lt(_seen_scale(), 0.7, "800 × 500 draws the interface smaller")


## In a window smaller than half the interface's size, the floors stop growing at what they are at half
## size (`FightMarks.MAX_PER_REAL`), rather than falling back to the base sizes.
func test_below_half_size_the_floors_clamp_rather_than_switch_off() -> void:
	var sergeant: Unit = _sergeant()
	await _bring(sergeant, Vector3(-0.5, 0, -1.5))
	sergeant.take_hit(100)
	await _window(Vector2i(640, 360), 1.0)
	var at_half: float = marks.chevron_rect(sergeant).size.y
	var drop_frame: float = marks.frame_width(sergeant)
	assert_almost_eq(at_half, FightMarks.CHEVRON_MIN_REAL * FightMarks.MAX_PER_REAL, 0.5, "at half size")
	await _window(Vector2i(400, 225), 1.0)
	assert_almost_eq(marks.chevron_rect(sergeant).size.y, at_half, 0.01, "smaller still: as at half")
	assert_almost_eq(marks.frame_width(sergeant), drop_frame, 0.01)


func test_a_whole_sergeant_shows_his_chevron_alone() -> void:
	var sergeant: Unit = _sergeant()
	await _bring(sergeant, Vector3(-2, 0, -1))
	assert_false(marks.has_bar(sergeant), "whole: no bar")
	assert_true(marks.has_chevron(sergeant), "but the chevron")
	assert_true(marks.mark_rect(sergeant).has_point(Vector2(_head(sergeant).x, marks.mark_rect(sergeant).get_center().y)), "over his head")
	assert_eq(marks.mark_rect(_crusader()), Rect2(), "a whole crusader shows nothing")


func test_a_sergeants_name_shows_while_the_pointer_is_near_or_he_is_stilled() -> void:
	var sergeant: Unit = _sergeant()
	await _bring(sergeant, Vector3(-2, 0, -1))
	sergeant.take_hit(100)
	main.input.point_at(Vector2(5, 700))
	await wait_process_frames(1)
	assert_eq(marks.shown_name(sergeant), "", "the pointer far off")
	main.input.point_at(marks.bar_rect(sergeant).get_center() + Vector2(FightMarks.NAME_NEAR - 10, 0))
	await wait_process_frames(1)
	assert_eq(marks.shown_name(sergeant), "Sergeant", "the pointer near his bar")
	main.input.point_at(Vector2(5, 700))
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.stuns = true
	stun.duration = 5.0
	sergeant.add_effect(stun)
	await wait_process_frames(1)
	assert_eq(marks.shown_name(sergeant), "Sergeant", "stilled")
	assert_eq(marks.word(sergeant), "Stilled")
	assert_eq(marks.shown_name(_crusader()), "", "a crusader shows no name")


func test_the_drop_shows_with_the_feed_mark_and_pulses_when_a_click_would_feed() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(1.5, 0, -1.5))
	foe.take_hit(10)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_false(foe.has_feed_mark())
	assert_eq(marks.drop_of(foe), FightMarks.Drop.NONE, "no mark, no drop")
	Arena.weaken(foe, 0.15)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_true(foe.has_feed_mark())
	main.player.stats.gain_blood(main.player.stats.max_blood)
	await wait_process_frames(1)
	assert_eq(main.player.stats.blood, main.player.stats.max_blood)
	assert_eq(main.player.stats.health, main.player.stats.max_health)
	assert_eq(marks.drop_of(foe), FightMarks.Drop.SHOWN, "Blood and health full: a click attacks")
	assert_almost_eq(marks.drop_rect(foe).size.y, FightMarks.DROP_HEIGHT, 0.1)
	main.input.click_at(_body(foe))
	assert_eq(main.player.attack_target(), foe, "and attacks it does")
	main.player.stats.spend_blood(10)
	await wait_process_frames(1)
	assert_eq(marks.drop_of(foe), FightMarks.Drop.PULSING, "short of Blood: a click feeds")
	main.input.click_at(_body(foe))
	assert_eq(main.player.feed_target(), foe, "and feeds it does")


func test_the_drop_pulses_exactly_when_the_click_would_feed() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(1.5, 0, -1.5))
	Arena.weaken(foe, 0.15)
	await wait_physics_frames(2)
	var at: Vector2 = _body(foe)
	var feeds := func() -> bool: return main.input.intent_at(at).action == ClickIntent.Action.FEED
	var cases: Array[String] = ["short of Blood", "a Rite waiting", "Blood and health full"]
	for case: String in cases:
		match case:
			"short of Blood":
				main.player.stats.spend_blood(10)
			"a Rite waiting":
				main.input.press_gift(1)
				assert_eq(main.input.targeting_gift(), 1)
			"Blood and health full":
				main.input.cancel_targeting()
				main.player.stats.gain_blood(main.player.stats.max_blood)
		await wait_process_frames(1)
		assert_eq(main.input.would_feed_on(foe), feeds.call(), case)
		assert_eq(marks.drop_of(foe) == FightMarks.Drop.PULSING, feeds.call(), case)
	assert_false(feeds.call(), "full: the last case attacks")


func test_a_feeding_member_and_the_enemy_drunk_from_are_marked() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(0.9, 0, -0.6))
	Arena.weaken(foe, 0.15)
	main.player.stats.spend_blood(30)
	await wait_physics_frames(2)
	main.player.order_feed(foe)
	main.set_paused(false)
	await wait_until(func() -> bool: return main.player.is_feeding(), 3.0)
	await wait_physics_frames(10)
	main.set_paused(true)
	await wait_process_frames(1)
	assert_eq(marks.word(main.player), "Feeding")
	assert_eq(marks.drop_of(foe), FightMarks.Drop.DRAINING)


## The drop of an enemy being drunk from is not the feed drop, even early in the drain while nearly all
## of it is left: the feed drop is solid and pale (and pulses when a click would feed), the draining one
## hollow, a pale outline with the Blood left in it in dark red, falling, and it never pulses.
func test_a_draining_drop_is_hollow_and_still_unlike_the_feed_drop() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(0.9, 0, -0.6))
	Arena.weaken(foe, 0.15)
	main.player.stats.spend_blood(30)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_eq(marks.drop_of(foe), FightMarks.Drop.PULSING, "before: a click would feed")
	assert_eq(marks.drop_look(foe), MarkShapes.DropLook.FULL, "the feed drop: solid and pale")
	main.player.order_feed(foe)
	main.set_paused(false)
	await wait_until(func() -> bool: return main.player.is_feeding(), 3.0)
	main.set_paused(true)
	await wait_process_frames(1)
	assert_eq(marks.drop_of(foe), FightMarks.Drop.DRAINING, "being drunk from")
	assert_gt(main.player.feed_left(), 0.8, "early in the drain: nearly all left")
	assert_eq(marks.drop_look(foe), MarkShapes.DropLook.DRAINING, "yet hollow, draining")
	assert_false(marks.drop_pulses(foe), "and still")


func test_a_member_in_the_fury_is_marked() -> void:
	main.set_paused(false)
	main.party[1].stats.spend_blood(55)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	assert_true(main.party[1].is_in_fury())
	assert_eq(marks.word(main.party[1]), "The Fury")


func test_the_words_are_in_spanish() -> void:
	var sergeant: Unit = _sergeant()
	await _bring(sergeant, Vector3(-2, 0, -1))
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.stuns = true
	stun.duration = 5.0
	sergeant.add_effect(stun)
	Language.apply("es")
	await wait_process_frames(2)
	assert_eq(marks.word(sergeant), "Inmóvil", "no gender: the same word for anyone stilled")
	assert_eq(marks.shown_name(sergeant), "Sargento")


## Points the mouse at `at` over the world, as a motion the HUD lets through does.
func _move_mouse(at: Vector2) -> void:
	main.input.point_at(at)
	await wait_process_frames(2)


## Moves the mouse to `at` as a real motion does, through the viewport: the HUD takes it there first.
func _move_mouse_over_hud(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	main.hud.get_viewport().push_input(motion, true)
	await wait_process_frames(2)


func test_the_label_names_an_enemy_to_attack_and_the_click_attacks_it() -> void:
	var foe: Unit = _sergeant()
	await _bring(foe, Vector3(2, 0, -1))
	await _move_mouse(_body(foe))
	assert_eq(marks.hover_text(), "Sergeant — attack")
	assert_eq(marks.ring_unit(), foe, "the ring at his feet")
	main.input.click_at(_body(foe))
	assert_eq(main.player.attack_target(), foe)


func test_hovering_a_whole_enemy_shows_its_bar_tied_to_it() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(2, 0, -1))
	assert_false(marks.has_bar(foe), "whole: no bar")
	await _move_mouse(_body(foe))
	assert_eq(marks.ring_unit(), foe)
	assert_true(marks.has_bar(foe), "hovered: its bar shows")
	assert_eq(marks.hovered_unit(), foe, "its mark is the hovered one")
	assert_lt(marks.stem_end(foe).distance_to(_head(foe)), 1.0, "its stem ends on its head")
	await _move_mouse(Vector2(5, 700))
	assert_false(marks.has_bar(foe), "the pointer gone: whole, no bar again")
	assert_null(marks.hovered_unit())


func test_the_hovered_mark_is_the_picked_figures_own_in_a_row_behind_another() -> void:
	var front: Unit = _of_kind("Crusader")[0]
	var back: Unit = _of_kind("Crusader")[1]
	var sergeant: Unit = _sergeant()
	await _bring(front, Vector3(1, 0, -1))
	var away: Vector3 = -_camera().global_basis.z
	away.y = 0.0
	await _bring(back, Vector3(1, 0, -1) + away.normalized() * 0.6)
	await _bring(sergeant, Vector3(1, 0, -1) - away.normalized() * 0.4)
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.stuns = true
	stun.duration = 5.0
	sergeant.add_effect(stun)
	# On the back figure's head, over the front figures' marks.
	var at: Vector2 = _camera().unproject_position(back.global_position + Vector3.UP * 1.6)
	await _move_mouse(at)
	var picked: Unit = Picker.unit_at(_camera(), at)
	assert_not_null(picked)
	assert_eq(marks.ring_unit(), picked)
	assert_eq(marks.hovered_unit(), picked)
	assert_true(marks.has_bar(picked))
	assert_lt(marks.stem_end(marks.hovered_unit()).distance_to(_head(picked)), 1.0,
			"the hovered mark's stem ends on the picked figure's head")


func test_a_hovered_unit_freed_between_the_pick_and_the_draw_is_not_read() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(2, 0, -1))
	await _move_mouse(_body(foe))
	assert_eq(marks.ring_unit(), foe)
	# Gone after this frame's pick, before its draw (the `draw` signal comes before `_draw()`), as when a
	# room's enemies are freed.
	var gone := func() -> void:
		main.enemies.erase(foe)
		foe.free()
	marks.draw.connect(gone, CONNECT_ONE_SHOT)
	marks.queue_redraw()
	await wait_process_frames(2)
	assert_false(is_instance_valid(foe))
	assert_null(marks.ring_unit())
	assert_engine_error_count(0)


func test_the_label_says_feed_on_a_marked_enemy_when_short_of_blood() -> void:
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(2, 0, -1))
	Arena.weaken(foe, 0.15)
	await wait_physics_frames(2)
	await _move_mouse(_body(foe))
	assert_eq(main.player.stats.blood < main.player.stats.max_blood, true, "Álvar starts short of Blood")
	assert_eq(marks.hover_text(), "Crusader — feed")
	main.input.click_at(_body(foe))
	assert_eq(main.player.feed_target(), foe)


func test_the_label_names_a_companion_to_select() -> void:
	var zahra: Unit = main.party[1]
	await _bring(zahra, Vector3(2, 0, 1))
	await _move_mouse(_body(zahra))
	assert_eq(marks.hover_text(), "Zahra — select")
	assert_eq(marks.ring_unit(), zahra)
	main.input.click_at(_body(zahra))
	await wait_process_frames(1)
	assert_eq(main.selected, zahra)


func test_the_label_names_the_rite_waiting_for_its_target() -> void:
	var foe: Unit = _sergeant()
	await _bring(foe, Vector3(2, 0, -1))
	main.input.press_gift(1)
	assert_eq(main.input.targeting_gift(), 1)
	await _move_mouse(_body(foe))
	assert_eq(marks.hover_text(), "Baleful Eye — Sergeant")
	main.input.click_at(_body(foe))
	assert_true(foe.is_stunned(), "the click cast it")


func test_over_two_overlapping_enemies_the_label_names_the_one_the_click_picks() -> void:
	var front: Unit = _of_kind("Crusader")[0]
	var back: Unit = _of_kind("Crusader")[1]
	await _bring(front, Vector3(1, 0, -1))
	# Behind the first along the camera's line of sight, so both lie under one point.
	var away: Vector3 = -_camera().global_basis.z
	away.y = 0.0
	await _bring(back, Vector3(1, 0, -1) + away.normalized() * 0.5)
	back.take_hit(30)
	var at: Vector2 = _camera().unproject_position(front.global_position + Vector3.UP * 1.5)
	await _move_mouse(at)
	var picked: Unit = Picker.unit_at(_camera(), at)
	assert_not_null(picked)
	assert_eq(marks.ring_unit(), picked)
	assert_eq(marks.hover_text(), "Crusader — attack")
	main.input.click_at(at)
	assert_eq(main.player.attack_target(), picked)
	assert_eq(marks.ring_unit(), main.player.attack_target(), "label, ring and click agree")


## Moves `unit` over the floor until a point on its body, where a click picks it, is drawn at `screen`,
## as near as the floor allows.
func _put_body_at(unit: Unit, screen: Vector2) -> void:
	var aim: Vector2 = screen
	for i: int in 4:
		var ground: Variant = Picker.ground_at(_camera(), aim)
		if ground == null:
			return
		unit.global_position = ground
		aim += screen - _body(unit)
	await wait_physics_frames(2)
	await wait_process_frames(1)


## The pointer's label lies in the view and on none of the HUD's parts, which would hide it.
func _assert_label_off_the_hud() -> void:
	var label: Rect2 = marks.hover_rect()
	assert_true(marks.get_viewport_rect().encloses(label), "the label %s in the view" % label)
	var taken: Array[Rect2] = []
	main.hud.taken_rects(taken)
	for rect: Rect2 in taken:
		assert_false(label.intersects(rect), "the label %s on %s" % [label, rect])


func test_over_a_panel_the_label_names_its_member_to_select_never_what_lies_behind() -> void:
	var panel: PartyMemberPanel = main.hud.panels()[1]
	var at: Vector2 = panel.get_global_rect().get_center()
	var foe: Unit = _crusader()
	await _put_body_at(foe, at)
	assert_eq(Picker.unit_at(_camera(), at), foe, "the foe lies behind the panel")
	assert_eq(main.input.intent_at(at).action, ClickIntent.Action.ATTACK, "a click in the world there would attack")
	await _move_mouse_over_hud(at)
	assert_eq(marks.hover_text(), "Zahra — select", "what the click on the panel does")
	_assert_label_off_the_hud()
	assert_null(marks.ring_unit(), "no ring at the foe's feet")
	assert_false(main.input.is_pointing(), "the mouse is on the HUD, not the world")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.global_position = at
	click.pressed = true
	main.hud.get_viewport().push_input(click, true)
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	main.hud.get_viewport().push_input(release, true)
	await wait_process_frames(2)
	assert_eq(main.selected, main.party[1], "and the click selects her")
	assert_ne(main.player.attack_target(), foe, "not the foe behind")


func test_over_a_panel_with_a_rite_waiting_the_label_names_the_rite_on_its_member() -> void:
	var zahra: Unit = main.party[1]
	main.select(zahra)
	await wait_process_frames(1)
	main.input.press_gift(0)
	assert_eq(main.input.targeting_gift(), 0, "Mend Flesh waits for its target")
	var at: Vector2 = main.hud.panels()[0].get_global_rect().get_center()
	await _move_mouse_over_hud(at)
	assert_eq(marks.hover_text(), "Mend Flesh — Brother Álvar")


func test_over_a_rite_button_the_label_names_the_rite_and_over_the_controls_button_nothing() -> void:
	var button: GiftButton = main.hud.gift_buttons()[0]
	var foe: Unit = _crusader()
	var at: Vector2 = button.get_global_rect().get_center()
	await _put_body_at(foe, at)
	await _move_mouse_over_hud(at)
	assert_eq(marks.hover_text(), "Iron Sinew", "the Rite the button uses")
	_assert_label_off_the_hud()
	assert_null(marks.ring_unit())
	var corner: Vector2 = main.hud.find_child("ControlsButton").get_global_rect().get_center()
	await _put_body_at(foe, corner)
	await _move_mouse_over_hud(corner)
	assert_eq(marks.hover_text(), "", "the ? button: nothing")
	assert_null(marks.ring_unit())


func test_the_label_is_in_spanish() -> void:
	var foe: Unit = _sergeant()
	await _bring(foe, Vector3(2, 0, -1))
	Language.apply("es")
	await _move_mouse(_body(foe))
	assert_eq(marks.hover_text(), "Sargento — atacar")
	main.input.press_gift(1)
	await _move_mouse(_body(foe))
	assert_eq(marks.hover_text(), "Ojo Funesto — Sargento", "the Rite's label, with the dash")


func test_a_panel_pulses_while_its_member_is_under_a_third_of_health_in_a_fight() -> void:
	var panel: PartyMemberPanel = main.hud.panels()[1]
	var zahra: Unit = main.party[1]
	Arena.weaken(zahra, 0.4)
	await wait_process_frames(2)
	assert_false(panel.is_in_trouble(), "at 40%")
	Arena.weaken(zahra, 0.3)
	await wait_process_frames(2)
	assert_true(panel.is_in_trouble(), "at 30%, in a fight")
	assert_false(main.hud.panels()[0].is_in_trouble(), "Álvar is whole")
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	await wait_process_frames(2)
	assert_false(panel.is_in_trouble(), "no fight in the room")


func test_a_panel_shows_a_drop_while_its_member_is_short_of_blood() -> void:
	var panel: PartyMemberPanel = main.hud.panels()[2]
	var gonzalo: Unit = main.party[2]
	assert_false(panel.is_short_of_blood())
	gonzalo.stats.spend_blood(gonzalo.stats.blood - int(gonzalo.stats.max_blood / 3.0) + 1)
	await wait_process_frames(2)
	assert_true(panel.is_short_of_blood())


func test_a_panels_drop_for_short_of_blood_is_emptied_not_the_feed_drop() -> void:
	var panel: PartyMemberPanel = main.hud.panels()[2]
	var gonzalo: Unit = main.party[2]
	assert_eq(panel.blood_drop(), MarkShapes.DropLook.NONE)
	gonzalo.stats.spend_blood(gonzalo.stats.blood - int(gonzalo.stats.max_blood / 3.0) + 1)
	await wait_process_frames(2)
	assert_eq(panel.blood_drop(), MarkShapes.DropLook.EMPTIED, "short of Blood: an emptied drop")
	var foe: Unit = _crusader()
	await _bring(foe, Vector3(1.5, 0, -1.5))
	Arena.weaken(foe, 0.15)
	await wait_physics_frames(2)
	await wait_process_frames(1)
	# Drawn with `MarkShapes.draw_drop()`, full.
	assert_has([FightMarks.Drop.SHOWN, FightMarks.Drop.PULSING], marks.drop_of(foe), "can be drunk from: the full drop")


func test_a_panel_in_trouble_still_selects_its_member_when_clicked() -> void:
	var panel: PartyMemberPanel = main.hud.panels()[1]
	Arena.weaken(main.party[1], 0.2)
	await wait_process_frames(2)
	assert_true(panel.is_in_trouble())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = panel.get_global_rect().get_center()
	click.global_position = click.position
	click.pressed = true
	main.hud.get_viewport().push_input(click, true)
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	main.hud.get_viewport().push_input(release, true)
	await wait_process_frames(2)
	assert_eq(main.selected, main.party[1])
	assert_eq(main.player.current_order(), Unit.Order.NONE, "and gave no order in the world")


## Moves `unit` over the floor until the bottom middle of its bar would be at `screen`, as near as the
## floor allows; returns where it is drawn then.
func _put_bar_at(unit: Unit, screen: Vector2) -> void:
	var want: Vector2 = screen + Vector2(0, FightMarks.BAR_ABOVE)
	var aim: Vector2 = want
	for i: int in 4:
		var ground: Variant = Picker.ground_at(_camera(), aim)
		if ground == null:
			return
		unit.global_position = ground
		aim += want - _head(unit)
	await wait_physics_frames(1)
	await wait_process_frames(1)


func test_every_bar_hangs_on_a_stem_down_to_its_own_head() -> void:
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
	var nudged: int = 0
	for unit: Unit in everyone:
		var bar: Rect2 = marks.bar_rect(unit)
		var head: Vector2 = _head(unit)
		assert_lt(marks.stem_end(unit).distance_to(head), 1.0, "%s's stem ends on its head" % unit.name)
		assert_between(marks.stem_start(unit).x, bar.position.x, bar.end.x, "%s's stem leaves its own bar" % unit.name)
		assert_gte(marks.stem_start(unit).y, bar.end.y, "%s's stem starts under its bar" % unit.name)
		# Nudged up, or sideways off the middle of its head.
		if head.y - bar.end.y > FightMarks.BAR_ABOVE + 2.0 or absf(bar.get_center().x - head.x) > 1.0:
			nudged += 1
	assert_gt(nudged, 0, "in this crowd some marks were nudged, and their stems tell whose they are")


## Puts all nine within a metre of Álvar, a tight three by three with him in the middle, each struck so
## each has a bar; two crusaders weak enough to drink from, so their marks carry drops, and a sergeant
## stilled, so his carries his name and a word.
func _knot() -> Array[Unit]:
	var everyone: Array[Unit] = []
	everyone.append_array(main.party)
	everyone.append_array(main.enemies)
	everyone.erase(main.player)
	everyone.insert(4, main.player)
	for k: int in everyone.size():
		var unit: Unit = everyone[k]
		if unit != main.player:
			unit.global_position = main.player.global_position + Vector3((k % 3) - 1, 0, (k / 3) - 1) * 0.15
		unit.take_hit(10)
	for crusader: Unit in _of_kind("Crusader").slice(0, 2):
		Arena.weaken(crusader, 0.15)
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.stuns = true
	stun.duration = 5.0
	_sergeant().add_effect(stun)
	# Drawn back as far as the camera goes, where the figures crowd closest on screen.
	for i: int in 12:
		main.rig.zoom_by(1)
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	await wait_process_frames(1)
	return everyone


## Whether some of the segment from `a` to `b` lies outside every rect of `rects`.
func _partly_outside(a: Vector2, b: Vector2, rects: Array[Rect2]) -> bool:
	for step: int in 21:
		var point: Vector2 = a.lerp(b, step / 20.0)
		if not rects.any(func(rect: Rect2) -> bool: return rect.has_point(point)):
			return true
	return false


func test_nine_in_a_knot_rise_at_most_48_px_and_each_stem_stays_its_own() -> void:
	var everyone: Array[Unit] = await _knot()
	for unit: Unit in everyone:
		assert_true(marks.has_bar(unit), unit.name)
		var bar: Rect2 = marks.bar_rect(unit)
		var head: Vector2 = _head(unit)
		var natural: float = head.y - FightMarks.BAR_ABOVE
		assert_lte(natural - bar.end.y, FightMarks.MAX_RISE + 0.5, "%s no more than 48 px above its place" % unit.name)
		assert_lt(marks.stem_end(unit).distance_to(head), 1.0, "%s's stem ends on its own head" % unit.name)
		var others: Array[Rect2] = []
		for other: Unit in everyone:
			if other != unit:
				others.append(marks.bar_rect(other))
		if marks.stem_start(unit).distance_to(head) > 1.0:
			assert_true(_partly_outside(marks.stem_start(unit), head, others),
					"%s's stem is not hidden by another's bar" % unit.name)


func test_in_a_knot_marks_overlap_by_a_third_of_their_height_at_most() -> void:
	var everyone: Array[Unit] = await _knot()
	for i: int in everyone.size():
		for j: int in range(i + 1, everyone.size()):
			var a: Rect2 = marks.mark_rect(everyone[i])
			var b: Rect2 = marks.mark_rect(everyone[j])
			var shared: Rect2 = a.intersection(b)
			assert_lte(shared.size.y, minf(a.size.y, b.size.y) / 3.0 + 0.5,
					"%s and %s" % [everyone[i].name, everyone[j].name])


func test_a_mark_goes_sideways_when_that_keeps_it_nearer_its_head() -> void:
	# Two crusaders side by side, a little apart: their bars would just overlap at the ends; one moves
	# a few pixels sideways rather than climbing a bar's height plus.
	var a: Unit = _of_kind("Crusader")[0]
	var b: Unit = _of_kind("Crusader")[1]
	await _bring(a, Vector3(1, 0, -1.5))
	await _bring(b, Vector3(1.27, 0, -1.5))
	a.take_hit(30)
	b.take_hit(30)
	await wait_process_frames(1)
	var bar_a: Rect2 = marks.bar_rect(a)
	var bar_b: Rect2 = marks.bar_rect(b)
	assert_lt(absf(_head(a).x - _head(b).x), bar_a.size.x, "their bars would overlap in place")
	assert_false(marks.mark_rect(a).intersects(marks.mark_rect(b)))
	for unit: Unit in [a, b]:
		assert_almost_eq(marks.bar_rect(unit).end.y, _head(unit).y - FightMarks.BAR_ABOVE, 0.5, "%s kept its height" % unit.name)


func test_a_whole_sergeants_chevron_hangs_on_a_stem_too() -> void:
	var sergeant: Unit = _sergeant()
	await _bring(sergeant, Vector3(-2, 0, -1))
	assert_lt(marks.stem_end(sergeant).distance_to(_head(sergeant)), 1.0)


func test_no_mark_is_drawn_over_the_paused_line_or_a_hint() -> void:
	assert_true(main.is_paused())
	var taken: Array[Rect2] = []
	main.hud.taken_rects(taken)
	var paused: Rect2 = main.hud.paused_text_rect()
	assert_true(paused.has_area(), "the paused line is up")
	assert_lt(paused.size.x, marks.get_viewport_rect().size.x * 0.6, "its words, not its whole band")
	assert_true(taken.has(paused), "kept clear")
	main.hud.show_hint("Space pauses the fight: give your orders, then let it run.")
	await wait_process_frames(1)
	var hint: Rect2 = main.hud.hint_text_rect()
	assert_true(hint.has_area())
	taken.clear()
	main.hud.taken_rects(taken)
	assert_true(taken.has(hint), "the hint kept clear")
	var foe: Unit = _crusader()
	foe.take_hit(30)
	await _put_bar_at(foe, hint.get_center())
	assert_true(hint.has_point(_head(foe) - Vector2(0, FightMarks.BAR_ABOVE + 2.0)), "the bar would fall on the hint")
	assert_false(marks.has_bar(foe), "so it is not drawn there")
	main.hud.hide_notice()
	await wait_process_frames(1)
	assert_true(marks.has_bar(foe), "and comes back with the hint gone")


func test_the_pointers_label_keeps_off_the_rite_bar() -> void:
	var foe: Unit = _crusader()
	var button: Rect2 = main.hud.gift_buttons()[0].get_global_rect()
	# A foe whose body stands just over the Rite bar, so the label by the pointer would fall on it.
	await _put_bar_at(foe, button.get_center() - Vector2(0, 140))
	var at: Vector2 = _body(foe)
	await _move_mouse(at)
	assert_eq(marks.hover_text(), "Crusader — attack")
	var label: Rect2 = marks.hover_rect()
	var taken: Array[Rect2] = []
	main.hud.taken_rects(taken)
	for rect: Rect2 in taken:
		assert_false(label.intersects(rect), "the label %s on %s" % [label, rect])
