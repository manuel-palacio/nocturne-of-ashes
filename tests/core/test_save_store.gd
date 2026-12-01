extends GutTest

var store: SaveStore

func before_each() -> void:
	store = SaveStore.new()
	store.path = "user://test_save_%d.json" % randi()
	store.clear()

func after_each() -> void:
	store.clear()

func _write(text: String) -> void:
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func test_no_file_means_no_save() -> void:
	assert_false(store.has_save())
	assert_null(store.load_state())

func test_save_then_load() -> void:
	var state := GameState.fragua_beginning()
	state.change_conscience(-2)
	state.join(&"zahra")
	assert_true(store.save(state))
	assert_true(store.has_save())
	var back: GameState = store.load_state()
	assert_eq(back.to_dict(), state.to_dict())

func test_saving_again_replaces_the_save() -> void:
	var state := GameState.fragua_beginning()
	store.save(state)
	state.set_flag(&"met_malakor")
	store.save(state)
	assert_true(store.load_state().has_flag(&"met_malakor"))

func test_clear_removes_it() -> void:
	store.save(GameState.fragua_beginning())
	store.clear()
	assert_false(store.has_save())
	store.clear()  # clearing nothing is fine

func test_an_empty_file_is_unusable() -> void:
	_write("")
	assert_null(store.load_state())
	assert_push_warning("save")
	assert_false(store.has_save())

func test_a_file_that_is_not_json_is_unusable() -> void:
	_write("{ not json")
	assert_null(store.load_state())
	assert_push_warning("save")

func test_json_of_the_wrong_shape_is_unusable() -> void:
	_write("[1, 2, 3]")
	assert_null(store.load_state())
	assert_push_warning("save")

func test_a_save_from_another_version_is_unusable() -> void:
	var data: Dictionary = GameState.fragua_beginning().to_dict()
	data["version"] = GameState.VERSION + 1
	_write(JSON.stringify(data))
	assert_null(store.load_state())
	assert_push_warning("save")

func test_saving_leaves_no_temporary_file() -> void:
	assert_true(store.save(GameState.fragua_beginning()))
	assert_false(FileAccess.file_exists(store.path + SaveStore.TEMP_SUFFIX))
	assert_true(store.has_save())

func test_a_failed_write_keeps_the_old_save() -> void:
	var state := GameState.fragua_beginning()
	store.save(state)
	var temp: String = store.path + SaveStore.TEMP_SUFFIX
	DirAccess.make_dir_absolute(temp)  # a directory where the temporary file goes cannot be written
	state.set_flag(&"met_malakor")
	assert_false(store.save(state))
	DirAccess.remove_absolute(temp)
	assert_false(store.load_state().has_flag(&"met_malakor"))

func test_clear_removes_a_leftover_temporary_file() -> void:
	var temp: String = store.path + SaveStore.TEMP_SUFFIX
	var file := FileAccess.open(temp, FileAccess.WRITE)
	file.store_string("{ half a sa")
	file.close()
	store.clear()
	assert_false(FileAccess.file_exists(temp))
