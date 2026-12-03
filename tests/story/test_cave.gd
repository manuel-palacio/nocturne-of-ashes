# tests/story/test_cave.gd
extends GutTest
## The descent below the first hall, played headless as a person plays it (`Descent`): from the cleared
## first hall to the voice behind the last door for each of the sergeant's three answers and both of
## Gonzalo's, with the Alma, the Blood and the flags each leaves, and what Zahra and Gonzalo say of what
## Álvar did before; the conversations said once each and never in a fight, in any order of walking and
## after a reload; the wheels in each case the review names; a fall in each fight restarting it with
## what was done kept, for a party with no Blood that still finishes; the three hints once each and in
## order; old saves at the old closing card and mid-vault going on down the stair; a descent in
## Spanish; Malakor's word for a party come back up; and the retreat upward losing nothing.

const FIXTURES: String = "res://tests/fixtures/saves/vault_end/"
const HAVEN: Resource = preload("res://dialogue/haven.dialogue")
## Seconds of game time a descent may take, falls and all.
const LIMIT: float = 900.0
## The conversations of a whole descent, in order, with two wrong orders turned at the wheels.
const ALL_TALKED: Array[String] = ["stair", "faith", "candle", "sergeant", "served", "captain", "his_men", "order", "opened",
	"bled", "gonzalo", "door"]
## The flags every descent leaves, whatever was answered.
const ALWAYS: Array[StringName] = [&"cave_stair_spoken", &"zahra_asked_of_faith", &"cave_wall_read", &"sergeant_answered",
	&"zahra_asked_gonzalo", &"captain_spoke", &"zahra_spoke_of_his_men", &"hall_of_locks_wardens_woken",
	&"nothing_bled_spoken", &"gonzalo_spoke", &"last_door_heard",
	&"flooded_gallery_cleared", &"hall_of_locks_cleared", &"hall_of_locks_wheels_open"]
const SERGEANT_FLAGS: Array[StringName] = [&"sergeant_fed", &"sergeant_drained", &"sergeant_left"]
const SERGEANT_FALLEN: StringName = &"flooded_gallery_fallen_EnemySpawnSergeantWounded"

var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	Language.apply("en")
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	main = null


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


func _boot(state: GameState) -> void:
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	VaultFight.speed_up()


## The first hall cleared, the party in it by its west door, which leads down now; with `flags` (what
## came before) and the Alma `alma`.
static func _at_the_stair(flags: Array[StringName], alma: int = GameState.CONSCIENCE_START) -> GameState:
	var state: GameState = PageBoot.haven_finished()
	state.set_flag(&"vault_cleared")
	state.entry = &"from_below"
	for flag: StringName in flags:
		state.set_flag(flag)
	state.change_conscience(alma - state.conscience)
	return state


## Goes down the first hall's west door, into the gallery.
func _go_down() -> void:
	(main.room.find_child("WestDoor") as Door).use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"flooded_gallery", "down the stair")


## What happens at the sergeant's choice, watched each step: Álvar's Blood as the choice is shown and
## once the answer is given, and the screen's darkness when the sergeant falls.
class ChoiceWatch:
	var before: int = -1
	var after: int = -1
	var fade_at_his_fall: float = -1.0

	func look(d: Descent) -> void:
		var main: Main = d.main
		if main.room.room_id != &"flooded_gallery":
			return
		if before < 0 and main.is_talking() and not main.dialogue.choice_texts().is_empty() and d.talked[-1] == "sergeant":
			before = main.player.stats.blood
		if before >= 0 and after < 0 and main.state.has_flag(&"sergeant_answered") and not main.is_talking():
			after = main.player.stats.blood
		var sergeant: Unit = (main.find_child("Encounter") as Encounter).enemy_named(&"EnemySpawnSergeantWounded")
		if sergeant != null and sergeant.is_alive() and not sergeant.has_meta(&"watched"):
			sergeant.set_meta(&"watched", true)
			sergeant.died.connect(func(_unit: Unit) -> void: fade_at_his_fall = main.hud.fade())


## Plays the descent from the gallery to the card as a careful person, with `choices` by cue and two
## wrong orders at the wheels first; `watch` is called every step.
func _descend(choices: Dictionary, watch: Callable = Callable()) -> Descent:
	var descent := Descent.new(main, choices).careful()
	descent.wrong_orders = [[&"moor"], [&"castile"]]
	descent.each_step = watch
	var why: String = await descent.play(self, LIMIT)
	VaultFight.slow_down()
	assert_eq(why, "heard", "the descent reaches the voice behind the last door: talked %s, falls %s" % [descent.talked, descent.falls])
	gut.p("the descent in %.0f s of game time; falls %s in %s; Blood %s" % [descent.clock(), descent.falls, descent.fell_in,
			descent.blood_at])
	return descent


