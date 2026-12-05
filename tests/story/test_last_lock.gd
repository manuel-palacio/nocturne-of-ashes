# tests/story/test_last_lock.gd
extends GutTest
## The last lock (`LastLock`, `dialogue/last_lock.dialogue`, the door's moment in `cave.dialogue`):
## every earlier choice answered rightly in every combination (Review Focus 1, generated: the
## conversations read through with every answer and every Alma from 0 to 10, each line asserted by the
## flags, none contradicting them, none missing, none said twice); the seam at the last door, from the
## saves that rested there and from a fresh descent; the beat played whole in the real room in the four
## states of the fight; the fight that cannot be spoiled and the ending that cannot be failed, skipped
## or repeated (Review Focus 2 and 3: falls, reloads and a page closed at each stage); a party of two
## once Gonzalo has gone up; a save made mid-fight; the Spanish playing the same story; the room's two
## hints once; the staged figures never drawn before their entrance; and nothing of it leaking back
## into the rooms before (Review Focus 5).

const CAVE: Resource = preload("res://dialogue/cave.dialogue")
const LAST_DOOR: String = "res://tests/fixtures/saves/last_door/"
## The earlier answers, every one.
const GATES: Array[String] = ["run", "stay"]
const BOYS: Array[String] = ["run", "gate", "cut", "none"]
const LETTERS: Array[String] = ["kept", "handed"]
const CAPTIVES: Array[String] = ["spared", "drunk", "dead"]
const SERGEANTS: Array[String] = ["fed", "drained", "left"]
const GONZALOS: Array[String] = ["choose", "obey"]
## The fight's four states (L1–L4) and an answer for each of the rest.
const STATES: Array[Dictionary] = [
	{"gonzalo": "choose", "letter": "kept", "gate": "run", "boy": "gate", "sergeant": "left", "captive": "spared"},
	{"gonzalo": "choose", "letter": "handed", "gate": "stay", "boy": "cut", "sergeant": "drained", "captive": "dead"},
	{"gonzalo": "obey", "letter": "kept", "gate": "stay", "boy": "run", "sergeant": "fed", "captive": "drunk"},
	{"gonzalo": "obey", "letter": "handed", "gate": "run", "boy": "none", "sergeant": "drained", "captive": "drunk"},
]

var main: Main
## The fights' starts played so far, by answers and Alma (`_to_the_fight()`): a member, as GUT runs every
## test of the file on one instance.
var _fight_starts: Dictionary = {}
## The story's flags at the end of the four states' plays, by index in `STATES` (the Spanish play is held
## against the English one).
var _played_flags: Dictionary = {}


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	Language.apply("en")
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	main = null


# --- What every combination must and must not say ---

## The Alma band: "high" (8 and over), "mid" (5 to 7), "low" (4 and under).
static func band(alma: int) -> String:
	return "high" if alma >= 8 else "mid" if alma >= 5 else "low"


## What is said with `answers`, Alma `alma` and Sancha bled or not: `must` (parts of lines that are said),
## and `variants` (every part of a line that depends on an answer: what is not in `must` must not be said).
static func oracle(answers: Dictionary, alma: int, bled: bool) -> Dictionary:
	var must: Array[String] = ["Something the kings were right to lock.", "\"Nine. I have closed eight.\"",
		"The last lock is not iron: it is this, the ninth seal.", "Tonight I set it.",
		"Elena: It is what keeps it shut.", "Zahra: I keep count.", "Álvar: I died once for that casket.", "Elena: Novem. It is shut.",
		"Álvar: Elena. The arch is going"]
	var by: Dictionary = {
		"gate": {"run": ["You told me to run, and I ran. I looked back once", "Elena: Again, then. I do not know what you are now."],
			"stay": ["I stayed behind you, as you said.", "I watched you fall once. I will not watch this."]},
		"boy": {"run": ["Álvar: And let a boy run on the way", "Elena: Nobody learned whose, that night."],
			"gate": ["Elena: A boy barred the gate behind me", "Álvar: He had a sword when I found him. I sent him without it."],
			"cut": ["Zahra: And cut down a boy on the way", "Elena: There were boys with swords in the quarter that night. I do not know which one he was."],
			"none": []},
		"captive": {"dead": ["Zahra: From a crusader in Malakor's cellar, with his leg broken. To the last."],
			"spared": ["Zahra: Not from the crusader in Malakor's cellar. He left him breathing."],
			"drunk": ["Zahra: From a crusader in Malakor's cellar: a little, and he stopped."]},
		"sergeant": {"fed": ["Zahra: And from a sergeant of the crusaders, in the cistern, with his leg crushed. Enough to walk on"],
			"drained": ["Zahra: And from a sergeant of the crusaders, in the cistern, with his leg crushed. To the last."],
			"left": ["Zahra: And he walked past a sergeant", "and, thirsty as he was, left him his blood."]},
		"letter": {"kept": ["Álvar: Your letter. I told Malakor it burned.", "finish your master's work below.", "Elena: He did both.",
			"Then I trust the man who carried it", "Gonzalo: Mail, on the stair. Not many."],
			"handed": ["Álvar: I gave it to Malakor.", "my master's work, below. He knew where I would go.",
			"And you will not be the only ones he has sent down.", "Gonzalo: Mail, on the stair. Many."]},
		"gonzalo": {"choose": ["Gonzalo: I said I would choose when it came. It has come, Sancha.", "and Zahra and Gonzalo after her."],
			"obey": ["Gonzalo: My order was that nobody reaches what is under there.", "Gonzalo: I go up. I will tell him what I saw", "and Zahra after her."]},
	}
	var variants: Array[String] = []
	for kind: String in by:
		for answer: String in by[kind]:
			for part: String in by[kind][answer]:
				variants.append(part)
		must.append_array(by[kind][answers.get(kind)] as Array)
	# Zahra's reason: the true thing she watched, by the band and the sergeant.
	var reasons: Dictionary = {
		"high": {"left": "walk past a full cup in the cistern, thirsty. I stand beside",
			"fed": "drink from the sergeant and stop, and leave him his lamp. I stand beside",
			"drained": "cross yourself in the cistern when the bolts stopped, and mean it. I stand beside"},
		"mid": {"fed": "drink from the sergeant, and stop. Half of you is Malakor's. Which half said no to her? I stay to find out.",
			"left": "leave the sergeant his blood, thirsty as you were. Half of you is Malakor's. Which half said no to her? I stay to find out.",
			"drained": "cross yourself at the bolts, and then drain the sergeant. Which of the two said no to her? I stay to find out."},
		"low": {"drained": "drain the sergeant to the last. And now you say no to the first he forged. Do you mean it? I stay to see.",
			"fed": "drink from a man who could not stand. And now you say no to the first he forged. Do you mean it? I stay to see.",
			"left": "go down every stair he sent you down. And now you say no to the first he forged. Do you mean it? I stay to see."},
	}
	for each: String in reasons:
		for sergeant: String in reasons[each]:
			variants.append(reasons[each][sergeant])
	must.append(reasons[band(alma)][answers.get("sergeant")])
	var lasts: Dictionary = {"high": "Álvar: In manus tuas, Domine. I held what I could.", "low_bled": "Álvar: Sancha's. Still warm.",
		"low": "Álvar: Still warm."}
	variants.append_array(lasts.values())
	var last: String = band(alma) if band(alma) != "low" or not bled else "low_bled"
	if lasts.has(last):
		must.append(lasts[last])
	var cards: Dictionary = {"high": "Álvar kept his prayers", "mid": "Álvar kept her name", "low": "Álvar kept the Blood"}
	variants.append_array(cards.values())
	must.append(cards[band(alma)])
	return {"must": must, "variants": variants, "by": by}


## Asserts `said` (lines, and the cards' bodies) holds what `oracle()` says for `answers`, `alma`, `bled`:
## every part it must say, no variant it must not, no line twice; `why` names the combination.
func assert_answered(said: Array[String], answers: Dictionary, alma: int, bled: bool, why: String) -> void:
	var expected: Dictionary = oracle(answers, alma, bled)
	var text: String = "\n".join(said)
	for part: String in expected.must:
		assert_true(text.contains(part), "%s: says \"%s\"" % [why, part])
	for part: String in expected.variants:
		if not (expected.must as Array).has(part):
			assert_false(text.contains(part), "%s: does not say \"%s\"" % [why, part])
	var seen: Dictionary = {}
	for line: String in said:
		assert_false(seen.has(line), "%s: said once: %s" % [why, line])
		seen[line] = true
	# Zahra's count in its order: the captive first, then the sergeant, then her close.
	var at := func(part: String) -> int:
		for index: int in said.size():
			if said[index].contains(part):
				return index
		return -1
	var captive: int = at.call((expected.by.captive[answers.get("captive")] as Array)[0])
	var sergeant: int = at.call((expected.by.sergeant[answers.get("sergeant")] as Array)[0])
	var close: int = at.call("Zahra: I keep count.")
	assert_true(captive >= 0 and captive < sergeant and sergeant < close,
		"%s: the captive, then the sergeant, then her count (%d, %d, %d)" % [why, captive, sergeant, close])
	var reasons: int = said.filter(func(line: String) -> bool: return line.begins_with("Zahra: I watched you")).size()
	assert_eq(reasons, 1, "%s: one reason from Zahra" % why)
	if band(alma) == "mid":
		assert_true(said.has("Álvar: Elena."), "%s: her name, his last word" % why)


# --- The conversations read through, every combination (Review Focus 1) ---

## The hooks a conversation read through with no room is given: they keep what the scenes would do
## (the card, the fight asked for, the end) in `log`, and every staging call does nothing.
class Reading extends StoryHooks:
	var log: Dictionary

	func _init(state: GameState, shared: Dictionary) -> void:
		super(state, func() -> Variant: return null)
		log = shared

	func copy() -> StoryHooks:
		return Reading.new(_state, log)

	func card(title: String, body: String = "") -> void:
		(log.cards as Array).append("%s|%s" % [title, body])

	func fight(enemies: String) -> void:
		(log.fights as Array).append(enemies)

	func stand_out(member: String) -> void:
		(log.aside as Array).append(member)

	func end_story() -> void:
		log.ended = true


## Reads the conversation at `cue` of `resource` through with `state`, as the room would play it but
## with nothing staged; returns its lines as "speaker: text".
func _read(state: GameState, resource: Resource, cue: String, log: Dictionary) -> Array[String]:
	var runner := DialogueRunner.new()
	add_child(runner)
	var lines: Array[String] = []
	runner.line_shown.connect(func(speaker: String, text: String, _choices: Array[String]) -> void:
		lines.append("%s: %s" % [DialogueRunner.speaker_name(speaker), text])
		runner.advance.call_deferred())
	runner.start(resource, cue, Reading.new(state, log))
	var frames: int = 0
	while runner.is_running() and frames < 2000:
		frames += 1
		await wait_process_frames(1)
	assert_false(runner.ended_in_error(), "%s read to its end" % cue)
	runner.queue_free()
	return lines


