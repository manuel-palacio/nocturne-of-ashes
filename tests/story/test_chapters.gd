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
	store.save(GameState.fragua_beginning())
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
	var fragua: ChapterScript = Chapters.script_for(Chapters.FRAGUA)
	assert_true(fragua is CaveDescent, "the Fragua's, for the rooms below the first hall")
	fragua.free()
	assert_eq(Chapters.warmed_rooms(), [&"quarter_street", &"gate_way", &"haven", &"vault", &"flooded_gallery", &"hall_of_locks", &"first_lock"] as Array[StringName])
	for room_id: StringName in Chapters.warmed_rooms():
		assert_true(Main.ROOMS.has(room_id), "%s is a room" % room_id)


## `Main` makes the script of each chapter that has one, and only that chapter's script hears of its
## rooms; rooms a script does not own play by themselves.
func test_main_runs_the_script_of_the_chapter_it_is_in() -> void:
	main = Story.boot(self, Chapters.beginning(Chapters.FRAGUA))
	await wait_physics_frames(3)
	var scripts: Array[Node] = main.get_children().filter(func(n: Node) -> bool: return n is ChapterScript)
	assert_eq(scripts.size(), 2, "one for each chapter: the night's and the Fragua's")
	assert_eq((scripts[0] as ChapterScript).chapter, Chapters.QUARTER)
	assert_eq((scripts[1] as ChapterScript).chapter, Chapters.FRAGUA)
	assert_eq(main.room.room_id, &"haven")
	assert_false((scripts[1] as ChapterScript).owns(&"haven"), "the haven plays by itself")
	assert_false(main.is_talking())


## A fall restarts the prologue's streets whole, a property of the room: not of the Fragua's rooms.
func test_a_fall_restarts_the_streets_whole_and_no_other_room() -> void:
	for room_id: StringName in Main.ROOMS:
		var room: Room = Main.room_scene(room_id).instantiate()
		assert_eq(room.fall_restarts_whole, room_id in [&"quarter_street", &"gate_way"], String(room_id))
		room.free()


## `Main` holds no chapter by name: what a chapter does is its script's and its rooms'.
func test_main_names_no_chapter() -> void:
	var source: String = FileAccess.get_file_as_string("res://src/main.gd")
	for name: String in ["QuarterNight", "Chapters.QUARTER", "Chapters.FRAGUA"]:
		assert_false(source.contains(name), "main.gd names %s" % name)


## With no checkpoint and no save, a reload begins where a new game begins: the burning quarter.
func test_a_reload_with_nothing_saved_begins_where_a_new_game_begins() -> void:
	main = Story.boot(self, Chapters.beginning(Chapters.FRAGUA))
	await wait_physics_frames(3)
	main.store.clear()
	main.set("_last_checkpoint", {})
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"quarter_street")
	assert_eq(main.state.chapter, Chapters.QUARTER)
	assert_true(main.state.mortal and main.player.mortal, "mortal, as a new game")


## A state whose room is gone begins at the start of its chapter, with a warning: the prologue's where a
## new game begins, the Fragua's at the haven, never a mortal in the Fragua or a turned Álvar in the night.
func test_a_state_whose_room_is_gone_begins_at_the_start_of_its_chapter() -> void:
	for chapter: StringName in [Chapters.QUARTER, Chapters.FRAGUA]:
		var state: GameState = Chapters.beginning(chapter)
		state.room = &"a_room_long_gone"
		state.entry = &"nowhere"
		main = Story.boot(self, state)
		await wait_physics_frames(3)
		assert_eq(main.room.room_id, Chapters.STARTS[chapter][0], String(chapter))
		assert_eq(main.state.entry, Chapters.STARTS[chapter][1], String(chapter))
		assert_eq(main.state.chapter, chapter)
		assert_eq(main.player.mortal, chapter == Chapters.QUARTER, String(chapter))
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)


## A chapter script that records the rooms it is told of.
class Recorder extends ChapterScript:
	var entered: Array[StringName] = []
	var ticked: Array[StringName] = []

	func begin_room(room_entered: Room, _state_now: GameState) -> void:
		entered.append(room_entered.room_id)

	func tick(_state_now: GameState, room_now: Room, _delta: float) -> void:
		ticked.append(room_now.room_id)

	func _playing() -> GameState:
		return Chapters.beginning(chapter)


## Every script `Chapters.SCRIPTS` names loads, is a chapter script, and owns rooms that exist.
func test_every_chapter_script_named_loads_and_owns_rooms_that_exist() -> void:
	for chapter: StringName in Chapters.SCRIPTS:
		assert_true(Chapters.has(chapter), "%s is a chapter" % chapter)
		var script: Variant = load(Chapters.SCRIPTS[chapter])
		assert_true(script is GDScript, "%s loads" % chapter)
		var made: ChapterScript = Chapters.script_for(chapter)
		assert_not_null(made, "%s makes a chapter script" % chapter)
		if made != null:
			for room_id: StringName in made.rooms:
				assert_true(Main.ROOMS.has(room_id), "%s's script owns %s, which is a room" % [chapter, room_id])
			made.free()


## A script owns the rooms it lists, or every room when it lists none.
func test_a_script_owns_the_rooms_it_lists_or_all_when_it_lists_none() -> void:
	var script := Recorder.new()
	assert_true(script.owns(&"vault") and script.owns(&"haven"), "none listed: all")
	script.rooms = [&"vault"]
	assert_true(script.owns(&"vault"), "a listed room")
	assert_false(script.owns(&"haven"), "an unlisted one")
	script.free()


## A script is ticked only in the rooms it owns.
func test_a_script_is_ticked_only_in_its_rooms() -> void:
	var script := Recorder.new()
	script.chapter = Chapters.FRAGUA
	script.rooms = [&"vault"]
	var room := Room.new()
	script._room = func() -> Room: return room
	script._state = func() -> GameState: return null
	script._party = autofree(Party.new())
	add_child_autofree(script)
	add_child_autofree(room)
	room.room_id = &"haven"
	await wait_physics_frames(2)
	assert_eq(script.ticked, [] as Array[StringName], "not in the haven")
	room.room_id = &"vault"
	await wait_physics_frames(2)
	assert_false(script.ticked.is_empty(), "in the vault")
	for ticked: StringName in script.ticked:
		assert_eq(ticked, &"vault")


## `Main` tells a script of the rooms it owns being entered, and of no others.
func test_main_tells_a_script_only_of_its_rooms() -> void:
	main = Story.boot(self, Night.beginning([&"night_begun"]))
	await wait_physics_frames(3)
	var real: ChapterScript = main._scripts[Chapters.QUARTER]
	var recorder := Recorder.new()
	recorder.rooms = [&"gate_way"]
	main._scripts[Chapters.QUARTER] = recorder
	main.enter_room(&"gate_way", &"from_school")
	await wait_physics_frames(3)
	assert_eq(recorder.entered, [&"gate_way"] as Array[StringName], "told of the gate's way")
	main.enter_room(&"quarter_street", &"from_gate")
	await wait_physics_frames(3)
	assert_eq(recorder.entered, [&"gate_way"] as Array[StringName], "not told of the street")
	main._scripts[Chapters.QUARTER] = real
	recorder.free()
