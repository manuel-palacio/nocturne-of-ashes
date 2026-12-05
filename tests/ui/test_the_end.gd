# tests/ui/test_the_end.gd
extends GutTest
## The end of the story's first part: a conversation asks for it (`do end_story()`), and once it has
## ended the state rests "after the end" (`GameState.after_the_end`, saved), the end is recorded beside
## the save (`SaveStore`, `Chapters.STORY_END`) and the closing screen shows (`EndScreen`), holding the
## world. Continue on such a save shows the closing screen, not a room; Begin again gives way to the
## title's two beginnings, and a beginning chosen starts a new game; a save from before the end, or of
## any published build, loads as it did.

const GAME := preload("res://scenes/game.tscn")
const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const AFTER_THE_END: String = "res://tests/fixtures/saves/the_end/after_the_end.json"

var main: Main


func after_each() -> void:
	Story.finish(main)
	TranslationServer.set_locale("en")


func _title() -> TitleScreen:
	return main.find_child("TitleScreen") as TitleScreen


func _end() -> EndScreen:
	return main.find_child("EndScreen") as EndScreen


func _held() -> bool:
	return (main.find_child("WorldHold") as WorldHold).is_held()


## Boots with the title, the store holding `saved` (none when null).
func _boot_with_title(saved: GameState) -> void:
	main = GAME.instantiate()
	main.rooms.merge({&"lock_test": ROOM})
	main.store = SaveStore.new()
	main.store.path = "user://test_the_end_%d.json" % randi()
	main.store.clear()
	main.store.forget_finished()
	if saved != null:
		main.store.save(saved)
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)


func _after_the_end() -> GameState:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.room = &"lock_test"
	state.after_the_end = true
	return state


# --- The state ---

func test_the_state_after_the_end_is_saved_and_read_back() -> void:
	var state := GameState.fragua_beginning()
	assert_false(state.after_the_end)
	assert_false(state.to_dict().has("after_the_end"), "absent until the end: old builds read it as ever")
	state.after_the_end = true
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	assert_eq(data["version"], 1.0, "the version stays 1")
	assert_true(GameState.from_dict(data).after_the_end)
	data["after_the_end"] = "yes"
	assert_null(GameState.from_dict(data), "a field of the wrong type makes the data unusable")
	data.erase("after_the_end")
	assert_false(GameState.from_dict(data).after_the_end, "missing: before the end")


func test_the_fixture_after_the_end_loads() -> void:
	var store := SaveStore.new()
	store.path = AFTER_THE_END
	var saved: GameState = store.load_state()
	assert_not_null(saved)
	assert_true(saved.after_the_end)
	assert_eq(saved.joined(), [&"alvar", &"zahra"] as Array[StringName])


# --- Reaching it ---

func test_the_conversations_end_saves_records_and_shows_the_closing_screen() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	var runner: SceneRunner = main.find_child("SceneRunner", true, false)
	runner.end_story()
	assert_false(_end().is_open(), "not before the conversation ends")
	runner.conversation_ended()
	await wait_physics_frames(3)
	assert_true(_end().is_open())
	assert_true(main.is_end_open())
	assert_true(_held(), "the world is held behind it")
	assert_false(main.input.enabled)
	assert_true(main.state.after_the_end)
	assert_true(main.store.load_state().after_the_end, "saved")
	assert_true(main.store.has_finished(Chapters.STORY_END), "recorded beside the save")
	assert_eq(_end().texts(), ["The first part of the story is complete.", "Thank you for playing.",
			"Your game is saved: the ending you reached is kept.", "Begin again"] as Array[String])
	Input.action_press("confirm")
	await wait_process_frames(2)
	Input.action_release("confirm")
	await wait_physics_frames(2)
	assert_true(_end().is_open(), "no key ends it")


## Where the browser keeps no saves, the closing screen says the ending lasts until the page is closed.
func test_where_no_save_keeps_the_closing_screen_says_so() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	main.store.path = "user://no_such_folder_%d/save.json" % randi()
	var runner: SceneRunner = main.find_child("SceneRunner", true, false)
	runner.end_story()
	runner.conversation_ended()
	await wait_physics_frames(3)
	assert_true(_end().is_open())
	assert_eq(_end().texts()[2], "This browser is not keeping saves: this ending lasts until the page is closed.")
	assert_false(_end().texts().any(func(t: String) -> bool: return t.contains("is saved")), "no claim of a save")
	assert_eq(TranslationServer.get_translation_object("es").get_message(EndScreen.NOT_KEPT_TEXT),
			"Este navegador no guarda las partidas: este final dura hasta que se cierre la página.")


