# tests/audio/test_sound_events.gd
extends GutTest
## The game's events become sounds through one table (`SoundEvents`), asserted through the layer's
## recorder: every event's sound is in the sound table; a fight in a bench room (a blow swung and
## landed, by what on what, a wind-up, a fall, a bolt loosed and striking, a warden waking, a Rite of
## each side, feeding, the Fury) each heard once, where it happens; footsteps from the walk's cadence,
## on stone and in water; a door, a wheel and its bite; the scenes' acts; the interface; and none from a
## held world, a staged figure or a room left, and none doubled after a reload.

const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")
const LOCK: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const SCENE: Resource = preload("res://tests/fixtures/test_scene.dialogue")
const TALK: Resource = preload("res://tests/fixtures/test_talk.dialogue")
const RITE_ENEMY: PackedScene = preload("res://tests/fixtures/units/rite_enemy.tscn")

var audio: AudioLayer
var main: Main


func before_each() -> void:
	audio = get_node(^"/root/Audio") as AudioLayer
	audio.forget()


func after_each() -> void:
	Story.finish(main)
	main = null
	audio.forget()
	audio.apply_test_env()


## Boots the story in `room` of `rooms`, the sound started (as after a first click), strict.
func _boot(rooms: Dictionary, room: StringName) -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	for gift: StringName in GameState.ALL_GIFTS[GameState.LEADER]:
		state._add_gift(GameState.LEADER, gift)
	state.room = room
	main = Story.boot(self, state, false, rooms)
	await wait_physics_frames(5)
	audio.start()
	audio.strict = true
	audio.recorder.clear()


## The bench room with every enemy staged: the archers' first a crossbowman, the guard a warden.
func _bench(keep_enemies: bool = true) -> PackedScene:
	return CaveBench.scene(func(room: Room) -> void:
		if not keep_enemies:
			for marker: Marker3D in room.enemy_markers():
				room.remove_child(marker)
				marker.free()
			return
		room.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman", &"EnemySpawnGuard1": &"warden"}
		room.staged_spawns = [&"EnemySpawnArcher1", &"EnemySpawnArcher2", &"EnemySpawnGuard1"] as Array[StringName])


func _encounter() -> Encounter:
	return main.get_node(^"Encounter") as Encounter


## Wakes the staged enemy at `marker_name`, its brain off, set down `offset` from Álvar.
func _wake(marker_name: StringName, offset: Vector3) -> Unit:
	var foe: Unit = _encounter().wake([marker_name], false)[0]
	var brain := foe.get_node_or_null(^"Brain") as CombatBrain
	if brain != null:
		brain.enabled = false
	foe.global_position = main.player.global_position + offset
	return foe


func _count(sound_name: StringName) -> int:
	return audio.recorder.count(sound_name)


# --- The table ---

func test_every_event_names_a_sound_the_table_has() -> void:
	var table: SoundTable = SoundTable.from_file()
	var names: Array[StringName] = SoundEvents.sound_names()
	assert_gt(names.size(), 40)
	for sound_name: StringName in names:
		assert_true(table.has(&"effects", sound_name), "the table has %s" % sound_name)
	for rite: StringName in SoundEvents.rites():
		assert_true(names.has(StringName("rite_%s_cast" % rite)), "each Rite is cast")
		assert_true(names.has(StringName("rite_%s_land" % rite)), "and lands")
	for cue: StringName in [&"title", &"gate", &"door", &"fight", &"sleep"]:
		assert_true(table.has(&"music", cue), "the cue %s" % cue)
	assert_eq(int(table.entry(&"effects", &"step_stone")["priority"]), 0, "footsteps give way first")
	for sound_name: StringName in table.names(&"effects"):
		var entry: Dictionary = table.entry(&"effects", sound_name)
		if String(sound_name).begins_with("ui_"):
			assert_eq(entry["load"], "start", "%s loads before the first room" % sound_name)
			assert_false(entry["positional"], "%s has no place" % sound_name)


# --- A fight ---