func _assert_flags(set_flags: Array[StringName], unset: Array[StringName]) -> void:
	for flag: StringName in ALWAYS + set_flags:
		assert_true(main.state.has_flag(flag), "%s is set" % flag)
	for flag: StringName in unset:
		assert_false(main.state.has_flag(flag), "%s is not set" % flag)


## `lines` were said one straight after another, in this order.
func _assert_in_a_row(descent: Descent, lines: Array[String], why: String) -> void:
	var at: int = descent.lines.find(lines[0])
	assert_gte(at, 0, "%s: said %s" % [why, lines[0]])
	assert_eq(descent.lines.slice(at, at + lines.size()), lines, why)


func _assert_said(descent: Descent, lines: Array[String], not_lines: Array[String] = []) -> void:
	for line: String in lines:
		assert_true(descent.lines.has(line), "said: %s" % line)
	for line: String in not_lines:
		assert_false(descent.lines.has(line), "not said: %s" % line)


## A descent from the prologue's night (the boy sent to the gate), the captive spared and the letter
## said to have burned; the sergeant given a drink and left living, and Gonzalo told he will have to
## choose too.
func _feed_and_choose() -> Descent:
	await _boot(_at_the_stair([&"boy_spared", &"boy_at_gate", &"captive_spared", &"kept_letter"]))
	await _go_down()
	var watch := ChoiceWatch.new()
	var descent: Descent = await _descend({"sergeant": 0, "gonzalo": 0}, watch.look)
	descent.set_meta(&"watch", watch)
	return descent


func test_feeding_the_sergeant_and_telling_gonzalo_to_choose() -> void:
	var descent: Descent = await _feed_and_choose()
	var watch: ChoiceWatch = descent.get_meta(&"watch")
	assert_eq(descent.talked, ALL_TALKED, "each conversation once, in order")
	assert_eq(descent.talked_in_a_fight, [] as Array[String], "none while a fight is on")
	assert_eq(main.state.conscience, GameState.CONSCIENCE_START, "the Alma holds")
	assert_eq(watch.after, mini(watch.before + 60, main.player.stats.max_blood), "a drink of 60")
	_assert_flags([&"sergeant_fed", &"gonzalo_told_to_choose"], [&"sergeant_drained", &"sergeant_left", SERGEANT_FALLEN])
	_assert_said(descent, ["Zahra: Another crusader who cannot stand, friar. The last one you left breathing.",
		"Zahra: And before the captive? The night you died, was there another at your feet?",
		"Álvar: A boy, with a sword. I sent him to carry water at the gate.",
		"Zahra: Enough to walk on, and he keeps his life. A physician's measure. Does it feel like mercy?",
		"Zahra: He will sit by his lamp and wait for them. Who goes back to tell him?", "Álvar: Nobody.",
		"Zahra: The cross, the star, the castle: the kings in the order they held the city.",
		"Gonzalo: Then I will choose. When it comes, not before.",
		"Gonzalo: You told him the letter burned. It is at your belt still; you touch it when you think. I said nothing.",
		"A voice: ...quinque, sex, septem, octo...", "Álvar: Who is there?", "Elena: ...Álvar?"],
		["Zahra: Ah."])
	_assert_in_a_row(descent, ["Gonzalo: Whoever.",
		"Gonzalo: You told him the letter burned. It is at your belt still; you touch it when you think. I said nothing.",
		"Gonzalo: Then I will choose. When it comes, not before."], "the letter before the choice, his answer last")
	_assert_in_a_row(descent, ["A voice: ...quinque, sex, septem, octo...", "Álvar: Who is there?", "Elena: ...Álvar?"],
		"Álvar asks, and the counting stops")
	var lock := main.room.get_node("Wheels") as WheelLock
	assert_eq(lock.wrong_tries(), 2)
	for bar: String in ["Bar1", "Bar2", "Bar3"]:
		assert_almost_eq((main.room.find_child(bar) as Node3D).position.x, CaveDescent.BAR_DRAWN, 0.01, "%s drawn" % bar)
	# No card at the last door now: it opens from within and the party goes through to the first lock,
	# where a reload comes back.
	var on := LockWay.new(main, LockWay.End.NONE)
	await on.play(self, 60.0, func(w: LockWay) -> bool: return w.main.room.room_id == LastLock.FIRST_LOCK)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "through the last door")
	assert_false(main.is_closing_open(), "no card at the door")
	assert_true(main.state.following().has(&"elena"), "Elena with them")
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "a reload comes back there")


