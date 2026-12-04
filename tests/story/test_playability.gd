# tests/story/test_playability.gd
extends GutTest
## Nobody gets stuck, nothing drags: the cleared vault leads on below, the vault is one fight,
## leaving a fight and the silent refusals are said aloud, saves that will not keep are owned up to,
## a hidden page pauses, Íñigo does not repeat himself, the title shows its preparing advance, and the
## fall prompt and the tiring guard's line are on show long enough to be read.

const HAVEN := preload("res://dialogue/haven.dialogue")
const GAME := preload("res://scenes/game.tscn")
const SKIRMISH := preload("res://scenes/main.tscn")

var main: Main
## The actions a test pressed, released after it.
var _pressed: Array[StringName] = []


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	# Nothing a test pressed stays down for the next.
	for action: StringName in _pressed:
		Input.action_release(action)
	_pressed.clear()


func _boot(state: GameState) -> void:
	main = Story.boot(self, state)
	await wait_physics_frames(3)


func _tap(action: StringName) -> void:
	_pressed.append(action)
	Input.action_press(action)
	# Drawn frames, not physics ticks: the dialogue box and the cards poll `is_action_just_pressed` in
	# `_process`, and under load two physics ticks can fall within one drawn frame.
	await wait_process_frames(2)
	Input.action_release(action)
	await wait_process_frames(2)


func _click(at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.global_position = at
	click.pressed = true
	main.hud.get_viewport().push_input(click, true)
	var release: InputEventMouseButton = click.duplicate()
	release.pressed = false
	main.hud.get_viewport().push_input(release, true)


func _clear_the_vault() -> void:
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)


func _door(node_name: String) -> Door:
	return main.room.find_child(node_name) as Door


## The lines of the conversation at `title`, played through with the first choice at each.
func _lines_of(title: String) -> Array[String]:
	var lines: Array[String] = []
	var note := func(_speaker: String, text: String, _choices: Array[String]) -> void: lines.append(text)
	main.dialogue.line_shown.connect(note)
	main.talk(HAVEN, title)
	await wait_physics_frames(2)
	var guard: int = 0
	while main.is_talking() and guard < 60:
		guard += 1
		if main.dialogue.choice_texts().size() > 0:
			main.dialogue.choose(0)
		else:
			main.dialogue.advance()
		await wait_physics_frames(2)
	main.dialogue.line_shown.disconnect(note)
	return lines


func _haven_after_the_order() -> GameState:
	var state := PageBoot.haven_finished()
	state.room = &"haven"
	state.entry = &"start"
	return state


# --- 1. The cleared vault leads on ---

func test_a_vault_cleared_by_an_older_save_has_the_stair_lead_on_through_the_last_door() -> void:
	var state := PageBoot.haven_finished()
	state.set_flag(&"vault_cleared")
	await _boot(state)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"flooded_gallery")
	await CaveWay.from_the_gallery_to_the_last_door(self, main)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "the last door opens, and the story goes on through it")


func test_the_skirmish_keeps_its_cleared_line() -> void:
	main = add_child_autofree(SKIRMISH.instantiate())
	await wait_physics_frames(3)
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	assert_true((main.hud.find_child("ClearedLabel") as Label).visible, "its line stays")


func test_the_last_lock_says_the_way_on_once_the_vault_is_cleared() -> void:
	await _boot(PageBoot.haven_finished())
	_door("LastLock").use(main.player)
	await wait_physics_frames(2)
	assert_eq(main.hud.notice(), "The last lock does not yield. Not yet.")
	await _clear_the_vault()
	_door("LastLock").use(main.player)
	await wait_physics_frames(2)
	assert_eq(main.hud.notice(), "The way on is the stair down.")


func test_malakor_sends_nobody_anywhere_once_the_vault_is_cleared() -> void:
	var state := _haven_after_the_order()
	await _boot(state)
	var before: String = " ".join(await _lines_of("malakor"))
	assert_string_contains(before, "Go down.")
	main.state.set_flag(&"vault_cleared")
	var after: Array[String] = await _lines_of("malakor")
	assert_eq(after.size(), 1, "one closing line")
	assert_false(" ".join(after).contains("Go down"))
	assert_false(" ".join(after).contains("stair is open"))


# --- 2. The second group comes ---

