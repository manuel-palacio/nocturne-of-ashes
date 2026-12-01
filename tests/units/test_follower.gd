# tests/units/test_follower.gd
extends GutTest
## A follower (Elena): she follows the leader as a companion does, with the companions' own rules,
## and keeps out of every fight: at least `FollowerBrain.keep_away` from the nearest enemy, behind the
## leader. Nobody targets her (with only her in reach, enemies go for the leader), and she cannot be
## hit, fed on, selected (click, Tab or panel) or ordered; she shows no health bar and no label but her
## name under the pointer. She is not a party member, and passes through doors with the party.

const ELENA: PackedScene = preload("res://scenes/units/elena.tscn")
const STAGE: PackedScene = preload("res://tests/fixtures/stage_room.tscn")

var arena: Arena
var main: Main


func after_each() -> void:
	Story.finish(main)


func _elena_in_arena(at: Vector3) -> Follower:
	var elena: Follower = ELENA.instantiate()
	arena.room.add_child(elena)
	elena.global_position = at
	return elena


func _flat(a: Node3D, b: Node3D) -> float:
	return Arena.flat(a.global_position, b.global_position)


func test_she_follows_the_leader_within_two_to_four_metres_as_he_walks() -> void:
	arena = Arena.new(self)
	var alvar: Unit = arena.spawn(Arena.ALVAR, Vector3(-8, 0, -6))
	var elena: Follower = _elena_in_arena(Vector3(-8, 0, -8))
	(elena.get_node("Brain") as FollowerBrain).leader = alvar
	await wait_physics_frames(3)
	alvar.order_move(Vector3(-8, 0, 8))
	var gaps: Array[float] = []
	await wait_seconds(0.8)
	while alvar.is_moving():
		gaps.append(_flat(elena, alvar))
		await wait_physics_frames(5)
	assert_gt(gaps.size(), 10)
	assert_between(gaps.min(), 2.0, 4.0, "never under 2 m")
	assert_between(gaps.max(), 2.0, 4.0, "never over 4 m")
	await wait_seconds(1.5)
	assert_between(_flat(elena, alvar), 2.0, 5.0, "at rest near him")


func test_she_is_seen_by_no_brain_and_the_enemies_go_for_the_leader() -> void:
	arena = Arena.new(self)
	var alvar: Unit = arena.spawn(Arena.ALVAR, Vector3(-5, 0, -2))
	var elena: Follower = _elena_in_arena(Vector3(0, 0, -6))
	(elena.get_node("Brain") as FollowerBrain).enabled = false
	var crusader: Unit = arena.spawn(Arena.CRUSADER, Vector3(0, 0, -5), true)
	await wait_seconds(0.6)
	assert_eq(crusader.attack_target(), alvar, "she stands within a metre, he at six: he is the one")
	assert_false(elena.is_in_group(&"units"))
	assert_eq(elena.take_hit(Arena.LETHAL, crusader), 0, "she cannot be hit")
	assert_true(elena.is_alive())
	assert_false(alvar.can_feed_on(elena))


func test_in_a_fight_she_keeps_five_metres_from_every_enemy_behind_the_leader() -> void:
	arena = Arena.new(self)
	var alvar: Unit = arena.spawn(Arena.ALVAR, Vector3(-2, 0, -5))
	var elena: Follower = _elena_in_arena(Vector3(-2, 0, -2))
	(elena.get_node("Brain") as FollowerBrain).leader = alvar
	var foes: Array[Unit] = [arena.spawn(Arena.CRUSADER, Vector3(-2, 0, 2), true),
			arena.spawn(Arena.CRUSADER, Vector3(0, 0, 3), true)]
	for foe: Unit in foes:
		foe.stats.max_health = 100000
		foe.stats.heal(100000)
	alvar.stats.max_health = 100000
	alvar.stats.heal(100000)
	var nearest: float = INF
	var behind: int = 0
	var checks: int = 0
	await wait_seconds(1.5)
	for i: int in 40:
		await wait_physics_frames(6)
		checks += 1
		var near: float = INF
		for foe: Unit in foes:
			near = minf(near, _flat(elena, foe))
		nearest = minf(nearest, near)
		var foe_side: Vector3 = (foes[0].global_position + foes[1].global_position) / 2.0 - alvar.global_position
		var her_side: Vector3 = elena.global_position - alvar.global_position
		if Vector2(foe_side.x, foe_side.z).dot(Vector2(her_side.x, her_side.z)) < 0.0:
			behind += 1
	assert_gte(nearest, FollowerBrain.KEEP_AWAY - 0.3, "never in the melee")
	assert_gte(behind, checks * 0.8, "behind the leader, away from the fight")


func _stage_with_elena() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	state.follow(&"elena")
	main = Story.boot(self, state, false, {&"stage": STAGE})
	await wait_physics_frames(5)


func test_she_is_not_a_party_member_and_has_no_panel() -> void:
	await _stage_with_elena()
	assert_eq(main.party.size(), 1)
	assert_eq(main.followers().size(), 1)
	var elena: Follower = main.followers()[0]
	assert_eq(elena.follower_id, &"elena")
	assert_eq(main.hud.panels().size(), 1)
	assert_lt(_flat(elena, main.room.entry(&"start").get_node("Follower")), 0.5, "she arrives at the entry's follower place")


