# tests/units/test_feeding_below.gd
extends GutTest
## Feeding below the first hall: an enemy kind can give no Blood (the locks' wardens: never a meal, never
## marked), and what a kind gives is its own number (`Unit.feed_value`), which a room can lower for every
## enemy on its floor (`Room.enemy_feed_value`).

const WARDEN: PackedScene = preload("res://scenes/units/warden.tscn")
const CROSSBOWMAN: PackedScene = preload("res://scenes/units/crossbowman.tscn")

var arena: Arena
var alvar: Unit


func after_each() -> void:
	VaultFight.slow_down()


func before_each() -> void:
	# On game time, faster than the clock: every wait here is of game seconds (`VaultFight.speed_up()`).
	VaultFight.speed_up()
	arena = Arena.new(self)
	alvar = arena.spawn(Arena.ALVAR, Vector3.ZERO)
	alvar.stats.blood = 20


func test_the_warden_is_a_kind_that_gives_no_blood() -> void:
	assert_true(Encounter.KINDS.has(&"warden"))
	assert_eq(Encounter.kind_scene(&"warden"), WARDEN)
	var warden: Unit = arena.spawn(WARDEN, Vector3(0, 0, 1.2))
	await wait_physics_frames(3)
	assert_false(warden.gives_blood)
	Arena.weaken(warden, 0.05)
	assert_false(alvar.can_feed_on(warden), "weakened, still no meal")
	alvar.order_feed(warden)
	assert_ne(alvar.current_order(), Unit.Order.FEED)


func test_a_kind_that_gives_no_blood_is_never_marked_and_a_click_strikes_it() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	var main: Main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnGuard1": &"warden", &"EnemySpawnArcher1": &"crusader"})})
	await wait_physics_frames(3)
	main.set_paused(true)
	main.player.stats.blood = 20
	var places: Array[Vector3] = [Vector3(2, 0, 0), Vector3(-2, 0, 1.5), Vector3(0, 0, -2.5)]
	for index: int in main.enemies.size():
		var enemy: Unit = main.enemies[index]
		Arena.weaken(enemy, 0.05)
		enemy.global_position = main.player.global_position + places[index]
	await wait_physics_frames(3)
	var warden: Unit = main.enemies.filter(func(e: Unit) -> bool: return not e.gives_blood)[0]
	var crusader: Unit = main.enemies.filter(func(e: Unit) -> bool: return e.display_name == "Crusader")[0]
	assert_false(warden.has_feed_mark(), "no mark on the warden")
	assert_true(crusader.has_feed_mark(), "the crusader is marked")
	assert_false(main.input.would_feed_on(warden))
	# A click on the weakened warden strikes him.
	main.set_paused(false)
	main.rig.snap_to_target()
	main.input.click_at(main.rig.camera().unproject_position(warden.global_position + Vector3.UP * 1.1))
	assert_eq(main.player.attack_target(), warden, "the click strikes")
	assert_eq(main.player.feed_target(), null, "and does not feed")
	Story.finish(main)


func test_a_feed_gives_the_kinds_own_value() -> void:
	var foe: Unit = arena.spawn(Arena.CRUSADER, Vector3(0, 0, 1.2))
	foe.feed_value = 30
	await wait_physics_frames(3)
	Arena.weaken(foe, 0.1)
	alvar.order_feed(foe)
	await wait_for_signal(alvar.fed, 5.0)
	assert_eq(alvar.stats.blood, 50, "20 and the kind's 30")


func test_by_default_a_feed_gives_the_drinkers_own_gain() -> void:
	var foe: Unit = arena.spawn(Arena.CRUSADER, Vector3(0, 0, 1.2))
	assert_eq(foe.feed_value, -1)
	await wait_physics_frames(3)
	Arena.weaken(foe, 0.1)
	alvar.order_feed(foe)
	await wait_for_signal(alvar.fed, 5.0)
	assert_eq(alvar.stats.blood, 20 + alvar.feed_gain)


func test_a_room_can_lower_the_feed_of_every_enemy_on_its_floor() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	var main: Main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnGuard1": &"warden", &"EnemySpawnArcher1": &"crossbowman"}
			bench.enemy_feed_value = 25)})
	await wait_physics_frames(3)
	main.set_paused(true)
	var meals: Array[Unit] = []
	for enemy: Unit in main.enemies:
		if enemy.gives_blood:
			meals.append(enemy)
		else:
			assert_false(enemy.gives_blood, "the warden still gives none")
	assert_eq(meals.size(), 2, "the crossbowman and the crusader")
	# Each fed on in turn: each gives the room's 25, whatever its kind's own.
	for meal: Unit in meals:
		main.player.stats.blood = 10
		meal.get_node("Brain").enabled = false
		Arena.weaken(meal, 0.05)
		meal.global_position = main.player.global_position + Vector3(1.2, 0, 0)
		main.set_paused(false)
		main.player.order_feed(meal)
		await wait_for_signal(main.player.fed, 5.0)
		main.set_paused(true)
		assert_eq(main.player.stats.blood, 35, "%s gave 25" % meal.display_name)
	Story.finish(main)
