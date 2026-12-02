# tests/story/test_scripted_fight.gd
extends GutTest
## Fights a conversation starts, in the stage room. A plain one wakes the staged enemies, who come for
## the party and can be beaten. A scripted one cannot be won or lost: no enemy goes under a tenth of
## its health, Álvar never under 1; it ends by rule, once he is under a tenth or its time is up, with
## no fall prompt, no reload and nobody dead, and the scene goes on with the conversation it names.
## A reload in the middle of it forgets it.

const SCENE := preload("res://tests/fixtures/test_scene.dialogue")
const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")

var main: Main


func before_each() -> void:
	# On game time, faster than the clock (`VaultFight.speed_up()`): every wait here is of game
	# seconds, each physics tick still a sixtieth of one.
	VaultFight.speed_up()


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	main = Story.boot(self, state, false, {&"stage": STAGE})
	await wait_physics_frames(5)


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


func _ambushers() -> Array[Unit]:
	return [_encounter().enemy_named(&"EnemySpawnAmbush1"), _encounter().enemy_named(&"EnemySpawnAmbush2")]


## Plays the conversation at `cue` to its end.
func _play(cue: String) -> void:
	main.talk(SCENE, cue)
	await wait_physics_frames(2)
	var guard: int = 0
	while main.is_talking() and guard < 20:
		guard += 1
		main.dialogue.advance()
		await wait_physics_frames(2)
	await wait_physics_frames(2)


func test_staged_enemies_stand_as_scenery_until_woken() -> void:
	await _boot()
	for enemy: Unit in _ambushers():
		assert_true(_encounter().is_staged(enemy))
		assert_false(enemy.is_in_group(&"units"), "no brain sees them")
		assert_eq(enemy.collision_layer, 0, "no click finds them")
	main.player.global_position = _ambushers()[0].global_position + Vector3(-2, 0, 0)
	await wait_seconds(1.0)
	assert_false(main.fight_is_on(), "they do not come for him")
	assert_false(_encounter().is_cleared(), "the room is not quiet while they stand")
	assert_eq(main.hud.notice(), "", "no hint of a fight that has not begun")
	assert_false(main.hud.fight_marks().is_fight_on(), "no reading aids for scenery")
	await _play("fight")
	await wait_physics_frames(5)
	assert_eq(main.hud.notice(), Hints.TEXTS[&"pause"], "once woken, the fight is taught")


func test_a_plain_fight_wakes_them_and_they_can_be_beaten() -> void:
	await _boot()
	await _play("fight")
	await wait_seconds(0.6)
	for enemy: Unit in _ambushers():
		assert_false(_encounter().is_staged(enemy))
		assert_true(enemy.is_in_group(&"units"))
		assert_eq(enemy.attack_target(), main.player, "they come for him at once, from across the room")
	for enemy: Unit in _ambushers():
		enemy.take_hit(Arena.LETHAL, main.player)
	await wait_physics_frames(3)
	assert_true(main.is_cleared())


func test_a_scripted_fight_cannot_be_won_or_lost_and_ends_once_he_is_down() -> void:
	await _boot()
	var fallen_shown: Array[bool] = [false]
	var rooms_started: Array[int] = [0]
	main.room_started.connect(func() -> void: rooms_started[0] += 1)
	await _play("ambush")
	var started: int = Time.get_ticks_msec()
	assert_true(_encounter().is_scripted_fight_on())
	await wait_seconds(0.8)
	for enemy: Unit in _ambushers():
		enemy.take_hit(Arena.LETHAL, main.player)
		assert_true(enemy.is_alive(), "his blows barely mark them")
		assert_eq(enemy.stats.health, ceili(enemy.stats.max_health * Encounter.SCRIPTED_FLOOR))
	main.player.take_hit(Arena.LETHAL)
	assert_true(main.player.is_alive(), "he cannot die in it")
	assert_eq(main.player.stats.health, 1)
	while _encounter().is_scripted_fight_on() and Time.get_ticks_msec() - started < 10000:
		fallen_shown[0] = fallen_shown[0] or main.hud.is_fallen_shown()
		await wait_physics_frames(2)
	assert_false(fallen_shown[0], "no fall prompt")
	await wait_physics_frames(3)
	assert_true(main.is_talking(), "the scene goes on")
	assert_true(main.state.has_flag(&"after"))
	assert_eq(rooms_started[0], 0, "no reload")
	for enemy: Unit in _ambushers():
		assert_true(enemy.is_alive(), "nobody dead")
	assert_true(main.player.is_alive())


