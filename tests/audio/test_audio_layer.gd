# tests/audio/test_audio_layer.gd
extends GutTest
## The audio layer (`AudioLayer`, the autoload `Audio`) on the dummy driver, asserted through its
## recorder and the buses, never by ear: three buses under the master; nothing before the first input;
## a hidden page silent; variation that never repeats; the voice limit and its priorities, and sixty
## blows in a second; a missing sound; the settings kept beside the save, and absent or broken settings
## read as the defaults; the mute key; ducking under a conversation, the story card and a pause; a
## room's bed crossfaded at a room change and its points, one driven; music cues, their fades, the
## driven cue, and what a reload does to each kind.

const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")
const TALK: Resource = preload("res://tests/fixtures/test_talk.dialogue")
const SETTINGS: String = "user://test_sound_settings.json"

var audio: AudioLayer
var main: Main


func before_each() -> void:
	audio = get_node(^"/root/Audio") as AudioLayer
	audio.forget()
	audio.strict = true
	audio.rng.seed = 11


func after_each() -> void:
	Story.finish(main)
	main = null
	audio.forget()
	audio.table = SoundTable.from_file()
	audio.use_settings("user://save_sound.json")
	audio.apply_test_env()
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(SETTINGS)


func _boot(rooms: Dictionary = {&"stage": STAGE}, room: StringName = &"stage") -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = room
	main = Story.boot(self, state, false, rooms)
	await wait_physics_frames(5)


func _key(pressed: bool, key: Key = KEY_SHIFT) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


# --- Buses ---

func test_the_buses_are_music_ambience_and_effects_under_the_master() -> void:
	assert_eq(AudioServer.bus_count, 4)
	assert_eq(AudioServer.get_bus_name(0), "Master")
	for bus: String in ["Music", "Ambience", "Effects"]:
		var index: int = AudioServer.get_bus_index(bus)
		assert_gt(index, 0, bus)
		assert_eq(AudioServer.get_bus_send(index), &"Master", "%s sends to the master" % bus)
	assert_eq(AudioServer.get_driver_name(), "Dummy", "the suite runs on the dummy driver")


# --- Starting and stopping ---

func test_nothing_plays_before_the_first_input_and_what_waited_starts_with_it() -> void:
	Tones.effect(audio, &"t_blow")
	Tones.cue(audio, &"t_cue")
	audio.play(&"t_blow")
	audio.music(&"t_cue")
	assert_false(audio.is_started())
	assert_eq(audio.recorder.asks.size(), 0, "nothing asked to play before the first input")
	assert_eq(audio.voices(), 0)
	assert_eq(audio.cue(), &"t_cue", "the cue waits")
	_key(true)
	await wait_process_frames(2)
	_key(false)
	await wait_process_frames(1)
	assert_true(audio.is_started(), "a key starts the sound")
	assert_eq(audio.recorder.names(), [&"t_cue"] as Array[StringName], "the cue that waited starts with it")
	assert_eq(audio.recorder.count(&"t_blow"), 0, "the effect asked before is not played late")
	audio.play(&"t_blow")
	assert_eq(audio.recorder.count(&"t_blow"), 1)
	assert_eq(audio.voices(), 1)


func test_a_mouse_motion_starts_nothing_but_a_click_does() -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(10, 10)
	Input.parse_input_event(motion)
	await wait_process_frames(2)
	assert_false(audio.is_started(), "a move is no gesture")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(5, 5)
	click.pressed = true
	Input.parse_input_event(click)
	await wait_process_frames(2)
	click.pressed = false
	Input.parse_input_event(click)
	await wait_process_frames(1)
	assert_true(audio.is_started())


func test_a_hidden_page_is_silent_and_a_shown_one_is_heard_again() -> void:
	audio.start()
	assert_false(AudioServer.is_bus_mute(0))
	audio.set_hidden(true)
	assert_true(AudioServer.is_bus_mute(0), "hidden: the master is silenced")
	audio.set_hidden(false)
	assert_false(AudioServer.is_bus_mute(0), "shown: heard again")
	audio.settings.muted = true
	audio.set_hidden(false)
	assert_true(AudioServer.is_bus_mute(0), "a mute chosen stays on when the page is shown")


# --- Effects ---