## From the Fragua's beginning (no night behind him: Zahra says nothing of a boy), the captive drained
## and the letter handed over; the sergeant drained, out of sight, and Gonzalo told to do as he was
## told.
func test_draining_the_sergeant_and_telling_gonzalo_to_do_as_he_was_told() -> void:
	await _boot(_at_the_stair([&"captive_dead", &"gave_letter"], 6))
	await _go_down()
	var watch := ChoiceWatch.new()
	var descent: Descent = await _descend({"sergeant": 1, "gonzalo": 1}, watch.look)
	assert_eq(main.state.conscience, 5, "the Alma down one")
	assert_eq(watch.after, main.player.stats.max_blood, "full")
	assert_gte(watch.fade_at_his_fall, 0.99, "he falls with the screen dark")
	_assert_flags([&"sergeant_drained", SERGEANT_FALLEN], [&"sergeant_fed", &"sergeant_left", &"gonzalo_told_to_choose"])
	_assert_said(descent, ["Zahra: Another crusader who cannot stand, friar. You know how the last one ended.",
		"Zahra: Full, then, and his men will come back to a dark lamp. Was that the hunger, friar, or the dark?",
		"Zahra: So nobody is left waiting for anybody. Does that make it lighter, friar?",
		"Gonzalo: I will. So will you.", "Gonzalo: You gave him her letter without a word. He will remember that you did."],
		["Zahra: And before the captive? The night you died, was there another at your feet?"])
	_assert_in_a_row(descent, ["Gonzalo: Whoever.", "Gonzalo: You gave him her letter without a word. He will remember that you did.",
		"Gonzalo: I will. So will you."], "the letter before the choice, his answer last")
	# Back in the gallery, he sits there no more (from the hall as Gonzalo's word left it).
	main.reload_checkpoint()
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"hall_of_locks")
	(main.room.find_child("BackDoor") as Door).use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, &"flooded_gallery")
	assert_null(_encounter().enemy_named(&"EnemySpawnSergeantWounded"), "nobody in the bay")


## The night's boy cut down, the captive drunk from; the sergeant left, thirsty, Alma at its height
## already, and Gonzalo told he will have to choose.
func test_leaving_the_sergeant_and_telling_gonzalo_to_choose() -> void:
	await _boot(_at_the_stair([&"boy_cut_down", &"kept_letter"], GameState.CONSCIENCE_MAX))
	await _go_down()
	var watch := ChoiceWatch.new()
	var descent: Descent = await _descend({"sergeant": 2, "gonzalo": 0}, watch.look)
	assert_eq(main.state.conscience, GameState.CONSCIENCE_MAX, "the Alma up one, to at most 10")
	assert_eq(watch.after, watch.before, "no Blood")
	_assert_flags([&"sergeant_left", &"gonzalo_told_to_choose"], [&"sergeant_fed", &"sergeant_drained", SERGEANT_FALLEN])
	_assert_said(descent, ["Zahra: Another crusader who cannot stand, friar. From the last one you drank a little, and let him be.",
		"Álvar: A boy, with a sword. I cut him down.", "Zahra: Ah.",
		"Zahra: You are thirsty, and you walked past a full cup. I will remember that.",
		"Zahra: You left him to wait for them, and you walk on thirsty. Was it worth it?"])


## The descent in Spanish, the sergeant left and Gonzalo told to do as he was told (another of the
## answers than the English descents' first): every line shown in Spanish, and the story's flags as the
## English descents leave for those answers.
func test_a_descent_in_spanish_plays_the_same_story() -> void:
	Language.apply("es")
	await _boot(_at_the_stair([&"boy_cut_down", &"kept_letter"]))
	await _go_down()
	var descent: Descent = await _descend({"sergeant": 2, "gonzalo": 1})
	_assert_flags([&"sergeant_left"], [&"sergeant_fed", &"sergeant_drained", &"gonzalo_told_to_choose", SERGEANT_FALLEN])
	_assert_said(descent, ["Álvar: Un muchacho, con una espada. Acabé con él.",
		"Zahra: Tienes sed y has pasado de largo junto a una copa llena. Me acordaré.",
		"Zahra: Lo has dejado esperándolos, y tú sigues adelante con sed. ¿Ha valido la pena?",
		"Zahra: Te has santiguado cuando han parado los virotes. ¿Todavía te sirve?", "Gonzalo: Es la mía.",
		"Álvar: No ha sangrado nada.", "Álvar: ¿Quién anda ahí?", "Elena: ¿...Álvar?",
		"Gonzalo: Lo haré. Y tú también.", "Una voz: ...quinque, sex, septem, octo..."])
	for line: String in descent.lines:
		assert_false(line.contains(" friar") or line.contains(" the "), "Spanish: %s" % line)


## The gallery's fight won, Álvar at the sergeant's bay with `blood`: answers the sergeant with `choice`
## and returns Álvar's Blood once the answer is given.
func _answer_the_sergeant(choice: int, blood: int) -> int:
	await _boot(Descent.below(&"flooded_gallery", [&"cave_stair_spoken"]))
	for marker: StringName in CaveDescent.GALLERY_FIGHT:
		_encounter().enemy_named(marker).take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	main.player.stats.spend_blood(main.player.stats.blood - blood)
	main.player.global_position = (main.room.find_child("Mark_Sergeant") as Node3D).global_position
	var descent := Descent.new(main, {"sergeant": choice})
	await descent.play(self, 120.0, func(d: Descent) -> bool: return d.main.state.has_flag(&"sergeant_answered") and not d.main.is_talking())
	return main.player.stats.blood


