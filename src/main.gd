class_name Main
extends Node3D
## The game's shell: boots from a `GameState`, loads rooms, has the `Party` spawn the members who have
## joined and the `Encounter` run the room's fight, wires camera, input and HUD, hands control to the
## party's selected member, pauses the world, has the `Conversation` node run conversations, the
## `Hints` node teach the fight's rules as they first apply and, in a story, the `Travel` node answer
## the doors.
##
## The skirmish (`main.tscn`) always plays the vault with the whole party at full strength and restarts
## it after Álvar's fall. The story (`game.tscn`) plays from a `GameState`, saves it at checkpoints and
## reloads the last checkpoint after Álvar's fall; it opens on the title, with Continue and New game.
## The story is told in chapters (`Chapters`): a new game begins at the first, the burning quarter, the
## prologue in which Álvar is mortal; a chapter's own script (a `ChapterScript`, as `Chapters.SCRIPTS`
## names it) starts its moments, and the `SceneRunner` stages them for its conversations. Ending a chapter (`finish_chapter()`) hands the
## state over to the next, the Fragua, and records the prologue as finished, after which the title's
## New game offers both beginnings.
## The story's first part ends when a conversation asks for it (`end_story()`): the state rests "after
## the end" (`GameState.after_the_end`, saved), the end is recorded beside the save as the prologue's is
## (`Chapters.STORY_END`), and the closing screen (`EndScreen`) shows, holding the world and the input.
## Continue on a save after the end shows that screen, not a room; its Begin again gives way to the
## title, offering the two beginnings at once.
## Where the story rests for now, the room whose `Room.story_rests` is set (the story's last built),
## once its fight is over and its `Room.rests_after` flag set, the HUD's closing card says so, once,
## holding the world as the controls card does; it waits for the pause, a conversation and the controls
## card to close first.
##
## When the page is hidden (on the web: the document's `visibilitychange`; elsewhere: the window losing
## focus) the world pauses as Space pauses it, unless a conversation, a card, the fall prompt or the
## title is showing; it is never resumed by itself.

## Emitted whenever a room is entered (also on a reload and a new game), once its units are in place.
signal room_started
## Emitted when a party member becomes the selected one, as `Party.selection_changed` describes.
signal selection_changed(unit: Unit)
## Emitted once per round, when the last enemy falls; not when a room is entered already cleared.
signal room_cleared
## Emitted when a party member falls or rises.
signal party_changed
## Emitted when the world pause turns on or off.
signal pause_changed(paused: bool)
## Emitted when `checkpoint()` has saved the state.
signal checkpoint_saved
## Emitted when a new game, or the end of the chapter before, begins `chapter` (one of
## `Chapters.ORDER`), before its first room is entered; also for a chapter not written yet, which hands
## straight over to the next.
signal chapter_begun(chapter: StringName)

## Every room, by its `Room.room_id`: a scene loaded with the game, or, for the rooms below the first
## hall, a scene's path, loaded when the warm-up reaches it or the party first enters it (`room_scene()`).
const ROOMS: Dictionary = {
	&"vault": preload("res://scenes/rooms/vault_room.tscn"),
	&"haven": preload("res://scenes/rooms/forge_haven.tscn"),
	&"quarter_street": preload("res://scenes/rooms/quarter_street.tscn"),
	&"gate_way": preload("res://scenes/rooms/gate_way.tscn"),
	&"flooded_gallery": "res://scenes/rooms/flooded_gallery.tscn",
	&"hall_of_locks": "res://scenes/rooms/hall_of_locks.tscn",
	&"first_lock": "res://scenes/rooms/first_lock.tscn",
}

## The first hall, whose guard closing ranks has a line of its own (`REGROUPED_NOTICE`).
const FIRST_HALL: StringName = &"vault"
## The flag a published build set when its closing card, then in the first hall, was closed. Nothing
## sets it now; the card's place keeps its own (`rest_shown_flag()`).
const REST_SHOWN_FLAG: StringName = &"rest_shown"
## The reason the world is held while the story card is open.
const STORY_CARD_HOLD: StringName = &"story_card"
## The reason the world is held while the closing screen is open.
const END_HOLD: StringName = &"the_end"
## Shown on coming back to where the story rests once the closing card has been seen, unless the room
## has its own (`Room.rest_notice`, as the hall of the locks has): the line of the first hall, where the
## story rested in earlier builds.
const REST_NOTICE: String = "The vault is quiet. The story rests here, for now."
## Shown on coming back to a room left with its fight begun and enemies standing: they are restored.
const REGROUPED_NOTICE: String = "The vault's guard has closed ranks again."
## In place of `REGROUPED_NOTICE` in any room but the vault.
const REGROUPED_NOTICE_ELSEWHERE: String = "The guard has closed ranks again."
## Shown on entering the first hall quiet while Gonzalo's word at the foot of the stair below has not
## been said (a returning player, the story's old resting place behind him): where it goes on.
const STAIR_DOWN_NOTICE: String = "A stair leads down beyond the west door."
## Shown on coming back to a room after a fall, once falls have tired its guard (`guard_strength()`).
const TIRING_NOTICE: String = "The guard is tiring."
## Shown on coming back through a door to a room whose guard falls have tired, in place of
## `REGROUPED_NOTICE` and `TIRING_NOTICE`: the guard is whole again, as the door hint said, but tired.
const TIRED_REGROUPED_NOTICE: String = "The guard has closed ranks, and tires."
## Seconds `TIRING_NOTICE` and `TIRED_REGROUPED_NOTICE` stay on show: long enough to be read after the fall prompt.
const TIRING_NOTICE_TIME: float = 4.0
## From this fall of Álvar's in the same room on, its guard comes back tired, unless the room says
## otherwise (`Room.tires_from_fall`).
const TIRING_FROM_FALL: int = 2
## Each such fall takes this share of the guard's tuned strength, its health and its blow alike, down
## to `TIRING_FLOOR`.
const TIRING_STEP: float = 0.2
## The highest share at which a spam clicker with no Blood still gets through (`test_fight_balance.gd`,
## row I); reached at the fourth fall.
const TIRING_FLOOR: float = 0.4