func test_a_scripted_fight_ends_by_time_when_he_holds() -> void:
	# On the clock: it reads time, or drawn frames, as a player has them.
	VaultFight.slow_down()
	await _boot()
	main.player.stats.max_health = 100000
	main.player.stats.heal(100000)
	await _play("ambush")
	var started: int = Time.get_ticks_msec()
	await wait_until(func() -> bool: return main.state.has_flag(&"after"), 8.0)
	var took: int = Time.get_ticks_msec() - started
	assert_between(took, 3500, 5500, "it lasts its four seconds")
	assert_gt(main.player.stats.health * 10, main.player.stats.max_health)


func test_a_scripted_fight_ends_once_he_is_under_a_tenth() -> void:
	await _boot()
	await _play("ambush_long")
	await wait_seconds(0.5)
	assert_false(main.state.has_flag(&"after"))
	main.player.take_hit(main.player.stats.health - main.player.stats.max_health / 10 + 1)
	await wait_physics_frames(5)
	assert_true(main.state.has_flag(&"after"), "the scene takes over at once")
	assert_false(main.fight_is_on(), "they stand down")
	for enemy: Unit in _ambushers():
		assert_null(enemy.attack_target())


func test_the_time_of_a_scripted_fight_waits_while_the_world_is_paused() -> void:
	await _boot()
	main.player.stats.max_health = 100000
	main.player.stats.heal(100000)
	await _play("ambush")
	main.set_paused(true)
	await wait_seconds(5.0)
	assert_false(main.state.has_flag(&"after"), "no time passes in the pause")
	main.set_paused(false)
	await wait_until(func() -> bool: return main.state.has_flag(&"after"), 6.0)
	assert_true(main.state.has_flag(&"after"))


func test_a_reload_mid_fight_plays_its_staging_conversation_again() -> void:
	await _boot()
	await _play("ambush")
	await wait_seconds(1.0)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_false(_encounter().is_scripted_fight_on())
	for enemy: Unit in _ambushers():
		assert_true(_encounter().is_staged(enemy), "they stand again as at the start")
	await wait_seconds(4.5)
	assert_false(main.state.has_flag(&"after"), "the old fight's sequel never comes")
	assert_eq(main.dialogue.line_text(), "You cannot win this.", "its conversation waits to be played again")


# --- The fights a conversation starts are part of the saved state ---

func _fall_and_rise() -> void:
	main.player.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_true(main.hud.is_fallen_shown())
	await wait_until(func() -> bool: return main.hud.is_fallen_answerable(), Hud.FALLEN_DELAY + 1.0)
	main.reload_checkpoint()
	await wait_physics_frames(5)


## The trigger is a plain talk, which does not play again: a fall in its fight still finds it on.
func test_a_fall_in_a_fight_a_conversation_started_restarts_the_room_with_the_fight_on() -> void:
	await _boot()
	await _play("fight")
	await wait_seconds(0.5)
	assert_true(main.fight_is_on())
	await _fall_and_rise()
	assert_true(main.player.is_alive())
	for enemy: Unit in _ambushers():
		assert_false(_encounter().is_staged(enemy), "the fight is on again")
		assert_true(enemy.is_in_group(&"units"))
	await wait_seconds(0.6)
	assert_true(main.fight_is_on())
	for enemy: Unit in _ambushers():
		enemy.take_hit(Arena.LETHAL, main.player)
	await wait_physics_frames(3)
	assert_true(main.is_cleared(), "and it can be won")


func test_the_fight_is_on_after_a_page_reload_too() -> void:
	await _boot()
	await _play("fight")
	var saved: GameState = main.store.load_state()
	Story.finish(main)
	main.queue_free()
	main = Story.boot(self, saved, false, {&"stage": STAGE})
	await wait_physics_frames(5)
	for enemy: Unit in _ambushers():
		assert_false(_encounter().is_staged(enemy))


