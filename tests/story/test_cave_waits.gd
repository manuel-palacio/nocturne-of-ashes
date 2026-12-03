# tests/story/test_cave_waits.gd
extends GutTest
## What the Cave's moments wait for: no line by place and no staged conversation while a member of the
## party is in the Fury (a conversation would walk a raging member, whose walk becomes an attack on a
## companion); nobody struck during a conversation. The wall and the sergeant wait for the gallery's fight
## to be won; the doorway's five for the captain's line.

const HALL: StringName = &"hall_of_locks"

var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	main = null


func _boot(state: GameState) -> void:
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)


func _mark(mark_name: String) -> Vector3:
	return (main.room.find_child(mark_name) as Node3D).global_position


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


## The hall with its doorway won, its lock open and its four wardens awake.
static func _wardens_awake() -> GameState:
	var state: GameState = Descent.below(HALL, [&"captain_spoke", &"zahra_spoke_of_his_men", CaveDescent.WARDENS_WOKEN])
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(HALL, marker))
	for wheel: StringName in CaveWay.ORDER:
		state.set_flag(WheelLock.turned_flag(CaveWay.LOCK, wheel))
	state.set_flag(WheelLock.open_flag(CaveWay.LOCK))
	for marker: StringName in CaveDescent.WARDENS:
		state.set_flag(Encounter.woken_flag(HALL, marker))
	return state


## Álvar's Blood spent from 15 to 5, below his line: the Fury.
func _rage(unit: Unit) -> void:
	unit.stats.blood = 15
	await wait_physics_frames(1)
	unit.stats.spend_blood(10)
	await wait_physics_frames(1)


## The Fury begun as the last warden falls: `bled` and Gonzalo's word wait for it to pass and are said
## then; while either is on, nobody is in the Fury and nobody is struck.
func test_the_halls_last_words_wait_for_the_fury_to_pass() -> void:
	await _boot(_wardens_awake())
	VaultFight.speed_up()
	var wardens: Array[Unit] = []
	for marker: StringName in CaveDescent.WARDENS:
		wardens.append(_encounter().enemy_named(marker))
	for index: int in 3:
		wardens[index].take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	# Álvar past the hall's middle, where `bled` is said, his companions by him.
	main.player.global_position = _mark("Mark_Talk2") + Vector3(0, 0, -1.0)
	await _rage(main.player)
	assert_true(main.player.is_in_fury(), "in the Fury")
	wardens[3].take_hit(Arena.LETHAL)
	var said_in_fury: Array[String] = []
	var struck_talking: Array[String] = []
	var health: Dictionary = {}
	var ticks: int = 0
	while not main.state.has_flag(CaveDescent.GONZALO_SPOKE) and ticks < 60 * 60:
		await wait_physics_frames(1)
		ticks += 1
		var raging: bool = false
		for member: Unit in main.party:
			raging = raging or member.is_in_fury()
		if main.is_talking():
			if raging:
				said_in_fury.append(main.dialogue.line_text())
			for member: Unit in main.party:
				if health.has(member) and member.stats.health < int(health[member]):
					struck_talking.append("%s at '%s'" % [member.member_id, main.dialogue.line_text()])
			if not main.dialogue.line_text().is_empty():
				if not main.dialogue.choice_texts().is_empty():
					main.dialogue.choose(0)
				else:
					main.dialogue.advance()
		elif not raging and not main.state.has_flag(CaveDescent.NOTHING_BLED):
			# The Fury over and the hall quiet, he comes back to where `bled` is said.
			main.player.global_position = _mark("Mark_Talk2") + Vector3(0, 0, -1.0)
		for member: Unit in main.party:
			health[member] = member.stats.health
	assert_true(main.state.has_flag(CaveDescent.NOTHING_BLED), "bled said once the Fury passed")
	assert_true(main.state.has_flag(CaveDescent.GONZALO_SPOKE), "and Gonzalo's word")
	assert_eq(said_in_fury, [] as Array[String], "nothing said while anyone raged")
	assert_eq(struck_talking, [] as Array[String], "nobody struck during a conversation")


