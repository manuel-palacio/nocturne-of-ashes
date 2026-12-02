# tests/units/test_ranged.gd
extends GutTest
## The crossbowman (`RangedAttack`, `Bolt`, `RangedBrain`): keeps his distance where the floor allows,
## shoots a bolt that is seen in flight, about a second at range, and that hits a target standing in its
## line and misses one who has stepped out of it; a wall stops it and hides the target; reached, he
## fights badly and gives ground; stilled by the Baleful Eye he does not shoot. In the test room.

const ALVAR: PackedScene = preload("res://scenes/units/alvar.tscn")
const CROSSBOWMAN: PackedScene = preload("res://scenes/units/crossbowman.tscn")
const EYE: Gift = preload("res://resources/gifts/baleful_eye.tres")

var room: Room


func after_each() -> void:
	VaultFight.slow_down()


func before_each() -> void:
	# On game time, faster than the clock: every wait here is of game seconds (`VaultFight.speed_up()`).
	VaultFight.speed_up()
	room = await CaveBench.add_to(self)


## Adds `scene` at `at`; its brain kept and alerted when `thinking`, else taken out.
func _spawn(scene: PackedScene, at: Vector3, thinking: bool = false) -> Unit:
	var unit: Unit = scene.instantiate()
	var brain := unit.get_node_or_null(^"Brain") as CombatBrain
	if brain != null and not thinking:
		unit.remove_child(brain)
		brain.free()
	room.add_child(unit)
	unit.global_position = at
	if brain != null and thinking:
		brain.alerted = true
	return unit


func _ranged(unit: Unit) -> RangedAttack:
	return unit.get_node("Ranged") as RangedAttack


func _bolts() -> Array[Node]:
	return get_tree().get_nodes_in_group(&"bolts")


func test_the_crossbowman_is_a_kind_a_room_can_hold() -> void:
	assert_true(Encounter.KINDS.has(&"crossbowman"))
	assert_eq(Encounter.kind_scene(&"crossbowman"), CROSSBOWMAN)
	var archer: Unit = CROSSBOWMAN.instantiate()
	assert_true(archer.get_node("Brain") is RangedBrain)
	assert_true(archer.get_node("Ranged") is RangedAttack)
	assert_eq(archer.display_name, "Crossbowman")
	archer.free()


func test_he_keeps_his_distance_from_the_nearest_of_the_party() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(8, 0, 0), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, 0))
	await wait_seconds(3.0)
	var keep: float = _ranged(archer).keep_distance
	assert_gte(Arena.flat(archer.global_position, alvar.global_position), keep - RangedBrain.KEEP_SLACK - 0.3,
			"he backed away to his distance")
	assert_lte(Arena.flat(archer.global_position, alvar.global_position), _ranged(archer).attack_range)


func test_where_the_floor_ends_he_holds_and_shoots() -> void:
	# Against the room's east and south edges, the foe coming from the north-west: no place is farther.
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(14.5, 0, -9.5), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(9.5, 0, -4.5))
	watch_signals(_ranged(archer))
	await wait_seconds(2.0)
	assert_true(room.floor_rect.grow(1.0).has_point(Vector2(archer.global_position.x, archer.global_position.z)),
			"he stays on the floor")
	assert_signal_emitted(_ranged(archer), "shot")


func test_a_bolt_is_seen_in_flight_for_about_a_second_at_range_and_hits_who_stands_still() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(13, 0, 2))
	var alvar: Unit = _spawn(ALVAR, Vector3(0, 0, 2))
	await wait_physics_frames(2)
	var weapon: RangedAttack = _ranged(archer)
	var health: int = alvar.stats.health
	assert_true(weapon.try_shoot(alvar))
	var bolt: Bolt = _bolts()[0]
	assert_true(bolt.is_inside_tree())
	assert_true((bolt.get_node("Shaft") as MeshInstance3D).is_visible_in_tree(), "the shaft is drawn")
	var loosed: int = Engine.get_physics_frames()
	var flight: Array[float] = [-1.0]
	bolt.landed.connect(func(_on: Unit, _amount: int) -> void:
		flight[0] = float(Engine.get_physics_frames() - loosed) / VaultFight.BASE_TICKS)
	await wait_seconds(2.0)
	assert_between(flight[0], 0.8, 1.2, "13 m in about a second")
	assert_eq(alvar.stats.health, health - weapon.damage, "it hit him for its damage")


