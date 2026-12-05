class_name LastLock
extends CaveDescent
## The Fragua's own script past the hall of the locks (`CaveDescent`, whose rooms it plays as before):
## the last door opened from within, and the well of the first lock (`FIRST_LOCK`), where the story's
## first part ends.
##
## The door: in the hall, once the voice behind it has been heard (`CaveDescent.DOOR_HEARD`) and the door
## is still shut, its moment goes on (the cue `opens` of `CaveDescent.DIALOGUE`, which the door's own
## conversation runs straight into): the last bar is drawn from within, the leaves swing, Elena stands in
## the doorway and follows. A save that rested at the door (every player of the last build) plays it on
## arriving. Once the door is open (`LAST_DOOR_OPEN`) the hall leads the party straight through, into the
## first lock: nobody is left wandering above with Elena at their heels.
##
## The first lock: each moment a conversation of `last_lock.dialogue`, said once, with no choices: every
## branch comes from what the player chose before. Elena's at the well (`WELL_SPOKEN`; entered without
## her following, she follows again first); then Sancha's entrance, the order, Álvar's refusal,
## Gonzalo's word and Zahra's reason (`SANCHA_SPOKE`), which ends in the fight with Elena kneeling at the
## ninth seal and Gonzalo, if he obeys, standing aside; the party has caught its breath as her talk begins
## (`CaveDescent._catch_breath()`: whole, its Blood as it is). Until her entrance Sancha and the Blood-Forged
## wait in the stair's passage undrawn (`_keep_the_stair_unseen()`): no idle enemy stands in view while
## Elena speaks, at any turn of the camera or width of the window. Once the fight is won (by the clock or
## Sancha's fall) those still standing go back up the stair; once they are gone Gonzalo, if he stood
## aside, follows them with his line (`GONZALO_WENT_UP`, a checkpoint: the party is two), and the collapse plays and ends the
## story (`COLLAPSED`, then the closing screen). A collapse that goes wrong is played again from the
## win's checkpoint, at most twice in a session; then its plain ending (`COLLAPSE_PLAIN`: the dark, his
## last line, the card) plays in its place. A reload or a page closed after the win finds the room
## won (`Encounter.won_flag()`) and plays what follows the win again, whole.

const FIRST_LOCK: StringName = &"first_lock"
## Loaded when the first lock is first entered: nothing of it is needed before.
const LOCK_DIALOGUE_PATH: String = "res://dialogue/last_lock.dialogue"
## The flags the conversations set at their moments.
const WELL_SPOKEN: StringName = &"lock_well_spoken"
const SANCHA_SPOKE: StringName = &"lock_sancha_spoke"
const GONZALO_WENT_UP: StringName = &"gonzalo_went_up"
const COLLAPSED: StringName = &"lock_collapsed"
## Set as the fight is won if Sancha was wounded or fell in it: her blood is on the stone.
const SANCHA_BLED: StringName = &"sancha_bled"
## Set when Sancha is dead at the win, or falls as she withdraws after it: kept after the end, for what
## comes later.
const SANCHA_FELL: StringName = &"sancha_fell"
## What the player decided earlier that this room answers.
const TOLD_TO_CHOOSE: StringName = &"gonzalo_told_to_choose"
const KEPT_LETTER: StringName = &"kept_letter"
## Sancha and the Blood-Forged, by their markers: with the letter kept she comes with two, handed over
## with four.
const SANCHA: StringName = &"EnemySpawnSancha"
const FORGED: Array[StringName] = [&"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnForged3", &"EnemySpawnForged4"]
const FORGED_WITH_THE_LETTER_KEPT: int = 2
## The collapse's cues: the scene, and the plain ending played in its place once it has gone wrong
## `COLLAPSE_TRIES` times in the session (`conversation_failed()`).
const COLLAPSE: StringName = &"collapse"
const COLLAPSE_PLAIN: StringName = &"collapse_plain"
const COLLAPSE_TRIES: int = 2
## Where those still standing when the fight is won go: up the stair, out of view.
const STAIR_OUT: StringName = &"Mark_StairOut"
## The landings of the pieces the collapse drops, kept clear of anyone lying fallen there.
const LANDINGS: Array[StringName] = [&"Landing_Fall2", &"Landing_Fall5", &"Landing_Fall3", &"Landing_Fall6",
	&"Landing_ArchStone1", &"Landing_ArchStone2", &"Landing_ArchStone3", &"Landing_ArchStone4", &"Landing_ArchStone5"]
## How far from a landing a fallen body is moved, in metres: beyond `SceneRunner.DROP_CLEAR`.
const LANDING_CLEAR: float = 1.5
## The room's hints (`Hints.declare()`), English source texts.
const EYE_HINT: String = "A companion stilled by her eye is freed when any of you strikes her."
const SEAL_HINT: String = "Hold until the ninth seal closes."
## The one skill her fight is tuned around: her blow is wound up, seen coming, and lands only on one
## still in reach.
const BLOW_HINT: String = "Her raised blow can be stepped out of."
const SEAL_NEAR_HINT: String = "The seal is almost shut."
## The share of the clock past which the seal's last stretch is said.
const SEAL_NEAR: float = 0.75