func test_leaving_the_sergeant_raises_the_alma_by_one() -> void:
	var alma: int = Descent.below(&"flooded_gallery").conscience
	var blood: int = await _answer_the_sergeant(2, 20)
	assert_eq(main.state.conscience, alma + 1)
	assert_eq(blood, 20, "no Blood")


## The drink and the drain told apart: from 20, a drink gives 60 and the drain fills.
func test_the_drink_gives_sixty_and_the_drain_fills() -> void:
	assert_eq(await _answer_the_sergeant(0, 20), 80, "a drink of 60")
	Story.finish(main)
	main.queue_free()
	await wait_physics_frames(3)
	assert_eq(await _answer_the_sergeant(1, 20), 100, "drained, full")


## A party with no Blood at all, falling once in each fight as it wakes: each fall restarts that fight
## alone, with what was done before it kept (the conversations not said again, the sergeant's answer, the
## wheels' state); and it still reaches the last door.
func test_a_party_with_no_blood_falling_in_each_fight_still_finishes() -> void:
	var state: GameState = _at_the_stair([])
	for member: StringName in GameState.MEMBERS:
		state.set_vitals(member, -1, 0)
	await _boot(state)
	await _go_down()
	var felled: Dictionary = {}
	var kept: Array[String] = []
	var watch := func(d: Descent) -> void:
		for label: String in d.blood_at:
			if felled.has(label) or not d.main.player.is_alive() or d.main.is_talking():
				continue
			felled[label] = true
			if label == "doorway":
				kept.append("sergeant answered %s" % d.main.state.has_flag(&"sergeant_answered"))
			if label == "wardens":
				kept.append("lock open %s" % (d.main.room.get_node("Wheels") as WheelLock).is_open())
			d.main.player.health_floor = 0
			d.main.player.take_hit(Arena.LETHAL)
	var descent := Descent.new(main, {}).careful()
	descent.each_step = watch
	var why: String = await descent.play(self, LIMIT)
	VaultFight.slow_down()
	assert_eq(why, "heard", "a party with no Blood finishes: talked %s, falls %s" % [descent.talked, descent.falls])
	assert_eq(int(descent.falls.get(&"flooded_gallery", 0)), 1, "a fall in the gallery")
	assert_gte(int(descent.falls.get(&"hall_of_locks", 0)), 2, "one at the doorway and one with the wardens")
	assert_eq(kept, ["sergeant answered true", "lock open true"] as Array[String])
	for cue: String in ["stair", "candle", "sergeant", "captain", "opened"]:
		assert_eq(descent.talked.count(cue), 1, "%s said once, falls and all: %s" % [cue, descent.talked])
	gut.p("dry, falling: %.0f s, falls %s, Blood %s" % [descent.clock(), descent.falls, descent.blood_at])


## The candle and the sergeant, whichever way the gallery's east end is come to: straight into the
## sergeant's bay, the wall is read first; and a reload with the wall read brings the sergeant again,
## the wall never.
func test_the_east_end_says_the_wall_first_whatever_the_way_and_once_after_a_reload() -> void:
	await _boot(Descent.below(&"flooded_gallery", [&"cave_stair_spoken"]))
	for marker: StringName in CaveDescent.GALLERY_FIGHT:
		_encounter().enemy_named(marker).take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	assert_false(main.is_talking(), "nothing before the east end")
	main.player.global_position = (main.room.find_child("Mark_Sergeant") as Node3D).global_position
	var descent := Descent.new(main, {"sergeant": 0})
	await descent.play(self, 60.0, func(d: Descent) -> bool: return d.main.state.has_flag(&"cave_wall_read") and d.talked.size() >= 3)
	assert_eq(descent.talked, ["faith", "candle", "sergeant"] as Array[String], "Zahra's question, the wall, then the sergeant")
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_true(main.state.has_flag(&"cave_wall_read"), "the wall kept")
	assert_false(main.state.has_flag(&"sergeant_answered"), "the sergeant's conversation cut short")
	main.player.global_position = (main.room.find_child("Mark_Talk3") as Node3D).global_position + Vector3(1, 0, 0)
	var again := Descent.new(main, {"sergeant": 0})
	await again.play(self, 60.0, func(d: Descent) -> bool: return d.main.state.has_flag(&"sergeant_answered") and not d.main.is_talking())
	assert_eq(again.talked, ["sergeant"] as Array[String], "the sergeant again, the wall never")
	# The way on waits for the answer, and opens once it is given.
	assert_false((main.room.find_child("OnDoor") as Door).is_locked(main.state))