func test_a_bolt_misses_a_target_who_stepped_out_of_its_line() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(13, 0, 2))
	var alvar: Unit = _spawn(ALVAR, Vector3(3, 0, 2))
	await wait_physics_frames(2)
	var health: int = alvar.stats.health
	watch_signals(_ranged(archer))
	assert_true(_ranged(archer).try_shoot(alvar))
	var bolt: Bolt = _bolts()[0]
	watch_signals(bolt)
	await wait_physics_frames(10)
	alvar.global_position = Vector3(3, 0, 4)
	await wait_seconds(2.0)
	assert_false(is_instance_valid(bolt), "the bolt is gone")
	assert_eq(alvar.stats.health, health, "untouched")
	assert_signal_not_emitted(_ranged(archer), "hit")


func test_a_wall_hides_the_target_and_stops_a_bolt() -> void:
	# The wall block stands between x 7.5 and 8.5, z −8 to −6.
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, -7))
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, -7))
	await wait_physics_frames(2)
	assert_false(_ranged(archer).has_line(alvar))
	assert_false(_ranged(archer).try_shoot(alvar), "no shot through a wall")
	var bolt := Bolt.new()
	bolt.loose(archer, Vector3(12, 1.3, -7), Vector3(4, 1.3, -7), 14.0, 18.0, 20)
	room.add_child(bolt)
	var health: int = alvar.stats.health
	await wait_seconds(1.0)
	assert_false(is_instance_valid(bolt))
	assert_eq(alvar.stats.health, health)


func test_reached_he_fights_badly_and_gives_ground() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(8, 0, 0), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(6.6, 0, 0))
	var health: int = alvar.stats.health
	await wait_seconds(2.0)
	var melee: MeleeAttack = archer.get_node("Melee")
	assert_lte(melee.damage, 4, "a poor blow")
	assert_lt(alvar.stats.health, health, "he swung at the man upon him")
	assert_gt(Arena.flat(archer.global_position, alvar.global_position), _ranged(archer).reached_distance,
			"and gave ground")


func test_stilled_by_the_eye_he_does_not_shoot() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, 2), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, 2))
	await wait_physics_frames(2)
	var gifts: GiftUser = alvar.get_node("Gifts")
	gifts.gifts = [EYE] as Array[Gift]
	assert_true(gifts.use(0, archer), "the Eye on him")
	watch_signals(_ranged(archer))
	await wait_seconds(minf((EYE as BalefulEye).duration - 0.3, 3.0))
	assert_signal_not_emitted(_ranged(archer), "shot")
	assert_eq(_bolts().size(), 0)
	await wait_seconds((EYE as BalefulEye).duration + 0.5)
	assert_signal_emitted(_ranged(archer), "shot", "he shoots again once he is free")


func test_a_bolt_in_flight_stays_where_it_is_while_the_world_is_held() -> void:
	# The game brings its own room: the bench added for the others goes, so the two do not overlap.
	room.get_parent().remove_child(room)
	room.queue_free()
	await wait_physics_frames(2)
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	var main: Main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman"})})
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	var archer: Unit = main.enemies.filter(func(e: Unit) -> bool: return e.display_name == "Crossbowman")[0]
	main.player.global_position = Vector3(3, 0, 0)
	await wait_physics_frames(2)
	assert_true(_ranged(archer).try_shoot(main.player))
	await wait_physics_frames(6)
	var bolt: Bolt = _bolts()[0]
	main.set_paused(true)
	var held_at: Vector3 = bolt.global_position
	await wait_physics_frames(30)
	assert_eq(bolt.global_position, held_at, "held")
	assert_eq(main.hud.fight_marks().streaks_drawn(), 1, "and drawn")
	assert_eq(main.hud.fight_marks().word(archer), "Shooting", "who shot is marked")
	main.set_paused(false)
	await wait_physics_frames(10)
	assert_false(is_instance_valid(bolt) and bolt.global_position == held_at, "it flies on")
	assert_true((main.find_child("Encounter") as Encounter).has_shot_at_party(), "the room knows the party was shot at")
	Story.finish(main)