enum Boot { SKIRMISH, STORY }

## The rooms this game can enter, by `Room.room_id`: `ROOMS`, and any added before entering the tree
## (the tests' rooms).
var rooms: Dictionary = ROOMS.duplicate()

@export var boot: Boot = Boot.SKIRMISH

## The members who have joined, in `GameState.MEMBERS` order, Álvar first: the `Party` node's.
var party: Array[Unit]:
	get:
		return _party.members
## Always `party[0]`, Álvar, whose fall ends the round.
var player: Unit:
	get:
		return _party.leader
var selected: Unit:
	get:
		return _party.selected
## The room's enemies: the `Encounter` node's.
var enemies: Array[Unit]:
	get:
		return _encounter.enemies
## Seconds without a fight before fallen companions rise: the `Encounter` node's.
var calm_time: float:
	get:
		return _encounter.calm_time
	set(value):
		_encounter.calm_time = value
## The room the party is in.
var room: Room
## What outlives a room. Set before entering the tree, or made at `_ready()`: the skirmish's, or a new game.
## The skirmish's `start_room()`, `reload_checkpoint()` and `new_game()` replace it with another object,
## so anything that listens to it must read `main.state` again on `room_started`, as the `Conversation`
## node does for `GameState.flag_changed`.
var state: GameState
## Where the story is saved; null in a skirmish. Set before entering the tree, or made at `_ready()`.
var store: SaveStore
## Whether the story opens on the title screen. Set before entering the tree. While the title is open
## there is no room and no party, the world is held and input is off.
var show_title: bool = true
## Whether a new game opens with its first conversation, as `Conversation.play_opening()` describes.
var opening_enabled: bool = true

var _paused: bool = false
## The save's room a Continue waits for the warm-up to draw (a scene or its path); null when none does.
var _continue_into: Variant = null
## The state at the last checkpoint, as `GameState.to_dict()`, for a reload when the store has none.
var _last_checkpoint: Dictionary = {}
## Whether the closing card is due, waiting for the pause, a conversation or the controls card to end.
var _closing_due: bool = false
## Whether the last checkpoint could not be written, so the closing card does not say the game is saved.
var _last_write_failed: bool = false
## True while the closing card is closed by a room change rather than by the player.
var _closing_put_away: bool = false
## Held so the page's `visibilitychange` callback stays alive; on the web only.
var _visibility_callback: JavaScriptObject
## The rooms left in this play through a door with their fight begun (an enemy hurt or fallen) and
## enemies standing, whose enemies are whole again on the way back. Forgotten on a reload or a new game.
var _left_mid_fight: Dictionary = {}  # StringName -> true
## Álvar's falls in each room since it was last cleared or a game begun, by `Room.room_id`. Kept in this
## play only, outside the state: a fall's reload of the checkpoint and leaving by a door keep it,
## nothing saves it, so a page reload forgets it.
var _falls: Dictionary = {}  # StringName -> int

@onready var input: PlayerInput = $PlayerInput
@onready var rig: CameraRig = $CameraRig
@onready var hud: Hud = $Hud
## Runs the conversations; driven through `talk()`.
@onready var dialogue: DialogueRunner = $DialogueRunner
@onready var _units: Node3D = $Units
@onready var _party: Party = $Party
@onready var _encounter: Encounter = $Encounter
@onready var _conversation: Conversation = $Conversation
@onready var _world_hold: WorldHold = $WorldHold
@onready var _travel: Travel = $Travel
@onready var _hints: Hints = $Hints
@onready var _warmup: ShaderWarmup = $ShaderWarmup
## Stages the scenes conversations ask for; made at `_ready()`.
var _scene: SceneRunner
## Each chapter's own script, by chapter, for those that have one (`Chapters.SCRIPTS`); made at `_ready()`.
var _scripts: Dictionary = {}  # StringName -> ChapterScript
## What every chapter script is given (`ChapterScript.setup()`); made at `_ready()`.
var _context: ChapterContext
## Only the story scene has one.
@onready var _title: TitleScreen = get_node_or_null(^"TitleLayer/TitleScreen")
## The closing screen; only the story scene has one.
@onready var _end_screen: EndScreen = get_node_or_null(^"TitleLayer/EndScreen")


func _enter_tree() -> void:
	PageBoot.configure(self)
	# A language given on the command line (as the tests do) wins over the page and the system.
	if not _locale_chosen_before_start():
		Language.apply(Language.pick(Language.requested_from_page(), OS.get_locale()))
	var probe: Node = get_node_or_null(^"/root/Probe")
	if probe != null:
		probe.watch(self)