func test_a_sound_never_plays_the_variation_it_played_last() -> void:
	audio.start()
	Tones.effect(audio, &"t_blow", 3, 0.05, {"pitch_spread": 0.05, "volume_spread_db": 1.5, "volume_db": -6.0})
	var seen: Dictionary = {}
	var last: int = -1
	for i: int in 60:
		audio.play(&"t_blow")
		var ask: Dictionary = audio.recorder.asks[-1]
		assert_ne(ask["variation"], last, "never the one before")
		last = ask["variation"]
		seen[last] = true
		assert_between(float(ask["pitch"]), 0.95, 1.05, "a little pitch")
		assert_between(float(ask["volume_db"]), -7.5, -4.5, "a little level")
	assert_eq(seen.size(), 3, "every variation is heard")


func test_one_variation_repeats_and_none_plays_nothing_but_is_recorded() -> void:
	audio.start()
	Tones.effect(audio, &"t_one", 1)
	audio.play(&"t_one")
	audio.play(&"t_one")
	assert_eq(audio.recorder.asks[0]["variation"], 0)
	assert_eq(audio.recorder.asks[1]["variation"], 0)
	audio.table.define(&"effects", &"t_none", {"files": []})
	audio.play(&"t_none", Vector3(1, 0, 1))
	assert_eq(audio.recorder.asks[-1]["variation"], -1, "a name with no file yet is asked for, and heard as nothing")
	assert_eq(audio.recorder.asks[-1]["at"], Vector3(1, 0, 1), "where it was asked for")
	assert_eq(audio.voices(), 2, "it takes no voice")


func test_at_the_voice_limit_footsteps_give_way_first_then_the_farthest() -> void:
	audio.start()
	Tones.effect(audio, &"t_long", 1, 2.0, {"priority": 5})
	Tones.effect(audio, &"t_step", 1, 2.0, {"priority": 0})
	Tones.effect(audio, &"t_loud", 1, 2.0, {"priority": 9})
	for i: int in AudioLayer.MAX_VOICES - 1:
		audio.play(&"t_long", Vector3(10.0 + i, 0, 0))
	audio.play(&"t_step", Vector3(1, 0, 0))
	assert_eq(audio.voices(), AudioLayer.MAX_VOICES)
	audio.play(&"t_long", Vector3(30, 0, 0))
	assert_eq(audio.recorder.asks[-1].get("stole"), &"t_step", "a step gives way to a blow, however near")
	assert_false(audio.voice_names().has(&"t_step"))
	audio.play(&"t_step", Vector3(0.5, 0, 0))
	assert_eq(audio.recorder.asks[-1].get("dropped"), "voices", "a step finds no voice among louder sounds")
	audio.play(&"t_long", Vector3(5, 0, 0))
	assert_eq(audio.recorder.asks[-1].get("stole"), &"t_long", "the nearer takes the farthest's voice")
	audio.play(&"t_long", Vector3(35, 0, 0))
	assert_eq(audio.recorder.asks[-1].get("dropped"), "voices", "the farther is dropped")
	audio.play(&"t_loud", Vector3(39, 0, 0))
	assert_true(audio.recorder.asks[-1].has("stole"), "the most important wins, far or not")
	assert_eq(audio.voices(), AudioLayer.MAX_VOICES, "never more than the limit")
	audio.play(&"t_long", Vector3(45, 0, 0))
	assert_eq(audio.recorder.asks[-1].get("dropped"), "far", "beyond its reach it is not heard")


func test_voices_end_with_their_sound() -> void:
	audio.start()
	Tones.effect(audio, &"t_short", 2, 0.1)
	for i: int in 5:
		audio.play(&"t_short")
	assert_eq(audio.voices(), 5)
	await wait_seconds(0.4)
	assert_eq(audio.voices(), 0, "each voice is free once its sound has played")