## A player who walks Zahra ahead to the candle's niche and follows with Álvar a few steps behind hears
## the wall read: a line across the way is said once a companion has passed it with the leader near.
func test_a_companion_walked_to_the_candle_with_alvar_behind_reads_the_wall() -> void:
	await _boot(Descent.below(&"flooded_gallery", [&"cave_stair_spoken", CaveDescent.FAITH_ASKED]))
	for marker: StringName in CaveDescent.GALLERY_FIGHT:
		_encounter().enemy_named(marker).take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	var talk3: Vector3 = (main.room.find_child("Mark_Talk3") as Node3D).global_position
	var zahra: Unit = null
	for member: Unit in main.party:
		if member.member_id == &"zahra":
			zahra = member
	(zahra.get_node("Brain") as CombatBrain).enabled = false
	zahra.global_position = talk3 + Vector3(1.5, 0, 0)
	main.player.global_position = talk3 + Vector3(-3.0, 0, 0)
	await wait_until(func() -> bool: return main.is_talking(), 3.0)
	assert_true(main.is_talking(), "the wall's line begins")
	await CaveWay.talk_through(self, main)
	assert_true(main.state.has_flag(&"cave_wall_read"), "the wall read")


## Fought from the dry way round, past the candle's niche: the wall's line waits while the fight is on
## and is still said once it is won, before the sergeant.
func test_a_fight_from_the_dry_way_round_leaves_the_wall_to_be_read_after() -> void:
	await _boot(Descent.below(&"flooded_gallery", [&"cave_stair_spoken"]))
	var east: Vector3 = (main.room.find_child("Mark_Talk3") as Node3D).global_position + Vector3(1.5, 0, 0)
	for index: int in main.party.size():
		main.party[index].global_position = east + Vector3(0, 0, 0.8 * index)
	await wait_until(func() -> bool: return _encounter().fight_is_on(), 10.0)
	var descent := Descent.new(main, {"sergeant": 2}).careful()
	var why: String = await descent.play(self, 400.0, func(d: Descent) -> bool:
			return d.main.state.has_flag(CaveDescent.SERGEANT_ANSWERED) and not d.main.is_talking())
	VaultFight.slow_down()
	assert_eq(why, "done", "talked %s, falls %s" % [descent.talked, descent.falls])
	assert_eq(descent.talked_in_a_fight, [] as Array[String], "nothing said while the fight is on")
	assert_eq(descent.talked, ["faith", "candle", "sergeant"] as Array[String], "the question, the wall, the sergeant, once each")
	assert_true(main.state.has_flag(&"flooded_gallery_cleared"), "the fight was fought first")


## The gallery's way on, used: with the fight on it names the guard; with the fight won and the sergeant
## not yet answered, it says someone in the bay is waiting (in English and Spanish); once he has his
## answer it opens.
func test_the_way_on_waits_for_the_sergeants_answer() -> void:
	await _boot(Descent.below(&"flooded_gallery", [&"cave_stair_spoken"]))
	VaultFight.slow_down()
	var door := main.room.find_child("OnDoor") as Door
	var notice := main.hud.find_child("NoticeLabel") as Label
	assert_true(door.use(main.player), "used with the fight on")
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"flooded_gallery")
	assert_eq(main.hud.notice(), "Not with the gallery's guard at your back.")
	for enemy: Unit in main.enemies.duplicate():
		if CaveDescent.GALLERY_FIGHT.has(enemy.get_meta(&"marker", &"")):
			enemy.take_hit(Arena.LETHAL)
	await wait_until(func() -> bool: return main.state.has_flag(&"flooded_gallery_cleared"), 5.0)
	assert_false(main.state.has_flag(CaveDescent.SERGEANT_ANSWERED))
	await wait_physics_frames(3)
	if main.is_talking():
		main.dialogue.stop()
		await wait_physics_frames(3)
	main.hud.hide_notice()
	assert_true(door.use(main.player), "used with the fight won")
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"flooded_gallery")
	assert_eq(main.hud.notice(), "Not yet. Someone in the bay is still waiting on you.")
	Language.apply("es")
	await wait_physics_frames(2)
	assert_eq(notice.text, "Aún no. Alguien en el recodo sigue esperándote.")
	Language.apply("en")
	main.state.set_flag(CaveDescent.SERGEANT_ANSWERED)
	assert_true(door.use(main.player), "used once he has his answer")
	await wait_until(func() -> bool: return main.room.room_id == &"hall_of_locks", 5.0)
	assert_eq(main.room.room_id, &"hall_of_locks", "it opens")