## The beat's conversations in the order the room says them, for `answers` and Alma `alma`, read through
## (`_read()`): the door, the well, Sancha, Gonzalo going up if he stood aside, the collapse.
func _read_the_beat(answers: Dictionary, alma: int, bled: bool) -> Dictionary:
	var state: GameState = LockWay.at_the_door(answers, alma)
	state.set_flag(LastLock.SANCHA_BLED, bled)
	var log: Dictionary = {"cards": [], "fights": [], "aside": [], "ended": false}
	var said: Array[String] = []
	said.append_array(await _read(state, CAVE, "opens", log))
	var lock: Resource = load(LastLock.LOCK_DIALOGUE_PATH)
	for cue: String in ["well", "sancha"]:
		said.append_array(await _read(state, lock, cue, log))
	var talked: Array[String] = ["opens", "well", "sancha"]
	if not state.has_flag(LastLock.TOLD_TO_CHOOSE):
		said.append_array(await _read(state, lock, "stair", log))
		talked.append("stair")
	said.append_array(await _read(state, lock, "collapse", log))
	talked.append("collapse")
	for card: String in log.cards:
		said.append(card)
	return {"said": said, "log": log, "state": state, "talked": talked}


## Every combination of the earlier answers read through, each with an Alma (they go round 0 to 10, so
## every Alma meets every answer of most kinds), and then every Alma from 0 to 10 with every answer the
## Alma's lines depend on (the gate, the letter, the sergeant, Gonzalo): each conversation's lines as the
## flags have them. Combinations are read `READ_TOGETHER` at a time, side by side: each has its own state,
## runners and log, so they cannot meet.
const READ_TOGETHER: int = 16


func test_every_earlier_answer_is_answered_rightly_in_every_combination() -> void:
	var started: int = Time.get_ticks_msec()
	var combinations: Array[Array] = []
	for gate: String in GATES:
		for boy: String in BOYS:
			for letter: String in LETTERS:
				for captive: String in CAPTIVES:
					for sergeant: String in SERGEANTS:
						for gonzalo: String in GONZALOS:
							combinations.append([{"gate": gate, "boy": boy, "letter": letter, "captive": captive,
								"sergeant": sergeant, "gonzalo": gonzalo}, combinations.size() % 11])
	for alma: int in 11:
		for gate: String in GATES:
			for letter: String in LETTERS:
				for sergeant: String in SERGEANTS:
					for gonzalo: String in GONZALOS:
						combinations.append([{"gate": gate, "boy": BOYS[alma % BOYS.size()], "letter": letter,
							"captive": CAPTIVES[alma % CAPTIVES.size()], "sergeant": sergeant, "gonzalo": gonzalo}, alma])
	var done: Array[int] = [0]
	var read_one := func(answers: Dictionary, alma: int, bled: bool) -> void:
		var read: Dictionary = await _read_the_beat(answers, alma, bled)
		var why: String = "%s, Alma %d%s" % [answers, alma, ", Sancha bled" if bled else ""]
		assert_answered(read.said, answers, alma, bled, why)
		_assert_the_beat_ends(read, answers, why)
		done[0] += 1
	for first: int in range(0, combinations.size(), READ_TOGETHER):
		var last: int = mini(first + READ_TOGETHER, combinations.size())
		for index: int in range(first, last):
			# Sancha bled on every other one.
			read_one.call(combinations[index][0], combinations[index][1], (index + 1) % 2 == 0)
		while done[0] < last:
			await wait_process_frames(1)
	assert_eq(done[0], 552, "every combination read")
	gut.p("%d combinations read in %.1f s" % [done[0], (Time.get_ticks_msec() - started) / 1000.0])


## The fight asked for and who stands aside, the card and the end, by the answers.
func _assert_the_beat_ends(read: Dictionary, answers: Dictionary, why: String) -> void:
	var log: Dictionary = read.log
	var kept: bool = answers.letter == "kept"
	assert_eq(log.fights, ["EnemySpawnSancha, EnemySpawnForged1, EnemySpawnForged2" if kept else
			"EnemySpawnSancha, EnemySpawnForged1, EnemySpawnForged2, EnemySpawnForged3, EnemySpawnForged4"],
			"%s: Sancha with %s" % [why, "two" if kept else "four"])
	assert_eq(log.aside, [] if answers.gonzalo == "choose" else ["gonzalo"], "%s: Gonzalo aside only if he obeys" % why)
	assert_eq((log.cards as Array).size(), 1, "%s: one card" % why)
	assert_true((log.cards[0] as String).begins_with("The Long Sleep.|"), why)
	assert_true(log.ended, "%s: the story ends" % why)
	var state: GameState = read.state
	assert_false(state.has_joined(&"zahra"), "%s: Zahra out by the conduit" % why)
	assert_false(state.has_joined(&"gonzalo"), "%s: Gonzalo gone" % why)
	assert_eq(state.has_flag(LastLock.GONZALO_WENT_UP), answers.gonzalo == "obey", "%s: up the stair only if he stood aside" % why)
	assert_false(state.following().has(&"elena"), "%s: Elena gone by the conduit" % why)
	for flag: StringName in [CaveDescent.LAST_DOOR_OPEN, LastLock.WELL_SPOKEN, LastLock.SANCHA_SPOKE, LastLock.COLLAPSED]:
		assert_true(state.has_flag(flag), "%s: %s" % [why, flag])


## No conversation of the last lock has a choice: every branch comes from what was chosen before.
func test_no_conversation_here_offers_a_choice() -> void:
	for path: String in ["res://dialogue/last_lock.dialogue"]:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			assert_false(line.strip_edges().begins_with("- "), "no choice: %s" % line)
	var opens: String = FileAccess.get_file_as_string("res://dialogue/cave.dialogue").get_slice("~ opens", 1)
	for line: String in opens.split("\n"):
		assert_false(line.strip_edges().begins_with("- "), "none at the door: %s" % line)


# --- The real room ---

func _boot(state: GameState) -> void:
	main = Story.boot(self, state)
	await wait_physics_frames(5)


## The state the store reads from the fixture `file` of the last door, as a player's browser holds it.
func _fixture(file: String) -> GameState:
	var store := SaveStore.new()
	store.path = "user://test_last_lock_fixture_%d.json" % randi()
	var out := FileAccess.open(store.path, FileAccess.WRITE)
	out.store_string(FileAccess.get_file_as_string(LAST_DOOR + file))
	out.close()
	var state: GameState = store.load_state()
	store.clear()
	return state


## The answers a fixture's flags hold, as `LockWay.apply()` names them.
static func answers_of(state: GameState) -> Dictionary:
	var boy: String = ("cut" if state.has_flag(&"boy_cut_down") else "gate" if state.has_flag(&"boy_at_gate")
			else "run" if state.has_flag(&"boy_spared") else "none")
	var sergeant: String = ("fed" if state.has_flag(&"sergeant_fed") else "drained" if state.has_flag(&"sergeant_drained")
			else "left")
	return {"gate": "run" if state.has_flag(&"told_elena_to_run") else "stay", "boy": boy,
		"letter": "kept" if state.has_flag(&"kept_letter") else "handed", "sergeant": sergeant,
		"captive": "dead" if state.has_flag(&"captive_dead") else "spared" if state.has_flag(&"captive_spared") else "drunk",
		"gonzalo": "choose" if state.has_flag(&"gonzalo_told_to_choose") else "obey"}


## The lines said and the cards' bodies, as `assert_answered()` reads them.
static func said_of(way: LockWay) -> Array[String]:
	var said: Array[String] = way.lines.duplicate()
	for card: String in way.cards:
		var parts: PackedStringArray = card.split("\n")
		said.append("%s|%s" % [parts[0], parts[1] if parts.size() > 1 else ""])
	return said


## Plays from here to the closing screen at speed; returns the helper.
func _play_to_the_end(ending: LockWay.End = LockWay.End.CLOCK, limit: float = 400.0) -> LockWay:
	VaultFight.speed_up()
	var way := LockWay.new(main, ending)
	var why: String = await way.play(self, limit)
	VaultFight.slow_down()
	assert_eq(why, "ended", "played to the closing screen: talked %s" % [way.talked])
	return way


## What the end leaves: after the end, saved and recorded, the party Álvar alone, the closing screen.
func _assert_the_end() -> void:
	assert_true(main.is_end_open(), "the closing screen")
	assert_true(main.state.after_the_end)
	assert_true(main.store.load_state().after_the_end, "saved after the end")
	assert_true(main.store.has_finished(Chapters.STORY_END), "the end recorded")
	assert_eq(main.state.joined(), [GameState.LEADER] as Array[StringName], "Zahra and Gonzalo gone")
	assert_eq(main.state.following(), [] as Array[StringName], "Elena gone")
	assert_true(main.state.has_flag(LastLock.COLLAPSED))
	assert_eq(main.state.flags_with_prefix(GameState.KEPT_PREFIX), [] as Array[StringName],
			"nobody kept at a task after the end")
	assert_eq(main.store.load_state().flags_with_prefix(GameState.KEPT_PREFIX), [] as Array[StringName],
			"nor in the save")


## The saves the last build left at the last door (the card open, and closed after): each goes on through
## the door; the first plays on to the end with the lines its answers call for (the second, with the same
## answers, only as far as the new room).
func test_a_save_resting_at_the_last_door_goes_on_through_it_to_the_end() -> void:
	for file: String in ["at_the_closing_card.json", "after_the_closing_card.json"]:
		var state: GameState = _fixture(file)
		assert_not_null(state, file)
		await _boot(state)
		assert_eq(main.room.room_id, LockWay.HALL, "%s: at the last door" % file)
		if file == "after_the_closing_card.json":
			# The second, the same answers: it goes on through the door into the new room, as the first.
			VaultFight.speed_up()
			var through := LockWay.new(main, LockWay.End.NONE)
			await through.play(self, 60.0, func(w: LockWay) -> bool: return w.main.room.room_id == LastLock.FIRST_LOCK)
			VaultFight.slow_down()
			assert_eq(through.talked, ["opens"] as Array[String], "%s: the door's moment" % file)
			assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "%s: through the door" % file)
			assert_true(main.state.following().has(&"elena"), "%s: Elena with them" % file)
			Story.finish(main)
			main.queue_free()
			await wait_process_frames(2)
			continue
		var way: LockWay = await _play_to_the_end()
		assert_eq(way.talked, ["opens", "well", "sancha", "collapse"] as Array[String], "%s: Gonzalo chose, so no stair" % file)
		assert_eq(way.lines[0], "Zahra: Iron, on the far side. Someone is drawing a bar.", "%s: the door first" % file)
		assert_answered(said_of(way), answers_of(state), state.conscience, main.state.has_flag(LastLock.SANCHA_BLED), file)
		_assert_the_end()
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


