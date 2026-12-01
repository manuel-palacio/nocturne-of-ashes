# tests/story/test_chapters.gd
extends GutTest
## Where a new game starts: at the first chapter, the burning quarter, in its street, mortal, on the
## night's opening card. Finishing the prologue wakes Álvar in the Fragua, turned, with the Alma the
## state carries, and is recorded beside the save, outliving a new game; with storage refused the
## record is simply absent.

const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")

var main: Main
var _stores: Array[SaveStore] = []


func after_each() -> void:
	Story.finish(main)
	for store: SaveStore in _stores:
		store.forget_finished()
	_stores.clear()


func test_a_new_game_begins_in_the_burning_quarter_mortal_on_its_card() -> void:
	main = Story.boot(self, null, true)
	await wait_physics_frames(3)
	var begun: Array[StringName] = []
	main.chapter_begun.connect(func(chapter: StringName) -> void: begun.append(chapter))
	main.new_game()
	await wait_physics_frames(5)
	assert_eq(begun, [Chapters.QUARTER] as Array[StringName])
	assert_eq(main.room.room_id, &"quarter_street")
	assert_eq(main.state.chapter, Chapters.QUARTER)
	assert_true(main.state.mortal)
	assert_true(main.player.mortal)
	assert_eq(main.player.stats.blood, 0)
	assert_eq(main.state.conscience, GameState.CONSCIENCE_START)
	assert_true(main.is_talking(), "the night begins")
	assert_true(main.hud.is_story_card_open(), "on its card")
	assert_false(main.store.has_finished(Chapters.PROLOGUE), "not yet played")
	assert_eq(main.store.load_state().chapter, Chapters.QUARTER)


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


## Each chapter says which script it has, if any, and which rooms are warmed behind the title for it:
## the street a new game begins in first.
func test_each_chapter_names_its_script_and_the_rooms_it_warms() -> void:
	var script: ChapterScript = Chapters.script_for(Chapters.QUARTER)
	assert_true(script is QuarterNight, "the night's script")
	script.free()
	assert_null(Chapters.script_for(Chapters.FRAGUA), "the Fragua has none")
	assert_eq(Chapters.warmed_rooms(), [&"quarter_street", &"gate_way", &"haven", &"vault"] as Array[StringName])
	for room_id: StringName in Chapters.warmed_rooms():
		assert_true(Main.ROOMS.has(room_id), "%s is a room" % room_id)


## `Main` makes the script of each chapter that has one, and only that chapter's script hears of its
## rooms; a chapter without one plays by its rooms alone.
func test_main_runs_the_script_of_the_chapter_it_is_in() -> void:
	main = Story.boot(self, Chapters.beginning(Chapters.FRAGUA))
	await wait_physics_frames(3)
	var scripts: Array[Node] = main.get_children().filter(func(n: Node) -> bool: return n is ChapterScript)
	assert_eq(scripts.size(), 1, "one script, the night's")
	assert_eq((scripts[0] as ChapterScript).chapter, Chapters.QUARTER)
	assert_eq(main.room.room_id, &"haven", "the Fragua plays without one")
	assert_false(main.is_talking())


## A fall restarts the prologue's streets whole, a property of the room: not of the Fragua's rooms.
func test_a_fall_restarts_the_streets_whole_and_no_other_room() -> void:
	for room_id: StringName in Main.ROOMS:
		var room: Room = (Main.ROOMS[room_id] as PackedScene).instantiate()
		assert_eq(room.fall_restarts_whole, room_id in [&"quarter_street", &"gate_way"], String(room_id))
		room.free()


## `Main` holds no chapter by name: what a chapter does is its script's and its rooms'.
func test_main_names_no_chapter() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/main.gd")
	for name: String in ["QuarterNight", "Chapters.QUARTER", "Chapters.FRAGUA"]:
		assert_false(source.contains(name), "main.gd names %s" % name)