## Boots the game in the test room with crossbowmen only (at `EnemySpawnArcher1`, `…2`), every other
## marker empty; the bench added by `before_each` is taken out first, so the two do not overlap.
func _boot_with_archers() -> Main:
	room.get_parent().remove_child(room)
	room.queue_free()
	await wait_physics_frames(2)
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	state.set_flag(&"never_here")
	var game: Main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman", &"EnemySpawnArcher2": &"crossbowman"}
			bench.spawn_unless = {&"EnemySpawnGuard1": &"never_here"})})
	await wait_physics_frames(3)
	await VaultFight.settle(self, game)
	return game


## Two archers seeing Álvar take aim before the first bolt (`RangedAttack.aim_time`), the second a
## second after the first (`RangedAttack.volley_stagger`); their bolts of 50 come every 4 s, and the
## first volley leaves him standing from full.
func test_two_archers_take_aim_one_after_the_other_and_their_volley_does_not_kill() -> void:
	var game: Main = await _boot_with_archers()
	for member: Unit in game.party:
		member.health_floor = 0
	game.party[1].global_position = Vector3(-12, 0, 9)
	game.party[2].global_position = Vector3(-12, 0, 7)
	var shots: Array[float] = []
	var clock: Array[float] = [0.0]
	for enemy: Unit in game.enemies:
		var weapon: RangedAttack = _ranged(enemy)
		assert_eq(weapon.damage, 50, "a bolt of 50")
		assert_almost_eq(weapon.cooldown, 4.0, 0.001, "every 4 s")
		weapon.shot.connect(func(_b: Bolt, _t: Unit) -> void: shots.append(clock[0]))
	var taken: Array[int] = []
	game.player.was_hit.connect(func(amount: int, _source: Unit) -> void: taken.append(amount))
	game.player.global_position = Vector3(2, 0, 0)
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start < 4 * VaultFight.BASE_TICKS:
		await wait_physics_frames(1)
		clock[0] = float(Engine.get_physics_frames() - start) / VaultFight.BASE_TICKS
	assert_eq(shots.size(), 2, "one bolt each: %s" % [shots])
	assert_gte(shots[0], 1.3, "the first after taking aim")
	assert_gte(shots[1] - shots[0], 0.9, "the second a second later")
	assert_true(game.player.is_alive(), "the volley leaves him standing")
	assert_eq(taken, [50, 50] as Array[int], "both bolts landed on him")
	Story.finish(game)


## A shooting archer is in the fight: a fallen companion stays down while one shoots at the party.
func test_a_fallen_companion_stays_down_while_an_archer_shoots() -> void:
	var game: Main = await _boot_with_archers()
	var encounter := game.find_child("Encounter") as Encounter
	game.player.health_floor = 1
	game.player.global_position = Vector3(4, 0, 0)
	game.party[2].global_position = Vector3(-10, 0, 6)
	var zahra: Unit = game.party[1]
	zahra.global_position = Vector3(-10, 0, 8)
	await wait_physics_frames(2)
	zahra.take_hit(Arena.LETHAL)
	var shots: Array[int] = [0]
	for enemy: Unit in game.enemies:
		(enemy.get_node("Ranged") as RangedAttack).shot.connect(func(_b: Bolt, _t: Unit) -> void: shots[0] += 1)
	await wait_seconds(encounter.calm_time + 2.0)
	assert_gt(shots[0], 0, "they shot meanwhile")
	assert_true(encounter.fight_is_on(), "a shooting archer is a fight")
	assert_false(zahra.is_alive(), "she stays down while they shoot")
	Story.finish(game)


## With the wall block between them, he does not pace at his distance: he goes to a place at about his
## distance from which he sees his foe, and shoots from there.
func test_out_of_sight_he_finds_a_place_with_a_line_and_shoots() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, -7), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, -7))
	alvar.health_floor = 1
	await wait_physics_frames(2)
	assert_false(_ranged(archer).has_line(alvar), "the wall between them")
	watch_signals(_ranged(archer))
	await wait_seconds(5.0)
	assert_signal_emitted(_ranged(archer), "shot", "he found a line")
	assert_true(_ranged(archer).has_line(alvar))
	var settled: Vector3 = archer.global_position
	await wait_seconds(1.5)
	assert_lt(Arena.flat(archer.global_position, settled), 0.5, "and holds there, not pacing")