## Come down to the well hurt (as the wardens leave a party that came down in one go), the party has
## caught its breath by the time Sancha's fight begins: everyone whole, their Blood as it was, as a save
## resting at the last door (whose hall catches it on arriving) already brings them.
func test_the_party_catches_its_breath_at_the_well_and_keeps_its_blood() -> void:
	await _boot(LockWay.at_the_door({"gonzalo": "choose", "letter": "kept"}))
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	var hurt: Array[bool] = [false]
	way.each_step = func(w: LockWay) -> void:
		if not hurt[0] and w.main.room.room_id == LastLock.FIRST_LOCK:
			hurt[0] = true
			for member: Unit in w.main.party:
				member.stats.health = 9
				member.stats.blood = 10
	await way.play(self, 200.0, func(w: LockWay) -> bool: return (w.main.state.has_flag(LastLock.SANCHA_SPOKE)
			and not w.main.is_talking() and w._encounter().enemies_awake() > 0))
	VaultFight.slow_down()
	assert_true(hurt[0], "came into the first lock")
	for member: Unit in main.party:
		assert_gt(member.stats.health, member.stats.max_health - 15, "%s whole as the fight begins (but its first blow)" % member.name)
		assert_eq(member.stats.blood, 10, "%s keeps the Blood he came with" % member.name)


## A player coming fresh from Gonzalo's word: the voice, then straight on, the bar drawn within and the
## door open, with no card between; the leaves stand open and Elena, seen in the doorway, follows.
func test_a_fresh_descent_hears_the_voice_and_the_door_opens_straight_on() -> void:
	var state: GameState = LockWay.at_the_door({"gate": "run", "letter": "kept"}, 7)
	state.set_flag(CaveDescent.DOOR_HEARD, false)
	await _boot(CaveWay.quiet(state))
	VaultFight.speed_up()
	main.player.global_position = (main.room.find_child("Mark_Door") as Node3D).global_position
	var seen_in_the_doorway: Array[bool] = [false]
	var way := LockWay.new(main, LockWay.End.NONE)
	way.each_step = func(w: LockWay) -> void:
		var npc := w.main.room.find_child("ElenaInTheDoorway", true, false) as Node3D
		if npc != null and npc.visible:
			seen_in_the_doorway[0] = true
	await way.play(self, 60.0, func(w: LockWay) -> bool: return (w.main.state.has_flag(CaveDescent.LAST_DOOR_OPEN)
			and not w.main.is_talking()))
	VaultFight.slow_down()
	var at: int = way.said.find("door|Elena: ...Álvar?")
	assert_gte(at, 0, "the voice: %s" % [way.said])
	assert_eq(way.said[at + 1], "door|Zahra: Iron, on the far side. Someone is drawing a bar.", "straight on, in the same moment")
	assert_true(seen_in_the_doorway[0], "Elena seen in the doorway")
	assert_true(main.state.following().has(&"elena"), "she follows")
	await wait_physics_frames(10)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "and the party goes through")


## The four states of the fight played whole in the real room, ended by the clock and by Sancha's fall.
func test_the_four_states_play_whole_to_the_end() -> void:
	for index: int in STATES.size():
		var answers: Dictionary = STATES[index]
		var alma: int = [9, 6, 3, 5][index]
		await _boot(LockWay.at_the_door(answers, alma))
		var way: LockWay = await _play_to_the_end(LockWay.End.CLOCK if index % 2 == 0 else LockWay.End.CENTRE)
		var why: String = "L%d %s" % [index + 1, answers]
		assert_answered(said_of(way), answers, alma, main.state.has_flag(LastLock.SANCHA_BLED), why)
		assert_eq(way.talked_in_a_fight, [] as Array[String], "%s: no conversation in a fight" % why)
		if index % 2 == 1:
			assert_true(main.state.has_flag(LastLock.SANCHA_BLED), "%s: felled, she bled" % why)
		_assert_the_end()
		_played_flags[index] = _story_flags()
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


## Whether Sancha fell is kept (`LastLock.SANCHA_FELL`), into the save after the end: felled for the
## win; withdrawn untouched by the clock's; and cut down as she goes up the stair after the clock's (she
## bled then too).
func test_whether_sancha_fell_is_kept_after_the_end() -> void:
	for how: String in ["felled", "withdrew", "cut down leaving"]:
		await _to_the_fight({"gonzalo": "choose", "letter": "kept"}, 3)
		var encounter: Encounter = _encounter()
		var sancha: Unit = encounter.centre()
		if how == "felled":
			sancha.take_hit(Arena.LETHAL)
		else:
			encounter._clock_run = encounter.room_clock()
		await wait_until(func() -> bool: return encounter.is_won(), 1.0)
		await wait_physics_frames(2)
		if how == "cut down leaving":
			assert_true(_scene().is_leaving(sancha), "she withdraws")
			assert_false(main.state.has_flag(LastLock.SANCHA_FELL), "not fallen yet")
			sancha.take_hit(Arena.LETHAL, main.player)
			await wait_physics_frames(2)
			assert_true(main.store.load_state().has_flag(LastLock.SANCHA_FELL), "her fall kept at once")
		var way: LockWay = await _play_to_the_end(LockWay.End.NONE)
		var fell: bool = how != "withdrew"
		assert_eq(main.state.has_flag(LastLock.SANCHA_FELL), fell, "%s: kept" % how)
		assert_eq(main.store.load_state().has_flag(LastLock.SANCHA_FELL), fell, "%s: in the save after the end" % how)
		assert_eq(main.state.has_flag(LastLock.SANCHA_BLED), fell, "%s: bled" % how)
		assert_eq(way.lines_with("Sancha's. Still warm.").size(), 1 if fell else 0, "%s: the low last line" % how)
		_assert_the_end()
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


## Until Sancha's entrance begins (the walk after Gonzalo hears mail on the stair), no staged figure of
## the stair's passage is drawn, whatever the camera's turn; with the letter kept the two who do not come
## are never drawn.
func test_no_staged_figure_is_drawn_before_her_entrance() -> void:
	await _boot(LockWay.at_the_door({"letter": "kept"}, 7))
	var drawn_early: Array[String] = []
	var marks: Array[StringName] = [LastLock.SANCHA]
	marks.append_array(LastLock.FORGED)
	var way := LockWay.new(main, LockWay.End.NONE)
	way.each_step = func(w: LockWay) -> void:
		if w.main.room.room_id != LastLock.FIRST_LOCK:
			return
		w.main.rig.rotate_by(PI / 2)
		var encounter: Encounter = w._encounter()
		var entering: bool = w.lines_with("Mail, on the stair").size() > 0
		for marker: StringName in marks:
			var enemy: Unit = encounter.enemy_named(marker)
			if enemy == null:
				continue
			var shown: bool = (enemy.get_node("Visual") as Node3D).visible
			var comes: bool = entering and LastLock.FORGED.find(marker) < LastLock.FORGED_WITH_THE_LETTER_KEPT
			if shown and not comes:
				drawn_early.append("%s at %s" % [marker, w.lines.back() if not w.lines.is_empty() else "arrival"])
	VaultFight.speed_up()
	await way.play(self, 120.0, func(w: LockWay) -> bool: return (w.main.state.has_flag(LastLock.SANCHA_SPOKE)
			and not w.main.is_talking()))
	VaultFight.slow_down()
	assert_eq(drawn_early, [] as Array[String], "nobody of the stair drawn before the entrance")
	var encounter := main.find_child("Encounter") as Encounter
	for marker: StringName in [&"EnemySpawnForged3", &"EnemySpawnForged4"]:
		assert_null(encounter.enemy_named(marker), "%s never comes: not in the room at all" % marker)


## Plays to the fight (its conversation over, the fight live) in a state with `answers`.
## To the fight's start with `answers` and Alma `alma`: the first time for them, played from the last
## door through the door's moment and the talks; after that, booted from the checkpoint that play left
## at the fight's start (Sancha's talk said, her fight woken, Elena kept at the seal, Gonzalo aside if he
## obeys), as a reload there brings it, the party at the way in.
func _to_the_fight(answers: Dictionary, alma: int = 7) -> void:
	var key: String = "%s|%d" % [answers, alma]
	if _fight_starts.has(key):
		await _boot(GameState.from_dict(_fight_starts[key]))
		for frame: int in 60:
			if _encounter().enemies_awake() > 0 and not main.is_talking():
				break
			await wait_physics_frames(1)
		await wait_physics_frames(3)
		return
	await _boot(LockWay.at_the_door(answers, alma))
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	await way.play(self, 120.0, func(w: LockWay) -> bool: return (w.main.state.has_flag(LastLock.SANCHA_SPOKE)
			and not w.main.is_talking() and w._encounter().enemies_awake() > 0))
	VaultFight.slow_down()
	await wait_physics_frames(3)
	_fight_starts[key] = (main.get(&"_last_checkpoint") as Dictionary).duplicate(true)


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


func _scene() -> SceneRunner:
	return main.find_child("SceneRunner", true, false) as SceneRunner


## Review Focus 2 in the room: Elena at the seal is untouched by a fight that runs; the clock holds while
## the world is paused or the page is hidden; Gonzalo aside is never struck and never fights.
func test_the_fight_cannot_be_spoiled() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "handed"})
	var encounter: Encounter = _encounter()
	assert_eq(encounter.enemies_awake(), 5, "Sancha and four")
	var elena: Follower = main.find_child("Units").get_children().filter(func(n: Node) -> bool: return n is Follower)[0]
	var seat: Vector3 = (main.room.find_child("Mark_Elena", true, false) as Node3D).global_position
	assert_lt(SceneRunner.flat(elena.global_position, seat), 0.3, "Elena at the seal")
	assert_true(_scene().is_kept("elena"), "kept at her task")
	var gonzalo: Unit = main.party.filter(func(u: Unit) -> bool: return u.member_id == &"gonzalo")[0]
	assert_true(gonzalo.standing_out, "Gonzalo aside")
	var gonzalo_health: int = gonzalo.stats.health
	var aside: Vector3 = (main.room.find_child("Mark_GonzaloAside", true, false) as Node3D).global_position
	assert_lt(SceneRunner.flat(gonzalo.global_position, aside), 1.0, "at the aside mark")
	main.player.health_floor = 1
	await wait_seconds(4.0)
	assert_lt(SceneRunner.flat(elena.global_position, seat), 0.3, "Elena unmoved through the fight")
	for enemy: Unit in encounter.remaining():
		assert_ne(enemy.attack_target(), gonzalo, "%s never goes for Gonzalo" % enemy.name)
	assert_eq(gonzalo.stats.health, gonzalo_health, "Gonzalo never struck")
	assert_null(gonzalo.attack_target(), "and never fights")
	var progress: float = encounter.clock_progress()
	assert_gt(progress, 0.0, "the clock runs while the fight is on")
	main.set_paused(true)
	await wait_seconds(1.0)
	assert_eq(encounter.clock_progress(), progress, "held by the pause")
	main.set_paused(false)
	main.page_hidden()
	assert_true(main.is_paused(), "a hidden page pauses the fight")
	await wait_seconds(1.0)
	assert_eq(encounter.clock_progress(), progress, "and holds the clock")
	main.set_paused(false)


