# tests/core/test_prologue_saves.gd
extends GutTest
## Saves the published build wrote in the middle of the prologue (`tests/fixtures/saves/prologue/`,
## made by playing that build to each point) load and continue where they were: on the way to the gate
## after Elena's first line, with the way's fights before the party; and at the gate with the ambush
## under way, which plays its conversation again and ends the night in the Fragua.

const SAVES: String = "res://tests/fixtures/saves/prologue/"

var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	main = null


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


## The state the store reads from the saved file `name`, as a player's browser would hold it.
func _load(name: String) -> GameState:
	var store := SaveStore.new()
	store.path = "user://test_prologue_save_%d.json" % randi()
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
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)


## Whether the enemy that stood at `marker_name` stands, and whether it waits for the story.
func _stands(marker_name: StringName, staged: bool) -> void:
	var enemy: Unit = _encounter().enemy_named(marker_name)
	assert_not_null(enemy, "%s stands" % marker_name)
	if enemy == null:
		return
	assert_true(enemy.is_alive(), "%s lives" % marker_name)
	assert_eq(_encounter().is_staged(enemy), staged, "%s waits for the story: %s" % [marker_name, staged])


func test_on_the_way_after_her_first_line_the_way_goes_on() -> void:
	await _continue("way_after_the_letter.json")
	assert_eq(main.room.room_id, &"gate_way")
	assert_eq(main.state.entry, &"from_school")
	assert_eq(main.state.chapter, Chapters.QUARTER)
	assert_true(main.state.mortal and main.player.mortal, "still mortal")
	assert_eq(main.followers().size(), 1, "Elena follows")
	assert_false(main.is_talking(), "the meeting and her first line do not play again")
	for marker_name: StringName in [&"EnemySpawnLooter1", &"EnemySpawnLooter2"]:
		_stands(marker_name, false)
	for marker_name: StringName in [&"EnemySpawnLooter3", &"EnemySpawnLooter4", &"EnemySpawnLooter5", &"EnemySpawnForged1",
			&"EnemySpawnForged2", &"EnemySpawnMalakor", &"EnemySpawnBoy"]:
		_stands(marker_name, true)
	VaultFight.speed_up()
	var night := Night.new(main)
	night.next_fight = 2
	var why: String = await night.play(self, 300.0,
			func(n: Night) -> bool: return n.main.state.has_flag(&"gate_way_fought"))
	assert_eq(why, "done", "the way's fights are fought: fights %s, talked %s" % [night.fights, night.talked])
	assert_true(main.state.has_flag(&"elena_spoke_of_the_south"), "her second line came")


func test_with_the_ambush_under_way_the_gate_plays_again_and_the_night_ends() -> void:
	await _continue("ambush_under_way.json")
	assert_eq(main.room.room_id, &"gate_way")
	assert_eq(main.state.entry, &"gate")
	assert_true(main.is_talking(), "the gate's conversation plays again from its start")
	for marker_name: StringName in [&"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnMalakor", &"EnemySpawnBoy"]:
		_stands(marker_name, true)
	for marker_name: StringName in [&"EnemySpawnLooter1", &"EnemySpawnLooter2", &"EnemySpawnLooter3", &"EnemySpawnLooter4", &"EnemySpawnLooter5"]:
		assert_null(_encounter().enemy_named(marker_name), "%s: the way's fights are behind" % marker_name)
	VaultFight.speed_up()
	var night := Night.new(main, {"gate": 1})
	night.next_fight = Night.FIGHTS.size()
	var why: String = await night.play(self, 300.0, func(_n: Night) -> bool: return false)
	assert_eq(why, "left", "the night ends: talked %s" % [night.talked])
	await wait_physics_frames(5)
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_eq(main.room.room_id, &"haven")
	assert_false(main.state.mortal)
	assert_true(main.state.has_flag(&"boy_at_gate"))
	assert_false(main.state.has_flag(&"told_elena_to_run"))
	assert_eq(main.state.conscience, 8)


## A flag a published build wrote that names a street's marker by its old number (a fight a
## conversation woke) is read under the marker's name now: that fight is on again.
func test_a_flag_naming_an_old_marker_keeps_working() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVES + "way_after_the_letter.json"))
	(data["flags"] as Array).append("gate_way_woken_EnemySpawn3")
	(data["flags"] as Array).append("quarter_street_woken_EnemySpawn4")
	var state: GameState = GameState.from_dict(data)
	assert_true(state.has_flag(&"gate_way_woken_EnemySpawnLooter3"))
	assert_true(state.has_flag(&"quarter_street_woken_EnemySpawnBoy"))
	assert_false(state.has_flag(&"gate_way_woken_EnemySpawn3"))
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	_stands(&"EnemySpawnLooter3", false)
	_stands(&"EnemySpawnLooter4", true)