func test_a_blow_swung_landed_and_a_fall_each_heard_once_where_it_happens() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var alvar: Unit = main.player
	var foe: Unit = _wake(&"EnemySpawnArcher2", Vector3(1.0, 0, 0))
	assert_true((alvar.get_node(^"Melee") as MeleeAttack).try_hit(foe))
	assert_eq(_count(&"blow_swing"), 1, "swung")
	assert_eq(_count(&"blow_hit_mail"), 1, "landed on a crusader's mail")
	assert_almost_eq(audio.recorder.asks_for(&"blow_hit_mail")[0]["at"] as Vector3, foe.global_position + Vector3.UP, Vector3.ONE * 0.01,
			"at the one struck")
	assert_almost_eq(audio.recorder.asks_for(&"blow_swing")[0]["at"] as Vector3, alvar.global_position + Vector3.UP, Vector3.ONE * 0.01,
			"swung where the striker is")
	foe.take_hit(9999)
	assert_eq(_count(&"fall"), 1, "a fall")
	assert_eq(audio.recorder.missing, [] as Array[StringName])


func test_a_wound_up_blow_is_heard_coming_then_falling_and_a_missed_one_falls_on_air() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var alvar: Unit = main.player
	var foe: Unit = _wake(&"EnemySpawnArcher1", Vector3(1.0, 0, 0))
	var melee := foe.get_node(^"Melee") as MeleeAttack
	melee.windup = 0.2
	melee.try_hit(alvar)
	assert_eq(_count(&"blow_windup"), 1, "the wind-up")
	assert_eq(_count(&"blow_swing"), 0, "nothing has come down yet")
	await wait_seconds(0.35)
	assert_eq(_count(&"blow_swing"), 1)
	assert_eq(_count(&"blow_hit_flesh"), 1, "on Álvar's flesh")
	await wait_seconds(melee.cooldown)
	melee.try_hit(alvar)
	alvar.global_position += Vector3(-4, 0, 0)
	await wait_seconds(0.35)
	assert_eq(_count(&"blow_swing"), 2, "a blow stepped out of still comes down")
	assert_eq(_count(&"blow_hit_flesh"), 1, "on nothing")


func test_stone_turns_a_blow_and_a_warden_wakes() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var warden: Unit = _wake(&"EnemySpawnGuard1", Vector3(1.0, 0, 0))
	assert_eq(_count(&"warden_wake"), 1, "a warden woken")
	(main.player.get_node(^"Melee") as MeleeAttack).try_hit(warden)
	assert_eq(_count(&"blow_hit_stone"), 1, "a blow on stone")
	assert_eq(_count(&"blow_turned"), 1, "turned by it")
	_encounter().wake([&"EnemySpawnArcher2"], false)
	assert_eq(_count(&"warden_wake"), 1, "a man is no warden")


func test_a_bolt_loosed_and_striking() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var archer: Unit = _wake(&"EnemySpawnArcher1", Vector3(6.0, 0, 0))
	assert_true((archer.get_node(^"Ranged") as RangedAttack).try_shoot(main.player))
	assert_eq(_count(&"bolt_loose"), 1)
	await wait_until(func() -> bool: return _count(&"bolt_hit") > 0, 2.0)
	assert_eq(_count(&"bolt_hit"), 1, "it strikes")
	assert_eq(_count(&"bolt_miss"), 0)


func test_a_rite_of_each_side_is_cast_and_lands_an_enemys_lower() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var alvar: Unit = main.player
	var gifts: GiftUser = alvar.find_children("*", "", false, false).filter(func(n: Node) -> bool: return n is GiftUser)[0]
	var sinew: int = -1
	for i: int in gifts.count():
		if gifts.gift(i).id == &"iron_sinew":
			sinew = i
	assert_gt(sinew, -1, "Álvar has Iron Sinew")
	alvar.stats.gain_blood(alvar.stats.max_blood)
	assert_true(gifts.use(sinew))
	assert_eq(_count(&"rite_iron_sinew_cast"), 1, "cast")
	assert_eq(_count(&"rite_iron_sinew_land"), 1, "and landed, at once")
	assert_between(float(audio.recorder.asks_for(&"rite_iron_sinew_cast")[0]["pitch"]), 0.9, 1.1)
	var enemy: Unit = RITE_ENEMY.instantiate()
	main.get_node(^"Units").add_child(enemy)
	(enemy.get_node(^"Brain") as CombatBrain).enabled = false
	enemy.global_position = alvar.global_position + Vector3(2, 0, 0)
	await wait_physics_frames(2)
	var theirs: GiftUser = enemy.find_children("*", "", false, false).filter(func(n: Node) -> bool: return n is GiftUser)[0]
	var eye: int = -1
	for i: int in theirs.count():
		if theirs.gift(i).id == &"baleful_eye":
			eye = i
	# Her brain, off here, would ask again as it lands.
	theirs.landing_check = Callable()
	assert_true(theirs.announce(eye, alvar, 0.2), "her Eye announced")
	assert_eq(_count(&"rite_baleful_eye_cast"), 1, "heard as it is announced")
	assert_eq(_count(&"rite_baleful_eye_land"), 0)
	assert_lt(float(audio.recorder.asks_for(&"rite_baleful_eye_cast")[0]["pitch"]), 0.95, "an enemy's lower")
	await wait_seconds(0.35)
	assert_eq(_count(&"rite_baleful_eye_cast"), 1, "not cast again as it lands")
	assert_eq(_count(&"rite_baleful_eye_land"), 1, "it lands")