## In the hall the doorway's guard comes first: the wheels will not turn while it fights, wherever it
## stands; once it is down Zahra's word on the sergeant's men waits for the party to come into the
## doorway, where the fallen lie before it.
func test_no_wheel_turns_while_the_doorways_fight_is_on_and_zahra_waits_for_the_hall() -> void:
	await _boot(Descent.below(&"hall_of_locks", [&"captain_spoke"]))
	var lock := main.room.get_node("Wheels") as WheelLock
	main.player.health_floor = 1
	await wait_until(func() -> bool: return _encounter().fight_is_on(), 10.0)
	var zahra: Unit = main.party[1]
	assert_false(lock.turn(lock.wheel(&"goth"), zahra), "refused while the fight is on")
	assert_true(lock.turned_ids().is_empty())
	assert_eq(main.hud.notice(), "Not while the fight goes on")
	await CaveWay.fell_the_awake(self, main)
	# In the antechamber, short of the doorway.
	main.player.global_position = Vector3(0, 0, 11.6)
	await wait_seconds(1.0)
	assert_false(main.state.has_flag(&"zahra_spoke_of_his_men"), "not short of the doorway")
	main.player.global_position = (main.room.find_child("Mark_Doorway") as Node3D).global_position + Vector3(0, 0, -0.5)
	await wait_until(func() -> bool: return main.is_talking(), 3.0)
	await CaveWay.talk_through(self, main)
	assert_true(main.state.has_flag(&"zahra_spoke_of_his_men"), "in the doorway")
	# Said once the three have stepped clear into the hall, the fallen behind them.
	var clear: Vector3 = (main.room.find_child("Mark_Talk2") as Node3D).global_position
	assert_lt(Vector2(main.player.global_position.x - clear.x, main.player.global_position.z - clear.z).length(), 0.8,
			"Álvar stepped clear of the fallen")
	for member: Unit in main.party:
		assert_lt(member.global_position.distance_to(main.player.global_position), 2.5, "%s beside him" % member.member_id)


## The wheels below: a companion turning pays the bite from her own Blood, never her health; one with no
## Blood pays nothing; after two wrong orders Zahra says the order, once, not after a third; a reload
## after one and after two right turns gives them back; leaving and coming back keeps them; and the
## kings' order opens it, whereon the bars draw and the wardens wake.
func test_the_wheels_below() -> void:
	var state: GameState = CaveWay.below(&"hall_of_locks")
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(&"hall_of_locks", marker))
	state.set_flag(&"hall_of_locks_cleared")
	state.set_vitals(&"zahra", -1, 50)
	state.set_vitals(&"gonzalo", -1, 0)
	main = Story.boot(self, state)
	await wait_physics_frames(5)
	var lock := main.room.get_node("Wheels") as WheelLock
	var zahra: Unit = main.party[1]
	var gonzalo: Unit = main.party[2]
	assert_true(lock.turn(lock.wheel(&"moor"), zahra))
	assert_eq(zahra.stats.blood, 35, "Zahra pays the bite")
	assert_eq(zahra.stats.health, zahra.stats.max_health, "never with her health")
	assert_eq(main.hud.notice(), "The lock bites. Every wheel turns back.")
	assert_true(lock.turn(lock.wheel(&"castile"), gonzalo))
	assert_eq(gonzalo.stats.blood, 0)
	assert_eq(gonzalo.stats.health, gonzalo.stats.max_health, "Gonzalo, with no Blood, pays nothing")
	await wait_until(func() -> bool: return main.is_talking(), 3.0)
	assert_true(main.is_talking(), "after two wrong orders Zahra works it out")
	await CaveWay.talk_through(self, main)
	assert_true(main.state.has_flag(&"zahra_said_the_order"))
	assert_true(lock.turn(lock.wheel(&"castile"), main.player))
	await wait_seconds(1.0)
	assert_false(main.is_talking(), "once: not after a third")
	assert_eq(lock.wrong_tries(), 3)
	lock.turn(lock.wheel(&"goth"), main.player)
	main.reload_checkpoint()
	await wait_physics_frames(4)
	lock = main.room.get_node("Wheels") as WheelLock
	assert_eq(lock.turned_ids(), [&"goth"] as Array[StringName], "one turn kept through a reload")
	assert_true(lock.wheel(&"goth").is_turned(), "and shown turned")
	lock.turn(lock.wheel(&"moor"), main.player)
	(main.room.find_child("BackDoor") as Door).use(main.player)
	await wait_physics_frames(5)
	(main.room.find_child("OnDoor") as Door).use(main.player)
	await wait_physics_frames(5)
	lock = main.room.get_node("Wheels") as WheelLock
	assert_eq(lock.turned_ids(), [&"goth", &"moor"] as Array[StringName], "two kept through leaving and coming back")
	assert_true(lock.turn(lock.wheel(&"castile"), main.player))
	assert_true(lock.is_open())
	await wait_until(func() -> bool: return main.is_talking(), 3.0)
	await CaveWay.talk_through(self, main)
	for bar: String in ["Bar1", "Bar2"]:
		assert_almost_eq((main.room.find_child(bar) as Node3D).position.x, CaveDescent.BAR_DRAWN, 0.01, "%s drawn" % bar)
	assert_almost_eq((main.room.find_child("Bar3") as Node3D).position.x, 0.0, 0.01, "the last bar holds")
	for marker: StringName in CaveDescent.WARDENS:
		assert_false(_encounter().is_staged(_encounter().enemy_named(marker)), "%s awake" % marker)