func test_she_cannot_be_selected_by_click_tab_or_panel() -> void:
	await _stage_with_elena()
	var elena: Follower = main.followers()[0]
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	var at: Vector2 = main.rig.camera().unproject_position(elena.global_position + Vector3.UP * 0.9)
	var intent: ClickIntent = main.input.intent_at(at)
	assert_ne(intent.action, ClickIntent.Action.SELECT)
	assert_null(intent.unit)
	main.input.click_at(at)
	main.select(elena)
	main.select_next()
	await wait_physics_frames(2)
	assert_eq(main.selected, main.player)


func test_under_the_pointer_she_shows_her_name_and_no_bar() -> void:
	await _stage_with_elena()
	var elena: Follower = main.followers()[0]
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	main.input.point_at(main.rig.camera().unproject_position(elena.global_position + Vector3.UP * 0.9))
	await wait_physics_frames(3)
	var marks: FightMarks = main.hud.fight_marks()
	assert_eq(marks.hover_text(), "Elena")
	assert_null(marks.hovered_unit())


func test_she_passes_through_doors_with_the_party() -> void:
	await _stage_with_elena()
	main.enter_room(&"stage", &"west")
	await wait_physics_frames(5)
	assert_eq(main.followers().size(), 1)
	var elena: Follower = main.followers()[0]
	assert_lt(_flat(elena, main.room.entry(&"west").get_node("Follower")), 0.5)
	assert_eq(main.store.load_state().following(), [&"elena"] as Array[StringName])


func test_she_joins_and_leaves_when_told() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	main = Story.boot(self, state, false, {&"stage": STAGE})
	await wait_physics_frames(5)
	assert_eq(main.followers().size(), 0)
	main.state.follow(&"elena")
	await wait_physics_frames(3)
	assert_eq(main.followers().size(), 1)
	main.state.unfollow(&"elena")
	await wait_physics_frames(3)
	assert_eq(main.followers().size(), 0)


func test_where_an_entry_has_no_follower_place_she_arrives_behind_him_not_on_a_companions_place() -> void:
	await _stage_with_elena()
	main.enter_room(&"stage", &"east")
	await wait_physics_frames(5)
	var elena: Follower = main.followers()[0]
	var leader: Unit = main.player
	var behind: Vector3 = leader.global_position + leader.global_transform.basis.z * 1.5
	assert_lt(_flat(elena, leader), 2.0)
	assert_lt(Arena.flat(elena.global_position, behind), 0.4, "1.5 m behind him, away from where he faces")
	var entry: Marker3D = main.room.entry(&"east")
	for index: int in [1, 2]:
		assert_gt(_flat(elena, entry.get_node("Companion%d" % index)), 0.5, "not on a companion's place")


func test_her_character_is_hidden_by_the_call_that_makes_her_follow() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"met_malakor")
	state.room = &"stage"
	main = Story.boot(self, state, false, {&"stage": STAGE})
	await wait_physics_frames(5)
	var npc: Npc = (load("res://scenes/rooms/npc.tscn") as PackedScene).instantiate()
	npc.label = "Elena"
	main.room.add_child(npc)
	npc.global_position = Vector3(-2, 0, -2)
	await wait_physics_frames(2)
	assert_true(npc.visible)
	main.state.follow(&"elena")
	await wait_physics_frames(3)
	assert_false(npc.visible, "her character goes as she begins to follow, with no flag")
	assert_lt(_flat(main.followers()[0], npc), 0.3, "she stands where her character stood: no jump")
	main.state.unfollow(&"elena")
	await wait_physics_frames(3)
	assert_true(npc.visible)


func test_she_has_no_bar_even_hurt_in_a_fight() -> void:
	await _stage_with_elena()
	(main.find_child("Encounter") as Encounter).wake([&"EnemySpawnAmbush1"] as Array[StringName])
	var elena: Follower = main.followers()[0]
	elena.stats.take_damage(10)
	await wait_physics_frames(5)
	assert_true(main.hud.fight_marks().is_fight_on())
	assert_eq(main.hud.fight_marks().mark_rect(elena), Rect2())


## Hostiles closing on the leader from two sides have their middle on him: she still finds a place
## clear of both, rather than one between them.
func test_with_enemies_on_two_sides_of_him_she_holds_back_clear_of_both() -> void:
	arena = Arena.new(self)
	var alvar: Unit = arena.spawn(Arena.ALVAR, Vector3(0, 0, 0))
	var west: Unit = arena.spawn(Arena.CRUSADER, Vector3(-1.5, 0, 0))
	var east: Unit = arena.spawn(Arena.CRUSADER, Vector3(1.5, 0, 0))
	var elena: Follower = _elena_in_arena(Vector3(0, 0, 2.0))
	var brain := elena.get_node("Brain") as FollowerBrain
	brain.leader = alvar
	await wait_physics_frames(3)
	var hostiles: Array[Unit] = [west, east]
	var spot: Vector3 = brain._hold_back_spot(hostiles)
	assert_gte(Arena.flat(spot, west.global_position), FollowerBrain.KEEP_AWAY, "clear of the one")
	assert_gte(Arena.flat(spot, east.global_position), FollowerBrain.KEEP_AWAY, "clear of the other")
