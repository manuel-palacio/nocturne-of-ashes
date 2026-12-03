class_name LockWay
extends RefCounted
## Test helper: the last lock played headless from wherever the story stands (the last door, the first
## lock, its won room) to the closing screen. It talks through each conversation as a reader does (a
## card closed once it answers, a plain line gone on from: there are no choices here), records each line
## shown as "speaker: text" in the box's language with the cue it came in, and ends the fight without
## playing it, by the means the clock fight leaves: the clock run out, or Sancha felled. It never walks:
## every moment of the beat comes by itself.

const LOCK: StringName = &"first_lock"
const HALL: StringName = &"hall_of_locks"

## How the fight is ended: by the clock (`CLOCK`), by Sancha's fall (`CENTRE`), or not at all (`NONE`:
## the caller plays it).
enum End { CLOCK, CENTRE, NONE }

var main: Main
var end: End = End.CLOCK
## The cues talked through, in order, and the lines shown, each "speaker: text", in order, with the cue
## each came in ("cue|speaker: text" in `said`).
var talked: Array[String] = []
var lines: Array[String] = []
var said: Array[String] = []
## The cards shown, each as `StoryCard.text()` shows it (heading, body and hint, one a line).
var cards: Array[String] = []
## The cues begun while a fight was on.
var talked_in_a_fight: Array[String] = []
## Called every step with this helper.
var each_step: Callable = Callable()


func _init(on: Main, ending: End = End.CLOCK) -> void:
	main = on
	end = ending


## The story at the last door as the last milestone left it, with the earlier answers `answers` as
## `combination()` names them, and Alma `alma`.
static func at_the_door(answers: Dictionary = {}, alma: int = GameState.CONSCIENCE_START) -> GameState:
	var state: GameState = PageBoot.at_the_last_door()
	apply(state, answers, alma)
	return state


## Sets in `state` the earlier answers `answers` (keys `gate`: "run"/"stay"; `boy`: "run"/"gate"/"cut"/
## "none"; `letter`: "kept"/"handed"; `captive`: "spared"/"drunk"/"dead"; `sergeant`: "fed"/"drained"/
## "left"; `gonzalo`: "choose"/"obey"), clearing what an earlier answer of the same kind set, and Alma.
static func apply(state: GameState, answers: Dictionary, alma: int) -> void:
	for flag: StringName in [&"told_elena_to_run", &"boy_answered", &"boy_spared", &"boy_at_gate", &"boy_cut_down",
			&"kept_letter", &"gave_letter", &"captive_spared", &"captive_dead", &"sergeant_fed", &"sergeant_drained",
			&"sergeant_left", &"gonzalo_told_to_choose"]:
		state.set_flag(flag, false)
	if answers.get("gate", "stay") == "run":
		state.set_flag(&"told_elena_to_run")
	match answers.get("boy", "none"):
		"run":
			state.set_flag(&"boy_answered")
			state.set_flag(&"boy_spared")
		"gate":
			state.set_flag(&"boy_answered")
			state.set_flag(&"boy_spared")
			state.set_flag(&"boy_at_gate")
		"cut":
			state.set_flag(&"boy_answered")
			state.set_flag(&"boy_cut_down")
	state.set_flag(&"kept_letter" if answers.get("letter", "handed") == "kept" else &"gave_letter")
	match answers.get("captive", "drunk"):
		"spared":
			state.set_flag(&"captive_spared")
		"dead":
			state.set_flag(&"captive_dead")
	state.set_flag(StringName("sergeant_%s" % answers.get("sergeant", "fed")))
	if answers.get("gonzalo", "obey") == "choose":
		state.set_flag(&"gonzalo_told_to_choose")
	state.conscience = clampi(alma, 0, GameState.CONSCIENCE_MAX)


## Plays on until the closing screen opens ("ended"), `done(self)` holds ("done"), Álvar falls
## ("fell"), or `limit` seconds of game time pass ("timeout").
func play(test: GutTest, limit: float = 600.0, done: Callable = Callable()) -> String:
	var shown := func(speaker: String, text: String, _choices: Array[String]) -> void:
		var line: String = "%s: %s" % [DialogueRunner.speaker_name(speaker), text]
		if lines.is_empty() or lines[-1] != line:
			lines.append(line)
			said.append("%s|%s" % [_cue(), line])
	main.dialogue.line_shown.connect(shown)
	var clock: float = 0.0
	var step: float = 0.1
	var why: String = "timeout"
	while clock < limit:
		if main.is_end_open():
			why = "ended"
			break
		if done.is_valid() and done.call(self):
			why = "done"
			break
		if main.player != null and not main.player.is_alive():
			why = "fell"
			break
		var card := main.hud.find_child("StoryCard", true, false) as StoryCard
		if card != null and card.is_open():
			var seen: String = card.text()
			if cards.is_empty() or cards[-1] != seen:
				cards.append(seen)
			if card.accepts_answer():
				card.close()
		elif main.is_talking():
			_talk_on()
		elif end != End.NONE:
			_end_the_fight()
		if each_step.is_valid():
			each_step.call(self)
		await test.wait_physics_frames(6)
		clock += step
	if main.dialogue.line_shown.is_connected(shown):
		main.dialogue.line_shown.disconnect(shown)
	return why


func _talk_on() -> void:
	var cue: String = _cue()
	if cue.is_empty() or main.dialogue.line_text().is_empty():
		return
	if talked.is_empty() or talked[-1] != cue:
		talked.append(cue)
		if _encounter().fight_is_on():
			talked_in_a_fight.append(cue)
	main.dialogue.advance()


## Ends the room's live clock fight, once it is live: the clock run out, or Sancha felled.
func _end_the_fight() -> void:
	var encounter: Encounter = _encounter()
	if main.room.room_id != LOCK or encounter.is_won() or encounter.enemies_awake() == 0:
		return
	if end == End.CLOCK:
		encounter._clock_run = encounter.room_clock()
	elif end == End.CENTRE:
		var sancha: Unit = encounter.centre()
		if sancha != null and sancha.is_alive():
			sancha.take_hit(Arena.LETHAL)


func _cue() -> String:
	var hooks: StoryHooks = main.dialogue.get("_hooks")
	return hooks.cue if hooks != null else ""


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


## The lines said whose text (English) contains `part`.
func lines_with(part: String) -> Array[String]:
	return lines.filter(func(line: String) -> bool: return line.contains(part))