func test_sixty_blows_in_a_second_stay_within_the_limit() -> void:
	audio.start()
	Tones.effect(audio, &"t_blow", 3, 0.6)
	for i: int in 60:
		audio.play(&"t_blow", Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
		if i % 6 == 5:
			await wait_process_frames(1)
	assert_lte(audio.voices(), AudioLayer.MAX_VOICES)
	assert_eq(audio.recorder.count(&"t_blow"), 60, "every blow asked for, some dropped")
	var playing: int = audio.get_children().filter(func(child: Node) -> bool:
		return (child is AudioStreamPlayer or child is AudioStreamPlayer3D) and child.get(&"playing")).size()
	assert_gt(playing, 0)
	assert_lte(playing, AudioLayer.MAX_VOICES, "no more players playing than voices")


func test_a_missing_sound_fails_a_test_and_is_a_quiet_no_op_in_play() -> void:
	audio.start()
	audio.play(&"no_such_sound")
	assert_push_error("There is no sound no_such_sound")
	assert_eq(audio.recorder.missing, [&"no_such_sound"] as Array[StringName])
	assert_eq(audio.voices(), 0)
	audio.strict = false
	audio.play(&"no_such_sound_either")
	audio.play(&"no_such_sound_either")
	assert_push_error_count(1, "in play no error")
	assert_push_warning("There is no sound no_such_sound_either")
	assert_push_warning_count(1, "a warning, once")
	assert_eq(audio.recorder.missing.size(), 2)


# --- Settings ---

func test_absent_or_broken_settings_read_as_the_defaults() -> void:
	audio.use_settings(SETTINGS)
	for bus: StringName in SoundSettings.BUSES:
		assert_eq(audio.settings.level(bus), SoundSettings.DEFAULT_LEVEL, "no file: %s at the default" % bus)
	assert_false(audio.settings.muted)
	for text: String in ["not json", "[1, 2]", "{\"music\": \"loud\", \"muted\": 1}"]:
		var file := FileAccess.open(SETTINGS, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var read: SoundSettings = SoundSettings.load_from(SETTINGS)
		assert_eq(read.level(&"Music"), SoundSettings.DEFAULT_LEVEL, text)
		assert_false(read.muted, text)
	var clamped: SoundSettings = SoundSettings.from_dict({"music": 3, "effects": -1.0, "ambience": 0.25})
	assert_eq(clamped.level(&"Music"), 1.0)
	assert_eq(clamped.level(&"Effects"), 0.0)
	assert_eq(clamped.level(&"Ambience"), 0.25)


func test_the_settings_are_kept_beside_the_save_and_set_the_buses() -> void:
	await _boot()
	var path: String = main.store.sound_path()
	assert_eq(audio.settings_path, path, "beside the game's save")
	assert_eq(path.get_base_dir(), main.store.path.get_base_dir())
	audio.set_level(&"Music", 0.3)
	audio.set_level(&"Effects", 0.0)
	audio.set_muted(true)
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")), linear_to_db(0.3), 0.01)
	assert_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Effects")), AudioLayer.SILENT_DB)
	assert_true(AudioServer.is_bus_mute(0))
	# Another session: the layer reads them back.
	audio.forget()
	audio.use_settings(path)
	assert_almost_eq(audio.settings.level(&"Music"), 0.3, 0.001)
	assert_eq(audio.settings.level(&"Effects"), 0.0)
	assert_eq(audio.settings.level(&"Ambience"), 1.0)
	assert_true(audio.settings.muted)
	assert_false(main.store.load_state().to_dict().has("muted"), "never in the save")
	main.new_game()
	await wait_physics_frames(3)
	assert_true(FileAccess.file_exists(path), "a new game keeps them")


func test_the_mute_key_mutes_and_unmutes() -> void:
	audio.use_settings(SETTINGS)
	_key(true, KEY_M)
	await wait_process_frames(2)
	_key(false, KEY_M)
	await wait_process_frames(1)
	assert_true(audio.settings.muted)
	assert_true(AudioServer.is_bus_mute(0))
	assert_true(SoundSettings.load_from(SETTINGS).muted, "kept")
	_key(true, KEY_M)
	await wait_process_frames(2)
	_key(false, KEY_M)
	await wait_process_frames(1)
	assert_false(audio.settings.muted)
	assert_false(AudioServer.is_bus_mute(0))


# --- Ducking ---

func test_a_conversation_lowers_music_and_ambience_a_card_the_ambience_a_pause_everything() -> void:
	await _boot()
	audio.start()
	main.talk(TALK, "start")
	await wait_seconds(0.5)
	assert_true(main.is_talking())
	assert_eq(audio.duck(&"Music"), AudioLayer.DUCK_TALK)
	assert_eq(audio.duck(&"Ambience"), AudioLayer.DUCK_TALK)
	assert_eq(audio.duck(&"Effects"), 1.0, "the effects are not lowered")
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")), linear_to_db(AudioLayer.DUCK_TALK), 0.01)
	(main.get_node(^"Conversation") as Conversation).stop()
	await wait_seconds(0.5)
	assert_eq(audio.duck(&"Music"), 1.0, "back after the conversation")
	main.hud.show_story_card("A card", "Its body.")
	await wait_seconds(0.5)
	assert_eq(audio.duck(&"Ambience"), AudioLayer.DUCK_CARD)
	assert_eq(audio.duck(&"Music"), 1.0)
	main.hud.hide_story_card()
	main.set_paused(true)
	await wait_seconds(0.5)
	assert_eq(audio.duck(&"Master"), AudioLayer.DUCK_PAUSE)
	assert_almost_eq(AudioServer.get_bus_volume_db(0), linear_to_db(AudioLayer.DUCK_PAUSE), 0.01)
	main.set_paused(false)
	await wait_seconds(0.5)
	assert_eq(audio.duck(&"Master"), 1.0)
	assert_eq(audio.duck(&"Ambience"), 1.0)


# --- Ambience ---

func _bench(bed: StringName, points: Array[SoundPoint] = []) -> PackedScene:
	return CaveBench.scene(func(room: Room) -> void:
		room.ambience = bed
		for point: SoundPoint in points:
			room.add_child(point)
			point.owner = room)


func test_a_rooms_bed_waits_for_the_first_input_and_crosses_into_the_next_rooms() -> void:
	Tones.bed(audio, &"t_bed_a")
	Tones.bed(audio, &"t_bed_b")
	var a: PackedScene = _bench(&"t_bed_a")
	var b: PackedScene = _bench(&"t_bed_b")
	await _boot({&"bench_a": a, &"bench_b": b, &"stage": STAGE}, &"bench_a")
	assert_eq(audio.bed(), &"t_bed_a", "the room's bed is set")
	assert_eq(audio.recorder.asks.size(), 0, "and waits for the first input")
	audio.start()
	assert_eq(audio.recorder.names("bed"), [&"t_bed_a"] as Array[StringName])
	await wait_seconds(AudioLayer.BED_FADE + 0.2)
	main.enter_room(&"bench_b")
	await wait_physics_frames(3)
	assert_eq(audio.bed(), &"t_bed_b")
	await wait_seconds(0.5)
	assert_eq(audio._bed_out.size(), 1, "the last room's bed still fading out")
	assert_between(audio._bed.gain, 0.1, 0.9, "this room's fading in")
	await wait_seconds(AudioLayer.BED_FADE)
	assert_eq(audio._bed_out.size(), 0, "and gone")
	assert_eq(audio._bed.gain, 1.0)
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(audio.recorder.names("bed"), [&"t_bed_a", &"t_bed_b"] as Array[StringName],
			"the same bed goes on through a reload")
	main.enter_room(&"stage")
	await wait_physics_frames(3)
	assert_eq(audio.bed(), &"", "a room without one is quiet")
	await wait_seconds(AudioLayer.BED_FADE + 0.2)
	assert_null(audio._bed)
	assert_eq(audio._bed_out.size(), 0, "the loop stops")


func test_a_rooms_points_play_from_the_first_input_and_one_can_be_driven() -> void:
	Tones.bed(audio, &"t_torch")
	Tones.bed(audio, &"t_hum")
	var torch := SoundPoint.new()
	torch.name = &"Torch"
	torch.sound = &"t_torch"
	torch.position = Vector3(-10, 1, 0)
	var hum := SoundPoint.new()
	hum.name = &"Hum"
	hum.sound = &"t_hum"
	hum.layer = &"seal_hum"
	await _boot({&"bench": _bench(&"", [torch, hum])}, &"bench")
	assert_eq(audio.recorder.asks.size(), 0)
	audio.start()
	assert_eq(audio.recorder.names("point"), [&"t_torch", &"t_hum"] as Array[StringName])
	var placed: SoundPoint = main.room.find_child("Torch") as SoundPoint
	assert_eq(audio.recorder.asks_for(&"t_torch")[0]["at"], placed.global_position, "where the room puts it")
	var driven: SoundPoint = main.room.find_child("Hum") as SoundPoint
	assert_eq(audio.point_level(driven), 1.0)
	audio.drive(&"seal_hum", 0.3)
	await wait_process_frames(2)
	assert_almost_eq(audio.point_level(driven), 0.3, 0.001)
	var player := driven.get_child(0) as AudioStreamPlayer3D
	assert_almost_eq(player.volume_db, linear_to_db(0.3), 0.01, "its level follows the drive")
	assert_almost_eq((placed.get_child(0) as AudioStreamPlayer3D).volume_db, 0.0, 0.01, "the other plays at its level")
	# A point outside the room the party is in (a room the warm-up draws) is not heard.
	var stray := SoundPoint.new()
	stray.sound = &"t_torch"
	add_child_autofree(stray)
	assert_eq(audio.point_level(stray), -1.0)
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(audio.recorder.count(&"t_torch"), 2, "the room's new points play")


func test_a_point_driven_by_the_fight_clock_follows_it() -> void:
	Tones.bed(audio, &"t_hum")
	var hum := SoundPoint.new()
	hum.name = &"Hum"
	hum.sound = &"t_hum"
	hum.driven_by = &"fight_clock"
	var scene: PackedScene = CaveBench.scene(func(room: Room) -> void:
		room.fight_clock = 10.0
		room.add_child(hum)
		hum.owner = room)
	await _boot({&"bench": scene}, &"bench")
	audio.start()
	var encounter := main.get_node(^"Encounter") as Encounter
	encounter._clock_run = 4.0
	await wait_process_frames(2)
	assert_almost_eq(audio.point_level(main.room.find_child("Hum") as SoundPoint), encounter.clock_progress(), 0.02)
	assert_gt(encounter.clock_progress(), 0.3)


# --- Music ---

func test_one_cue_at_a_time_each_fading_in_and_the_last_out() -> void:
	audio.start()
	Tones.cue(audio, &"t_one", 3.0, {"fade_in": 0.4, "fade_out": 0.4})
	Tones.cue(audio, &"t_two", 3.0, {"fade_in": 0.4, "fade_out": 0.4, "loop": true})
	audio.music(&"t_one")
	assert_eq(audio.cue(), &"t_one")
	await wait_seconds(0.2)
	assert_between(audio._cue.gain, 0.2, 0.8, "fading in")
	await wait_seconds(0.4)
	assert_eq(audio._cue.gain, 1.0)
	audio.music(&"t_one")
	assert_eq(audio.recorder.count(&"t_one"), 1, "the cue playing goes on")
	audio.music(&"t_two")
	assert_eq(audio.cue(), &"t_two")
	assert_eq(audio._cue_out.size(), 1, "the last one fades out")
	await wait_seconds(0.6)
	assert_eq(audio._cue_out.size(), 0, "and is gone")
	assert_true((audio._cue.players[0] as AudioStreamPlayer).playing)
	assert_eq(((audio._cue.players[0] as AudioStreamPlayer).stream as AudioStreamWAV).loop_mode,
			AudioStreamWAV.LOOP_FORWARD, "a looping cue loops")
	audio.music_stop(0.2)
	assert_eq(audio.cue(), &"")
	await wait_seconds(0.4)
	assert_eq(audio._cue_out.size(), 0, "stopped")


func test_a_driven_cue_plays_its_layer_by_the_drive_or_the_fight_clock() -> void:
	Tones.cue(audio, &"t_fight", 2.0, {"fade_in": 0.0, "loop": true, "driven_by": "fight_clock"}, true)
	var scene: PackedScene = CaveBench.scene(func(room: Room) -> void: room.fight_clock = 10.0)
	await _boot({&"bench": scene}, &"bench")
	audio.start()
	audio.music(&"t_fight")
	await wait_process_frames(2)
	assert_eq(audio._cue.players.size(), 2, "the cue and its layer, in step")
	var encounter := main.get_node(^"Encounter") as Encounter
	encounter._clock_run = 5.0
	await wait_process_frames(2)
	assert_almost_eq(audio.cue_drive(), encounter.clock_progress(), 0.02, "the fight's clock drives it")
	var layer := audio._cue.players[1] as AudioStreamPlayer
	assert_almost_eq(layer.volume_db, linear_to_db(audio.cue_drive()), 0.2)
	audio.drive(&"music", 0.9)
	await wait_process_frames(2)
	assert_almost_eq(layer.volume_db, linear_to_db(0.9), 0.01, "or a drive by hand")


func test_a_cue_the_story_started_stops_at_a_reload_and_a_fight_cue_comes_back_with_its_fight() -> void:
	Tones.cue(audio, &"t_story", 3.0, {"fade_out": 0.2})
	Tones.cue(audio, &"t_fight", 3.0, {"loop": true, "during": "fight:cave_bench", "fade_out": 0.2})
	await _boot({&"bench": CaveBench.scene(), &"stage": STAGE}, &"bench")
	audio.start()
	await wait_process_frames(2)
	assert_eq(audio.cue(), &"t_fight", "a fight cue plays while its room's fight is on")
	(main.get_node(^"SceneRunner") as SceneRunner).music("t_story")
	assert_eq(audio.cue(), &"t_story", "the story's call")
	await wait_process_frames(2)
	assert_eq(audio.cue(), &"t_fight", "but the fight's own cue holds while it is on")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(audio.cue(), &"t_fight", "and comes back with the fight after a reload")
	assert_eq(audio.recorder.count(&"t_fight"), 2)
	for enemy: Unit in main.enemies:
		enemy.take_hit(9999)
	await wait_physics_frames(3)
	assert_eq(audio.cue(), &"", "the fight over, it fades")
	main.enter_room(&"stage")
	await wait_physics_frames(3)
	(main.get_node(^"SceneRunner") as SceneRunner).music("t_story")
	assert_eq(audio.cue(), &"t_story")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(audio.cue(), &"", "a cue the story started is silent after a reload, unless its moment comes again")
	main.new_game()
	await wait_physics_frames(3)
	assert_eq(audio.cue(), &"")


func test_the_title_plays_its_cue_after_the_first_input_and_it_fades_at_new_game() -> void:
	main = Story.GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_audio_title_%d.json" % randi()
	main.opening_enabled = false
	add_child_autofree(main)
	await wait_physics_frames(3)
	assert_true(main.is_title_open())
	assert_eq(audio.recorder.asks.size(), 0, "silent until the first input")
	audio.start()
	await wait_process_frames(2)
	assert_eq(audio.cue(), &"title")
	assert_eq(audio.recorder.names("music"), [&"title"] as Array[StringName])
	(main.find_child("TitleScreen") as TitleScreen).new_game_chosen.emit()
	await wait_until(func() -> bool: return main.room != null, 15.0)
	await wait_process_frames(2)
	assert_eq(audio.cue(), &"", "it fades at New game")


# --- The settings on the controls card ---

func test_the_controls_card_sets_the_levels_and_the_mute_in_both_languages() -> void:
	await _boot()
	var card := main.hud.find_child("ControlsCard") as ControlsCard
	var panel := card.find_child("SoundPanel") as SoundPanel
	card.open()
	await wait_process_frames(2)
	assert_true(panel.is_visible_in_tree())
	assert_eq(panel.slider(&"Music").value, 1.0, "the settings shown")
	panel.slider(&"Music").value = 0.4
	panel.slider(&"Ambience").value = 0.0
	assert_almost_eq(audio.settings.level(&"Music"), 0.4, 0.001)
	assert_eq(audio.settings.level(&"Ambience"), 0.0)
	assert_almost_eq(SoundSettings.load_from(main.store.sound_path()).level(&"Music"), 0.4, 0.001, "kept")
	panel.mute_box().button_pressed = true
	assert_true(audio.settings.muted)
	assert_true(AudioServer.is_bus_mute(0))
	audio.toggle_mute()
	assert_false(panel.mute_box().button_pressed, "the M key shows on the card")
	assert_eq(panel.slider(&"Music").focus_mode, Control.FOCUS_NONE, "no keyboard focus taken")
	assert_eq(panel.text(), "Sound\nMusic\nAmbience\nEffects\nMute (M)")
	Language.apply("es")
	await wait_process_frames(2)
	assert_eq(panel.text(), "Sonido\nMúsica\nAmbiente\nEfectos\nSilenciar (M)")
	Language.apply("en")
	await wait_process_frames(2)
	card.close()