func _ready() -> void:
	_world_hold.setup(_units, _encounter)
	# First, so the feed marks are right before anyone else hears of a fall or a selection.
	_encounter.watch(_party)
	# In a fight with a named centre the camera leans toward her (no other room has one).
	rig.lean_toward = _encounter.lean_point
	_encounter.cleared.connect(room_cleared.emit)
	input.select_requested.connect(select)
	input.select_next_requested.connect(select_next)
	_party.selection_changed.connect(_on_selection_changed)
	_party.member_fell.connect(_on_member_died)
	_party.member_rose.connect(_on_member_revived)
	_party.member_added.connect(_on_member_added)
	_party.member_removed.connect(_on_member_removed)
	_party.gifts_changed.connect(_on_gifts_changed)
	input.targeting_changed.connect(hud.show_targeting)
	input.notice_requested.connect(hud.show_notice)
	hud.member_pressed.connect(input.press_member)
	hud.gift_chosen.connect(input.press_gift)
	hud.fallen_pressed.connect(reload_checkpoint)
	hud.controls_toggled.connect(_on_controls_toggled)
	hud.closing_toggled.connect(_on_closing_toggled)
	hud.story_card_toggled.connect(_on_story_card_toggled)
	selection_changed.connect(hud.show_selected)
	pause_changed.connect(hud.set_paused)
	# A fight won by its clock or its centre's fall says no quiet line of its own: the scene that follows
	# speaks.
	room_cleared.connect(func() -> void:
		if not _encounter.is_won():
			hud.show_cleared(room.cleared_notice if not room.cleared_notice.is_empty() else Hud.VAULT_QUIET))
	# A cleared room stays cleared even if Álvar falls right after.
	room_cleared.connect(checkpoint)
	room_cleared.connect(_on_room_cleared)
	_scene = SceneRunner.new()
	_scene.name = &"SceneRunner"
	add_child(_scene)
	_scene.setup(_party, _encounter, _world_hold, hud, func() -> Room: return room, talk, finish_chapter)
	_scene.rig = rig
	_scene.end_the_story = end_story
	_scene.state_of = func() -> GameState: return state
	if _end_screen != null:
		_end_screen.begin_again_chosen.connect(_begin_again)
	_conversation.setup(dialogue, input, _party, _encounter, _world_hold, _scene)
	var context := ChapterContext.new()
	_context = context
	context.party = _party
	context.encounter = _encounter
	context.scene = _scene
	context.state = func() -> GameState: return state
	context.room = func() -> Room: return room
	context.talk = talk
	# A chapter's moments wait while anyone of the party rages: a conversation would walk them, and a
	# walk in the Fury becomes an attack on a companion.
	context.free = func() -> bool: return (boot == Boot.STORY and not _paused and not _is_screen_taken()
			and _conversation.can_talk() and not _party.anyone_in_fury())
	context.checkpoint = checkpoint
	context.keep = keep
	context.hints = _hints
	context.enter = func(room_id: StringName, entry: StringName) -> void: enter_room.call_deferred(room_id, entry)
	for chapter: StringName in Chapters.ORDER:
		var script: ChapterScript = Chapters.script_for(chapter)
		if script == null:
			continue
		script.name = StringName("Chapter_%s" % chapter)
		add_child(script)
		script.setup(chapter, context)
		_scripts[chapter] = script
	hud.bind_dialogue(dialogue)
	# An ended conversation is a checkpoint, a stopped one is not, a failed one reloads the last (deferred).
	# What a conversation staged is undone however it ends; what it asked for starts only after a
	# normal end, once it is in the state and its checkpoint is taken.
	_conversation.ended.connect(_on_conversation_ended)
	_conversation.failed.connect(_scene.reset)
	_conversation.failed.connect(reload_checkpoint, CONNECT_DEFERRED)
	room_started.connect(func() -> void: _conversation.play_opening(opening_enabled))
	room_started.connect(func() -> void: _scene.replay_if_due(state, room.room_id))
	_travel.setup(input, _party, _encounter, hud, enter_room, keep)
	# No hint before a chapter's opening (the street's card), which the room's first frame does not yet show.
	_hints.setup(_party, _encounter, hud, func() -> bool: return _is_screen_taken() or _opening_due(), keep_flag)
	hud.bind_fight(input, _party, _encounter, _is_screen_taken)
	if boot == Boot.STORY and store == null:
		store = SaveStore.new()
	# A story with no state here is a test page's that skips the title with no save (`PageBoot`): it
	# plays the Fragua's beginning, as it did before the prologue was written.
	if state == null:
		state = GameState.fragua_beginning() if boot == Boot.STORY else GameState.skirmish()
	input.rig = rig
	_watch_page_visibility()
	if boot == Boot.STORY and show_title and _title != null:
		_open_title()
	else:
		_play(state)


func _process(_delta: float) -> void:
	# Continue waits for the save's room to be drawn by the warm-up (`_continue()`).
	if _continue_into != null and not (_warmup.is_warming() and _warmup.is_cold(_continue_into)):
		_continue_into = null
		_title.hold_for_continue(false)
		reload_checkpoint()
	if _closing_due:
		_open_closing_when_free()
	# While talking, the dialogue box has the keys; while a card is open, the card has them.
	if is_title_open() or is_end_open() or is_talking() or _is_card_open():
		return
	# Polled rather than read from events, so presses made with Input.action_press count too.
	if not player.is_alive() and hud.is_fallen_answerable() and Input.is_action_just_pressed(&"confirm"):
		reload_checkpoint()
	if Input.is_action_just_pressed(&"pause"):
		set_paused(not _paused)