func test_feeding_and_the_fury_are_heard() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var alvar: Unit = main.player
	var foe: Unit = _wake(&"EnemySpawnArcher2", Vector3(1.2, 0, 0))
	foe.stats.take_damage(foe.stats.health - 1)
	alvar.stats.spend_blood(alvar.stats.blood / 2)
	alvar.order_feed(foe)
	await wait_until(func() -> bool: return alvar.is_feeding(), 3.0)
	assert_eq(_count(&"feed"), 1, "the feed begins")
	alvar.stop()
	await wait_physics_frames(2)
	alvar.stats.gain_blood(alvar.stats.max_blood)
	alvar.stats.spend_blood(alvar.stats.blood - alvar.fury_threshold + 1)
	await wait_physics_frames(2)
	assert_true(alvar.is_in_fury())
	assert_eq(_count(&"fury_start"), 1)
	(alvar.get_node(^"Fury") as Fury).end()
	await wait_physics_frames(2)
	assert_eq(_count(&"fury_end"), 1)


func test_footsteps_follow_the_walk_on_stone_and_in_water() -> void:
	await _boot({&"bench": _bench(false)}, &"bench")
	var alvar: Unit = main.player
	alvar.order_move(Vector3(-3.0, 0, 2.0))
	await wait_until(func() -> bool: return alvar.current_order() == Unit.Order.NONE, 5.0)
	await wait_physics_frames(3)
	# The run's stride is about 2.5 metres a step (`UnitVisual.STRIDE_SPEED`, `FOOTFALLS`).
	var steps: int = _count(&"step_stone")
	assert_between(steps, 3, 8, "a step at each footfall of the stride over nine metres")
	assert_eq(_count(&"step_water"), 0)
	var ask: Dictionary = audio.recorder.asks_for(&"step_stone")[0]
	assert_lt((ask["at"] as Vector3).distance_to(Vector3(-12.0, 1.0, 2.0)), 3.0, "where he walks")
	await wait_seconds(0.5)
	assert_eq(_count(&"step_stone"), steps, "none standing still")
	alvar.order_move(main.room.find_child("Mark_Wet").global_position)
	await wait_until(func() -> bool: return alvar.current_order() == Unit.Order.NONE, 6.0)
	assert_gt(_count(&"step_water"), 0, "wading")


# --- None from a held world, a staged figure, a room left; none doubled ---

func test_none_from_a_held_world_or_a_staged_figure() -> void:
	await _boot({&"bench": _bench()}, &"bench")
	var alvar: Unit = main.player
	var foe: Unit = _wake(&"EnemySpawnArcher2", Vector3(1.0, 0, 0))
	main.set_paused(true)
	(alvar.get_node(^"Melee") as MeleeAttack).try_hit(foe)
	foe.take_hit(9999)
	assert_eq(audio.recorder.names("effect"), [] as Array[StringName], "nothing from a paused world")
	main.set_paused(false)
	var staged: Unit = _encounter().enemy_named(&"EnemySpawnArcher1")
	assert_true(_encounter().is_staged(staged))
	staged.global_position = alvar.global_position + Vector3(-1, 0, 0)
	(staged.get_node(^"Melee") as MeleeAttack).try_hit(alvar)
	staged.take_hit(5)
	assert_eq(audio.recorder.names("effect"), [] as Array[StringName], "nothing from a figure staged as scenery")


func test_a_staged_figure_walked_by_a_scene_makes_no_steps() -> void:
	await _boot({&"stage": STAGE}, &"stage")
	main.talk(SCENE, "walk_enemy")
	await wait_physics_frames(2)
	main.dialogue.advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked"), 8.0)
	assert_eq(audio.recorder.names("effect"), [] as Array[StringName], "no step from the staged figure")