func _second_group() -> Array[Unit]:
	return main.enemies.slice(3) as Array[Unit]


func test_when_the_first_enemy_falls_the_rest_come_for_the_party() -> void:
	await _boot(PageBoot.haven_finished())
	# On game time, faster than the clock: the 15 s are of game time.
	VaultFight.speed_up()
	main.enemies[0].take_hit(Arena.LETHAL)
	var reached := func() -> bool:
		return _second_group().all(func(enemy: Unit) -> bool:
			return not enemy.is_alive() or enemy.attack_target() != null and main.party.any(
					func(member: Unit) -> bool: return Arena.flat(member.global_position, enemy.global_position) < 3.0))
	await wait_until(reached, 15.0)
	assert_true(reached.call(), "the second group reached the party within 15 s")


func test_ten_seconds_after_the_first_blow_every_enemy_is_alerted() -> void:
	await _boot(PageBoot.haven_finished())
	# On game time, faster than the clock: the 9 s and 2 s are of game time.
	VaultFight.speed_up()
	main.enemies[0].take_hit(1)
	await wait_seconds(9.0)
	assert_false(_second_group().any(func(enemy: Unit) -> bool: return enemy.attack_target() != null),
			"not before")
	await wait_seconds(2.0)
	assert_true(_second_group().all(func(enemy: Unit) -> bool: return enemy.attack_target() != null),
			"all of them, after")


## Plays the story's vault, brains on, for up to `seconds` of game time, calling `each_step` every tenth
## of a second; returns "cleared", "fall" or "stall".
func _play_the_vault(seconds: float, each_step: Callable) -> String:
	await _boot(PageBoot.haven_finished())
	# On game time, faster than the clock: the steps are of game time.
	VaultFight.speed_up()
	var steps: int = roundi(seconds * 10.0)
	var frames: int = maxi(1, Engine.physics_ticks_per_second / 10)
	for step: int in steps:
		each_step.call()
		await wait_physics_frames(frames)
		if main.is_cleared():
			return "cleared"
		if not main.player.is_alive():
			return "fall"
	return "stall"


## Walked into the first group with no further order, the fight still ends: the second group comes.
func test_walking_into_the_first_group_and_doing_nothing_more_ends_the_fight() -> void:
	var outcome: String = await _play_the_vault(60.0, func() -> void:
		if main.player.current_order() == Unit.Order.NONE and main.enemies_alive() == 6 \
				and main.player.global_position.x < -5.0:
			main.player.order_move(Vector3(0.5, 0.0, 0.0)))
	assert_true(outcome == "cleared" or outcome == "fall", "the fight ended (%s), it did not stall" % outcome)


## Clicking the nearest enemy every 1.2 s, with no Rite and no order, the fight still ends, won or lost:
## it does not stall. How often it is won is the scripted players' table, `test_fight_balance.gd`.
func test_a_spam_clickers_fight_ends() -> void:
	await _boot(PageBoot.haven_finished())
	await VaultFight.settle(self, main)
	VaultFight.speed_up()
	var result: Dictionary = await VaultFight.new(main, VaultFight.Kind.SPAM).play(self, 180.0)
	VaultFight.slow_down()
	assert_true(result.outcome == "cleared" or result.outcome == "fall",
			"the fight ended (%s after %.0f s of game time)" % [result.outcome, result.time])


# --- 3. Leaving a fight is said aloud ---

