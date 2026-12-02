# tests/story/test_fight_players.gd
extends GutTest
## The scripted players (`VaultFight`) play whatever room they were made in, and take a rule of the
## caller's before their own (`first`): where the fights below will add what each asks. Here, in the
## test room with a crossbowman, the rule stills him with the Baleful Eye, as a person would.

var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	main = null


func test_a_rule_of_the_callers_comes_first_and_plays_through_a_persons_calls() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman"}
			bench.spawn_unless = {&"EnemySpawnArcher2": &"never_here", &"EnemySpawnGuard1": &"never_here"})})
	await wait_physics_frames(3)
	main.state.set_flag(&"never_here")
	main.enter_room(CaveBench.ROOM_ID)
	await VaultFight.settle(self, main)
	assert_eq(main.enemies.size(), 1)
	var archer: Unit = main.enemies[0]
	main.player.global_position = archer.global_position + Vector3(-6, 0, 0)
	await wait_physics_frames(2)
	var fight := VaultFight.new(main, VaultFight.Kind.PLAYER)
	assert_eq(fight.room_id, CaveBench.ROOM_ID)
	var asked: Array[int] = [0]
	fight.first = func(player: VaultFight) -> bool:
		asked[0] += 1
		if archer.is_alive() and not archer.is_stunned():
			return player.rite_on(&"baleful_eye", archer)
		return false
	var stilled: Array[bool] = [false]
	archer.effects_changed.connect(func() -> void: stilled[0] = stilled[0] or archer.is_stunned())
	VaultFight.speed_up()
	var result: Dictionary = await fight.play(self, 20.0)
	VaultFight.slow_down()
	assert_gt(asked[0], 0, "asked each time the player acts")
	assert_true(stilled[0], "the Eye on the archer, by a key and a click")
	assert_eq(result["outcome"], "cleared", str(result))