func test_a_door_once_and_none_doubled_after_a_reload() -> void:
	await _boot({&"stage": STAGE}, &"stage")
	var door := main.room.find_child("WestDoor") as Door
	door.use(main.player)
	await wait_physics_frames(3)
	assert_eq(_count(&"door"), 1, "the door")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	(main.room.find_child("WestDoor") as Door).use(main.player)
	await wait_physics_frames(3)
	assert_eq(_count(&"door"), 2, "once more, not twice")
	main.hud.find_child("ControlsButton").pressed.emit()
	assert_eq(_count(&"ui_click"), 1, "a click, once, after the reloads")


func test_a_wheel_turned_its_bite_and_the_lock_opening() -> void:
	await _boot({&"bench": _bench(false)}, &"bench")
	var lock := main.room.find_child("Wheels") as WheelLock
	var wheels: Array[Wheel] = lock.wheels()
	assert_true(lock.turn(wheels[1], main.player), "out of order")
	assert_eq(_count(&"wheel_turn"), 1)
	assert_eq(_count(&"lock_bite"), 1, "it bites")
	for wheel: Wheel in wheels:
		lock.turn(wheel, main.player)
	assert_eq(_count(&"wheel_turn"), 4)
	assert_eq(_count(&"lock_open"), 1, "and opens")
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(_count(&"lock_open"), 1, "a reload plays nothing of it again")


func test_the_scenes_acts_are_heard_in_their_conversations() -> void:
	var state := GameState.fragua_beginning()
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": LOCK})
	await wait_physics_frames(5)
	audio.start()
	audio.strict = true
	var runner := main.get_node(^"SceneRunner") as SceneRunner
	runner.drop("Fall_Block1", "Landing_Block1", 0.2)
	assert_eq(_count(&"stone_fall"), 1, "a stone falls")
	await wait_until(func() -> bool: return _count(&"stone_land") > 0, 2.0)
	assert_eq(_count(&"stone_land"), 1, "and lands")
	runner.dust("Mark_Withdraw")
	assert_eq(_count(&"dust"), 1)
	await runner.slide("Mark_Aside", 1.0, 0.1)
	await wait_physics_frames(1)
	assert_eq(_count(&"bar_draw"), 1, "a bar drawn")
	await runner.swing("Mark_Aside", 45.0, 0.1)
	# Out of the runner's frame signal the swing returned in.
	await wait_physics_frames(1)
	assert_eq(_count(&"door_swing"), 1, "a leaf swung")
	runner.sound("bar_draw", "Mark_Aside")
	assert_eq(_count(&"bar_draw"), 2, "the story's own call")
	assert_eq(audio.recorder.asks_for(&"bar_draw")[1]["at"], main.room.find_child("Mark_Aside").global_position)
	runner.sound("bar_draw", "Mark_Nowhere")
	assert_push_error("Mark_Nowhere")
	(main.get_node(^"Encounter") as Encounter).fight_won.emit(Encounter.WON_BY_CLOCK)
	assert_eq(_count(&"seal_close"), 1, "the seal closes as its clock wins")


func test_the_interface_clicks_chooses_and_the_fall_prompt_is_heard() -> void:
	await _boot({&"stage": STAGE}, &"stage")
	main.talk(TALK, "start")
	await wait_physics_frames(3)
	main.dialogue.advance()
	await wait_physics_frames(3)
	var box := main.find_child("DialogueBox") as DialogueBox
	var choice: Button = box.find_children("*", "Button", true, false)[0]
	choice.pressed.emit()
	await wait_physics_frames(3)
	assert_eq(_count(&"ui_choice"), 1, "a choice")
	assert_eq(_count(&"ui_click"), 0, "not a click as well")
	main.hud.show_story_card("A card", "Its body.")
	assert_eq(_count(&"ui_card"), 1)
	main.hud.hide_story_card()
	(main.get_node(^"Hints") as Hints).shown.emit(&"test")
	assert_eq(_count(&"ui_hint"), 1)
	main.player.take_hit(9999)
	await wait_physics_frames(2)
	assert_eq(_count(&"ui_fall_prompt"), 1, "the fall prompt")
	assert_eq(_count(&"fall"), 1)