## Reloads at `seconds` into the scripted fight (0: as the conversation ends) and checks the game is
## back at the start of the conversation that staged it, which can then be played through once.
func _reload_into_the_ambush(seconds: float, page: bool) -> void:
	await _boot()
	var conscience: int = main.state.conscience
	await _play("ambush")
	if seconds > 0.0:
		await wait_seconds(seconds)
	if page:
		var saved: GameState = main.store.load_state()
		Story.finish(main)
		main.queue_free()
		main = Story.boot(self, saved, false, {&"stage": STAGE})
		await wait_physics_frames(5)
	else:
		main.reload_checkpoint()
		await wait_physics_frames(5)
	assert_false(_encounter().is_scripted_fight_on())
	assert_true(main.is_talking(), "the staging conversation plays again")
	assert_eq(main.dialogue.line_text(), "You cannot win this.")
	for enemy: Unit in _ambushers():
		assert_true(_encounter().is_staged(enemy))
	main.player.stats.max_health = 100000
	main.player.stats.heal(100000)
	main.dialogue.advance()
	await wait_physics_frames(3)
	await wait_until(func() -> bool: return main.state.has_flag(&"after"), 8.0)
	while main.is_talking():
		main.dialogue.advance()
		await wait_physics_frames(2)
	assert_eq(main.state.conscience, conscience + 1, "the sequel ran once")
	assert_true(main.state.replay.is_empty())
	assert_true(main.store.load_state().replay.is_empty(), "the replay is over once the sequel has run")
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_false(main.is_talking(), "nothing plays again after the sequel")
	assert_eq(main.state.conscience, conscience + 1)


func test_a_reload_as_the_ambush_begins_returns_to_its_conversation() -> void:
	await _reload_into_the_ambush(0.0, false)


func test_a_reload_in_the_middle_of_the_ambush_returns_to_its_conversation() -> void:
	await _reload_into_the_ambush(1.5, false)


func test_a_page_reload_near_the_end_of_the_ambush_returns_to_its_conversation() -> void:
	await _reload_into_the_ambush(3.2, true)



func test_unknown_names_in_a_fight_end_the_conversation_as_a_refused_call() -> void:
	await _boot()
	main.talk(SCENE, "fight_unknown")
	await wait_physics_frames(2)
	main.dialogue.advance()
	await wait_physics_frames(6)
	assert_push_error("EnemySpawnNobody")
	assert_false(main.is_talking())
	for enemy: Unit in _ambushers():
		assert_true(_encounter().is_staged(enemy), "nothing woke")


func test_unknown_names_in_a_scripted_fight_end_the_conversation_too() -> void:
	await _boot()
	main.talk(SCENE, "ambush_unknown")
	await wait_physics_frames(2)
	main.dialogue.advance()
	await wait_physics_frames(6)
	assert_push_error("EnemySpawnNobody")
	assert_false(main.is_talking())
	assert_false(_encounter().is_scripted_fight_on())


func test_no_door_opens_during_a_scripted_fight() -> void:
	await _boot()
	await _play("ambush_long")
	await wait_physics_frames(3)
	var door: Door = main.room.find_child("WestDoor") as Door
	main.player.global_position = door.global_position + Vector3(1.5, 0, 0)
	door.use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), Travel.NO_WAY_TEXT)
	assert_eq(main.room.room_id, &"stage")
	assert_true(_encounter().is_scripted_fight_on())
	TranslationServer.set_locale("es")
	assert_eq(TranslationServer.translate(Travel.NO_WAY_TEXT), "No hay forma de pasar entre ellos.")
	TranslationServer.set_locale("en")
	await wait_physics_frames(3)


func test_no_hint_of_the_vaults_fight_applies_in_a_scripted_fight() -> void:
	await _boot()
	main.state.learn(&"alvar", &"iron_sinew")
	main.state.learn(&"alvar", &"baleful_eye")
	await wait_physics_frames(2)
	var shown: Array[StringName] = []
	(main.find_child("Hints") as Hints).shown.connect(func(id: StringName) -> void: shown.append(id))
	main.player.stats.max_health = 1000
	main.player.stats.heal(1000)
	await _play("ambush_long")
	main.player.take_hit(600)  # 400 of 1000: under half, over a tenth
	main.player.stats.spend_blood(main.player.stats.blood - 10)
	await wait_seconds(Hints.RITE_DELAY + 3.0)
	assert_false(main.state.has_flag(Hints.flag(&"pause")), "the pause is still to be taught")
	assert_eq(shown, [] as Array[StringName], "no hint at all in a scripted fight")


func test_an_enemy_held_by_a_floor_cannot_be_fed_on() -> void:
	await _boot()
	main.player.stats.spend_blood(40)
	await _play("ambush_long")
	var enemy: Unit = _ambushers()[0]
	enemy.take_hit(Arena.LETHAL, main.player)
	await wait_physics_frames(3)
	assert_lte(enemy.stats.health * 5, enemy.stats.max_health, "weak enough to drink from")
	assert_false(main.player.can_feed_on(enemy))
	assert_false(enemy.has_feed_mark())


