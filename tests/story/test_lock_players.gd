# tests/story/test_lock_players.gd
extends GutTest
## The scripted person at the last lock (`LockPlayers`), in its test room against the stand-in named
## enemy: he reads what a player reads and acts as a player acts. No balance rows: those are tuned with
## the real fight.

const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const RITE_ENEMY: PackedScene = preload("res://tests/fixtures/units/rite_enemy.tscn")

var main: Main
var her: Unit
var fight: VaultFight


func after_each() -> void:
	Story.finish(main)


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	her = RITE_ENEMY.instantiate()
	# Her brain on (her Eye's hold lasts only while it is), but she goes for nobody on her own.
	(her.get_node("Brain") as CombatBrain).aggro_radius = 0.0
	main.find_child("Units").add_child(her)
	her.global_position = main.player.global_position + Vector3(0, 0, 3)
	main.enemies.append(her)
	await wait_physics_frames(2)
	var gifts: GiftUser = her.get_node("Gifts")
	for index: int in gifts.count():
		gifts._cooldowns[index] = 0.0
	fight = VaultFight.new(main, VaultFight.Kind.PLAYER)


func test_he_sees_her_and_whom_she_stills() -> void:
	await _boot()
	assert_eq(LockPlayers.centre(fight), her)
	var gifts: GiftUser = her.get_node("Gifts")
	gifts.use((her.get_node("Brain") as RiteBrain).eye_index(), main.party[1])
	await wait_process_frames(2)
	assert_eq(LockPlayers.stilled(fight), main.party[1])


func test_a_stilled_companion_is_freed_by_alvar_striking_her() -> void:
	await _boot()
	var zahra: Unit = main.party[1]
	var gifts: GiftUser = her.get_node("Gifts")
	gifts.use((her.get_node("Brain") as RiteBrain).eye_index(), zahra)
	await wait_process_frames(2)
	assert_true(LockPlayers.answerer().call(fight), "he acts")
	assert_eq(main.player.attack_target(), her, "Álvar goes for her")
	await wait_until(func() -> bool: return not zahra.is_stunned(), 6.0)
	assert_false(zahra.is_stunned(), "his blow freed her")


func test_he_steps_back_from_her_blow_seen_coming() -> void:
	await _boot()
	her.global_position = main.player.global_position + Vector3(0, 0, 1.2)
	# Zahra kept out of it: the blow is at Álvar.
	(main.party[1].get_node("Brain") as CombatBrain).enabled = false
	main.party[1].global_position = Vector3(-7, 0, -8)
	(her.get_node("Brain") as CombatBrain).alerted = true
	var gifts: GiftUser = her.get_node("Gifts")
	for index: int in gifts.count():
		gifts._cooldowns[index] = 999.0
	var watch: Callable = LockPlayers.answerer_watch()
	var before: Vector3 = main.player.global_position
	await wait_until(func() -> bool:
		watch.call(fight)
		fight._clock += 0.05
		return main.player.current_order() == Unit.Order.MOVE, 6.0)
	assert_eq(main.player.current_order(), Unit.Order.MOVE, "he moves out of it")
	await wait_seconds(0.6)
	assert_gt(Arena.flat(main.player.global_position, her.global_position), Arena.flat(before, her.global_position))


## The slow answerer steps out of her blow at Álvar only, and only once he has seen it a while
## (`LockPlayers.SLOW_REACTION`); a blow at a companion he leaves be.
func test_the_slow_answerer_steps_out_late_and_only_for_alvar() -> void:
	await _boot()
	(main.party[1].get_node("Brain") as CombatBrain).enabled = false
	var melee := her.get_node("Melee") as MeleeAttack
	var watch: Callable = LockPlayers.slow_answerer_watch()
	# A blow at Zahra: nothing.
	main.party[1].global_position = her.global_position + Vector3(1.0, 0, 0)
	melee._cooldown_left = 0.0
	melee.windup = 5.0
	melee.try_hit(main.party[1])
	for step: int in 20:
		watch.call(fight)
		fight._clock += 0.1
	assert_ne(main.player.current_order(), Unit.Order.MOVE, "not for a companion")
	melee.cancel()
	# A blow at Álvar: seen, then, 0.8 s later, a step away.
	main.player.global_position = her.global_position + Vector3(0, 0, -1.2)
	await wait_physics_frames(2)
	melee._cooldown_left = 0.0
	melee.try_hit(main.player)
	var moved_after: Array[float] = [-1.0]
	var started: float = fight.clock()
	for step: int in 12:
		watch.call(fight)
		if moved_after[0] < 0.0 and main.player.current_order() == Unit.Order.MOVE:
			moved_after[0] = fight.clock() - started
		fight._clock += 0.1
	assert_between(moved_after[0], LockPlayers.SLOW_REACTION, LockPlayers.SLOW_REACTION + 0.2, "he steps out, late")


## A round of the slow answerer: Álvar selected, Iron Sinew called, and her man clicked before her.
func test_the_slow_answerers_round() -> void:
	await _boot()
	var man: Unit = Encounter.CRUSADER.instantiate()
	main.find_child("Units").add_child(man)
	man.global_position = main.player.global_position + Vector3(2, 0, 0)
	main.enemies.append(man)
	main.state.learn(&"alvar", &"iron_sinew")
	main.player.stats.blood = main.player.stats.max_blood
	main.select(main.party[1])
	await wait_physics_frames(2)
	var round: Callable = LockPlayers.slow_answerer()
	assert_true(round.call(fight))
	assert_eq(main.selected, main.player, "Álvar first")
	assert_true(round.call(fight))
	await wait_physics_frames(3)
	assert_true(main.player.has_effect(&"iron_sinew"), "Iron Sinew")
	assert_eq(main.player.attack_target(), man, "her man, not her")