## The fight ends once: the seal closing and Sancha falling in the same tick win it once, and the
## collapse is said once.
func test_the_seal_and_her_fall_in_one_tick_end_it_once() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	var encounter: Encounter = _encounter()
	watch_signals(encounter)
	encounter._clock_run = encounter.room_clock()
	encounter.centre().take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	assert_signal_emit_count(encounter, "fight_won", 1)
	assert_signal_emit_count(encounter, "cleared", 1)
	var way: LockWay = await _play_to_the_end(LockWay.End.NONE)
	assert_eq(way.talked.count("collapse"), 1, "the collapse once")


## Won with Álvar standing where a stone of the collapse lands (by the vault's fallen piece; in the
## conduit's first length, beyond the arch): everyone is set clear before anything falls, and the collapse
## is played once, to the end, with nothing said twice.
func test_a_win_with_alvar_where_the_stones_fall_plays_the_collapse_once() -> void:
	for at: String in ["Landing_Fall5", "conduit"]:
		await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
		var point: Vector3 = Vector3(0, 0, -10.3)
		if at != "conduit":
			point = (main.room.find_child(at, true, false) as Node3D).global_position
		point.y = main.player.global_position.y
		main.player.global_position = point
		var encounter: Encounter = _encounter()
		encounter._clock_run = encounter.room_clock()
		await wait_physics_frames(2)
		var way: LockWay = await _play_to_the_end(LockWay.End.NONE)
		assert_eq(way.talked.count("collapse"), 1, "%s: the collapse once" % at)
		assert_eq(way.lines.filter(func(line: String) -> bool: return line.contains("Novem")).size(), 1,
				"%s: her first word of it said once" % at)
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


## A fall in the fight restarts it whole, with what was said kept: Elena kneeling, Gonzalo aside, the
## talk not said again, the guard tiring from the first fall.
func test_a_fall_mid_fight_restarts_it_with_what_was_said_kept() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "kept"})
	main.player.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	main.reload_checkpoint()
	await wait_physics_frames(6)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK)
	assert_eq(_encounter().enemies_awake(), 3, "the fight on again, whole")
	assert_true(_scene().is_kept("elena"), "Elena kneeling")
	assert_true(main.party.any(func(u: Unit) -> bool: return u.member_id == &"gonzalo" and u.standing_out), "Gonzalo aside")
	assert_lt(main.guard_strength(), 1.0, "the guard tires from the first fall")
	assert_eq(main.hud.notice(), "Doña Sancha's people are tiring.", "her people, in the room's words")
	TranslationServer.set_locale("es")
	assert_eq(TranslationServer.translate(main.room.tiring_notice), "La gente de doña Sancha se cansa.")
	TranslationServer.set_locale("en")
	assert_false(main.is_talking(), "nothing said again")
	var way: LockWay = await _play_to_the_end()
	assert_eq(way.talked, ["stair", "collapse"] as Array[String], "only what follows the win")
	_assert_the_end()


## A reload or a page closed at every stage: before the talk, in its middle, after the win in the middle
## of the collapse, on the card; each comes back to what follows its last checkpoint and finishes once.
func test_a_reload_at_every_stage_finishes_once() -> void:
	var answers := {"gonzalo": "choose", "letter": "handed"}
	await _boot(LockWay.at_the_door(answers, 6))
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.CLOCK)
	# Before the talk: on arriving in the first lock.
	await way.play(self, 60.0, func(w: LockWay) -> bool: return w.main.room.room_id == LastLock.FIRST_LOCK)
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "back in the first lock")
	# Mid-talk: five lines into Elena's.
	await way.play(self, 60.0, func(w: LockWay) -> bool: return (not w.talked.is_empty() and w.talked.back() == "well"
			and w.lines.size() >= 9))
	main.reload_checkpoint()
	await wait_physics_frames(4)
	var well_first: String = way.lines[4]
	# After the win, mid-collapse.
	await way.play(self, 200.0, func(w: LockWay) -> bool: return w.lines_with("Novem.").size() > 0)
	assert_true(_encounter().is_won())
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_true(_encounter().is_won(), "the room begins won")
	assert_eq(_encounter().enemies.size(), 0, "nobody stands there again")
	# On the card.
	await way.play(self, 120.0, func(w: LockWay) -> bool: return w.main.hud.is_story_card_open())
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_false(main.state.after_the_end, "the card closed by a reload is not the end")
	var why: String = await way.play(self, 120.0)
	VaultFight.slow_down()
	assert_eq(why, "ended")
	assert_eq(way.lines.count(well_first), 2, "Elena's talk said again whole after the page closed in it")
	assert_eq(way.talked.count("sancha"), 1, "Sancha once")
	_assert_the_end()
	# After the end: a reload, and a Continue, show the closing screen, not a room.
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_true(main.is_end_open(), "a reload after the end shows the closing screen")
	assert_false(main.is_talking(), "nothing plays again")
	var saved: GameState = main.store.load_state()
	var store_path: String = main.store.path
	main.queue_free()
	await wait_process_frames(2)
	main = Story.boot(self, saved)
	main.store.path = store_path
	await wait_physics_frames(5)
	assert_true(main.is_end_open(), "Continue after the end shows the closing screen")
	assert_false(main.is_talking())


## A collapse that goes wrong is played again from the win's checkpoint; one that goes wrong a second
## time in the session is not played a third: the plain ending follows (the dark, Álvar's last line by
## his Alma, what the collapse sets, the card, the end). The test's hook: a figure standing under the
## first stone's landing, put back at each start of the room, so each collapse pushes an error.
func test_a_collapse_that_fails_twice_ends_plainly_once() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"}, 6)
	var put_under := func() -> void:
		var landing := main.room.find_child("Landing_Fall5", true, false) as Node3D
		var blocker: Unit = Encounter.CRUSADER.instantiate()
		blocker.name = &"TestBlocker"
		main.find_child("Units").add_child(blocker)
		(blocker.get_node("Brain") as CombatBrain).enabled = false
		blocker.global_position = Vector3(landing.global_position.x, main.player.global_position.y, landing.global_position.z)
	put_under.call()
	main.room_started.connect(put_under)
	_encounter()._clock_run = _encounter().room_clock()
	await wait_physics_frames(2)
	var failures: Array[int] = [0]
	(main.find_child("Conversation", true, false) as Conversation).failed.connect(func() -> void: failures[0] += 1)
	var way: LockWay = await _play_to_the_end(LockWay.End.NONE)
	main.room_started.disconnect(put_under)
	assert_eq(failures[0], 2, "the collapse went wrong twice, and no more")
	assert_eq(get_errors().filter(func(e: Variant) -> bool: return e.contains_text("stands under Fall5's landing")).size(), 2,
			"the hook's two errors")
	assert_push_error_count(2, "and nothing else")
	assert_eq(way.lines.count("Elena: Novem. It is shut."), 2, "the collapse begun twice")
	assert_eq(way.talked.count("collapse_plain"), 1, "then the plain ending, once")
	assert_eq(way.lines.count("Álvar: Elena."), 1, "his last line said once, by his Alma")
	assert_eq(way.cards.filter(func(card: String) -> bool: return card.begins_with("The Long Sleep.")).size(), 1,
			"the card once")
	assert_true(not way.cards.is_empty() and way.cards[-1].contains("and Zahra and Gonzalo after her"),
			"the card the collapse would show")
	_assert_the_end()
	assert_false(main.is_talking(), "nothing plays again")


## Were the plain ending to go wrong too, the story ends without a word: what the collapse sets, the
## closing screen, once.
func test_a_plain_ending_gone_wrong_too_ends_without_words() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"}, 6)
	(main._scripts[Chapters.FRAGUA] as LastLock)._collapse_failures = LastLock.COLLAPSE_TRIES + 1
	_encounter()._clock_run = _encounter().room_clock()
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	var why: String = await way.play(self, 60.0)
	VaultFight.slow_down()
	assert_eq(why, "ended")
	assert_eq(way.talked, [] as Array[String], "nothing said")
	_assert_the_end()


## Clicks, keys and the pause pressed all through the collapse change nothing: it ends once.
func test_clicks_and_keys_during_the_collapse_change_nothing() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	_encounter()._clock_run = _encounter().room_clock()
	await wait_physics_frames(3)
	var centre := main.get_viewport().get_visible_rect().size / 2.0
	var presses: Array[int] = [0]
	var way := LockWay.new(main, LockWay.End.NONE)
	way.each_step = func(w: LockWay) -> void:
		if w.talked.is_empty() or w.talked.back() != "collapse":
			return
		presses[0] += 1
		for action: StringName in [&"pause", &"confirm", &"cancel"]:
			if InputMap.has_action(action):
				Input.action_press(action)
				Input.action_release(action)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = centre
		click.global_position = centre
		click.pressed = presses[0] % 2 == 0
		w.main.get_viewport().push_input(click, true)
	VaultFight.speed_up()
	var why: String = await way.play(self, 200.0)
	VaultFight.slow_down()
	assert_eq(why, "ended")
	assert_gt(presses[0], 10, "pressed all through")
	assert_eq(way.talked.count("collapse"), 1)
	_assert_the_end()


## Gonzalo gone up the stair: a reload finds a party of two, with two panels and Tab between them, and
## the collapse plays for them.
func test_a_party_of_two_after_gonzalo_goes_up() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "handed"}, 3)
	_encounter()._clock_run = _encounter().room_clock()
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	var two: Array[int] = [0]
	await way.play(self, 60.0, func(w: LockWay) -> bool:
		if w.main.state.has_flag(LastLock.GONZALO_WENT_UP) and two[0] == 0:
			two[0] = w.main.party.size()
		return not w.talked.is_empty() and w.talked.back() == "collapse")
	VaultFight.slow_down()
	assert_eq(way.talked, ["stair", "collapse"] as Array[String])
	assert_eq(two[0], 2, "two once he has gone")
	# The page closed as the collapse begins: back to the checkpoint his going took.
	main.reload_checkpoint()
	await wait_physics_frames(5)
	assert_eq(main.party.size(), 2, "two after a reload")
	assert_eq(main.state.joined(), [&"alvar", &"zahra"] as Array[StringName])
	assert_eq(main.hud.find_children("*", "PartyMemberPanel", true, false).size(), 2, "two panels")
	main.select_next()
	assert_eq(main.selected.member_id, &"zahra", "Tab to Zahra")
	main.select_next()
	assert_eq(main.selected.member_id, &"alvar", "and back")
	var rest: LockWay = await _play_to_the_end(LockWay.End.NONE)
	assert_eq(rest.talked, ["collapse"] as Array[String])
	assert_true(rest.lines_with("Gonzalo").is_empty(), "Gonzalo says nothing more")
	_assert_the_end()


