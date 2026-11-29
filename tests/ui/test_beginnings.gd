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