## The three hints below, each once, in their order: the archers on the first bolt shot at the party,
## the doorway once its captain stands awake, the scarce Blood once the party's falls under a third;
## seen, none comes again, in the next room or after a reload.
func test_the_hints_below_come_once_each_and_in_order() -> void:
	await _boot(Descent.below(&"flooded_gallery", [&"cave_stair_spoken"]))
	VaultFight.slow_down()
	var hints := main.find_child("Hints") as Hints
	var shown: Array[StringName] = []
	hints.shown.connect(func(id: StringName) -> void: shown.append(id))
	for id: StringName in [&"move", &"door", &"sergeant", &"feed", &"rites", &"dry", &"fury", &"pause", &"breath"]:
		main.state.set_flag(Hints.flag(id))
	main.player.health_floor = 1
	var archer: Unit = _encounter().enemy_named(&"EnemySpawnArcher1")
	main.player.global_position = archer.global_position + Vector3(0, 0, 8.0)
	await wait_until(func() -> bool: return _encounter().has_shot_at_party(), 15.0)
	await wait_until(func() -> bool: return main.state.has_flag(Hints.flag(&"archers")), 10.0)
	assert_eq(main.hud.notice(), hints.text_of(&"archers"))
	await CaveWay.fell_the_awake(self, main)
	main.state.set_flag(&"sergeant_answered")
	main.state.set_flag(&"captain_spoke")
	(main.room.find_child("OnDoor") as Door).use(main.player)
	await wait_physics_frames(5)
	main.player.health_floor = 1
	await wait_until(func() -> bool: return main.state.has_flag(Hints.flag(&"doorway")), 15.0)
	for member: Unit in main.party:
		member.stats.spend_blood(member.stats.blood)
	await wait_until(func() -> bool: return main.state.has_flag(Hints.flag(&"scarce")), 15.0)
	assert_eq(shown.filter(func(id: StringName) -> bool: return id in [&"archers", &"doorway", &"scarce"]),
			[&"archers", &"doorway", &"scarce"] as Array[StringName], "once each, in order: %s" % [shown])
	main.reload_checkpoint()
	await wait_physics_frames(4)
	main.player.health_floor = 1
	await wait_seconds(Hints.GAP * 2.0)
	assert_eq(shown.filter(func(id: StringName) -> bool: return id in [&"archers", &"doorway", &"scarce"]).size(), 3,
			"none again after a reload: %s" % [shown])


## Stone, said once: the first plain blow a warden turns brings the hint; a Rite's wound and a blow
## with Iron Sinew, taken whole, do not.
func test_the_first_plain_blow_a_warden_turns_says_what_stone_is() -> void:
	main = Story.boot(self, CaveWay.below(&"hall_of_locks"))
	await wait_physics_frames(5)
	for id: StringName in (main.find_child("Hints") as Hints).order():
		if id != &"stone":
			main.state.set_flag(Hints.flag(id))
	main.player.health_floor = 1
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	await CaveWay.open_the_lock(self, main)
	var warden: Unit = _encounter().enemy_named(CaveDescent.WARDENS[0])
	assert_false(_encounter().is_staged(warden), "awake")
	# The companions held, so no blow but the test's lands on a warden.
	for member: Unit in main.party:
		if member != main.player:
			member.process_mode = Node.PROCESS_MODE_DISABLED
	assert_false(_encounter().has_turned_a_blow(), "nothing turned yet")
	warden.take_hit(10, main.party[2], true)
	assert_false(_encounter().has_turned_a_blow(), "a Rite cuts through: nothing turned")
	var sinew := StatusEffect.new()
	sinew.id = &"iron_sinew"
	sinew.duration = 5.0
	main.player.add_effect(sinew)
	warden.take_hit(10, main.player)
	assert_false(_encounter().has_turned_a_blow(), "nor a blow with Iron Sinew")
	main.player.remove_effect(&"iron_sinew")
	warden.take_hit(10, main.player)
	assert_true(_encounter().has_turned_a_blow(), "a plain blow is turned")
	await wait_until(func() -> bool: return main.state.has_flag(Hints.flag(&"stone")), 10.0)
	assert_eq(main.hud.notice(), "Stone turns a plain blow. A Rite cuts through.")


