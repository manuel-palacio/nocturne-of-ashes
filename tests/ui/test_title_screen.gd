# tests/ui/test_title_screen.gd
extends GutTest

const GAME := preload("res://scenes/game.tscn")

var main: Main

func after_each() -> void:
	Story.finish(main)

func _boot_with_title(saved: GameState) -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_title_%d.json" % randi()
	main.store.clear()
	if saved != null:
		main.store.save(saved)
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)

func _title() -> TitleScreen:
	return main.find_child("TitleScreen") as TitleScreen

func test_without_a_save_only_new_game_is_offered() -> void:
	await _boot_with_title(null)
	assert_true(_title().is_open())
	assert_false(_title().find_child("ContinueButton").visible)
	assert_true(_title().find_child("NewGameButton").visible)
	assert_null(main.room)
	assert_false(main.input.enabled)

func test_new_game_enters_the_burning_quarter_on_its_card() -> void:
	await _boot_with_title(null)
	_title().new_game_chosen.emit()
	await wait_physics_frames(3)
	assert_false(_title().is_open())
	assert_eq(main.room.room_id, &"quarter_street")
	assert_true(main.is_talking(), "the night's opening card holds the input")
	assert_true(main.hud.is_story_card_open())

func test_continue_restores_the_save() -> void:
	var saved := GameState.skirmish()
	saved.change_conscience(-4)
	await _boot_with_title(saved)
	assert_true(_title().find_child("ContinueButton").visible)
	_title().continue_chosen.emit()
	# Continue enters once the save's room is warm (`Main._continue()`).
	await wait_until(func() -> bool: return main.room != null, 10.0)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.state.conscience, 3)
	assert_eq(main.party.size(), 3)

func test_enter_continues_when_it_can_and_starts_anew_when_it_cannot() -> void:
	var saved := GameState.skirmish()
	await _boot_with_title(saved)
	Input.action_press("confirm")
	await wait_physics_frames(2)
	Input.action_release("confirm")
	await wait_until(func() -> bool: return main.room != null, 10.0)
	assert_eq(main.room.room_id, &"vault")

func test_an_unusable_save_offers_only_new_game() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_title_%d.json" % randi()
	var file := FileAccess.open(main.store.path, FileAccess.WRITE)
	file.store_string("garbage")
	file.close()
	add_child_autofree(main)
	await wait_physics_frames(3)
	assert_false(_title().find_child("ContinueButton").visible)

func test_a_checkpoint_while_the_title_is_open_keeps_the_save() -> void:
	var saved := GameState.skirmish()
	saved.change_conscience(-4)
	await _boot_with_title(saved)
	watch_signals(main)
	main.checkpoint()
	assert_signal_not_emitted(main, "checkpoint_saved")
	assert_eq(main.store.load_state().conscience, 3)
	assert_eq(main.store.load_state().room, &"vault")

func test_pause_does_nothing_while_the_title_is_open() -> void:
	await _boot_with_title(null)
	Input.action_press("pause")
	await wait_physics_frames(2)
	Input.action_release("pause")
	await wait_physics_frames(2)
	assert_false(main.is_paused())
	assert_true(_title().is_open())

func test_a_reload_closes_the_title_and_turns_input_on() -> void:
	await _boot_with_title(GameState.skirmish())
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_false(_title().is_open())
	assert_true(main.input.enabled)
	assert_eq(main.room.room_id, &"vault")

func test_a_reload_from_the_title_over_an_unusable_save_warns_once_and_starts_a_new_game() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_title_%d.json" % randi()
	var file := FileAccess.open(main.store.path, FileAccess.WRITE)
	file.store_string("garbage")
	file.close()
	add_child_autofree(main)
	await wait_physics_frames(3)
	assert_push_warning_count(0)  # finding a save at boot does not read it
	main.reload_checkpoint()  # nothing in memory yet: the store is read
	await wait_physics_frames(3)
	assert_push_warning("save")
	assert_push_warning_count(1)
	assert_eq(main.room.room_id, &"quarter_street")
	assert_eq(main.state.conscience, 7)
	assert_true(main.store.has_save())

