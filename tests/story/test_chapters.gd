# tests/story/test_chapters.gd
extends GutTest
## Where a new game starts: at the first chapter, the burning quarter, which is not written yet and
## hands straight over to the Fragua, so a new game still opens on the waking, not mortal, with the
## Alma the state carries. Finishing the prologue is recorded beside the save, outliving a new game;
## with storage refused the record is simply absent.

const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")

var main: Main
var _stores: Array[SaveStore] = []


func after_each() -> void:
	Story.finish(main)
	for store: SaveStore in _stores:
		store.forget_finished()
	_stores.clear()


func test_a_new_game_begins_at_the_first_chapter_and_wakes_in_the_fragua() -> void:
	main = Story.boot(self, null, true)
	await wait_physics_frames(3)
	var begun: Array[StringName] = []
	main.chapter_begun.connect(func(chapter: StringName) -> void: begun.append(chapter))
	main.new_game()
	await wait_physics_frames(5)
	assert_eq(begun, [Chapters.QUARTER, Chapters.FRAGUA] as Array[StringName])
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_false(main.state.mortal)
	assert_false(main.player.mortal)
	assert_eq(main.player.stats.blood, 60)
	assert_eq(main.state.conscience, GameState.CONSCIENCE_START)
	assert_true(main.is_talking(), "the waking plays")
	assert_false(main.store.has_finished(Chapters.PROLOGUE), "the stub does not count as played")
	assert_eq(main.store.load_state().chapter, Chapters.FRAGUA)


func test_a_new_game_in_the_fragua_begins_there() -> void:
	main = Story.boot(self, null, true)
	await wait_physics_frames(3)
	var begun: Array[StringName] = []
	main.chapter_begun.connect(func(chapter: StringName) -> void: begun.append(chapter))
	main.new_game(Chapters.FRAGUA)
	await wait_physics_frames(3)
	assert_eq(begun, [Chapters.FRAGUA] as Array[StringName])
	assert_eq(main.room.room_id, &"haven")


## A night that left Álvar at 8 wakes him at 8: the Alma on waking is the state's.
func test_finishing_the_prologue_wakes_with_the_alma_it_left_and_records_it() -> void:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	state.room = &"stage"
	state.change_conscience(1)
	main = Story.boot(self, state, true, {&"stage": STAGE})
	await wait_physics_frames(3)
	assert_true(main.player.mortal)
	main.finish_chapter()
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_eq(main.state.conscience, 8)
	assert_false(main.player.mortal)
	assert_eq(main.player.stats.blood, 60)
	assert_true(main.is_talking(), "the waking plays")
	assert_true(main.store.has_finished(Chapters.PROLOGUE))
	main.new_game()
	await wait_physics_frames(3)
	assert_true(main.store.has_finished(Chapters.PROLOGUE), "a new game keeps the record")


func test_the_record_lives_beside_the_save_and_outlives_clearing_it() -> void:
	var store := _store("user://test_record_%d.json" % randi())
	assert_false(store.has_finished(Chapters.PROLOGUE))
	assert_true(store.record_finished(Chapters.PROLOGUE))
	assert_true(store.record_finished(Chapters.PROLOGUE), "twice is once")
	store.save(GameState.new_game())
	store.clear()
	assert_false(store.has_save())
	var again := _store(store.path)
	assert_true(again.has_finished(Chapters.PROLOGUE))
	assert_false(again.has_finished(Chapters.FRAGUA))
	assert_ne(store.finished_path(), store.path)


func test_with_storage_refused_the_record_is_absent() -> void:
	var store := _store("user://no_such_folder_%d/save.json" % randi())
	assert_false(store.record_finished(Chapters.PROLOGUE))
	assert_false(store.has_finished(Chapters.PROLOGUE))


func test_an_unreadable_record_counts_as_none() -> void:
	var store := _store("user://test_record_%d.json" % randi())
	var file := FileAccess.open(store.finished_path(), FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	assert_false(store.has_finished(Chapters.PROLOGUE))
	assert_true(store.record_finished(Chapters.PROLOGUE))
	assert_true(store.has_finished(Chapters.PROLOGUE))


func _store(path: String) -> SaveStore:
	var store := SaveStore.new()
	store.path = path
	_stores.append(store)
	return store