## Zahra felled in the fight's last second, or as it is won (the calm that raises the fallen stops while
## a conversation holds the world, so it is kept from coming here): she is on her feet before what
## follows the win is said, and walks out by the conduit with the others.
func test_a_companion_felled_at_the_win_rises_and_walks_out_by_the_conduit() -> void:
	for when: String in ["last second", "at the win"]:
		await _to_the_fight({"gonzalo": "obey", "letter": "kept"})
		var encounter: Encounter = _encounter()
		encounter.calm_time = 10000.0
		var zahra: Unit = main.party.filter(func(u: Unit) -> bool: return u.member_id == &"zahra")[0]
		if when == "last second":
			encounter._clock_run = encounter.room_clock() - 0.5
			await wait_until(func() -> bool: return encounter.clock_progress() > 0.99 or encounter.is_won(), 2.0)
			zahra.take_hit(Arena.LETHAL)
		else:
			encounter._clock_run = encounter.room_clock()
			await wait_until(func() -> bool: return encounter.is_won(), 1.0)
			zahra.take_hit(Arena.LETHAL)
		assert_false(zahra.is_alive(), "%s: Zahra felled" % when)
		var conduit: Vector3 = (main.room.find_child("Mark_Conduit", true, false) as Node3D).global_position
		var seen: Dictionary = {"up_at": {}, "nearest": INF}
		VaultFight.speed_up()
		var way := LockWay.new(main, LockWay.End.NONE)
		var her: WeakRef = weakref(zahra)
		way.each_step = func(w: LockWay) -> void:
			var unit := her.get_ref() as Unit
			if unit == null:
				return
			var cue: String = w._cue()
			if not cue.is_empty() and not (seen["up_at"] as Dictionary).has(cue):
				seen["up_at"][cue] = unit.is_alive()
			if unit.is_alive():
				seen["nearest"] = minf(seen["nearest"], SceneRunner.flat(unit.global_position, conduit))
		var why: String = await way.play(self, 400.0)
		VaultFight.slow_down()
		assert_eq(why, "ended", "%s: played to the end" % when)
		for cue: String in ["stair", "collapse"]:
			assert_true(seen["up_at"].get(cue, false), "%s: Zahra standing as %s begins" % [when, cue])
		assert_lt(seen["nearest"], 1.5, "%s: she walked to the conduit" % when)
		_assert_the_end()
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


## A save made by this build in the middle of the fight continues with the fight on, Elena at the seal
## and Gonzalo aside.
func test_a_save_made_mid_fight_continues_in_the_fight() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "handed"})
	var saved: Dictionary = main.store.load_state().to_dict()
	Story.finish(main)
	main.queue_free()
	await wait_process_frames(2)
	await _boot(GameState.from_dict(JSON.parse_string(JSON.stringify(saved))))
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK)
	assert_eq(_encounter().enemies_awake(), 5, "the fight on")
	assert_true(_scene().is_kept("elena"))
	assert_true(main.party.any(func(u: Unit) -> bool: return u.member_id == &"gonzalo" and u.standing_out))


## The Spanish plays the same story: the same flags at the end, the lines in Spanish, Doña Sancha named
## so in the box.
func test_the_spanish_plays_the_same_story() -> void:
	var answers: Dictionary = STATES[1]
	# The English play of this state, from the four states' test (played before in the file), or now.
	if not _played_flags.has(1):
		await _boot(LockWay.at_the_door(answers, 6))
		await _play_to_the_end(LockWay.End.CENTRE)
		_played_flags[1] = _story_flags()
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)
	Language.apply("es")
	await _boot(LockWay.at_the_door(answers, 6))
	var speaker_shown: Array[String] = []
	var way := LockWay.new(main, LockWay.End.CENTRE)
	way.each_step = func(w: LockWay) -> void:
		var label := w.main.hud.find_child("SpeakerLabel", true, false) as Label
		if label != null and label.visible and w.main.dialogue.speaker().contains("Sancha"):
			if not speaker_shown.has(label.text):
				speaker_shown.append(label.text)
	VaultFight.speed_up()
	var why: String = await way.play(self, 400.0)
	VaultFight.slow_down()
	assert_eq(why, "ended", "es")
	assert_eq(speaker_shown, ["Doña Sancha"] as Array[String], "es: her name in the box")
	assert_false(way.lines_with("Así que este es el fraile que forjó en la puerta del Tajo.").is_empty(), "in Spanish")
	assert_true(way.lines_with("So this is the friar").is_empty(), "nothing left in English")
	assert_false(way.cards.filter(func(c: String) -> bool: return c.begins_with("El largo sueño.")).is_empty(), "the card in Spanish")
	assert_eq(_story_flags(), _played_flags[1], "the same flags as the English play")


## The state's flags but the hints' (taught as they come): what the story recorded.
func _story_flags() -> Array:
	return main.state.flags_with_prefix(&"").filter(func(f: StringName) -> bool: return not String(f).begins_with("hint_"))


## The room's hints, each once, at its moment: holding until the seal closes as the fight begins; that
## her raised blow can be stepped out of, at a wind-up of hers at one of the party, after the seal's; and
## how a companion stilled by her eye is freed once one is.
func test_the_rooms_hints_once() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	# On the sped-up clock: the same game time a physics tick, sooner.
	VaultFight.speed_up()
	main.player.health_floor = 1
	await wait_until(func() -> bool: return main.state.has_flag(Hints.flag(&"lock_seal")), 15.0)
	assert_true(main.state.has_flag(Hints.flag(&"lock_seal")), "the seal's hint")
	var melee := _encounter().centre().get_node("Melee") as MeleeAttack
	var at_her_wind_up: Array[bool] = []
	(main.get_node("Hints") as Hints).shown.connect(func(id: StringName) -> void:
		if id == &"lock_blow":
			at_her_wind_up.append(melee.is_winding() and main.party.has(melee.winding_at())))
	await wait_until(func() -> bool: return main.state.has_flag(Hints.flag(&"lock_blow")), 30.0)
	assert_true(main.state.has_flag(Hints.flag(&"lock_blow")), "the blow's hint")
	assert_eq(at_her_wind_up, [true] as Array[bool], "shown once, as her blow is raised at one of the party")
	assert_eq((main.get_node("Hints") as Hints).text_of(&"lock_blow"), LastLock.BLOW_HINT)
	# Her eye on Zahra, as she casts it (again, while the hints keep their gap), until the hint is taught.
	var sancha: Unit = _encounter().centre()
	var zahra: Unit = main.party[1]
	var gifts := sancha.get_node("Gifts") as GiftUser
	var brain := sancha.get_node("Brain") as RiteBrain
	await wait_until(func() -> bool:
		if brain.holding().is_empty() and gifts.announced() < 0:
			gifts.announce(brain.eye_index(), zahra, 0.2)
		zahra.stats.heal(zahra.stats.max_health)
		return main.state.has_flag(Hints.flag(&"lock_eye")), 30.0)
	assert_true(main.state.has_flag(Hints.flag(&"lock_eye")), "the eye's hint")
	var hints := main.get_node("Hints") as Hints
	assert_eq(hints.text_of(&"lock_eye"), LastLock.EYE_HINT)
	assert_eq(hints.text_of(&"lock_seal"), LastLock.SEAL_HINT)
	main.player.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	main.reload_checkpoint()
	await wait_physics_frames(5)
	VaultFight.slow_down()
	assert_true(main.state.has_flag(Hints.flag(&"lock_seal")) and main.state.has_flag(Hints.flag(&"lock_eye"))
			and main.state.has_flag(Hints.flag(&"lock_blow")), "kept seen through a fall: not taught again")
	TranslationServer.set_locale("es")
	assert_eq(TranslationServer.translate(LastLock.BLOW_HINT), "De su golpe en alto puedes apartarte a tiempo.")
	TranslationServer.set_locale("en")


## The stair up is refused before the fight (the talk holds the party), in it (every door), and after the
## win until the collapse has played, in the Fury too: it never opens to the party.
func test_nobody_leaves_by_the_stair_before_the_end() -> void:
	var state: GameState = LockWay.at_the_door({}, 7)
	state.set_flag(CaveDescent.LAST_DOOR_OPEN)
	state.follow(&"elena")
	state.room = LastLock.FIRST_LOCK
	state.entry = Room.START
	await _boot(state)
	(main.get_node("Chapter_fragua") as ChapterScript).enabled = false
	var stair := main.room.find_child("BackDoor") as Door
	main.player.global_position = stair.global_transform * stair.use_mark_position()
	await wait_physics_frames(2)
	assert_true(stair.is_locked(main.state), "barred until the vault's fight is won")
	assert_eq(stair.locked_text_for(main.state), "Not now. Elena is at the well.")
	stair.use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "not up the stair")
	# Won, the collapse not yet played (it waits while anyone rages): still barred, raging or not.
	main.state.set_flag(Encounter.won_flag(LastLock.FIRST_LOCK))
	main.player.stats.spend_blood(main.player.stats.blood)
	await wait_physics_frames(2)
	assert_true(main.player.is_in_fury(), "Álvar in the Fury")
	assert_true(stair.is_locked(main.state), "won, and still barred until the collapse has played")
	stair.use(main.player)
	await wait_physics_frames(5)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "not up the stair in the Fury after the win")
	main.state.set_flag(LastLock.COLLAPSED)
	assert_false(stair.is_locked(main.state), "it opens to nobody before the collapse")


## With the letter kept Sancha comes with two: the two who never come are not in the room at all, so
## after the win nobody unseen in the stair's passage keeps the party from it ("Not while they are upon
## you"): the stair says what the story says.
func test_with_the_letter_kept_nobody_unseen_holds_the_stair_after_the_win() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	var encounter: Encounter = _encounter()
	assert_null(encounter.enemy_named(&"EnemySpawnForged3"), "the third never stands there")
	assert_null(encounter.enemy_named(&"EnemySpawnForged4"), "nor the fourth")
	assert_eq(encounter.enemies.size(), 3, "Sancha and two")
	(main.get_node("Chapter_fragua") as ChapterScript).enabled = false
	encounter._clock_run = encounter.room_clock()
	await wait_until(func() -> bool: return encounter.is_won() and not _scene().anyone_leaving(), 20.0)
	var stair := main.room.find_child("BackDoor") as Door
	main.player.global_position = stair.global_transform * stair.use_mark_position()
	await wait_physics_frames(2)
	stair.use(main.player)
	await wait_physics_frames(3)
	assert_ne(main.hud.notice(), Travel.FIGHT_TEXT, "nobody upon him")
	assert_eq(main.hud.notice(), stair.locked_text_for(main.state), "the story's word on the stair")
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK)