## Plays the room again. In a skirmish: the vault afresh, with the whole party at full strength. In the
## story: the current room, from its entry, with the health and Blood the party had on entering it, and
## nothing else rolled back; after a fall the story reloads its checkpoint instead.
func start_room() -> void:
	if boot == Boot.SKIRMISH:
		state = GameState.skirmish()
	else:
		_party.restore_entry_vitals(state)
	_enter(state.room, state.entry)


## Takes the party to `room_id`, arriving at its entry `entry` (or at its start, with a warning, when
## it has none), with each member's health and Blood as they leave; a fallen member arrives risen at
## `Unit.risen_health()`, and in a room without living enemies everyone's health is full. An unknown
## room is refused with a warning.
## It removes physics bodies from the tree at once, so from a physics callback such as `body_entered`
## call it deferred.
func enter_room(room_id: StringName, entry: StringName = Room.START) -> void:
	if not rooms.has(room_id):
		push_warning("There is no room %s; staying in %s" % [room_id, room.room_id])
		return
	_party.record(state)
	if room != null and not _encounter.is_cleared() and _encounter.is_disturbed():
		_left_mid_fight[room.room_id] = true
	_enter(room_id, entry, true)
	checkpoint()


## Records the party's health and Blood in `state`, keeps it in memory and saves it. Does nothing in a
## skirmish, while the title is open, or before a room is entered. In a room a fall restarts whole
## (`Room.fall_restarts_whole`, the prologue's streets) a checkpoint taken inside it (a conversation's
## end) keeps the health and Blood the party entered the room with, so a fall restarts the room as it
## was entered, not a hurt Álvar against whole enemies; a new point of entry within a room (the night's
## script, at the gate) first makes the present vitals the room's entry's
## (`Party.remember_entry_vitals()`).
func checkpoint() -> void:
	if store == null or room == null or is_title_open():
		return
	_party.record(state)
	if room.fall_restarts_whole:
		_party.restore_entry_vitals(state)
	_last_checkpoint = state.to_dict()
	_last_write_failed = not store.save(state)
	if _last_write_failed:
		push_warning("Could not write the save file %s" % store.path)
		return
	checkpoint_saved.emit()


## Sets `flag` in the state and in the last checkpoint, and saves that checkpoint: a flag set mid-room
## that neither a fall nor a reload may undo, such as a hint seen; `on` false clears it. As `keep()`.
func keep_flag(flag: StringName, on: bool = true) -> void:
	keep(func(kept: GameState) -> void: kept.set_flag(flag, on))


## Makes `change` (called with a `GameState`) in the state and in the last checkpoint, and saves that
## checkpoint: a change made mid-room that neither a fall nor a reload may undo, such as a wheel of a
## lock turned (`WheelLock`). Nothing else in the checkpoint changes, the party's health and Blood
## included. Without a store or a checkpoint, only the state.
func keep(change: Callable) -> void:
	change.call(state)
	if store == null or _last_checkpoint.is_empty():
		return
	var kept: GameState = GameState.from_dict(_last_checkpoint)
	change.call(kept)
	_last_checkpoint = kept.to_dict()
	_last_write_failed = not store.save(kept)
	if _last_write_failed:
		push_warning("Could not write the save file %s" % store.path)


## A conversation ran to its end: it is a checkpoint, with what it asked for in the state, unless it
## staged a scripted fight; then only that it is to be played again on a reload is kept (`SceneRunner`).
func _on_conversation_ended() -> void:
	if _scene.record_ending(state, room.room_id):
		checkpoint()
	else:
		_keep_replay()
	_scene.conversation_ended()
	# The last conversation of the story's last room may be what lets it rest (`Room.rests_after`).
	if _is_story_rest() and not state.has_flag(rest_shown_flag(room.room_id)) and not hud.is_closing_open():
		_closing_due = true


## Writes the state's `replay` into the last checkpoint and saves it, nothing else of the state, as
## `keep_flag()` does for a flag.
func _keep_replay() -> void:
	if store == null or _last_checkpoint.is_empty():
		return
	var kept: GameState = GameState.from_dict(_last_checkpoint)
	kept.replay = state.replay.duplicate()
	_last_checkpoint = kept.to_dict()
	_last_write_failed = not store.save(kept)
	if _last_write_failed:
		push_warning("Could not write the save file %s" % store.path)


## Plays on from the last checkpoint kept in memory, at its room and entry: within a session it is
## never older than the file, which a failed write leaves behind. Without one (at boot), from the
## store's save, else from where a new game begins (`Chapters.first()`). In a skirmish, with no save,
## it restarts the room.
func reload_checkpoint() -> void:
	if store == null:
		start_room()
		return
	var saved: GameState = (GameState.from_dict(_last_checkpoint) if not _last_checkpoint.is_empty()
			else store.load_state())
	if saved == null:
		_begin_chapter(Chapters.beginning(Chapters.first()))
		return
	_play(saved)