func test_when_a_scripted_fight_ends_everyone_leaves_the_fight() -> void:
	# On the clock: it reads time, or drawn frames, as a player has them.
	VaultFight.slow_down()
	await _boot()
	await _play("ambush_long")
	await wait_seconds(0.5)
	main.player.take_hit(main.player.stats.health - main.player.stats.max_health / 10 + 1)
	await wait_physics_frames(5)
	main.dialogue.stop()
	await wait_physics_frames(3)
	for enemy: Unit in _ambushers():
		assert_true(_encounter().is_staged(enemy), "they stand there, out of the fight")
		assert_true(enemy.is_alive())
	assert_eq(_encounter().enemies_awake(), 0)
	assert_false(main.fight_is_on())
	assert_false(main.hud.fight_marks().is_fight_on(), "no reading aids")
	for panel: PartyMemberPanel in main.hud.panels():
		assert_false(panel.in_fight, "no panel in a fight")
	for member: Unit in main.party:
		assert_eq(member.health_floor, 0, "the party's floors are gone")

func test_the_reading_aids_and_the_hints_pass_over_a_staged_enemy() -> void:
	# On the clock: it reads time, or drawn frames, as a player has them.
	VaultFight.slow_down()
	await _boot()
	var shown: Array[StringName] = []
	(main.find_child("Hints") as Hints).shown.connect(func(id: StringName) -> void: shown.append(id))
	main.state.set_flag(Hints.flag(&"pause"))
	var staged: Unit = _ambushers()[1]
	_encounter().wake([&"EnemySpawnAmbush1"] as Array[StringName])
	staged.global_position = main.player.global_position + Vector3(2, 0, 0)
	Arena.weaken(staged, 0.3)
	main.rig.snap_to_target()
	await wait_physics_frames(10)
	assert_true(main.hud.fight_marks().is_fight_on())
	assert_eq(main.hud.fight_marks().bar_rect(staged), Rect2(), "no bar over scenery")
	assert_false(staged.has_feed_mark())
	await wait_seconds(1.0)
	assert_false(shown.has(&"feed"), "a staged enemy teaches no feeding")


func test_a_room_names_who_stands_at_each_marker_and_what_they_wear() -> void:
	await _boot()
	var first: Unit = _encounter().enemy_named(&"EnemySpawnAmbush1")
	var second: Unit = _encounter().enemy_named(&"EnemySpawnAmbush2")
	assert_false(Encounter.is_sergeant(first))
	assert_eq((first.get_node("Visual") as UnitVisual).dress, preload("res://resources/dress/smith.tres"))
	assert_true(Encounter.is_sergeant(second), "the kind the room names")


func test_a_scripted_fight_followed_by_no_such_cue_is_refused_at_once() -> void:
	await _boot()
	main.talk(SCENE, "ambush_bad_cue")
	await wait_physics_frames(2)
	main.dialogue.advance()
	await wait_physics_frames(6)
	assert_push_error("nowhere")
	assert_false(main.is_talking())
	assert_false(_encounter().is_scripted_fight_on())
	assert_true(main.state.replay.is_empty())


## A save asks to play again something that is not there any more: it is said once and forgotten.
## Were it played, it would fail and reload the checkpoint, which plays it again, for ever within one
## frame: the room is counted as it is entered, and from the fourth entry the replay is taken out of the
## state before it can play, so such a regression fails here instead of hanging the suite.
func _boot_with_replay(dialogue: String, cue: String) -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	state.replay = {"room": "stage", "dialogue": dialogue, "cue": cue}
	main = Story.GAME.instantiate()
	main.rooms.merge({&"stage": STAGE})
	main.store = SaveStore.new()
	main.store.path = "user://test_story_%d.json" % randi()
	main.store.clear()
	main.state = state
	main.show_title = false
	main.opening_enabled = false
	var entered: Array[int] = [0]
	# Connected before `Main` connects its own, so it runs before the replay is looked at.
	main.room_started.connect(func() -> void:
		entered[0] += 1
		if entered[0] > 3:
			main.state.replay = {})
	add_child_autofree(main)
	await wait_physics_frames(5)
	assert_eq(entered[0], 1, "the room was entered once, not again and again by a failing replay")
	assert_push_warning("is not there")
	assert_false(main.is_talking())
	assert_true(main.state.replay.is_empty())
	assert_true(main.store.load_state().replay.is_empty(), "the checkpoint goes on without it")


func test_a_replay_of_a_file_that_is_gone_is_dropped() -> void:
	await _boot_with_replay("res://dialogue/no_such_file.dialogue", "start")


func test_a_replay_of_a_cue_that_is_gone_is_dropped() -> void:
	await _boot_with_replay(SCENE.resource_path, "no_such_cue")


func test_a_replay_of_something_that_is_not_a_conversation_is_dropped() -> void:
	await _boot_with_replay("res://tests/fixtures/stage_room.tscn", "start")


