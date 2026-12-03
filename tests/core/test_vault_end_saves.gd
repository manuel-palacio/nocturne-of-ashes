# tests/core/test_vault_end_saves.gd
extends GutTest
## Saves the published build wrote at the end of the Fragua as it stood before the descent
## (`tests/fixtures/saves/vault_end/`, made by playing that build from New game through the night,
## the haven and the vault): in the vault with its fight begun, at the closing card (the vault cleared,
## the card not yet closed), and after it. Each loads and continues where it was. They were made from
## commit 42d411c, which differs from the deployed 79831ca only by a chore that touches no save code
## (a scene runner's walk, the gate's wait and a doc line).

const SAVES: String = "res://tests/fixtures/saves/vault_end/"

var main: Main


func after_each() -> void:
	Story.finish(main)


## The state the store reads from the saved file `name`, as a player's browser would hold it.
func _load(name: String) -> GameState:
	var store := SaveStore.new()
	store.path = "user://test_vault_end_save_%d.json" % randi()
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(SAVES + name))
	file.close()
	var state: GameState = store.load_state()
	store.clear()
	return state


func _continue(name: String) -> void:
	var state: GameState = _load(name)
	assert_not_null(state, name)
	main = Story.boot(self, state)
	await wait_physics_frames(5)


func test_mid_vault_continues_at_the_vaults_door_with_its_guard_standing() -> void:
	await _continue("mid_vault.json")
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.state.entry, &"from_haven")
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_eq(main.party.size(), 3)
	assert_false(main.is_cleared())
	assert_eq(main.enemies_alive(), main.enemies.size())
	assert_false(main.is_closing_open())


func test_at_the_closing_card_the_vault_is_quiet() -> void:
	await _continue("at_the_closing_card.json")
	assert_eq(main.room.room_id, &"vault")
	assert_true(main.is_cleared())
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_false(main.state.has_flag(Main.REST_SHOWN_FLAG), "the card was not yet closed")


## A returning player is told where the story goes on: on entering the cleared first hall while
## Gonzalo's word at the stair's foot has not been said, a notice says a stair leads down beyond the
## west door; once each visit, and not once the word has been said.
func test_at_the_closing_card_a_notice_points_to_the_stair_down() -> void:
	await _continue("at_the_closing_card.json")
	assert_eq(main.hud.notice(), "A stair leads down beyond the west door.")
	main.hud.show_notice("")
	await wait_physics_frames(2)
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), "A stair leads down beyond the west door.", "again on the next visit")
	main.state.set_flag(CaveDescent.STAIR_SPOKEN)
	main.checkpoint()
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_ne(main.hud.notice(), "A stair leads down beyond the west door.", "not once the stair's word is said")


func test_after_the_closing_card_the_vault_is_quiet() -> void:
	await _continue("after_the_closing_card.json")
	assert_eq(main.room.room_id, &"vault")
	assert_true(main.is_cleared())
	assert_true(main.state.has_flag(Main.REST_SHOWN_FLAG))


func _west_door() -> Door:
	return main.room.get_node("WestDoor") as Door


## The way down: from the quiet first hall its west door is the stair down, to the gallery below, and
## on from there to the hall of the locks, whose last door opens from within: the story rests nowhere on
## the way, and goes on through the door into the first lock, where a reload comes back.
func _goes_down_to_the_card() -> void:
	assert_false(main.is_closing_open(), "the first hall rests no more")
	assert_eq(_west_door().shown_name(), "The stair down")
	_west_door().use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"flooded_gallery")
	assert_eq(main.state.entry, &"from_vault")
	assert_eq(main.party.size(), 3, "the whole party goes down")
	assert_false(main.is_closing_open(), "the story goes on below")
	await CaveWay.from_the_gallery_to_the_last_door(self, main)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "through the last door, opened from within")
	assert_false(main.is_closing_open(), "no card at the last door now")
	assert_true(main.state.has_flag(CaveDescent.LAST_DOOR_OPEN))
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "and a reload comes back there")
	assert_false(main.is_closing_open(), "never")


func test_at_the_closing_card_the_stair_leads_down() -> void:
	await _continue("at_the_closing_card.json")
	await _goes_down_to_the_card()


func test_after_the_closing_card_the_stair_leads_down() -> void:
	await _continue("after_the_closing_card.json")
	await _goes_down_to_the_card()


func test_mid_vault_the_west_door_is_still_the_retreat() -> void:
	await _continue("mid_vault.json")
	assert_eq(_west_door().shown_name(), "The west door")
	_west_door().use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.state.entry, &"from_vault")