func test_coming_back_to_a_vault_whose_guard_was_restored_says_so() -> void:
	var state := PageBoot.haven_finished()
	# The pause hint seen already: this test is about the game's own notices.
	state.set_flag(Hints.flag(&"pause"))
	await _boot(state)
	assert_eq(main.hud.notice(), "", "nothing on a first entry")
	main.enemies[0].take_hit(30)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	_door("StairDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "The vault's guard has closed ranks again.")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), "", "nothing on a reload or Continue")


# --- 4. Arriving from the vault, nobody stands under the party panels ---

func test_on_arriving_from_the_vault_nobody_to_talk_to_is_under_the_party_panels() -> void:
	var window_size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	var state := PageBoot.haven_finished()
	state.room = &"haven"
	state.entry = &"from_vault"
	state.set_flag(&"captive_spared")
	await _boot(state)
	main.rig.snap_to_target()
	await wait_process_frames(2)
	var panels: Rect2 = (main.hud.find_child("PartyColumn") as Control).get_global_rect()
	assert_gt(panels.size.y, 200.0, "three panels")
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(1280, 720))
	var camera: Camera3D = main.rig.camera()
	var shown: Array[String] = []
	for npc: Npc in main.room.npcs():
		if not npc.visible:
			continue
		shown.append(npc.label)
		for up: float in [0.1, 0.9, 1.7]:
			var at: Vector2 = camera.unproject_position(npc.global_position + Vector3.UP * up)
			# The captive's cell is at the far west wall, out of the view from the stair's side.
			if npc.label != "The captive":
				assert_true(view.has_point(at), "%s is on screen, feet to head (%s)" % [npc.label, at])
			assert_false(panels.grow(12.0).has_point(at),
					"%s is drawn at %s, under the panels %s" % [npc.label, at, panels])
	shown.sort()
	assert_eq(shown, ["Malakor", "The captive", "Íñigo"] as Array[String])
	var stair: Door = _door("StairDoor")
	for member: Unit in main.party:
		assert_gt(Arena.flat(member.global_position, stair.global_position), 1.5, "clear of the stair")
	get_tree().root.size = window_size


# --- 5. Silent refusals get a line ---

func test_a_click_to_feed_with_full_blood_says_so_and_attacks() -> void:
	main = add_child_autofree(SKIRMISH.instantiate())
	await wait_physics_frames(3)
	var meal: Unit = main.enemies[0]
	meal.get_node("Brain").queue_free()
	meal.take_hit(meal.stats.max_health - 10)
	meal.global_position = main.player.global_position + Vector3(2.0, 0, 0)
	main.player.stats.gain_blood(1000)
	main.rig.snap_to_target()
	await wait_physics_frames(3)
	assert_true(main.player.can_feed_on(meal))
	var at: Vector2 = main.rig.camera().unproject_position(meal.global_position + Vector3.UP * 0.9)
	main.input.click_at(at)
	assert_eq(main.player.current_order(), Unit.Order.ATTACK, "it still attacks")
	assert_eq(main.hud.notice(), "%s's Blood is full")
	assert_string_contains(main.hud.find_child("NoticeLabel").text, "Brother Álvar")


func test_a_door_in_the_fury_in_the_empty_fragua_names_the_fury() -> void:
	await _boot(_haven_after_the_order())
	main.player.stats.spend_blood(main.player.stats.blood - 5)
	assert_true(main.player.is_in_fury())
	_door("StairDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.hud.notice(), "Not while the Fury has you.")


# --- 6. Saves that will not keep ---

func _title_with(store_path: String) -> TitleScreen:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = store_path
	main.store.clear()
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)
	return main.find_child("TitleScreen") as TitleScreen


func test_a_store_that_cannot_write_shows_the_title_line() -> void:
	var title: TitleScreen = await _title_with("user://no_such_place/deeper/save.json")
	assert_false(main.store.keeps_saves())
	assert_true(title.is_storage_warning_shown())
	assert_eq((title.find_child("StorageLabel") as Label).text,
			"This browser is not keeping saves: progress lasts until the page is closed.")


func test_a_working_store_shows_no_title_line() -> void:
	var title: TitleScreen = await _title_with("user://test_playability_%d.json" % randi())
	assert_true(main.store.keeps_saves())
	assert_false(title.is_storage_warning_shown())
	assert_false(FileAccess.file_exists(main.store.path + SaveStore.PROBE_SUFFIX), "the probe is gone")


# --- 7. A hidden page pauses ---

func test_hiding_the_page_pauses_a_fight() -> void:
	await _boot(PageBoot.haven_finished())
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(main.is_paused())
	assert_true((main.hud.find_child("PausedLabel") as Label).visible)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait_physics_frames(3)
	assert_true(main.is_paused(), "it does not unpause by itself")


func test_hiding_the_page_does_not_pause_a_conversation_or_the_cards() -> void:
	await _boot(_haven_after_the_order())
	main.talk(HAVEN, "smith")
	await wait_physics_frames(2)
	assert_true(main.is_talking())
	main.page_hidden()
	assert_false(main.is_paused(), "not in a conversation")
	main.dialogue.stop()
	await wait_physics_frames(2)
	main.hud.find_child("ControlsButton").pressed.emit()
	await wait_physics_frames(2)
	main.page_hidden()
	assert_false(main.is_paused(), "not over the controls card")