func test_a_plain_fight_after_a_scripted_one_can_be_won() -> void:
	await _boot()
	await _play("ambush_long")
	await wait_seconds(0.3)
	main.player.take_hit(main.player.stats.health - main.player.stats.max_health / 10 + 1)
	await wait_physics_frames(5)
	main.dialogue.stop()
	await wait_physics_frames(2)
	await _play("fight")
	await wait_physics_frames(3)
	for enemy: Unit in _ambushers():
		assert_eq(enemy.health_floor, 0)
		enemy.take_hit(Arena.LETHAL, main.player)
		assert_false(enemy.is_alive(), "they can die now")


## Advances whatever conversation runs until none does or `until` holds.
func _talk_through(until: Callable, seconds: float) -> void:
	var end: int = Time.get_ticks_msec() + roundi(seconds * 1000.0)
	while not until.call() and Time.get_ticks_msec() < end:
		if main.is_talking():
			main.dialogue.advance()
		await wait_physics_frames(4)


func test_a_sequel_that_stages_another_scripted_fight_keeps_the_first_replay_point() -> void:
	await _boot()
	var conscience: int = main.state.conscience
	main.player.stats.max_health = 100000
	main.player.stats.heal(100000)
	await _play("ambush_twice")
	await _talk_through(func() -> bool: return main.dialogue.line_text() == "Again.", 6.0)
	await _talk_through(func() -> bool: return _encounter().is_scripted_fight_on(), 3.0)
	assert_true(_encounter().is_scripted_fight_on(), "the second fight is on")
	assert_eq(main.store.load_state().replay.get("cue"), "ambush_twice", "the first staging conversation")
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_eq(main.dialogue.line_text(), "First.")
	main.player.stats.max_health = 100000
	main.player.stats.heal(100000)
	await _talk_through(func() -> bool: return main.state.has_flag(&"after") and not main.is_talking(), 14.0)
	assert_eq(main.state.conscience, conscience + 1, "the last sequel ran once")
	assert_true(main.store.load_state().replay.is_empty(), "the replay ends with the last sequel")


func _refused(cue: String) -> void:
	await _boot()
	main.talk(SCENE, cue)
	await wait_physics_frames(2)
	main.dialogue.advance()
	await wait_physics_frames(6)
	assert_push_error("both a fight and the end of the chapter")
	assert_false(main.is_talking())
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"stage")
	assert_false(_encounter().is_scripted_fight_on())


func test_a_conversation_cannot_ask_for_a_fight_and_the_end_of_the_chapter() -> void:
	await _refused("fight_and_chapter")


func test_nor_for_the_end_of_the_chapter_and_then_a_scripted_fight() -> void:
	await _refused("chapter_and_fight")


func test_an_unknown_kind_at_a_marker_is_an_error_and_a_crusader_stands_there() -> void:
	var stage: Room = STAGE.instantiate()
	stage.spawn_kinds[&"EnemySpawnAmbush1"] = &"dragon"
	var packed := PackedScene.new()
	packed.pack(stage)
	stage.free()
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	main = Story.boot(self, state, false, {&"stage": packed})
	await wait_physics_frames(5)
	assert_push_error("unknown kind dragon")
	var enemy: Unit = _encounter().enemy_named(&"EnemySpawnAmbush1")
	assert_eq(enemy.scene_file_path, Encounter.CRUSADER.resource_path)


func test_the_blood_forged_and_the_boy_are_kinds_a_marker_can_name() -> void:
	var stage: Room = STAGE.instantiate()
	stage.spawn_kinds[&"EnemySpawnAmbush1"] = &"blood_forged"
	stage.spawn_kinds[&"EnemySpawnAmbush2"] = &"boy"
	stage.spawn_dresses.clear()
	var packed := PackedScene.new()
	packed.pack(stage)
	stage.free()
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	main = Story.boot(self, state, false, {&"stage": packed})
	await wait_physics_frames(5)
	var fighter: Unit = _encounter().enemy_named(&"EnemySpawnAmbush1")
	var boy: Unit = _encounter().enemy_named(&"EnemySpawnAmbush2")
	assert_eq(fighter.scene_file_path, "res://scenes/units/blood_forged.tscn")
	assert_eq(boy.scene_file_path, "res://scenes/units/boy.tscn")
	assert_eq((fighter.get_node(^"Visual") as UnitVisual).dress.resource_path, "res://resources/dress/blood_forged.tres")
	assert_eq((boy.get_node(^"Visual") as UnitVisual).dress.resource_path, "res://resources/dress/boy.tres")