## A foe out of range he walks towards.
func test_he_walks_towards_a_foe_out_of_range() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(13, 0, 8), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(-13, 0, -8))
	alvar.health_floor = 1
	await wait_physics_frames(2)
	var before: float = Arena.flat(archer.global_position, alvar.global_position)
	await wait_seconds(2.0)
	assert_lt(Arena.flat(archer.global_position, alvar.global_position), before - 2.0)


## A block 1.5 m high, on the walls' layer, for an archer to stand on.
func _ledge(at: Vector3) -> void:
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 1.5, 2)
	shape.shape = box
	block.add_child(shape)
	room.add_child(block)
	block.global_position = at + Vector3(0, 0.75, 0)


func test_from_a_ledge_a_bolt_flies_down_the_line_and_hits() -> void:
	_ledge(Vector3(10, 0, 4))
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(10, 1.6, 4))
	var alvar: Unit = _spawn(ALVAR, Vector3(3, 0, 4))
	await wait_physics_frames(10)
	assert_gt(archer.global_position.y, 1.3, "on the ledge")
	var health: int = alvar.stats.health
	assert_true(_ranged(archer).try_shoot(alvar))
	await wait_seconds(1.2)
	assert_eq(alvar.stats.health, health - _ranged(archer).damage, "hit from above")


func test_from_a_ledge_a_bolt_misses_one_who_stepped_aside() -> void:
	_ledge(Vector3(10, 0, 4))
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(10, 1.6, 4))
	var alvar: Unit = _spawn(ALVAR, Vector3(3, 0, 4))
	await wait_physics_frames(10)
	var health: int = alvar.stats.health
	assert_true(_ranged(archer).try_shoot(alvar))
	await wait_physics_frames(6)
	alvar.global_position = Vector3(3, 0, 6)
	await wait_seconds(1.5)
	assert_eq(alvar.stats.health, health)


## A door that shows its leaf (shut) blocks sight and bolts; one without (open) does not.
func test_a_shut_door_blocks_sight_and_bolts_and_an_open_one_does_not() -> void:
	var door: Door = (load("res://scenes/rooms/door.tscn") as PackedScene).instantiate()
	room.add_child(door)
	door.global_position = Vector3(8, 0, 2)
	door.rotation.y = PI / 2
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, 2))
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, 2))
	await wait_physics_frames(3)
	assert_false(_ranged(archer).has_line(alvar), "shut")
	var bolt := Bolt.new()
	bolt.loose(archer, Vector3(12, 1.3, 2), Vector3(4, 1.3, 2), 14.0, 18.0, 20)
	room.add_child(bolt)
	var health: int = alvar.stats.health
	await wait_seconds(1.0)
	assert_eq(alvar.stats.health, health, "the shut door stopped it")
	door.shows_leaf = false
	assert_true(_ranged(archer).has_line(alvar), "open")
	assert_true(_ranged(archer).try_shoot(alvar))
	await wait_seconds(1.0)
	assert_lt(alvar.stats.health, health, "through the open door")


## A bolt passes a follower (out of every fight) and a figure standing as scenery (on no layer), and
## hits the foe behind them.
func test_a_bolt_passes_followers_and_figures_standing_as_scenery() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, 2))
	var elena: Unit = _spawn(load("res://scenes/units/elena.tscn"), Vector3(9, 0, 2))
	var scenery: Unit = _spawn(load("res://scenes/units/zahra.tscn"), Vector3(7, 0, 2))
	scenery.set_deferred(&"collision_layer", 0)
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, 2))
	await wait_physics_frames(3)
	var healths: Array[int] = [scenery.stats.health, alvar.stats.health]
	var bolt := Bolt.new()
	bolt.loose(archer, Vector3(12, 1.3, 2), Vector3(4, 1.3, 2), 14.0, 18.0, 20)
	room.add_child(bolt)
	await wait_seconds(1.0)
	assert_eq(scenery.stats.health, healths[0], "the figure standing as scenery is passed")
	assert_eq(alvar.stats.health, healths[1] - 20, "the foe behind is hit")
	assert_true(elena.is_inside_tree())