## The figures walked in at Sancha's entrance in this visit: drawn from then on.
var _entering: Array[StringName] = []
## Whether the party has been sent on through the open last door in this visit to the hall.
var _sent_through: bool = false
var _lock_dialogue: Resource
## How many times the collapse, or its plain ending, has gone wrong in this session; a new game forgets it.
var _collapse_failures: int = 0


func _init() -> void:
	super()
	rooms.append(FIRST_LOCK)


func setup(for_chapter: StringName, context: ChapterContext) -> void:
	super(for_chapter, context)
	_encounter.fight_won.connect(_on_fight_won)


func begin_room(room: Room, state: GameState) -> void:
	var through_the_door: bool = _sent_through
	super(room, state)
	_entering.clear()
	_sent_through = false
	if room.room_id != FIRST_LOCK:
		return
	# Come through the door, whose moment ended dark: the room begins dark and Elena's talk fades it in.
	if through_the_door and _scene != null:
		_scene.darken()
	_declare_lock_hints()
	_keep_the_stair_unseen()


## The conversations of the first lock.
func lock_dialogue() -> Resource:
	if _lock_dialogue == null:
		_lock_dialogue = load(LOCK_DIALOGUE_PATH)
	return _lock_dialogue


func tick(state: GameState, room: Room, delta: float) -> void:
	if state.after_the_end:
		return
	if room.room_id == HALL_OF_LOCKS and state.has_flag(DOOR_HEARD):
		_at_the_open_door(state)
		return
	if room.room_id == FIRST_LOCK:
		_keep_the_stair_unseen()
		_first_lock(state)
		return
	super(state, room, delta)


## In the hall with the voice heard: the door's moment, if it has not opened yet; once open, on through it.
func _at_the_open_door(state: GameState) -> void:
	if not _free.call():
		return
	if not state.has_flag(LAST_DOOR_OPEN):
		if _all_standing():
			# While the door's moment holds the world, the room beyond is warmed next: a player who clicks
			# through it may come in before the room's turn.
			if _warm_next.is_valid():
				_warm_next.call(FIRST_LOCK)
			_talk.call(DIALOGUE, "opens")
		return
	if not _sent_through and _enter.is_valid():
		_sent_through = true
		_enter.call(FIRST_LOCK, Room.START)


func _first_lock(state: GameState) -> void:
	if state.has_flag(COLLAPSED) or not _free.call():
		return
	# Every moment here is Elena's: a room entered without her following (no save is in that state; a
	# hand-made one could be) has her follow again, and her moments go on.
	if _party.follower(&"elena") == null:
		state.follow(&"elena")
		return
	if _encounter.is_won():
		# Those of hers still standing go back up the stair first (`_on_fight_won()`): the story goes on
		# once they are gone, so nobody walks up the stair through them and the vault is the party's.
		if _scene.anyone_leaving():
			return
		# Whoever lies fallen rises before a word of it: the calm that raises them stops while a
		# conversation holds the world, and every walk of what follows is theirs too.
		_party.revive_fallen()
		var gonzalo_here: bool = _party.members.any(func(member: Unit) -> bool: return member.member_id == &"gonzalo")
		if gonzalo_here and not state.has_flag(TOLD_TO_CHOOSE) and not state.has_flag(GONZALO_WENT_UP):
			_talk.call(lock_dialogue(), "stair")
			return
		if _collapse_failures < COLLAPSE_TRIES:
			_clear_the_landings()
			_talk.call(lock_dialogue(), String(COLLAPSE))
		elif _collapse_failures == COLLAPSE_TRIES:
			_talk.call(lock_dialogue(), String(COLLAPSE_PLAIN))
		else:
			_end_without_words(state)
		return
	if _encounter.enemies_awake() > 0:
		return
	if not state.has_flag(WELL_SPOKEN):
		_talk.call(lock_dialogue(), "well")
		return
	if not state.has_flag(SANCHA_SPOKE):
		# Elena's talk was their rest: the party meets Sancha whole, with the Blood it came down with (as
		# a save resting at the last door brings it, its hall catching the breath on arriving), and the
		# fight's checkpoint, at the end of her talk, keeps it so.
		_catch_breath()
		_entering = [SANCHA]
		_entering.append_array(FORGED.slice(0, FORGED_WITH_THE_LETTER_KEPT if state.has_flag(KEPT_LETTER) else FORGED.size()))
		_talk.call(lock_dialogue(), "sancha")


## The collapse (or its plain ending) went wrong: counted, so that the reload that follows plays the
## plain ending after the second time (`COLLAPSE_TRIES`), and nothing staged after that: an error that
## recurs never plays the collapse round and round.
func conversation_failed(resource: Resource, cue: String) -> void:
	if resource == _lock_dialogue and StringName(cue) in [COLLAPSE, COLLAPSE_PLAIN]:
		_collapse_failures += 1


## A new game owes nothing to the collapse of the game before, in the same tab.
func new_game() -> void:
	_collapse_failures = 0