## A copy of the state after the end is kept beside the save: Begin again's new game replaces the save at
## once, and the copy, with the ending's choices, survives it.
func test_the_endings_copy_survives_a_new_game() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	state.set_flag(&"sancha_fell")
	state.conscience = 3
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	main.store.forget_ending()
	var runner: SceneRunner = main.find_child("SceneRunner", true, false)
	runner.end_story()
	runner.conversation_ended()
	await wait_physics_frames(3)
	assert_true(main.is_end_open())
	main.new_game(Chapters.FRAGUA)
	await wait_physics_frames(3)
	assert_false(main.store.load_state().after_the_end, "the save is the new game's")
	var copy: GameState = main.store.load_ending()
	assert_not_null(copy, "the ending's copy is still there")
	assert_true(copy.after_the_end)
	assert_true(copy.has_flag(&"sancha_fell"), "with what was chosen")
	assert_eq(copy.conscience, 3, "and the Alma it ended with")
	main.store.forget_ending()


func test_a_conversation_asking_for_the_end_and_a_fight_is_refused() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	var runner: SceneRunner = main.find_child("SceneRunner", true, false)
	runner.end_story()
	runner.fight([&"EnemySpawnGuard"])
	assert_push_error("only one can follow it")


func test_a_reset_forgets_an_end_asked_for() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	var runner: SceneRunner = main.find_child("SceneRunner", true, false)
	runner.end_story()
	runner.reset()
	runner.conversation_ended()
	await wait_physics_frames(3)
	assert_false(_end().is_open())
	assert_false(main.state.after_the_end)


# --- Continue and Begin again ---

func test_continue_after_the_end_shows_the_closing_screen_not_a_room() -> void:
	await _boot_with_title(_after_the_end())
	assert_true(_title().is_open())
	_title().continue_chosen.emit()
	await wait_until(func() -> bool: return _end().is_open(), 15.0)
	await wait_physics_frames(3)
	assert_true(_end().is_open())
	assert_false(_title().is_open())
	assert_null(main.room, "no room is entered")
	assert_true(_held())


func test_begin_again_offers_the_beginnings_and_one_starts_a_new_game() -> void:
	await _boot_with_title(_after_the_end())
	# The collapse went wrong in this tab before its end: a new game owes it nothing.
	var lock := main._scripts[Chapters.FRAGUA] as LastLock
	lock._collapse_failures = LastLock.COLLAPSE_TRIES
	_title().continue_chosen.emit()
	await wait_until(func() -> bool: return _end().is_open(), 15.0)
	var button: Button = _end().find_child("BeginAgainButton")
	assert_true(button.disabled, "no press at once")
	await wait_seconds(EndScreen.ANSWER_DELAY + 0.2)
	button.pressed.emit()
	await wait_physics_frames(3)
	assert_false(_end().is_open())
	assert_true(_title().is_open())
	assert_true(_title().is_offering_beginnings(), "the two beginnings, at once")
	await wait_seconds(TitleScreen.ANSWER_DELAY + 0.1)
	(_title().find_child("FraguaButton") as Button).pressed.emit()
	await wait_until(func() -> bool: return main.room != null, 15.0)
	await wait_physics_frames(3)
	assert_false(_title().is_open())
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_false(main.state.after_the_end, "a new game")
	assert_false(main.store.load_state().after_the_end)
	assert_false(_held())
	assert_eq(lock._collapse_failures, 0, "the collapse's failures forgotten with the game")


func test_escape_from_the_beginnings_goes_back_to_continue() -> void:
	await _boot_with_title(_after_the_end())
	_title().continue_chosen.emit()
	await wait_until(func() -> bool: return _end().is_open(), 15.0)
	await wait_seconds(EndScreen.ANSWER_DELAY + 0.2)
	(_end().find_child("BeginAgainButton") as Button).pressed.emit()
	await wait_physics_frames(3)
	Input.action_press("cancel")
	await wait_process_frames(2)
	Input.action_release("cancel")
	await wait_physics_frames(2)
	assert_false(_title().is_offering_beginnings())
	assert_true((_title().find_child("ContinueButton") as Button).visible, "the save still rests after the end")
	_title().continue_chosen.emit()
	await wait_until(func() -> bool: return _end().is_open(), 15.0)
	assert_true(_end().is_open())


func test_the_title_offers_both_beginnings_once_the_story_has_ended() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_the_end_%d.json" % randi()
	main.store.clear()
	main.store.forget_finished()
	main.store.record_finished(Chapters.STORY_END)
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)
	(_title().find_child("NewGameButton") as Button).pressed.emit()
	await wait_physics_frames(2)
	assert_true(_title().is_offering_beginnings())


func test_the_closing_screen_in_spanish() -> void:
	TranslationServer.set_locale("es")
	await _boot_with_title(_after_the_end())
	await wait_process_frames(2)
	assert_eq(_end().texts(), ["La primera parte de la historia ha concluido.", "Gracias por jugar.",
			"Tu partida está guardada: se conserva el final al que has llegado.", "Volver a empezar"] as Array[String])


func test_a_save_from_before_the_end_continues_into_its_room() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	await _boot_with_title(state)
	_title().continue_chosen.emit()
	await wait_until(func() -> bool: return main.room != null, 15.0)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"lock_test")
	assert_false(_end().is_open())
