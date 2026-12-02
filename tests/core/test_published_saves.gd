# tests/core/test_published_saves.gd
extends GutTest
## Saves written by the published build (`tests/fixtures/saves/`, made by playing that build to each
## point) still load and continue where they were: in the Fragua, with Zahra; at the vault's door with
## its guard standing; in the quiet vault, from which a stair leads down now. They never see the prologue and are not mortal.

const SAVES: String = "res://tests/fixtures/saves/"

var main: Main


func after_each() -> void:
	Story.finish(main)


## The state the store reads from the published save `name`, as a player's browser would hold it.
func _load(name: String) -> GameState:
	var store := SaveStore.new()
	store.path = "user://test_published_%d.json" % randi()
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string(SAVES + name))
	file.close()
	var state: GameState = store.load_state()
	store.clear()
	return state


func _continue(name: String) -> void:
	var state: GameState = _load(name)
	assert_not_null(state, name)
	main = Story.boot(self, state, true)
	await wait_physics_frames(5)


func test_mid_fragua_continues_in_the_fragua_with_zahra() -> void:
	await _continue("mid_fragua.json")
	assert_eq(main.room.room_id, &"haven")
	assert_false(main.is_talking(), "the waking does not play again")
	assert_eq(main.party.map(func(u: Unit) -> StringName: return u.member_id), [&"alvar", &"zahra"])
	assert_eq(main.player.stats.blood, 60)
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_false(main.state.mortal)
	assert_false(main.player.mortal)
	assert_eq(main.hud.gift_buttons().size(), 2)


func test_the_vault_uncleared_continues_at_its_door() -> void:
	await _continue("vault_uncleared.json")
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.state.entry, &"from_haven")
	assert_eq(main.party.size(), 3)
	assert_eq(main.enemies_alive(), main.enemies.size())
	assert_gt(main.enemies_alive(), 0)
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_false(main.state.mortal)


func test_the_vault_cleared_continues_quiet() -> void:
	await _continue("vault_cleared.json")
	assert_eq(main.room.room_id, &"vault")
	assert_true(main.is_cleared())
	assert_false(main.is_closing_open(), "the first hall rests no more")
	assert_eq((main.room.get_node("WestDoor") as Door).shown_name(), "The stair down", "a stair leads on")
	assert_false(main.state.mortal)


func test_a_published_save_written_again_keeps_its_version() -> void:
	var state: GameState = _load("vault_cleared.json")
	assert_eq(state.to_dict()["version"], 1)
