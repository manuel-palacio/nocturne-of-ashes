class_name Story
extends RefCounted
## Test helper: boots the story game with a throwaway save file.

const GAME: PackedScene = preload("res://scenes/game.tscn")


## Adds the story game to `test`, starting from `state` (a new game when null), with no title screen.
## The opening conversation of a new game plays only when `opening` is true. `rooms` adds rooms (test
## rooms from `tests/fixtures/`) to those `Main` can enter, by their `Room.room_id`.
static func boot(test: GutTest, state: GameState = null, opening: bool = false,
		rooms: Dictionary = {}) -> Main:
	var main: Main = GAME.instantiate()
	main.rooms.merge(rooms)
	main.store = SaveStore.new()
	main.store.path = "user://test_story_%d.json" % randi()
	main.store.clear()
	main.state = state if state != null else GameState.fragua_beginning()
	main.show_title = false
	main.opening_enabled = opening
	test.add_child_autofree(main)
	return main


## Removes the save of `main`, a `Main` or a freed instance or null (as `after_each` may pass).
static func finish(main: Variant) -> void:
	if is_instance_valid(main) and (main as Main).store != null:
		main.store.clear()
		main.store.forget_finished()
		main.store.forget_ending()
		main.store.forget_sound()
