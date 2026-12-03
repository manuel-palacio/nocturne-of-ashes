# tests/story/test_cave_waits.gd
extends GutTest
## What the Cave's moments wait for: no line by place and no staged conversation while a member of the
## party is in the Fury (a conversation would walk a raging member, whose walk becomes an attack on a
## companion); nobody struck during a conversation.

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