## Forgets the save and the last checkpoint and starts a new game at the beginning of `chapter`, by
## default the first (`Chapters`): the burning quarter, the prologue.
func new_game(chapter: StringName = Chapters.first()) -> void:
	_continue_into = null
	if store != null:
		store.clear()
	_last_checkpoint = {}
	_falls.clear()
	_begin_chapter(Chapters.beginning(chapter))


## Ends the chapter the party is in and begins the next at its start, carrying everything the state
## holds (`Chapters.hand_over()`: the Alma, the flags; followers stay behind; Álvar turned on leaving
## the prologue). The end of the prologue is recorded beside the save (`SaveStore.record_finished()`).
## Does nothing in the last chapter, or in a skirmish.
func finish_chapter() -> void:
	if boot != Boot.STORY or Chapters.next(state.chapter).is_empty():
		return
	_party.record(state)
	if state.chapter == Chapters.PROLOGUE and store != null:
		store.record_finished(state.chapter)
	_begin_chapter(Chapters.hand_over(state))


## Begins the chapter `from` is at the start of, handing a chapter not written yet over to the next,
## and plays it.
func _begin_chapter(from: GameState) -> void:
	chapter_begun.emit(from.chapter)
	while not Chapters.is_written(from.chapter) and not Chapters.next(from.chapter).is_empty():
		from = Chapters.hand_over(from)
		chapter_begun.emit(from.chapter)
	_play(from)


## Freezes or releases every unit; camera, selection and orders keep working. Orders given while
## frozen are stored by the units and begin on release. Turning it on is refused while Álvar is down.
func set_paused(on: bool) -> void:
	if on == _paused or (on and (player == null or not player.is_alive())):
		return
	_paused = on
	_world_hold.set_held(&"pause", on)
	pause_changed.emit(on)


func is_paused() -> bool:
	return _paused


## The page was hidden, or the window lost focus: pauses as Space does, unless a conversation, the
## controls or closing card, the fall prompt or the title is showing, or there is no room yet.
func page_hidden() -> void:
	if room == null or is_title_open() or is_end_open() or is_talking() or _is_card_open():
		return
	set_paused(true)


## Starts a conversation at the cue `title` of `resource`, as `Conversation.talk()` describes.
func talk(resource: Resource, title: String) -> void:
	_conversation.talk(resource, title)


func is_talking() -> bool:
	return _conversation.is_talking()


func is_title_open() -> bool:
	return _title != null and _title.is_open()


## Whether the closing screen is open (`end_story()`).
func is_end_open() -> bool:
	return _end_screen != null and _end_screen.is_open()


## Ends the story's first part, as a conversation asked (`SceneRunner.end_story()`): the state rests
## after the end and is saved, the end is recorded beside the save, and the closing screen shows. Only
## in the story.
func end_story() -> void:
	if boot != Boot.STORY or _end_screen == null:
		return
	state.after_the_end = true
	checkpoint()
	if store != null:
		store.record_finished(Chapters.STORY_END)
	_open_end()


## Shows the closing screen, holding the world and the input until Begin again.
func _open_end() -> void:
	_closing_due = false
	_put_closing_away()
	hud.hide_story_card()
	input.cancel_targeting()
	input.enabled = false
	_world_hold.set_held(END_HOLD, true)
	_end_screen.open()


## Begin again, on the closing screen: the title, offering the two beginnings at once. Escape takes
## them back to the title, whose Continue shows the closing screen again.
func _begin_again() -> void:
	_end_screen.close()
	_world_hold.set_held(&"title", true)
	_world_hold.set_held(END_HOLD, false)
	_title.open(store != null and store.has_save(), true, true)
	_title.offer_beginnings()


## Whether something holds the screen over the room: the title, a conversation, the controls or closing
## card, or the fall prompt. The hints wait and the fight's reading aids hide meanwhile.
func _is_screen_taken() -> bool:
	return is_title_open() or is_end_open() or is_talking() or _is_card_open() or hud.is_fallen_shown()


## Whether a card is open over the game: the controls, the closing or the story card.
func _is_card_open() -> bool:
	return hud.is_controls_open() or hud.is_closing_open() or hud.is_story_card_open()


## Whether the closing card, saying the story rests here, is open.
func is_closing_open() -> bool:
	return hud.is_closing_open()


## True from the fall of the room's last enemy, or from entering a cleared room, until the next round.
func is_cleared() -> bool:
	return _encounter.is_cleared()


## Who walks with the party without being in it: the `Party` node's followers.
func followers() -> Array[Follower]:
	return _party.followers


## Gives camera and input to `unit` and sets the other living members following it.
## Ignored unless `unit` is a living party member, and while Álvar is down.
func select(unit: Unit) -> void:
	_party.select(unit)


## Selects the next living party member after the selected one, wrapping round. Ignored while Álvar is down.
func select_next() -> void:
	_party.select_next()


## True while any living enemy is attacking someone, or shooting at someone (`Encounter.fight_is_on()`).
func fight_is_on() -> bool:
	return _encounter.fight_is_on()


func enemies_alive() -> int:
	return _encounter.enemies_alive()


## The share of its tuned strength, health and blow alike (`Unit.tire()`), the guard of the current room
## comes back with after Álvar's falls there: whole for the falls before the room's first tiring one
## (`Room.tires_from_fall`, else `TIRING_FROM_FALL`), then `Room.tiring_step` (else `TIRING_STEP`) of it
## less for each, never below `TIRING_FLOOR`.
func guard_strength() -> float:
	if room == null:
		return 1.0
	var falls: int = _falls.get(room.room_id, 0)
	var from: int = room.tires_from_fall if room.tires_from_fall > 0 else TIRING_FROM_FALL
	if falls < from:
		return 1.0
	var step: float = room.tiring_step if room.tiring_step > 0.0 else TIRING_STEP
	return maxf(1.0 - step * (falls - from + 1), TIRING_FLOOR)