## Nothing of the last lock leaks back: its hints and its script's moments belong to the first lock; a
## hall with the voice not yet heard plays as before; no room before it ends the story.
func test_nothing_of_the_end_leaks_back() -> void:
	for room_id: StringName in [&"vault", &"flooded_gallery", &"hall_of_locks"]:
		var state: GameState = CaveWay.below(&"hall_of_locks") if room_id != &"vault" else PageBoot.haven_finished()
		state.room = room_id
		state.entry = &"start" if room_id != &"vault" else &"from_haven"
		await _boot(state)
		var hints := main.get_node("Hints") as Hints
		assert_false(hints.order().has(&"lock_seal") or hints.order().has(&"lock_eye"), "%s: none of its hints" % room_id)
		await wait_physics_frames(10)
		assert_false(main.state.has_flag(CaveDescent.LAST_DOOR_OPEN), "%s: the door shut" % room_id)
		assert_false(main.state.after_the_end, room_id)
		assert_false(main.is_end_open(), room_id)
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


# --- The collapse, staged (fix round 1: S1, S2) ---

## The win is seen before anything goes dark: with the party near the seal as the fight ends (L1, ended
## by the clock), no fade from the win to "Novem. It is shut."; the camera at the default turn; Sancha
## seen withdrawing; and at her line the ninth seal in view, full, with Elena risen from it.
func test_the_win_is_seen_before_any_fade() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	var scene: SceneRunner = _scene()
	_encounter()._clock_run = _encounter().room_clock()
	var seen: Dictionary = {"dark": 0.0, "sancha": false, "novem": false}
	# Her word, checked as it is shown (the scripted reader may go on past it within one of its steps).
	var shown := func(_speaker: String, text: String, _choices: Array[String]) -> void:
		if text != "Novem. It is shut." or seen.novem:
			return
		seen.novem = true
		seen.dark = maxf(seen.dark, main.hud.fade())
		var seal := main.room.find_child("Seal9", true, false) as Node3D
		assert_true(scene.in_view(seal.global_position), "the ninth seal in view at her word")
		assert_almost_eq(main.rig.rotation.y, 0.0, 0.001, "at the default turn")
		assert_eq(_encounter().clock_progress(), 1.0, "the seal full")
		assert_false(scene.is_kept("elena"), "Elena risen")
		assert_true(scene.in_view(scene.figure("elena").global_position), "Elena in view")
	main.dialogue.line_shown.connect(shown)
	var way := LockWay.new(main, LockWay.End.NONE)
	# Each figure is looked up at each step: one gone from the room is never held here.
	way.each_step = func(_w: LockWay) -> void:
		if seen.novem:
			return
		seen.dark = maxf(seen.dark, main.hud.fade())
		var sancha: Variant = _encounter().centre()
		var her_figure: Node3D = (sancha as Unit).get_node_or_null(^"Visual") as Node3D if is_instance_valid(sancha) else null
		if her_figure != null and her_figure.visible and scene.in_view((sancha as Unit).global_position):
			seen.sancha = true
	VaultFight.speed_up()
	await way.play(self, 200.0, func(_w: LockWay) -> bool: return seen.novem)
	VaultFight.slow_down()
	main.dialogue.line_shown.disconnect(shown)
	assert_true(seen.novem, "her word said")
	assert_eq(seen.dark, 0.0, "nothing went dark between the win and her word")
	assert_true(seen.sancha, "Sancha seen going")


## Álvar holds the arch: in its opening against its jamb, braced, the camera nearer; Elena in the conduit's
## mouth beyond him, turned back to him, in view, for their words; she goes before the arch's stones
## fall; and no stone of the collapse lands within 1.5 m of anyone standing in the room (L1 and L4).
func test_alvar_holds_the_arch_and_no_stone_lands_by_anyone() -> void:
	for answers: Dictionary in [{"gonzalo": "choose", "letter": "kept"}, {"gonzalo": "obey", "letter": "handed"}]:
		await _to_the_fight(answers)
		var scene: SceneRunner = _scene()
		_encounter()._clock_run = _encounter().room_clock()
		var arch: Vector3 = (main.room.find_child("Mark_Arch", true, false) as Node3D).global_position
		var seen: Dictionary = {"held": false, "nearest": INF, "elena_at_stones": false, "drops": {}}
		# Every physics frame: each stone falling, and how near its landing anyone standing is.
		var watch := func() -> void:
			var elena: Variant = scene.figure("elena")
			for piece: Node3D in scene._landings:
				(seen.drops as Dictionary)[piece.name] = true
				var landing: Vector3 = (scene._landings[piece] as Transform3D).origin
				for unit: Node in get_tree().get_nodes_in_group(&"units"):
					var body := unit as Unit
					var figure := body.get_node_or_null(^"Visual") as Node3D if body != null else null
					if figure == null or not body.is_alive() or not figure.visible:
						continue
					seen.nearest = minf(seen.nearest, SceneRunner.flat(body.global_position, landing))
				var her: Node3D = (elena as Unit).get_node_or_null(^"Visual") as Node3D if is_instance_valid(elena) else null
				if String(piece.name).begins_with("ArchStone") and her != null and her.visible:
					seen.elena_at_stones = true
		get_tree().physics_frame.connect(watch)
		# His words at the arch, checked as they are shown.
		var shown := func(_speaker: String, text: String, _choices: Array[String]) -> void:
			if seen.held or not text.begins_with("Elena. The arch is going"):
				return
			seen.held = true
			var alvar: Unit = main.player
			var elena: Unit = scene.figure("elena")
			# The opening: 1.6 m wide between its jambs (x ±0.8), the wall from z -9 to -9.5: he stands in it
			# against the east jamb, not on the open floor before it.
			assert_lt(SceneRunner.flat(alvar.global_position, arch), 0.3, "%s: Álvar at the arch (%s)" % [answers, alvar.global_position])
			assert_lt(alvar.global_position.z, -8.9, "%s: in the opening, not before it" % answers)
			assert_lt(0.8 - alvar.global_position.x, 0.5, "%s: against its east jamb" % answers)
			assert_eq((alvar.get_node(^"Visual") as UnitVisual).clip(), &"brace", "braced against the jamb")
			assert_lt(main.rig.distance, 24.0, "the camera nearer")
			assert_not_null(elena, "Elena still here")
			if elena != null:
				assert_lt(elena.global_position.z, alvar.global_position.z - 0.3, "Elena beyond him, in the conduit's mouth")
				assert_lt(SceneRunner.flat(elena.global_position, alvar.global_position), 1.5, "near enough to speak")
				assert_true(scene.in_view(elena.global_position), "Elena in view")
				var to_him: Vector3 = alvar.global_position - elena.global_position
				var facing: Vector3 = -elena.global_transform.basis.z
				assert_gt(Vector2(facing.x, facing.z).normalized().dot(Vector2(to_him.x, to_him.z).normalized()), 0.8, "turned back to him")
		main.dialogue.line_shown.connect(shown)
		VaultFight.speed_up()
		var why: String = await LockWay.new(main, LockWay.End.NONE).play(self, 300.0)
		VaultFight.slow_down()
		get_tree().physics_frame.disconnect(watch)
		main.dialogue.line_shown.disconnect(shown)
		assert_eq(why, "ended", "%s: to the end" % answers)
		assert_true(seen.held, "%s: his words at the arch" % answers)
		assert_eq((seen.drops as Dictionary).size(), 9, "%s: every piece the collapse drops seen falling" % answers)
		assert_gt(seen.nearest, 1.5, "%s: every stone lands more than 1.5 m from anyone standing" % answers)
		assert_false(seen.elena_at_stones, "%s: Elena gone before the arch falls" % answers)
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)

# --- The well's talk, moved and framed (fix round 1: W12, S5) ---

## Elena's talk moves: after "Somebody should." she walks to the ring and the party follows, so "You
## were counting" is asked among the stones; at "In the casket" she turns to the kerb, where the casket
## is opened. Every figure of the talk stands above the dialogue box at every line, and the view is not
## one framing throughout (L1, the longest path).
func test_the_wells_talk_moves_and_nobody_stands_under_the_box() -> void:
	await _boot(LockWay.at_the_door({"gonzalo": "choose", "letter": "kept", "boy": "gate"}, 9))
	var scene: SceneRunner = _scene()
	var seen: Dictionary = {"lines": 0, "low": [], "shifts": {}, "ring": false, "kerb": false}
	var shown := func(_speaker: String, text: String, _choices: Array[String]) -> void:
		var hooks: StoryHooks = main.dialogue.get("_hooks")
		if hooks == null or hooks.cue != "well":
			return
		seen.lines += 1
		# Where the view is centred, to the metre.
		(seen.shifts as Dictionary)[main.rig.focus_for(main.rig.target.global_position).snappedf(1.0)] = true
		var camera: Camera3D = main.rig.camera()
		var box_top: float = (main.find_child("DialogueBox") as Control).get_global_rect().position.y
		for name: String in ["alvar", "zahra", "gonzalo", "elena"]:
			var figure: Unit = scene.figure(name)
			if figure != null and camera.unproject_position(figure.global_position + Vector3.UP * 0.1).y > box_top - 10.0:
				(seen.low as Array).append("%s at \"%s\"" % [name, text.left(30)])
		var elena: Unit = scene.figure("elena")
		if text == "You were counting, behind the door.":
			var ring := main.room.find_child("Mark_Ring", true, false) as Node3D
			seen.ring = SceneRunner.flat(elena.global_position, ring.global_position) < 0.8 \
					and SceneRunner.flat(main.player.global_position, elena.global_position) < 2.0
		if text.begins_with("In the casket"):
			var casket := main.room.find_child("Mark_Casket", true, false) as Node3D
			var to_it: Vector3 = casket.global_position - elena.global_position
			var facing: Vector3 = -elena.global_transform.basis.z
			seen.kerb = Vector2(facing.x, facing.z).normalized().dot(Vector2(to_it.x, to_it.z).normalized()) > 0.8
	main.dialogue.line_shown.connect(shown)
	VaultFight.speed_up()
	await LockWay.new(main, LockWay.End.NONE).play(self, 200.0, func(w: LockWay) -> bool: return w.main.state.has_flag(LastLock.WELL_SPOKEN))
	VaultFight.slow_down()
	main.dialogue.line_shown.disconnect(shown)
	assert_gt(seen.lines, 25, "the talk said")
	assert_true(seen.ring, "she asks among the stones, the party with her")
	assert_true(seen.kerb, "she turns to the kerb for the casket")
	assert_eq(seen.low, [], "nobody under the box")
	assert_gt((seen.shifts as Dictionary).size(), 1, "more than one framing: %s" % [seen.shifts.keys()])


