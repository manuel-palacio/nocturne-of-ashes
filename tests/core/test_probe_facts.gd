# tests/core/test_probe_facts.gd
extends GutTest
## The read-only facts the browser probe reports.

const MAIN := preload("res://scenes/main.tscn")

var main: Main

func before_each() -> void:
	main = add_child_autoqfree(MAIN.instantiate())
	await wait_physics_frames(3)

func _effect(id: StringName) -> StatusEffect:
	var effect := StatusEffect.new()
	effect.id = id
	effect.duration = 5.0
	return effect

func test_effect_ids_lists_the_active_effects_in_order() -> void:
	assert_eq(main.player.effect_ids(), [] as Array[StringName])
	main.player.add_effect(_effect(&"first"))
	main.player.add_effect(_effect(&"second"))
	assert_eq(main.player.effect_ids(), [&"first", &"second"] as Array[StringName])
	main.player.remove_effect(&"first")
	assert_eq(main.player.effect_ids(), [&"second"] as Array[StringName])

func test_is_cleared_once_the_last_enemy_falls_until_the_next_round() -> void:
	assert_false(main.is_cleared())
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_true(main.is_cleared())
	main.start_room()
	assert_false(main.is_cleared())

## The probe's foe details, read with the probe pointed at this game (on the web `watch()` does that).
func test_foe_details_tell_the_kinds_the_marks_the_attacks_and_the_stuns() -> void:
	var probe: Node = get_node("/root/Probe")
	probe._main = main
	var sergeant: Unit = main.enemies.filter(func(e: Unit) -> bool: return e.display_name == "Sergeant")[0]
	var crusader: Unit = main.enemies.filter(func(e: Unit) -> bool: return e.display_name == "Crusader")[0]
	Arena.weaken(crusader, 0.15)
	sergeant.order_attack(main.player)
	var stun := _effect(&"stun")
	stun.stuns = true
	crusader.add_effect(stun)
	await wait_physics_frames(2)
	var details: Array[Dictionary] = probe._foe_details(Vector2(1280, 720))
	probe._main = null
	var kinds: Array = details.map(func(d: Dictionary) -> String: return d.kind)
	assert_eq(kinds.filter(func(k: String) -> bool: return k == "sergeant").size(),
			main.enemies.filter(func(e: Unit) -> bool: return e.display_name == "Sergeant").size())
	assert_true(details.any(func(d: Dictionary) -> bool: return d.kind == "sergeant" and d.attacking))
	assert_true(details.any(func(d: Dictionary) -> bool: return d.kind == "crusader" and d.marked and d.stunned))
	assert_false(details.any(func(d: Dictionary) -> bool: return d.kind == "crusader" and d.attacking))

## The probe's followers, read with the probe pointed at a story with Elena following.
func test_followers_tell_their_names_and_screen_points() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	state.follow(&"elena")
	var story: Main = Story.boot(self, state, false, {&"stage": preload("res://tests/fixtures/stage_room.tscn")})
	await wait_physics_frames(5)
	var probe: Node = get_node("/root/Probe")
	probe._main = story
	var found: Array[Dictionary] = probe._followers(Vector2(story.get_viewport().get_visible_rect().size))
	assert_eq(found.size(), 1)
	assert_eq(found[0]["name"], "Elena")
	assert_true(found[0].has("at"))
	probe._main = null
	Story.finish(story)


## What the probe tells of the rooms below: who wades, the bolts in flight, who has just shot, and the
## locks of wheels; and a wheel is among the things on show, by its node name. In the test room.
func test_the_probe_tells_of_wading_bolts_shooters_and_wheels() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	var story: Main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman"})})
	main.queue_free()
	await wait_physics_frames(3)
	await VaultFight.settle(self, story)
	var probe: Node = get_node("/root/Probe")
	probe._main = story
	story.set_paused(true)
	story.party[1].global_position = Vector3(0, 0, -4)
	var archer: Unit = story.enemies.filter(func(e: Unit) -> bool: return e.display_name == "Crossbowman")[0]
	story.player.global_position = archer.global_position + Vector3(-6, 0, 0)
	await wait_physics_frames(2)
	# A wheel turned before the archer shoots: no wheel turns while a fight is on.
	var lock := story.room.get_node("Wheels") as WheelLock
	lock.turn(lock.wheel(&"goth"), story.party[2])
	assert_true((archer.get_node("Ranged") as RangedAttack).try_shoot(story.player))
	assert_true(probe._member_state(story.party[1])["wading"])
	assert_false(probe._member_state(story.player)["wading"])
	assert_eq(probe._bolts(), 1)
	var shooting: Array = probe._foe_details(Vector2(1280, 720)).filter(func(d: Dictionary) -> bool: return d.kind == "crossbowman")
	assert_true(shooting.size() == 1 and shooting[0].shooting)
	assert_eq(probe._wheels(), {"cave_bench_wheels": {"turned": ["goth"], "wrong": 0, "open": false}})
	assert_true(probe._people(Vector2(1280, 720)).has("Wheel_Goth"))
	probe._main = null
	Story.finish(story)


## For judging the triangle budget by what is drawn, the probe tells the last frame's drawn primitives
## (`RenderingServer`'s own count, after culling), a whole number; headless nothing is drawn.
func test_the_probe_tells_the_frames_drawn_primitives() -> void:
	var probe: Node = get_node("/root/Probe")
	var drawn: Variant = probe._drawn_primitives()
	assert_typeof(drawn, TYPE_INT)
	assert_eq(drawn, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	assert_string_contains(FileAccess.get_file_as_string("res://src/core/probe.gd"), '"drawn_primitives": _drawn_primitives()')