## Off the web, the window losing focus hides the game. On the web the engine sends no application
## focus-out (only the window's, when its canvas loses focus) and nothing when the page is hidden, so
## the page's visibility is followed instead.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not OS.has_feature("web"):
		page_hidden()


func _exit_tree() -> void:
	if _visibility_callback != null:
		JavaScriptBridge.get_interface("document").removeEventListener("visibilitychange", _visibility_callback)
		_visibility_callback = null


## On the web, follows the document's `visibilitychange`: a page becoming hidden is `page_hidden()`.
func _watch_page_visibility() -> void:
	if not OS.has_feature("web"):
		return
	_visibility_callback = JavaScriptBridge.create_callback(_on_visibility_changed)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _visibility_callback)


func _on_visibility_changed(_args: Array) -> void:
	if JavaScriptBridge.eval("document.hidden", true):
		page_hidden()


## True when the engine's locale is no longer the system's: `--language` (or code) chose it. Godot keeps
## `--language` out of `OS.get_cmdline_args()`, so the locales are compared. When they match, picking
## again gives the same language, or English where the system's has no texts.
func _locale_chosen_before_start() -> bool:
	return TranslationServer.get_locale() != TranslationServer.standardize_locale(OS.get_locale())


## Makes `from` the state and enters its room at its entry, or, with a warning, when its room does not
## exist, the start of its chapter (`Chapters.place_at_start()`: in the prologue, where a new game
## begins); then saves. Closes the title first.
func _play(from: GameState) -> void:
	# Play begun by any path ends a Continue's wait for its room.
	_continue_into = null
	# A warm-up still going goes on behind the game, a step at a time while the world is held (the
	# opening card, a conversation, a pause), never while the player has control.
	if _warmup.is_warming():
		_warmup.go_on_behind(_world_hold.is_held)
		_title.show_preparing(false)
	# A save that rests after the end shows the closing screen, held as the title held the world.
	if from.after_the_end and boot == Boot.STORY and _end_screen != null:
		state = from
		_open_end()
		if is_title_open():
			_title.close()
			_world_hold.set_held(&"title", false)
		return
	if is_title_open():
		_title.close()
		_world_hold.set_held(&"title", false)
	if is_end_open():
		_end_screen.close()
		_world_hold.set_held(END_HOLD, false)
	state = from
	_left_mid_fight.clear()
	if not rooms.has(state.room):
		var lost: StringName = state.room
		Chapters.place_at_start(state)
		push_warning("The game state's room %s does not exist; starting in %s" % [lost, state.room])
	_enter(state.room, state.entry)
	checkpoint()


## Stops any conversation, clears the last room's units, loads `room_id`, spawns the party at
## `entry_name`, rested when the room has no living enemies, and starts the room's fight and
## characters, with Álvar selected and nothing paused or targeted. `through_door`: the party came by
## `enter_room()`, not by a reload or a restart, which picks the tired guard's line.
func _enter(room_id: StringName, entry_name: StringName, through_door: bool = false) -> void:
	_conversation.stop()
	_scene.reset()
	_put_closing_away()
	hud.hide_story_card()
	set_paused(false)
	input.cancel_targeting()
	_clear_units()
	_load_room(room_id)
	_warmup.drop(rooms[room_id])
	var arrived_at: StringName = _spawn_party(entry_name)
	_encounter.guard_strength = guard_strength()
	_encounter.begin(room, state, _units)
	_party.arrive(_encounter.is_cleared())
	_conversation.begin_room(room, state)
	if boot == Boot.STORY:
		_travel.begin_room(room, state)
	_hints.begin_room(state, boot == Boot.STORY)
	var script: ChapterScript = _chapter_script()
	if script != null and script.owns(room.room_id):
		script.begin_room(room, state)
	hud.bind_state(state if boot == Boot.STORY else null)
	state.room = room_id
	state.entry = arrived_at
	_party.remember_entry_vitals(state)
	rig.far_fraction = room.camera_far_fraction
	rig.set_room_view(room.camera_distance, room.camera_look_ahead)
	rig.set_bounds(room.floor_bounds())
	_hand_control_to_alvar()
	var regrouped: bool = _left_mid_fight.has(room_id)
	_left_mid_fight.erase(room_id)
	if not _encounter.is_cleared():
		if guard_strength() < 1.0 and through_door:
			hud.show_notice(TIRED_REGROUPED_NOTICE, [], TIRING_NOTICE_TIME)
		elif guard_strength() < 1.0:
			hud.show_notice(room.tiring_notice if not room.tiring_notice.is_empty() else TIRING_NOTICE, [],
					TIRING_NOTICE_TIME)
		elif regrouped:
			hud.show_notice(REGROUPED_NOTICE if room_id == FIRST_HALL else REGROUPED_NOTICE_ELSEWHERE)
	if _is_story_rest():
		if state.has_flag(rest_shown_flag(room_id)):
			hud.show_notice(_rest_notice())
		else:
			_closing_due = true
	elif (boot == Boot.STORY and room_id == FIRST_HALL and _encounter.is_cleared()
			and not state.has_flag(CaveDescent.STAIR_SPOKEN)):
		hud.show_notice(STAIR_DOWN_NOTICE)
	# What the scenes set that must outlast a fall or a reload: a member standing aside, a figure kept at
	# her task.
	_scene.restore(state)
	room_started.emit()
	# A fight won by its clock or its centre stays won; what follows the win is the chapter script's.
	if script != null and script.owns(room.room_id) and _encounter.is_won() and not state.after_the_end:
		script.room_begins_won(room, state)