# --- The seal's progress where the eye is (fix round 1: S4) ---

## Over Elena kneeling at the ninth seal, in the fight's marks, a slim bar with her name fills with the
## clock while the fight is on, and is gone once it is won; past three quarters of the clock the hint
## band says once that the seal is almost shut (in Spanish too).
func test_the_seals_bar_fills_over_elena_and_the_last_quarter_is_said_once() -> void:
	await _seals_bar_in("en")


func test_the_seals_bar_and_the_last_quarter_in_spanish() -> void:
	await _seals_bar_in("es")


func _seals_bar_in(language: String) -> void:
	Language.apply(language)
	await _to_the_fight({"gonzalo": "obey", "letter": "kept"})
	# On the sped-up clock: the same game time a physics tick, sooner.
	VaultFight.speed_up()
	var marks := main.find_child("FightMarks", true, false) as FightMarks
	var encounter: Encounter = _encounter()
	for enemy: Unit in encounter.enemies:
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = false
	for step: int in 180:
		await wait_physics_frames(1)
		if marks.is_showing() and marks.is_fight_on():
			break
	await wait_physics_frames(2)
	assert_true(marks.is_showing(), "%s: the fight's marks on show (covered by %s)" % [language, main.hud.fade()])
	assert_true(marks.seal_bar_shown(), "%s: the seal's bar shown in the fight" % language)
	assert_eq(marks.seal_name(), "Elena", language)
	var elena: Unit = _scene().figure("elena")
	var feet: Vector2 = main.rig.camera().unproject_position(elena.global_position)
	var head: Vector2 = main.rig.camera().unproject_position(elena.global_position + Vector3.UP * 1.3)
	var bar: Rect2 = marks.seal_bar_rect()
	assert_lt(absf(bar.get_center().x - feet.x), 40.0, "%s: over her kneeling figure (%s, feet %s)" % [language, bar, feet])
	assert_lt(bar.end.y, feet.y, "%s: above her" % language)
	assert_gt(bar.end.y, head.y - 3.0 * (feet.y - head.y), "%s: near her head, not far above" % language)
	var hint := main.find_child("HintLabel", true, false) as Label
	var said: Array[String] = []
	var near_text: String = "The seal is almost shut." if language == "en" else "El sello está a punto de cerrarse."
	var was_shown: bool = false
	for share: float in [0.3, 0.6, 0.74, 0.8, 0.9]:
		encounter._clock_run = encounter.room_clock() * share
		# The bar is drawn each frame: two drawn frames on (two ticks, at the game's own speed).
		await wait_process_frames(2)
		assert_almost_eq(marks.seal_bar_share(), share, 0.03, "%s: the bar at %.2f of the clock" % [language, share])
		for step: int in 90:
			await wait_physics_frames(1)
			var shown: bool = hint != null and hint.is_visible_in_tree() and hint.text == near_text
			if shown and not was_shown:
				said.append("%.2f" % share)
			was_shown = shown
	assert_eq(said.size(), 1, "%s: said once: %s" % [language, said])
	assert_true(said.is_empty() or float(said[0]) > 0.75, "%s: past three quarters" % language)
	encounter._clock_run = encounter.room_clock()
	await wait_physics_frames(3)
	await wait_process_frames(3)
	assert_false(marks.seal_bar_shown(), "%s: gone once won" % language)
	VaultFight.slow_down()
	Language.apply("en")


## Every other room's fight has no seal's bar: a fight with no clock shows none.
func test_a_fight_without_a_clock_shows_no_seals_bar() -> void:
	var state := GameState.fragua_beginning()
	await _boot(state)
	var marks := main.find_child("FightMarks", true, false) as FightMarks
	main.enter_room(&"vault")
	await wait_physics_frames(5)
	var encounter: Encounter = _encounter()
	for enemy: Unit in encounter.enemies:
		encounter.wake([StringName(enemy.name)])
	for step: int in 30:
		await wait_physics_frames(1)
		assert_false(marks.seal_bar_shown())


# --- The door and the arrival (fix round 1: S6) ---

## Through the opened door the first lock is not cut to from black: it begins dark and fades in, over
## at least half a second, before Elena's first word.
func test_the_first_lock_fades_in_on_arrival() -> void:
	await _boot(LockWay.at_the_door({"gate": "run", "letter": "kept"}, 7))
	var seen: Dictionary = {"first": -1.0, "rise": 0, "before_word": -1.0}
	var watch := func() -> void:
		if main.room == null or main.room.room_id != LastLock.FIRST_LOCK or seen.before_word >= 0.0:
			return
		if seen.first < 0.0:
			seen.first = main.hud.fade()
		seen.rise += 1 if main.hud.fade() < 0.99 and main.hud.fade() > 0.01 else 0
		if main.is_talking() and not main.dialogue.line_text().is_empty():
			seen.before_word = main.hud.fade()
	get_tree().physics_frame.connect(watch)
	await LockWay.new(main, LockWay.End.NONE).play(self, 60.0, func(w: LockWay) -> bool: return seen.before_word >= 0.0)
	get_tree().physics_frame.disconnect(watch)
	assert_gt(seen.first, 0.99, "the room's first frame is dark")
	assert_gte(seen.rise, 25, "it fades in over frames, not at once")
	assert_eq(seen.before_word, 0.0, "lit before her first word")


## The door's leaves swing open clear of Elena standing in the doorway: no leaf comes within her body
## as it turns.
func test_the_doors_leaves_swing_clear_of_elena() -> void:
	await _boot(LockWay.at_the_door({"gate": "run", "letter": "kept"}, 7))
	var nearest: Array[float] = [INF]
	# Looked up each frame: the hall and her figure there go as the party goes through.
	var watch := func() -> void:
		if main.room == null or main.room.room_id != CaveDescent.HALL_OF_LOCKS:
			return
		var elena := main.room.find_child("ElenaInTheDoorway", true, false) as Node3D
		if elena == null or not elena.visible:
			return
		var her := Vector2(elena.global_position.x, elena.global_position.z)
		for leaf_name: String in ["LastDoorLeafWest", "LastDoorLeafEast"]:
			var leaf := main.room.find_child(leaf_name, true, false) as Node3D
			for node: Node in leaf.find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				var box: AABB = mesh.get_aabb()
				# The leaf's footprint: its box's four corners on the floor, as it stands turned now.
				var corners: PackedVector2Array = []
				for corner: Vector3 in [box.position, box.position + Vector3(box.size.x, 0, 0),
						box.position + Vector3(box.size.x, 0, box.size.z), box.position + Vector3(0, 0, box.size.z)]:
					var at: Vector3 = mesh.global_transform * corner
					corners.append(Vector2(at.x, at.z))
				var distance: float = 0.0
				if not Geometry2D.is_point_in_polygon(her, corners):
					distance = INF
					for k: int in 4:
						var closest: Vector2 = Geometry2D.get_closest_point_to_segment(her, corners[k], corners[(k + 1) % 4])
						distance = minf(distance, closest.distance_to(her))
				nearest[0] = minf(nearest[0], distance)
	get_tree().physics_frame.connect(watch)
	await LockWay.new(main, LockWay.End.NONE).play(self, 60.0, func(w: LockWay) -> bool: return w.main.room.room_id == LastLock.FIRST_LOCK)
	get_tree().physics_frame.disconnect(watch)
	assert_lt(nearest[0], INF, "the leaves seen with her there")
	assert_gt(nearest[0], 0.3, "no leaf within her body as it swings (nearest %.2f m)" % nearest[0])


## A first lock entered without Elena following (no save is in that state; a hand-made one could be):
## she follows again and her moments go on, rather than the room playing nothing (fix round 1: B6).
func test_a_first_lock_without_elena_following_brings_her_back() -> void:
	var state: GameState = LockWay.at_the_door({"gonzalo": "choose", "letter": "kept"}, 7)
	state.set_flag(CaveDescent.LAST_DOOR_OPEN)
	state.room = LastLock.FIRST_LOCK
	state.unfollow(&"elena")
	await _boot(state)
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK)
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	var why: String = await way.play(self, 120.0, func(w: LockWay) -> bool: return w.main.state.has_flag(LastLock.WELL_SPOKEN))
	VaultFight.slow_down()
	assert_eq(why, "done", "her talk at the well said")
	assert_true(main.state.following().has(&"elena"), "she follows again")
	assert_true(way.talked.has("well"))


# --- The fight that cannot be spoiled, in the real room (fix round 1: B5) ---

## Through a whole fight (L4: Sancha and her four, Gonzalo aside), played by the party's own brains with
## nobody falling: Elena is never an enemy's target, of a blow or of the Eye; Gonzalo aside is never a
## target and never struck.
func test_elena_and_gonzalo_aside_are_never_targets_through_a_whole_fight() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "handed"})
	var encounter: Encounter = _encounter()
	for member: Unit in main.party:
		member.health_floor = 1
	var elena: Unit = _scene().figure("elena")
	var gonzalo: Unit = null
	for member: Unit in main.party:
		if member.member_id == &"gonzalo":
			gonzalo = member
	assert_not_null(gonzalo)
	var gonzalo_health: int = gonzalo.stats.health
	var seen: Dictionary = {"frames": 0, "on_elena": 0, "on_gonzalo": 0, "eye": 0}
	var watch := func() -> void:
		seen.frames += 1
		for enemy: Unit in encounter.enemies:
			if not is_instance_valid(enemy) or not enemy.is_alive():
				continue
			if enemy.attack_target() == elena:
				seen.on_elena += 1
			if enemy.attack_target() == gonzalo:
				seen.on_gonzalo += 1
			var brain := enemy.get_node_or_null(^"Brain") as RiteBrain
			if brain != null and (brain.holding().has(elena) or brain.holding().has(gonzalo)):
				seen.eye += 1
	get_tree().physics_frame.connect(watch)
	VaultFight.speed_up()
	await LockWay.new(main, LockWay.End.NONE).play(self, 150.0, func(w: LockWay) -> bool: return encounter.is_won())
	VaultFight.slow_down()
	get_tree().physics_frame.disconnect(watch)
	assert_true(encounter.is_won(), "the whole fight played, to the seal")
	assert_gt(seen.frames, 1000)
	assert_eq(seen.on_elena, 0, "Elena never a blow's target")
	assert_eq(seen.on_gonzalo, 0, "Gonzalo aside never a blow's target")
	assert_eq(seen.eye, 0, "neither ever stilled by her Eye")
	assert_eq(gonzalo.stats.health, gonzalo_health, "Gonzalo never struck")