func test_a_bolt_in_flight_when_its_shooter_dies_still_lands() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, 2))
	var alvar: Unit = _spawn(ALVAR, Vector3(2, 0, 2))
	await wait_physics_frames(2)
	var health: int = alvar.stats.health
	assert_true(_ranged(archer).try_shoot(alvar))
	await wait_physics_frames(3)
	archer.take_hit(Arena.LETHAL)
	await wait_seconds(1.0)
	assert_eq(alvar.stats.health, health - _ranged(archer).damage)


## Walls on the world's layer round `at`, 2.5 m high and `half` metres out on every side, added under
## `parent`: nobody outside sees in, nobody inside sees out.
func _wall_in(parent: Node, at: Vector3, half: float) -> void:
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var block := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 2.5, half * 2.0 + 0.3) if side.x != 0.0 else Vector3(half * 2.0 + 0.3, 2.5, 0.3)
		shape.shape = box
		block.add_child(shape)
		parent.add_child(block)
		block.global_position = at + side * half + Vector3(0, 1.25, 0)


## An alerted archer who has no line to anyone and no place to shoot from is not in the fight: it does
## not hold `Encounter.fight_is_on()` for good, and a fallen companion rises after the calm time.
func test_an_archer_with_no_line_and_no_place_is_not_a_fight() -> void:
	var game: Main = await _boot_with_archers()
	var encounter := game.find_child("Encounter") as Encounter
	var inside := Vector3(-9, 0, 3)
	_wall_in(game.room, inside, 1.6)
	game.player.global_position = inside
	game.party[1].global_position = inside + Vector3(0.7, 0, 0.6)
	game.party[2].global_position = inside + Vector3(-0.7, 0, -0.6)
	for member: Unit in [game.party[1], game.party[2]]:
		var brain: Node = member.get_node_or_null(^"Brain")
		if brain != null:
			brain.set(&"enabled", false)
	for enemy: Unit in game.enemies:
		(enemy.get_node("Brain") as CombatBrain).alerted = true
	game.player.health_floor = 1
	# They come into range and find nowhere to see the party from.
	await wait_seconds(8.0)
	for enemy: Unit in game.enemies:
		assert_false((enemy.get_node("Ranged") as RangedAttack).has_line(game.player), "%s sees nobody" % enemy.name)
		assert_false((enemy.get_node("Ranged") as RangedAttack).engaged(), "%s is not engaged" % enemy.name)
	assert_false(encounter.fight_is_on(), "no fight while nobody can shoot anybody")
	var zahra: Unit = game.party[1]
	zahra.take_hit(Arena.LETHAL)
	assert_false(zahra.is_alive())
	await wait_seconds(encounter.calm_time + 1.0)
	assert_true(zahra.is_alive(), "she rises after the calm time")
	Story.finish(game)


## Past as many interactables in a row as it looks through (`SEEN_PAST`), the line is clear with nothing
## beyond them, and a wall beyond them still hides: the last ray is what finds it.
func test_a_wall_beyond_many_interactables_still_hides() -> void:
	var from := Vector3(-12, 1.3, 8)
	for i: int in RangedAttack.SEEN_PAST:
		var thing := Interactable.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.2, 2.0, 1.0)
		shape.shape = box
		thing.add_child(shape)
		room.add_child(thing)
		thing.global_position = from + Vector3(1.0 + i * 0.5, 0, 0)
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state
	assert_true(RangedAttack.obstacle(space, from, from + Vector3(12, 0, 0)).is_empty(), "seen past them, nothing beyond")
	_ledge(Vector3(-4, 0, 8))
	await wait_physics_frames(2)
	assert_false(RangedAttack.obstacle(space, from, from + Vector3(12, 0, 0)).is_empty(), "the wall beyond them hides")

## The place he found to shoot from is kept while he walks there: not looked for again each think.
func test_he_keeps_the_place_he_found_until_he_gets_there_or_his_foe_moves() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, -7), true)
	var alvar: Unit = _spawn(ALVAR, Vector3(4, 0, -7))
	alvar.health_floor = 1
	var brain := archer.get_node("Brain") as RangedBrain
	await wait_physics_frames(2)
	assert_false(_ranged(archer).has_line(alvar), "the wall between them")
	await wait_seconds(0.6)
	assert_eq(brain.place_searches, 1, "looked once, walking there")