## The gallery with its stair's word said, its enemies' brains out (they stand where they are, nobody
## engaged), and the men-at-arms on the walk felled: the archers alive on the ledge.
func _gallery_with_the_archers_standing() -> void:
	await _boot(CaveWay.below(CaveDescent.FLOODED_GALLERY))
	await CaveWay.talk_through(self, main)
	for enemy: Unit in main.enemies:
		var brain: Node = enemy.get_node_or_null(^"Brain")
		if brain != null:
			enemy.remove_child(brain)
			brain.free()
	for marker: StringName in [&"EnemySpawnMan1", &"EnemySpawnMan2", &"EnemySpawnMan3"]:
		_encounter().enemy_named(marker).take_hit(Arena.LETHAL)
	main.state.set_flag(CaveDescent.FAITH_ASKED)
	await wait_physics_frames(3)


## The wall and the sergeant wait for the gallery's fight to be won: the men down and the archers alive
## on the ledge, Álvar in the sergeant's bay says nothing; the archers down, the wall is read and the
## sergeant met.
func test_the_wall_and_the_sergeant_wait_for_the_archers() -> void:
	await _gallery_with_the_archers_standing()
	# Deep in the bay, beyond the quiet's reach of the archers on the ledge.
	main.player.global_position = Vector3(13.0, 0, 9.0)
	await wait_physics_frames(60)
	assert_false(main.is_talking(), "nothing is said with the archers alive")
	assert_false(main.state.has_flag(CaveDescent.WALL_READ), "the wall waits")
	assert_false(main.state.has_flag(CaveDescent.SERGEANT_ANSWERED), "the sergeant waits")
	for marker: StringName in CaveDescent.ARCHERS:
		_encounter().enemy_named(marker).take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	main.player.global_position = _mark("Mark_Sergeant") + Vector3(-0.8, 0, 0)
	VaultFight.speed_up()
	await CaveWay.talk_through(self, main)
	assert_true(main.state.has_flag(CaveDescent.WALL_READ), "the wall read once the archers are down")
	assert_true(main.state.has_flag(CaveDescent.SERGEANT_ANSWERED), "and the sergeant met")


## The captain's line cannot be lost: the doorway's five stand held (staged, out of the fight) until it
## has been said, whatever holds it back (here Álvar arrives in the Fury, and nothing may be said until
## it passes), and wake when it has.
func test_the_doorways_five_wait_for_the_captains_line() -> void:
	# In the Fury from the moment the hall is entered, before anything can be said.
	main = Story.boot(self, Descent.below(HALL))
	main.player.stats.blood = 15
	main.player.stats.spend_blood(10)
	assert_true(main.player.is_in_fury(), "in the Fury on arriving")
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		assert_true(_encounter().is_staged(_encounter().enemy_named(marker)), "%s waits for the line" % marker)
	assert_false(main.is_talking(), "not in the Fury")
	VaultFight.speed_up()
	await wait_until(func() -> bool: return not main.player.is_in_fury(), 20.0)
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		var enemy: Unit = _encounter().enemy_named(marker)
		assert_true(enemy.is_alive() and _encounter().is_staged(enemy), "%s still waits, unharmed" % marker)
	await wait_until(func() -> bool: return main.is_talking(), 5.0)
	assert_true(main.is_talking(), "the captain speaks once the Fury has passed")
	await CaveWay.talk_through(self, main)
	assert_true(main.state.has_flag(CaveDescent.CAPTAIN_SPOKE))
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		assert_false(_encounter().is_staged(_encounter().enemy_named(marker)), "%s woken after the line" % marker)
	assert_eq(_encounter().enemies_awake(), 5, "the doorway's fight is on")


## A hall entered with the captain's line said (a reload after it) has the doorway's five awake.
func test_a_hall_entered_after_the_captains_line_has_the_five_awake() -> void:
	await _boot(Descent.below(HALL, [CaveDescent.CAPTAIN_SPOKE]))
	await wait_physics_frames(2)
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		assert_false(_encounter().is_staged(_encounter().enemy_named(marker)), "%s awake" % marker)
	assert_eq(_encounter().enemies_awake(), 5)