## The saves line in Spanish, the longest of the title's texts, wraps inside the screen at 1280 × 720
## and at 800 × 500, clear of the preparing line below it and of the buttons above.
func test_the_saves_line_fits_in_spanish_wide_and_small() -> void:
	await _boot_with_title(null)
	var window_size: Vector2i = get_tree().root.size
	Language.apply("es")
	var title: TitleScreen = _title()
	title.show_storage_warning(true)
	var line := title.find_child("StorageLabel") as Label
	var preparing := title.find_child("PreparingLabel") as Label
	var controls := title.find_child("ControlsButton") as Control
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 500)]:
		get_tree().root.size = size
		await wait_physics_frames(2)
		var what: String = str(size)
		assert_eq(line.text, "Este navegador no guarda las partidas: el progreso dura hasta que se cierre la página.")
		assert_eq(line.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
		assert_lte(line.get_line_count(), 2, what)
		var view: Vector2 = line.get_viewport_rect().size
		var drawn: Rect2 = line.get_global_rect()
		assert_gte(drawn.position.x, 0.0, what)
		assert_lte(drawn.end.x, view.x, what)
		assert_lte(drawn.end.y, preparing.get_global_rect().position.y + 0.5, what)
		var text_top: float = drawn.end.y - line.get_line_count() * line.get_line_height()
		assert_gte(text_top, controls.get_global_rect().end.y, what)
	TranslationServer.set_locale("en")
	get_tree().root.size = window_size
	await wait_physics_frames(2)


## Before a new game the title's controls card teaches what a mortal Álvar can do: no feeding, Rites or
## party; so with a save from before the Turning. A save past the Turning shows the whole card.
func test_the_title_controls_card_is_the_mortal_one_unless_a_save_is_past_the_turning() -> void:
	var mid_night: GameState = Chapters.beginning(Chapters.QUARTER)
	var cases: Array = [[null, true, "no save"], [mid_night, true, "a save in the night"],
			[Chapters.beginning(Chapters.FRAGUA), false, "a save in the Fragua"], [GameState.skirmish(), false, "an old save"]]
	for case: Array in cases:
		await _boot_with_title(case[0])
		var card := _title().find_child("ControlsCard") as ControlsCard
		assert_eq(card.mortal, case[1], case[2])
		assert_eq(card.rows(), ControlsCard.ROWS.size() - (ControlsCard.NOT_FOR_A_MORTAL.size() if case[1] else 0), case[2])
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)


## With storage refused, or a save that cannot be read, nothing is known to be past the Turning: the
## title's controls card is the mortal one.
func test_the_title_controls_card_is_the_mortal_one_with_storage_refused_or_an_unreadable_save() -> void:
	for case: String in ["storage refused", "an unreadable save"]:
		main = GAME.instantiate()
		main.store = SaveStore.new()
		main.store.path = "user://test_title_%d.json" % randi()
		if case == "storage refused":
			# A folder that cannot be made: nothing can be written or read there.
			main.store.path = "user://no_such_folder_%d/save.json" % randi()
		else:
			var file := FileAccess.open(main.store.path, FileAccess.WRITE)
			file.store_string("{ not a save")
			file.close()
		main.opening_enabled = false
		add_child_autofree(main)
		await wait_physics_frames(3)
		assert_false(main.store.has_save(), case)
		var card := _title().find_child("ControlsCard") as ControlsCard
		assert_true(card.mortal, case)
		assert_eq(card.rows(), ControlsCard.ROWS.size() - ControlsCard.NOT_FOR_A_MORTAL.size(), case)
		Story.finish(main)
		main.store.clear()
		main.queue_free()
		main = null
		await wait_physics_frames(2)

## Held for Continue, the title takes the erase question back and its answers stay unanswerable, even
## once their wait would have ended.
func test_held_for_continue_the_erase_question_is_withdrawn_and_unanswerable() -> void:
	await _boot_with_title(GameState.skirmish())
	var title := _title()
	(title.find_child("NewGameButton") as Button).pressed.emit()
	await wait_process_frames(2)
	assert_true((title.find_child("QuestionLabel") as Label).visible, "the erase question shows")
	title.hold_for_continue(true)
	await wait_seconds(TitleScreen.ANSWER_DELAY + 0.3)
	assert_false((title.find_child("QuestionLabel") as Label).visible, "taken back")
	for name: String in ["YesButton", "NoButton", "QuarterButton", "FraguaButton"]:
		var button := title.find_child(name) as Button
		assert_true(not button.visible or button.disabled, "%s cannot be answered" % name)
	title.hold_for_continue(false)
