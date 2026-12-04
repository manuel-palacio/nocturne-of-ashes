# tests/ui/test_story_card.gd
extends GutTest
## A card of the story: full-screen text on the dark, holding the world while it is open; it answers
## Enter, Space, Escape or a click only after its delay, its hint showing only then; translated; the
## page hidden behind it does not pause the game, and the key that closes it does nothing else.

## Texts that have their Spanish in the interface's catalogue already: the last lock's card.
const TITLE: String = "The Long Sleep."
const BODY: String = "Elena went out by the conduit with the casket shut, and Zahra after her. Under the stone, Álvar kept her name, and the city forgot the door."

var main: Main


func after_each() -> void:
	Story.finish(main)
	TranslationServer.set_locale("en")


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	main = Story.boot(self, state)
	await wait_physics_frames(3)


func _card() -> StoryCard:
	return main.hud.find_child("StoryCard") as StoryCard


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await wait_physics_frames(2)
	Input.action_release(action)
	await wait_physics_frames(2)


func _wait_for_answer() -> void:
	await wait_until(func() -> bool: return _card().accepts_answer(), StoryCard.ANSWER_DELAY + 1.0)


func test_the_card_covers_the_screen_in_the_dark_and_holds_the_world() -> void:
	await _boot()
	main.hud.show_story_card(TITLE, BODY)
	await wait_physics_frames(2)
	assert_true(main.hud.is_story_card_open())
	assert_eq(_card().text(), "\n".join([TITLE, BODY, StoryCard.HINT]))
	var dark := _card().find_child("Dark") as ColorRect
	assert_eq(dark.color.a, 1.0, "on the dark, not over the room")
	assert_eq(_card().get_global_rect().size, _card().get_viewport_rect().size)
	assert_eq(main.find_child("Units").process_mode, Node.PROCESS_MODE_DISABLED, "the world is held")
	assert_true(main.input.suspended)
	assert_eq(_card().focus_mode, Control.FOCUS_NONE)


func test_it_answers_only_after_its_delay() -> void:
	await _boot()
	main.hud.show_story_card(TITLE, BODY)
	await wait_physics_frames(2)
	assert_false(_card().is_hint_shown())
	await _tap(&"confirm")
	assert_true(main.hud.is_story_card_open(), "a key at once does not close it")
	await _wait_for_answer()
	assert_true(_card().is_hint_shown())
	await _tap(&"confirm")
	assert_false(main.hud.is_story_card_open())
	await wait_physics_frames(2)
	assert_eq(main.find_child("Units").process_mode, Node.PROCESS_MODE_INHERIT, "the world moves again")
	assert_false(main.input.suspended)
	assert_false(main.is_paused(), "the key that closed it does not pause")


## A key pressed in the very frame the delay runs out closes it: the frame that finds the delay over
## also reads the key (a slow frame can carry the moment past 2.5 s and the press together).
func test_a_key_in_the_frame_its_delay_ends_closes_it() -> void:
	await _boot()
	main.hud.show_story_card(TITLE, BODY)
	await wait_physics_frames(2)
	assert_false(_card().accepts_answer())
	# Its delay over by the clock, not yet seen to be by a frame.
	_card().set(&"_opened_at", Time.get_ticks_msec() - roundi(StoryCard.ANSWER_DELAY * 1000.0) - 100)
	Input.action_press(&"confirm")
	await wait_process_frames(1)
	Input.action_release(&"confirm")
	await wait_process_frames(1)
	assert_false(main.hud.is_story_card_open(), "closed by the key pressed as it began to answer")


func test_space_escape_and_a_click_close_it_too() -> void:
	await _boot()
	for close: Callable in [func() -> void: await _tap(&"pause"), func() -> void: await _tap(&"cancel"),
			func() -> void:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				_card()._gui_input(click)
				await wait_physics_frames(2)]:
		main.hud.show_story_card(TITLE, BODY)
		await _wait_for_answer()
		await close.call()
		assert_false(main.hud.is_story_card_open())
		assert_false(main.is_paused())


func test_the_page_hidden_behind_it_does_not_pause() -> void:
	await _boot()
	main.hud.show_story_card(TITLE, BODY)
	await wait_physics_frames(2)
	main.page_hidden()
	assert_false(main.is_paused())


func test_it_reads_in_spanish_and_follows_a_change_of_language() -> void:
	await _boot()
	main.hud.show_story_card(TITLE, BODY)
	await wait_physics_frames(2)
	TranslationServer.set_locale("es")
	await wait_physics_frames(2)
	assert_eq(_card().text(), "\n".join([
		TranslationServer.translate(TITLE), TranslationServer.translate(BODY),
		TranslationServer.translate(StoryCard.HINT)]))
	assert_ne(TranslationServer.translate(StoryCard.HINT), StoryCard.HINT)
	# Back in English here, so the panels the change of language rebuilds are freed within the test.
	TranslationServer.set_locale("en")
	await wait_physics_frames(3)


func test_a_room_change_puts_it_away() -> void:
	await _boot()
	main.hud.show_story_card(TITLE, BODY)
	await wait_physics_frames(2)
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_false(main.hud.is_story_card_open())
	assert_eq(main.find_child("Units").process_mode, Node.PROCESS_MODE_INHERIT)
	assert_false(main.input.suspended)
