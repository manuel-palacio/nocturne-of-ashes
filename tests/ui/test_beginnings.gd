# tests/ui/test_beginnings.gd
extends GutTest
## The title's New game offers two beginnings, the burning quarter and the Fragua, only once the
## prologue has been finished on this browser; before that it begins as it always did. With a save, it
## asks to erase it first, then offers them. Escape takes the choice back. Its texts are translated.

const GAME := preload("res://scenes/game.tscn")

var main: Main


func after_each() -> void:
	if is_instance_valid(main):
		main.store.forget_finished()
	Story.finish(main)
	TranslationServer.set_locale("en")


func _boot_with_title(saved: GameState, finished: bool) -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_beginnings_%d.json" % randi()
	main.store.clear()
	if saved != null:
		main.store.save(saved)
	if finished:
		main.store.record_finished(Chapters.PROLOGUE)
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)


func _title() -> TitleScreen:
	return main.find_child("TitleScreen") as TitleScreen


func _button(name: String) -> Button:
	return _title().find_child(name) as Button


func _press(name: String) -> void:
	await wait_seconds(TitleScreen.ANSWER_DELAY + 0.1)
	_button(name).pressed.emit()
	await wait_physics_frames(3)


func test_before_the_prologue_is_finished_new_game_begins_at_once() -> void:
	await _boot_with_title(null, false)
	var begun: Array[StringName] = []
	main.chapter_begun.connect(func(chapter: StringName) -> void: begun.append(chapter))
	_button("NewGameButton").pressed.emit()
	await wait_physics_frames(3)
	assert_false(_title().is_open())
	assert_eq(begun.front(), Chapters.QUARTER)


func test_once_it_is_finished_new_game_offers_both_beginnings() -> void:
	await _boot_with_title(null, true)
	watch_signals(_title())
	_button("NewGameButton").pressed.emit()
	await wait_physics_frames(2)
	assert_true(_title().is_open())
	assert_true(_title().is_offering_beginnings())
	assert_signal_not_emitted(_title(), "new_game_chosen")
	assert_eq((_title().find_child("QuestionLabel") as Label).text, "Where to begin?")
	assert_eq(_button("QuarterButton").text, "The burning quarter")
	assert_eq(_button("FraguaButton").text, "The Fragua")
	assert_false(_button("NewGameButton").visible)
	for name: String in ["QuarterButton", "FraguaButton"]:
		assert_eq(_button(name).focus_mode, Control.FOCUS_NONE)
	assert_true(_button("FraguaButton").disabled, "no answer before the delay")


func test_the_fragua_begins_in_the_fragua() -> void:
	await _boot_with_title(null, true)
	var begun: Array[StringName] = []
	main.chapter_begun.connect(func(chapter: StringName) -> void: begun.append(chapter))
	_button("NewGameButton").pressed.emit()
	await _press("FraguaButton")
	assert_false(_title().is_open())
	assert_eq(begun, [Chapters.FRAGUA] as Array[StringName])
	assert_eq(main.room.room_id, &"haven")


func test_the_burning_quarter_begins_at_the_first_chapter() -> void:
	await _boot_with_title(null, true)
	var begun: Array[StringName] = []
	main.chapter_begun.connect(func(chapter: StringName) -> void: begun.append(chapter))
	_button("NewGameButton").pressed.emit()
	await _press("QuarterButton")
	assert_eq(begun.front(), Chapters.QUARTER)


func test_with_a_save_it_asks_to_erase_first_then_offers_them() -> void:
	await _boot_with_title(GameState.skirmish(), true)
	_button("NewGameButton").pressed.emit()
	await wait_physics_frames(2)
	assert_eq((_title().find_child("QuestionLabel") as Label).text, "Erase the saved game?")
	assert_false(_button("QuarterButton").visible)
	await _press("YesButton")
	assert_true(_title().is_open())
	assert_true(_title().is_offering_beginnings())
	assert_false(_button("YesButton").visible)
	await _press("FraguaButton")
	assert_eq(main.room.room_id, &"haven")


func test_escape_takes_the_choice_back() -> void:
	await _boot_with_title(null, true)
	_button("NewGameButton").pressed.emit()
	await wait_physics_frames(2)
	Input.action_press("cancel")
	await wait_physics_frames(2)
	Input.action_release("cancel")
	await wait_physics_frames(2)
	assert_false(_title().is_offering_beginnings())
	assert_true(_button("NewGameButton").visible)
	assert_true(_title().is_open())


