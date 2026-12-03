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