func _clear_units() -> void:
	for unit: Node in _units.get_children():
		# Out of the tree at once, so no new unit finds an old one in the "units" group.
		_units.remove_child(unit)
		unit.queue_free()
	_party.clear()


## Spawns the members who have joined at the room's entry `entry_name` and shows them in the HUD.
## Returns the name of the entry they arrived at. Álvar is spawned, with an error, if `state` lacks him.
func _spawn_party(entry_name: StringName) -> StringName:
	var entry: Marker3D = room.entry(entry_name)
	var members: Array[StringName] = state.joined()
	if not members.has(GameState.LEADER):
		push_error("The game state's party has no %s; spawning him anyway" % GameState.LEADER)
		members.push_front(GameState.LEADER)
	for index: int in members.size():
		var marker: Node3D = room
		if entry != null:
			marker = entry if index == 0 else room.companion_marker(entry, index)
		_party.spawn(members[index], marker, state, _units)
	_party.begin_room(state, room, entry, _units)
	hud.bind_party(party)
	if entry == null:
		return Room.START
	return StringName(String(entry.name).trim_prefix(Room.ENTRY_PREFIX))


## Shows the title, offering Continue when there is a usable save, and a line when saves will not
## keep, and holds the world until a choice. Its controls card is the mortal one unless the save is
## past the Turning.
## Called once, at boot.
func _open_title() -> void:
	_title.continue_chosen.connect(_continue)
	_title.new_game_chosen.connect(new_game.bind(Chapters.first()))
	_title.beginning_chosen.connect(new_game)
	_world_hold.set_held(&"title", true)
	input.enabled = false
	var saved: GameState = store.load_state() if store.has_save() else null
	_title.open(saved != null, store.has_finished(Chapters.PROLOGUE) or store.has_finished(Chapters.STORY_END),
			saved != null and not saved.mortal)
	_title.show_storage_warning(not store.keeps_saves())
	# Behind the title, the rooms' shaders are compiled while the player reads it, a little a frame: the
	# street a new game begins in first, so a New game pressed early finds it ready soonest.
	_title.show_preparing(true)
	_warmup.ended.connect(_title.show_preparing.bind(false), CONNECT_ONE_SHOT)
	_warmup.stepped.connect(_title.show_preparing_step)
	var warmed: Array = []
	for room_id: StringName in Chapters.warmed_rooms():
		warmed.append(ROOMS[room_id])
	_warmup.start(warmed)
	_warmup.load_scene = Main._scene_of


## Continue, from the title. When the warm-up behind the title has not yet drawn the save's room, that
## room is drawn next, the title held meanwhile with its line saying the rooms are being prepared, and
## the game enters it once it is drawn whole: entered cold, a room's first frame compiles its shaders
## all at once and holds Firefox for seconds. The other rooms follow behind the game as on any start.
func _continue() -> void:
	var saved: GameState = store.load_state() if store != null and store.has_save() else null
	# A save after the end enters no room: nothing to wait for.
	var scene: Variant = ROOMS.get(saved.room) if saved != null and not saved.after_the_end else null
	if scene != null and _warmup.is_warming() and _warmup.is_cold(scene):
		_title.hold_for_continue(true)
		_warmup.first(scene)
		# Played once the room is drawn (`_process()`): no wait outlives the game.
		_continue_into = scene
		return
	reload_checkpoint()


## The rooms given by path loaded so far, by path, kept for the game's whole run: the warm-up loads one
## as it draws it (`ShaderWarmup.load_scene`), and entering it later loads nothing at the door.
static var _loaded_rooms: Dictionary = {}  # String -> PackedScene


## The scene of the room `room_id` of `ROOMS`, loaded if it is given by path (and kept).
static func room_scene(room_id: StringName) -> PackedScene:
	return _scene_of(ROOMS[room_id])


## Whether the room `room_id`, given by path, has been loaded and kept (a scene given with the game
## always has).
static func has_loaded_room(room_id: StringName) -> bool:
	return not ROOMS[room_id] is String or _loaded_rooms.has(ROOMS[room_id])


## Forgets the rooms kept (`_loaded_rooms`), for tests that look at what is loaded.
static func forget_loaded_rooms() -> void:
	_loaded_rooms.clear()


## `room`, a scene or a scene's path, as a scene: a path is loaded once and kept.
static func _scene_of(room: Variant) -> PackedScene:
	if not room is String:
		return room as PackedScene
	if not _loaded_rooms.has(room):
		_loaded_rooms[room] = load(room) as PackedScene
	return _loaded_rooms[room]


## The script of the chapter the party is in; null for a chapter without one, or before any state.
func _chapter_script() -> ChapterScript:
	return _scripts.get(state.chapter) as ChapterScript if state != null else null