func test_the_choice_reads_in_spanish() -> void:
	await _boot_with_title(null, true)
	TranslationServer.set_locale("es")
	await wait_physics_frames(2)
	_button("NewGameButton").pressed.emit()
	await wait_physics_frames(2)
	assert_eq((_title().find_child("QuestionLabel") as Label).text, "¿Dónde empezar?")
	assert_eq(_button("QuarterButton").text, "El barrio en llamas")
	assert_eq(_button("FraguaButton").text, "La Fragua")
	TranslationServer.set_locale("en")
	await wait_physics_frames(3)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await wait_process_frames(2)
	Input.action_release(action)
	await wait_process_frames(2)


func test_enter_does_what_new_game_does_once_the_prologue_is_finished() -> void:
	await _boot_with_title(null, true)
	await _tap(&"confirm")
	assert_true(_title().is_open(), "Enter opens the two beginnings, as the button does")
	assert_true(_title().is_offering_beginnings())
	await wait_seconds(TitleScreen.ANSWER_DELAY + 0.2)
	await _tap(&"confirm")
	await _tap(&"pause")
	assert_true(_title().is_open(), "while they are on show Enter answers nothing")
	assert_true(_title().is_offering_beginnings())


func test_enter_begins_at_once_before_the_prologue_is_finished() -> void:
	await _boot_with_title(null, false)
	await _tap(&"confirm")
	assert_false(_title().is_open())


func test_with_a_save_enter_still_continues() -> void:
	await _boot_with_title(GameState.skirmish(), true)
	await _tap(&"confirm")
	# Continue enters once the save's room is warm (`Main._continue()`).
	await wait_until(func() -> bool: return main.room != null, 10.0)
	assert_eq(main.room.room_id, &"vault")


## The question stands over the middle of the two answers, and the title around them does not move,
## in English and in Spanish.
func test_the_beginnings_move_nothing_and_their_question_is_centred_over_them() -> void:
	for locale: String in ["en", "es"]:
		await _boot_with_title(null, true)
		TranslationServer.set_locale(locale)
		await wait_physics_frames(2)
		var watched: Array[String] = ["TitleLabel", "ControlsButton", "NewGameSlot", "QuestionLine"]
		var before: Array[Rect2] = []
		for name: String in watched:
			before.append((_title().find_child(name) as Control).get_global_rect())
		_button("NewGameButton").pressed.emit()
		await wait_physics_frames(3)
		for index: int in watched.size():
			assert_eq((_title().find_child(watched[index]) as Control).get_global_rect(), before[index],
					"%s does not move (%s)" % [watched[index], locale])
		var question := _title().find_child("QuestionLabel") as Label
		var pair: Rect2 = _button("QuarterButton").get_global_rect().merge(_button("FraguaButton").get_global_rect())
		assert_almost_eq(question.get_global_rect().get_center().x, pair.get_center().x, 2.0,
				"the question is centred over its answers (%s)" % locale)
		TranslationServer.set_locale("en")
		await wait_physics_frames(3)
		main.store.forget_finished()
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)


## The save's question as well: over the middle of Yes and No, nothing else moving, in both languages;
## Enter answers it with nothing. The title is booted and freed twice here, so whether Continue was
## chosen is counted by a connection of its own, not by GUT's signal watcher: the watcher, cleared at the
## test's end, could loop for ever over a watched object freed during the test (it hung the suite).
func test_the_erase_question_moves_nothing_is_centred_and_takes_no_enter() -> void:
	for locale: String in ["en", "es"]:
		await _boot_with_title(GameState.skirmish(), false)
		TranslationServer.set_locale(locale)
		await wait_physics_frames(2)
		var continued: Array[bool] = []
		_title().continue_chosen.connect(func() -> void: continued.append(true))
		var watched: Array[String] = ["TitleLabel", "ContinueButton", "ControlsButton", "NewGameSlot", "QuestionLine"]
		var before: Array[Rect2] = []
		for name: String in watched:
			before.append((_title().find_child(name) as Control).get_global_rect())
		_button("NewGameButton").pressed.emit()
		await wait_physics_frames(3)
		for index: int in watched.size():
			assert_eq((_title().find_child(watched[index]) as Control).get_global_rect(), before[index],
					"%s does not move (%s)" % [watched[index], locale])
		var question := _title().find_child("QuestionLabel") as Label
		var pair: Rect2 = _button("NoButton").get_global_rect().merge(_button("YesButton").get_global_rect())
		assert_almost_eq(question.get_global_rect().get_center().x, pair.get_center().x, 2.0,
				"the question is centred over its answers (%s)" % locale)
		await _tap(&"confirm")
		assert_eq(continued, [] as Array[bool], "Enter answers no question (%s)" % locale)
		assert_true(_title().is_asking())
		TranslationServer.set_locale("en")
		await wait_physics_frames(3)
		Story.finish(main)
		main.queue_free()
		await wait_physics_frames(2)