## Won by Sancha's fall with Gonzalo aside and her four standing at the way in, where they withdraw up
## the stair he must climb, the camera turned to look down it: her men are gone before he walks, and he
## walks out up the stair to its end, never stalled or carried off short of it in view; once the story
## says he has gone he is out of the room and the party is two.
func test_gonzalo_walks_up_the_stair_clear_of_her_men_withdrawing() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "handed"})
	var encounter: Encounter = _encounter()
	var gonzalo_id: int = 0
	for member: Unit in main.party:
		if member.member_id == &"gonzalo":
			gonzalo_id = member.get_instance_id()
	assert_ne(gonzalo_id, 0, "Gonzalo aside")
	# Her four at the way in and the stair's foot, between his recess and the stair; the camera turned to
	# look south, down the stair's passage, where the browser saw them go.
	var spots: Array[Vector3] = [Vector3(-0.6, 0, 8.2), Vector3(0.6, 0, 8.2), Vector3(-0.5, 0, 9.6), Vector3(0.5, 0, 9.6)]
	var men: Array[int] = []
	for index: int in LastLock.FORGED.size():
		var man: Unit = encounter.enemy_named(LastLock.FORGED[index])
		var spot: Vector3 = spots[index]
		spot.y = man.global_position.y
		man.global_position = spot
		men.append(man.get_instance_id())
	main.rig.rotation.y = PI
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	assert_eq(encounter.enemies_awake(), 5, "Sancha and her four")
	encounter.centre().take_hit(Arena.LETHAL)
	VaultFight.speed_up()
	var way := LockWay.new(main, LockWay.End.NONE)
	# Her men still in the room as his line shows; where he first stood still in view on his walk (a
	# stall) or was first carried (moved off his own walking, as `SceneRunner.carry()` takes a figure on
	# beyond the floor) short of the stair's end; where he was last seen in the room.
	var seen: Dictionary = {"men_at_his_line": -1, "still": 0, "stalled_at": Vector3.INF, "carried_from": Vector3.INF,
			"last": Vector3.INF, "gone_at": Vector3.INF}
	way.each_step = func(w: LockWay) -> void:
		if w.talked.is_empty() or w.talked.back() != "stair":
			return
		if int(seen.men_at_his_line) < 0:
			var standing: int = 0
			for id: int in men:
				var man := instance_from_id(id) as Unit
				if man != null and man.is_inside_tree() and man.is_alive():
					standing += 1
			seen.men_at_his_line = standing
		var gonzalo := instance_from_id(gonzalo_id) as Unit
		if gonzalo == null or not gonzalo.is_inside_tree():
			return
		var visual := gonzalo.get_node(^"Visual") as Node3D
		var here: Vector3 = gonzalo.global_position
		seen.gone_at = here
		if not visual.visible:
			return
		if not w.main.dialogue.line_text().is_empty():
			return
		if not gonzalo.is_physics_processing() and here.z < 14.0 and seen.carried_from == Vector3.INF:
			seen.carried_from = here
		var last: Vector3 = seen.last
		seen.still = int(seen.still) + 1 if last != Vector3.INF and SceneRunner.flat(here, last) < 0.01 else 0
		if int(seen.still) >= 10 and seen.stalled_at == Vector3.INF:
			seen.stalled_at = here
		seen.last = here
	var why: String = await way.play(self, 200.0, func(w: LockWay) -> bool: return (not w.talked.is_empty()
			and w.talked.back() == "collapse"))
	VaultFight.slow_down()
	assert_eq(why, "done", "on to the collapse: %s" % [way.talked])
	assert_eq(way.talked.slice(-2), ["stair", "collapse"] as Array[String])
	assert_eq(seen.men_at_his_line, 0, "none of her men still in the room as he says he goes up")
	assert_eq(seen.stalled_at, Vector3.INF, "he never stands stalled in view on his way up")
	assert_eq(seen.carried_from, Vector3.INF, "nor is carried off short of the stair's end")
	assert_gt((seen.gone_at as Vector3).z, 10.0, "out by the stair, beyond the way in: %s" % [seen.gone_at])
	assert_eq(main.party.size(), 2, "and the party is two")


## At "Novem. It is shut." the view is centred a metre south of where the party gathers by the seal
## (`Mark_Talk3`), so that Álvar, his companions and Elena stand above the dialogue box at the game's
## window (seen in the frames: centred on the mark itself, the nearest of them stood half under it), with
## Gonzalo (L1) and without him (L4). The view's focus is held, not the pixels: the headless window frames
## differently.
func test_at_novem_the_view_keeps_them_above_the_box() -> void:
	for answers: Dictionary in [{"gonzalo": "choose", "letter": "kept"}, {"gonzalo": "obey", "letter": "handed"}]:
		await _to_the_fight(answers)
		_encounter()._clock_run = _encounter().room_clock()
		var gathered: Vector3 = (main.room.find_child("Mark_Talk3", true, false) as Node3D).global_position
		var south: Array[float] = [INF]
		var shown := func(_speaker: String, text: String, _choices: Array[String]) -> void:
			if text == "Novem. It is shut.":
				south[0] = main.rig.focus_for(main.rig.target.global_position).z - gathered.z
		main.dialogue.line_shown.connect(shown)
		VaultFight.speed_up()
		await LockWay.new(main, LockWay.End.NONE).play(self, 200.0, func(_w: LockWay) -> bool: return south[0] != INF)
		VaultFight.slow_down()
		main.dialogue.line_shown.disconnect(shown)
		assert_almost_eq(south[0], 1.0, 0.2, "%s: the view centred a metre south of them at Novem" % [answers])
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)


## Gonzalo aside in his recess never blocks a way: a body walks past the recess's mouth both ways along
## the fight's ground, by the navmesh, without coming to a stop.
func test_gonzalo_aside_blocks_no_way() -> void:
	await _to_the_fight({"gonzalo": "obey", "letter": "kept"})
	for enemy: Unit in _encounter().enemies:
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = false
	var zahra: Unit = null
	for member: Unit in main.party:
		if member.member_id == &"zahra":
			zahra = member
	var aside: Vector3 = (main.room.find_child("Mark_GonzaloAside", true, false) as Node3D).global_position
	# Either side of the recess's mouth on the fight's ground, 5 m apart, the recess between.
	var inward: Vector3 = -Vector3(aside.x, 0, aside.z).normalized()
	var mouth: Vector3 = aside + inward * 2.6
	var across: Vector3 = inward.cross(Vector3.UP).normalized() * 2.5
	for leg: Array in [[mouth - across, mouth + across], [mouth + across, mouth - across]]:
		zahra.global_position = leg[0]
		await wait_physics_frames(2)
		zahra.order_move(leg[1], Unit.Issuer.SYSTEM)
		var waited: int = 0
		while SceneRunner.flat(zahra.global_position, leg[1]) > 0.6 and waited < 600:
			await wait_physics_frames(1)
			waited += 1
		assert_lt(SceneRunner.flat(zahra.global_position, leg[1]), 0.6, "walked past the recess from %s" % leg[0])


## The clock's rule, in the real room: it runs on game time while the fight is live (an enemy awake, not
## won), Álvar standing and the world not held. A conversation holds the world, so the clock with it; a
## member in the Fury still fights, and the clock runs on; with Álvar down it waits.
func test_the_clock_holds_through_a_conversation_and_runs_through_the_fury() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	var encounter: Encounter = _encounter()
	for enemy: Unit in encounter.enemies:
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = false
	await wait_seconds(0.5)
	var before: float = encounter.clock_progress()
	assert_gt(before, 0.0, "running")
	# A conversation holds the world for its talk (`Conversation.talk()`: `WorldHold.TALK`), as here.
	var hold := main.find_child("WorldHold", true, false) as WorldHold
	hold.set_held(WorldHold.TALK, true)
	await wait_seconds(1.0)
	assert_almost_eq(encounter.clock_progress(), before, 0.002, "held through a conversation")
	hold.set_held(WorldHold.TALK, false)
	await wait_physics_frames(3)
	var zahra: Unit = main.party[1]
	zahra.stats.spend_blood(zahra.stats.blood - 2)
	assert_true(zahra.is_in_fury())
	before = encounter.clock_progress()
	await wait_seconds(1.0)
	assert_gt(encounter.clock_progress(), before + 0.005, "runs on through a member's Fury")
	main.player.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	before = encounter.clock_progress()
	await wait_seconds(1.0)
	assert_almost_eq(encounter.clock_progress(), before, 0.002, "waits while Álvar is down")


## The stair is refused while the fight is on, the chapter script playing the room: the clock's own words,
## the party stays.
func test_the_stair_is_refused_in_the_fight_with_the_story_on() -> void:
	await _to_the_fight({"gonzalo": "choose", "letter": "kept"})
	for enemy: Unit in _encounter().enemies:
		var brain := enemy.get_node_or_null(^"Brain") as CombatBrain
		if brain != null:
			brain.enabled = false
	var door := main.room.find_child("BackDoor", true, false) as Door
	main.player.global_position = door.global_position + Vector3(0, 0, -1.0)
	await wait_physics_frames(2)
	door.use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), main.room.clock_text)
	assert_eq(main.hud.notice(), "Not now. Elena is at the well.", "the room's words, not the vault's")
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "the party stays")


## Nothing of the last lock shows before it: in the prologue's rooms and the Fragua's, none of its hints,
## flags or rules (the camera's lean, the seal's bar).
func test_nothing_of_the_lock_shows_in_the_prologue_or_the_fragua() -> void:
	var states: Array[GameState] = [Chapters.beginning(Chapters.first()), PageBoot.haven_finished()]
	var gate: GameState = Chapters.beginning(Chapters.first())
	gate.room = &"gate_way"
	states.append(gate)
	for state: GameState in states:
		await _boot(state)
		await wait_physics_frames(20)
		var where: StringName = main.room.room_id
		var hints := main.get_node("Hints") as Hints
		for id: StringName in [&"lock_seal", &"lock_eye", &"lock_seal_near", &"lock_blow"]:
			assert_false(hints.order().has(id), "%s: no %s" % [where, id])
		assert_eq(main.state.flags_with_prefix(&"lock_"), [] as Array[StringName], "%s: none of its flags" % where)
		assert_eq(main.state.flags_with_prefix(&"kept:"), [] as Array[StringName], "%s: no one kept" % where)
		assert_null(main.rig.lean_toward.call(), "%s: no lean" % where)
		assert_false((main.find_child("FightMarks", true, false) as FightMarks).seal_bar_shown(), "%s: no seal's bar" % where)
		Story.finish(main)
		main.queue_free()
		await wait_process_frames(2)