func test_hiding_the_page_does_not_pause_the_title() -> void:
	await _title_with("user://test_playability_%d.json" % randi())
	main.page_hidden()
	assert_false(main.is_paused())


# --- 8. Íñigo does not repeat his speech ---

func test_inigo_says_it_all_once_then_reminds_in_two_lines() -> void:
	await _boot(_haven_after_the_order())
	var first: Array[String] = await _lines_of("smith")
	assert_eq(first.size(), 3, "the rules in three lines; the fight teaches the rest")
	var second: Array[String] = await _lines_of("smith")
	assert_between(second.size(), 1, 2)
	var said: String = " ".join(second)
	assert_string_contains(said, "drink")
	assert_string_contains(said, "Fury")


# --- 9. The preparing line moves ---

func test_the_preparing_line_counts_its_steps() -> void:
	var title: TitleScreen = await _title_with("user://test_playability_%d.json" % randi())
	var line := title.find_child("PreparingLabel") as Label
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var seen: Dictionary = {line.text: true}
	# Read at each step, once the title has heard of it (it was connected first).
	warmup.stepped.connect(func(_done: int, _total: int) -> void: seen[line.text] = true)
	await wait_until(func() -> bool: return not warmup.is_warming(), 5.0)
	assert_gt(seen.size(), 3, "it changes between steps: %s" % [seen.keys()])
	# Seven rooms of six steps each: the four before the first hall's stair, the two below it and the
	# first lock beyond the hall.
	assert_true(seen.keys().any(func(text: String) -> bool: return text.ends_with("of 42")), "%s" % [seen.keys()])
	assert_true(seen.has("Preparing Toledo… 42 of 42"), "it counts to the end: %s" % [seen.keys()])


# --- 9. The fall prompt and the tiring line are read ---

## Clicks and Enter kept up through Álvar's fall do not answer the prompt unread: for 1.5 s after it
## shows neither does; then either does.
func test_the_fall_prompt_ignores_clicks_and_keys_for_its_first_moments() -> void:
	await _boot(PageBoot.haven_finished())
	main.player.take_hit(Arena.LETHAL)
	var shown_at: int = Time.get_ticks_msec()
	await wait_physics_frames(2)
	assert_true(main.hud.is_fallen_shown())
	assert_false(main.hud.is_fallen_answerable())
	for at: float in [0.1, 0.8, 1.3]:
		await wait_seconds(maxf(0.0, at - (Time.get_ticks_msec() - shown_at) / 1000.0))
		_click(Vector2(640, 360))
		await _tap(&"confirm")
		assert_true(main.hud.is_fallen_shown(), "still down at %.1f s" % at)
		assert_false(main.player.is_alive())
	await wait_until(func() -> bool: return main.hud.is_fallen_answerable(), 1.0)
	assert_gte(Time.get_ticks_msec() - shown_at, roundi(Hud.FALLEN_DELAY * 1000.0) - 20)
	_click(Vector2(640, 360))
	await wait_physics_frames(3)
	assert_false(main.hud.is_fallen_shown(), "a click answers it after its delay")
	assert_true(main.player.is_alive())


func test_enter_answers_the_fall_prompt_after_its_delay() -> void:
	await _boot(PageBoot.haven_finished())
	main.player.take_hit(Arena.LETHAL)
	await wait_until(func() -> bool: return main.hud.is_fallen_answerable(), Hud.FALLEN_DELAY + 1.0)
	await _tap(&"confirm")
	await wait_physics_frames(3)
	assert_true(main.player.is_alive())


## The tired guard's line stays at least 4 s, long enough to be read after the fall prompt.
func test_the_tiring_line_stays_long_enough_to_read() -> void:
	await _boot(PageBoot.haven_finished())
	for fall: int in 2:
		main.player.take_hit(Arena.LETHAL)
		await wait_physics_frames(2)
		main.reload_checkpoint()
		await wait_physics_frames(3)
	assert_eq(main.hud.notice(), Main.TIRING_NOTICE)
	await wait_seconds(3.8)
	assert_eq(main.hud.notice(), Main.TIRING_NOTICE, "on show for 4 s at least")