## Down the stair, the descent begins as for any party: Gonzalo's word at its foot, then the gallery's
## fight. This is the seam: an old save reaches the state a new descent starts from (a cleared first
## hall, the party by its west door), and from there the descents above, which begin from a cleared
## first hall, prove it can be finished to the last door.
func _the_descent_begins() -> void:
	await _go_down()
	var descent := Descent.new(main, {})
	var why: String = await descent.play(self, 60.0, func(d: Descent) -> bool:
			return d.main.state.has_flag(CaveDescent.STAIR_SPOKEN) and not d.main.is_talking())
	VaultFight.slow_down()
	assert_eq(why, "done", "Gonzalo's word at the stair's foot: %s" % [descent.talked])
	assert_eq(descent.talked, ["stair"] as Array[String])
	assert_false(main.is_cleared(), "the gallery's fight is next")


## A save at the old closing card goes down the stair, where the descent begins.
func test_a_save_at_the_old_closing_card_goes_on_down() -> void:
	await _boot(_fixture("at_the_closing_card.json"))
	assert_eq(main.room.room_id, &"vault")
	await _the_descent_begins()


## A save in the middle of the vault's fight: the fight won, then down, where the descent begins.
func test_a_save_mid_vault_wins_its_fight_and_goes_on_down() -> void:
	await _boot(_fixture("mid_vault.json"))
	assert_eq(main.room.room_id, &"vault")
	for attempt: int in 6:
		var fight := VaultFight.new(main, VaultFight.Kind.PLAYER)
		var result: Dictionary = await fight.play(self, 240.0)
		if result.outcome == "cleared":
			break
		main.reload_checkpoint()
		await wait_physics_frames(4)
	assert_true(main.is_cleared(), "the first hall won")
	await _the_descent_begins()


func _fixture(file: String) -> GameState:
	var store := SaveStore.new()
	store.path = "user://test_cave_fixture_%d.json" % randi()
	var out := FileAccess.open(store.path, FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(FIXTURES + file))
	out.close()
	var state: GameState = store.load_state()
	store.clear()
	return state


## Malakor's word for a party come back up to the Fragua: the cistern won, then the wheels turned, then
## the voice behind the last door heard.
func test_malakor_has_a_word_for_the_gallery_won_and_the_wheels_turned() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = &"haven"
	state.entry = &"from_vault"
	state.set_flag(&"vault_cleared")
	state.set_flag(&"flooded_gallery_cleared")
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	main.talk(HAVEN, "malakor")
	await wait_physics_frames(2)
	assert_eq(main.dialogue.line_text(), "The cistern is yours, then. The hall of the locks lies beyond it. Do not come up to me with half a thing done.")
	await CaveWay.talk_through(self, main)
	main.state.set_flag(&"hall_of_locks_wheels_open")
	main.talk(HAVEN, "malakor")
	await wait_physics_frames(2)
	assert_eq(main.dialogue.line_text(), "The wheels have turned below. I felt the old house shift under the city. Go back down.")
	await CaveWay.talk_through(self, main)
	main.state.set_flag(&"last_door_heard")
	main.talk(HAVEN, "malakor")
	await wait_physics_frames(2)
	assert_eq(main.dialogue.line_text(), "You heard her, then. Behind the last door, counting. Go back down, and wait for my word.")
	await CaveWay.talk_through(self, main)


## From the hall in the middle of the wardens' fight, back up the stair to the Fragua and down again:
## nothing is lost (the lock open, the answers given, the wardens awake on coming back).
func test_the_retreat_upward_loses_nothing() -> void:
	var state: GameState = CaveWay.below(&"hall_of_locks")
	for marker: StringName in CaveDescent.DOORWAY_FIGHT:
		state.set_flag(Encounter.fallen_flag(&"hall_of_locks", marker))
	main = Story.boot(self, state)
	await wait_physics_frames(5)
	main.player.health_floor = 1
	await CaveWay.open_the_lock(self, main)
	for step: Array in [["BackDoor", &"flooded_gallery"], ["StairUp", &"vault"], ["StairUp", &"haven"], ["StairDoor", &"vault"],
			["WestDoor", &"flooded_gallery"], ["OnDoor", &"hall_of_locks"]]:
		await CaveWay.talk_through(self, main)
		(main.room.find_child(step[0]) as Door).use(main.player)
		await wait_physics_frames(5)
		assert_eq(main.room.room_id, step[1], "through %s" % step[0])
	assert_true((main.room.get_node("Wheels") as WheelLock).is_open(), "the lock still open")
	for flag: StringName in [&"sergeant_answered", &"cave_wall_read", &"hall_of_locks_wardens_woken"]:
		assert_true(main.state.has_flag(flag), "%s kept" % flag)
	var awake: int = 0
	for marker: StringName in CaveDescent.WARDENS:
		awake += 0 if _encounter().is_staged(_encounter().enemy_named(marker)) else 1
	assert_eq(awake, 4, "the wardens awake again")