## Even the plain ending went wrong: the story ends without a word, with what the collapse sets (the
## party Álvar alone, Elena gone from her task at the seal and the party, the vault fallen).
func _end_without_words(state: GameState) -> void:
	_scene.release_place("elena")
	state.leave(&"zahra")
	state.leave(&"gonzalo")
	state.unfollow(&"elena")
	state.set_flag(COLLAPSED)
	_scene.darken()
	if _scene.end_the_story.is_valid():
		_scene.end_the_story.call()


## Sancha and the Blood-Forged wait in the stair's passage, which the way in and the ninth seal look into:
## each staged one is not drawn, until her entrance walks those who come in (`_entering`).
func _keep_the_stair_unseen() -> void:
	for marker_name: StringName in [SANCHA] + FORGED:
		if _entering.has(marker_name):
			continue
		var enemy: Unit = _encounter.enemy_named(marker_name)
		var visual := enemy.get_node_or_null(^"Visual") as Node3D if enemy != null else null
		if visual != null:
			visual.visible = not (enemy.is_alive() and _encounter.is_staged(enemy))


## The fight is won: whether Sancha bled in it is kept for the end (her blood on the stone), and whether
## she fell (`SANCHA_FELL`: dead at the win, or cut down as she withdraws), and those still standing go
## back up the stair.
func _on_fight_won(_reason: StringName) -> void:
	var room: Room = _room.call() if _room.is_valid() else null
	var state: GameState = _state.call() if _state.is_valid() else null
	if room == null or state == null or room.room_id != FIRST_LOCK:
		return
	var sancha: Unit = _encounter.enemy_named(SANCHA)
	if sancha != null and (not sancha.is_alive() or sancha.stats.health < sancha.stats.max_health):
		state.set_flag(SANCHA_BLED)
	if sancha != null and not sancha.is_alive():
		state.set_flag(SANCHA_FELL)
	elif sancha != null and not sancha.died.is_connected(_on_sancha_fell_leaving):
		sancha.died.connect(_on_sancha_fell_leaving, CONNECT_ONE_SHOT)
	_scene.withdraw_remaining(String(STAIR_OUT))


## Sancha, withdrawing after the win, is cut down on her way: she fell, and bled; kept at once, as the
## win's checkpoint is already taken.
func _on_sancha_fell_leaving(_unit: Unit) -> void:
	_keep.call(func(kept: GameState) -> void:
		kept.set_flag(SANCHA_FELL)
		kept.set_flag(SANCHA_BLED))


## Anyone lying fallen where the collapse drops a stone is moved off it first (a stone is never dropped
## onto a figure, `SceneRunner.drop()`); the living are walked clear by the scene itself.
func _clear_the_landings() -> void:
	var room: Room = _room.call()
	for enemy: Unit in _encounter.enemies:
		if not is_instance_valid(enemy) or enemy.is_alive():
			continue
		for landing_name: StringName in LANDINGS:
			var landing := room.find_child(String(landing_name), true, false) as Node3D
			if landing == null:
				continue
			var away: Vector3 = enemy.global_position - landing.global_position
			away.y = 0.0
			if away.length() > SceneRunner.DROP_CLEAR:
				continue
			away = away.normalized() if away.length() > 0.01 else Vector3.BACK
			enemy.global_position = landing.global_position + away * LANDING_CLEAR


## The first lock's hints, in its fight: holding until the ninth seal closes, first of all; that her
## raised blow can be stepped out of, while she winds one at a member of the party, after it; how a
## companion stilled by Sancha's eye is freed, before stone; and, past three quarters of the clock, that
## the seal is almost shut.
func _declare_lock_hints() -> void:
	if _hints == null:
		return
	_hints.declare(HintRule.make(&"lock_seal", SEAL_HINT, _fight_live, &"move", false, true))
	_hints.declare(HintRule.make(&"lock_blow", BLOW_HINT, _her_blow_raised, &"move", false, true))
	_hints.declare(HintRule.make(&"lock_eye", EYE_HINT, _someone_stilled, &"stone", false, true))
	_hints.declare(HintRule.make(&"lock_seal_near", SEAL_NEAR_HINT, _seal_nearly_shut, &"move", false, true))


func _fight_live() -> bool:
	return _encounter.has_clock() and not _encounter.is_won() and _encounter.enemies_awake() > 0


## Whether the fight is live with its clock past `SEAL_NEAR`.
func _seal_nearly_shut() -> bool:
	return _fight_live() and _encounter.clock_progress() > SEAL_NEAR


## Whether Sancha, in the live fight, is winding a blow at a member of the party.
func _her_blow_raised() -> bool:
	var sancha: Unit = _encounter.centre()
	var melee := sancha.get_node_or_null(^"Melee") as MeleeAttack if sancha != null else null
	return _fight_live() and melee != null and sancha.is_alive() and _party.members.has(melee.winding_at())


## Whether Sancha holds a member of the party stilled by her eye.
func _someone_stilled() -> bool:
	var sancha: Unit = _encounter.centre()
	var brain := sancha.get_node_or_null(^"Brain") as RiteBrain if sancha != null else null
	return brain != null and sancha.is_alive() and not brain.holding().is_empty()