## Whether the opening of the chapter the party is in is still to come (`ChapterScript.opening_due()`).
func _opening_due() -> bool:
	var script: ChapterScript = _chapter_script()
	return script != null and script.opening_due()


func _hand_control_to_alvar() -> void:
	hud.hide_fallen()
	hud.hide_cleared()
	hud.hide_notice()
	input.enabled = true
	select(player)
	rig.snap_to_target()


## Puts the room `room_id` in place of the current one, first among the children.
func _load_room(room_id: StringName) -> void:
	if room != null:
		# Out of the tree at once, so its navigation region leaves the map before the new one joins.
		remove_child(room)
		room.queue_free()
	room = _scene_of(rooms[room_id]).instantiate()
	add_child(room)
	move_child(room, 0)
	# Owned like the rest of the scene, so `find_child` reaches its markers.
	room.owner = self
	_world_hold.set_air(room.air())


func _on_selection_changed(unit: Unit) -> void:
	rig.target = unit
	input.unit = unit
	input.leader = player
	selection_changed.emit(unit)


## The party hands selection back to Álvar itself when a selected companion falls.
func _on_member_died(unit: Unit) -> void:
	party_changed.emit()
	if unit == player:
		_count_fall()
		input.cancel_targeting()
		input.enabled = false
		hud.show_fallen()


## The controls card holds the world as the pause does, the room's air with it, and while it is open
## no key or click reaches the game. Input comes back at the end of the frame the card closes in, so
## the Escape that closed it does not also cancel a Gift's targeting.
func _on_controls_toggled(open: bool) -> void:
	_world_hold.set_held(&"controls", open)
	if open:
		input.suspended = true
	else:
		input.set_deferred(&"suspended", false)


## Whether this is the story, in the room where it rests (`Room.story_rests`), its fight over and its
## `Room.rests_after` flag set: where the story rests for now.
func _is_story_rest() -> bool:
	return (boot == Boot.STORY and room != null and room.story_rests and _encounter.is_cleared()
			and (room.rests_after.is_empty() or state.has_flag(room.rests_after)))


## The flag set when the closing card shown in the room `room_id` is closed, so it is shown once.
static func rest_shown_flag(room_id: StringName) -> StringName:
	return StringName("%s_rest_shown" % room_id)


## What is shown on coming back to where the story rests: the room's own line, or the game's.
func _rest_notice() -> String:
	return room.rest_notice if not room.rest_notice.is_empty() else REST_NOTICE


func _on_room_cleared() -> void:
	_falls.erase(room.room_id)
	if _is_story_rest():
		_closing_due = true
		_open_closing_when_free()


## Opens the closing card once nothing else holds the screen: not on the title, in a conversation, over
## the controls card, in the pause or after Álvar's fall. It says the game is saved only when the last
## checkpoint where the story rests was written and the store keeps saves.
func _open_closing_when_free() -> void:
	if (is_title_open() or is_talking() or hud.is_controls_open() or _paused or player == null
			or not player.is_alive()):
		return
	_closing_due = false
	hud.show_closing(state.conscience, store != null and not _last_write_failed and store.keeps_saves(),
			room.closing_hint)


## Closes the closing card without counting it as seen, as a room change does; nothing is due after.
func _put_closing_away() -> void:
	_closing_due = false
	if not hud.is_closing_open():
		return
	_closing_put_away = true
	hud.hide_closing()
	_closing_put_away = false


## The closing card holds the world and the input as the controls card does. Dismissed by the player,
## it is seen: the flag is set and saved, so it does not show again, and the line shown on coming back
## to where the story rests (`_rest_notice()`) is shown at once, so a line stays on screen after the card.
func _on_closing_toggled(open: bool) -> void:
	_world_hold.set_held(&"closing", open)
	if open:
		input.suspended = true
		return
	input.set_deferred(&"suspended", false)
	if not _closing_put_away:
		state.set_flag(rest_shown_flag(room.room_id))
		checkpoint()
		hud.show_notice(_rest_notice())


## The story card holds the world and the input as the closing card does; input comes back at the
## end of the frame it closes in, so the key that closed it does nothing else.
func _on_story_card_toggled(open: bool) -> void:
	_world_hold.set_held(STORY_CARD_HOLD, open)
	if open:
		input.suspended = true
	else:
		input.set_deferred(&"suspended", false)


func _on_member_revived(_unit: Unit) -> void:
	party_changed.emit()


## A member who joined mid-room gets a panel; the selection stays as it was. Targeting closes, as the
## HUD's rebuilt Gift bar no longer marks it.
func _on_member_added(_unit: Unit) -> void:
	input.cancel_targeting()
	hud.bind_party(party)
	if selected != null:
		hud.show_selected(selected)


## A member who left the party mid-room takes his panel with him; the selection is the party's.
func _on_member_removed(_unit: Unit) -> void:
	input.cancel_targeting()
	hud.bind_party(party)
	if selected != null:
		hud.show_selected(selected)
	party_changed.emit()


## The Gift bar shows the selected member's Gifts as they now are; targeting closes, as indices move.
func _on_gifts_changed(unit: Unit) -> void:
	if unit == selected:
		input.cancel_targeting()
		hud.show_selected(unit)


## Counts a fall of Álvar's in the current room.
func _count_fall() -> void:
	if room != null:
		_falls[room.room_id] = _falls.get(room.room_id, 0) + 1