## With nowhere to shoot from, he looks again only now and then, not every think.
func test_with_nowhere_to_shoot_from_he_looks_again_only_now_and_then() -> void:
	var inside := Vector3(-9, 0, -2)
	_wall_in(room, inside, 1.6)
	var alvar: Unit = _spawn(ALVAR, inside)
	alvar.health_floor = 1
	var archer: Unit = _spawn(CROSSBOWMAN, inside + Vector3(9, 0, 0), true)
	var brain := archer.get_node("Brain") as RangedBrain
	await wait_seconds(0.5)
	assert_eq(brain.place_searches, 1, "once in the first half second")
	await wait_seconds(1.0)
	assert_eq(brain.place_searches, 2, "and again a second later")


## Out of sight and nearer than his keeping distance, he does not back away: only a line or a foe upon
## him makes him give ground.
func test_with_no_line_he_does_not_back_away_from_a_near_foe() -> void:
	var inside := Vector3(-9, 0, -2)
	_wall_in(room, inside, 1.6)
	var alvar: Unit = _spawn(ALVAR, inside)
	alvar.health_floor = 1
	var archer: Unit = _spawn(CROSSBOWMAN, inside + Vector3(4.5, 0, 0), true)
	await wait_physics_frames(2)
	assert_false(_ranged(archer).has_line(alvar))
	var before: float = Arena.flat(archer.global_position, alvar.global_position)
	await wait_seconds(2.0)
	assert_lte(Arena.flat(archer.global_position, alvar.global_position), before + 0.3, "he did not back away")


## The place kept is looked for again when its foe has moved 2 m, and once he has reached it.
func test_he_looks_for_a_place_again_when_his_foe_moves_or_he_arrives() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(12, 0, 4))
	var alvar: Unit = _spawn(ALVAR, Vector3(-8, 0, 4))
	var brain := RangedBrain.new()
	archer.add_child(brain)
	await wait_physics_frames(2)
	brain.enabled = false
	var weapon := _ranged(archer)
	var first: Variant = brain._kept_place(alvar, weapon)
	assert_not_null(first)
	assert_eq(brain.place_searches, 1)
	brain._kept_place(alvar, weapon)
	assert_eq(brain.place_searches, 1, "kept")
	alvar.global_position += Vector3(0, 0, 1.5)
	brain._kept_place(alvar, weapon)
	assert_eq(brain.place_searches, 1, "kept while he moves less than 2 m")
	alvar.global_position += Vector3(0, 0, 1.0)
	var second: Variant = brain._kept_place(alvar, weapon)
	assert_eq(brain.place_searches, 2, "looked again once he has moved 2.5 m")
	archer.global_position = second as Vector3
	brain._kept_place(alvar, weapon)
	assert_eq(brain.place_searches, 3, "and once he has arrived")


## Of the places with a line, the nearest to him (flat) is taken, and a dry one over any in the water.
func test_he_takes_the_nearest_place_and_a_dry_one_over_water() -> void:
	var alvar: Unit = _spawn(ALVAR, Vector3(-9, 0, 0))
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(-13, 0, -6))
	var brain := RangedBrain.new()
	archer.add_child(brain)
	await wait_physics_frames(2)
	brain.enabled = false
	var weapon := _ranged(archer)
	var place: Variant = brain._place_with_a_line(alvar, weapon)
	assert_not_null(place)
	var nearest: float = INF
	for ring: float in [weapon.keep_distance, weapon.keep_distance - RangedBrain.KEEP_SLACK, weapon.keep_distance + RangedBrain.KEEP_SLACK]:
		for step: int in roundi(TAU / RangedBrain.SIGHT_STEP):
			var angle: float = step * RangedBrain.SIGHT_STEP
			var wanted: Vector3 = alvar.global_position + Vector3(cos(angle), 0, sin(angle)) * ring
			if absf(wanted.x) < 15.0 and absf(wanted.z) < 10.0:
				nearest = minf(nearest, Arena.flat(wanted, archer.global_position))
	assert_lt(Arena.flat(place as Vector3, archer.global_position), nearest + 0.6, "the nearest place")
	archer.global_position = Vector3(0, 0, 0)
	await wait_physics_frames(2)
	var dry: Variant = brain._place_with_a_line(alvar, weapon)
	assert_not_null(dry)
	assert_false(Water.is_wet(dry as Vector3), "a dry place, though one in the water is nearer: %s" % dry)
