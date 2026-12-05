class_name SceneRunner
extends Node
## Stages the story's scenes for `Main`: what a conversation's calls that take time do (walk someone to
## a mark, wait, fade the screen, show a card, bring a follower to Álvar's side), and what they leave to
## the conversation's end (a fight to start, the chapter to end). The calls reach it through the
## `StoryHooks` of the conversation running; `StoryHooks` describes how a conversation writes them.
##
## Figures are named as a conversation names them: a party member by id (`"alvar"`), a follower by id
## (`"elena"`), an enemy by the name of the marker it stood at (`"EnemySpawnAmbush1"`). Marks are any
## node of the room by name (`"Mark_Gate"`). A name of nothing is an error, which ends the
## conversation as a refused call does, and the game goes back to its last checkpoint.
##
## Nothing it does can outlive the conversation that asked for it. When the conversation ends in an
## error, or is stopped by a room change or a reload (`reset()`, which `Main` calls on entering any
## room), every wait in progress ends at once and nothing waits on: the screen is clear again, the card
## put away, every figure being walked held with the world again where it stands (a reload puts them
## all back at their places anyway), and the fights and chapter asked for are dropped. When it runs to
## its end, the same is undone (a fade lifted gently, whatever else happens), then what it asked for starts, at the end of
## that frame: the chapter's end first, else the fight.
##
## What a fight asked for leaves in the state (`record_ending()`, before the conversation's checkpoint):
## a plain fight's enemies are recorded as woken, so a fall or a reload finds the fight on again; a
## scripted fight takes no checkpoint, and the conversation that staged it is recorded to be played
## again from its start on entering the room (`GameState.replay`), until its sequel has run. So nothing
## can be reloaded into the middle of a scripted fight, and its sequel runs once.

## The meta a room's piece names a neighbour by, which cracks with it (`crack()`): the first lock's kerb
## stones, each the next.
const CRACKS_WITH: StringName = &"cracks_with"
## Seconds the screen takes to clear when a conversation ends faded.
const LIFT_TIME: float = 0.4
## On a screen faded to black a walk sets the figure down at once. Otherwise a walk is given this many
## times the time its distance needs at the figure's pace, and this many
## seconds more. A figure that has not arrived by then, or whose walk is dropped, is set down at the
## mark only where nobody sees it (`_unseen()`: the screen dark, or both it and the mark off screen).
## In view, a walk its mover dropped for making no progress (a lip it cannot climb, someone in the way)
## is first taken up again after a step back (`STALL_RETRIES`); a walk still short after that, or out
## of time, leaves the figure standing where it is, with a warning, and the conversation goes on: a
## companion's or another figure's place in a scene is never worth a checkpoint's reload. Only Álvar's
## own walks, which the scene goes on from (where he stands is where the next lines and places are
## met), are still an error then, and the conversation is recovered, as for any refused call. Nobody is
## ever seen jumping.
const WALK_ALLOWANCE: float = 2.0
const WALK_SPARE: float = 2.0
## A figure this near its mark, flat, in metres, has arrived.
const ARRIVED: float = 0.6
## A figure whose walk ended this near its mark has arrived too.
const ENDED_NEAR: float = 1.2
## A walk its mover drops short of its mark, in time, is ordered again up to this many times.
const WALK_RETRIES: int = 3
## ... if it got at least this far, in metres, since it was last ordered.
const WALK_RETRY_PROGRESS: float = 0.5
## A walk dropped in view for making no progress is taken up again this many times, each after a step
## back of `STEP_BACK` metres the way it came (to the nearest point of the navmesh there), given at
## most `STEP_BACK_TIME` seconds.
const STALL_RETRIES: int = 2
const STEP_BACK: float = 0.6
const STEP_BACK_TIME: float = 1.5
## A figure sent off (`run_off()`) goes this far on once out of view, so that it lies out of view.
const RUN_OFF_BEYOND: float = 2.5
## Seconds of game time a figure sent off may take to run on out of view once its mark is reached in
## view (`run_off()`): far more than the screen's height at a run.
const RUN_OFF_LIMIT: float = 8.0
## How far ahead the point a figure runs on toward lies (`carry()`): never reached, a heading only.
const FAR_ON: float = 1000.0
## How many times a figure sent away is run on out of view before it is given up on: hidden and removed.
const RUN_ON_TRIES: int = 3
## A figure walked out (`walk_out()`) whose walk stalls in view short of the floor's end (someone in the
## way) is taken out in a moment's dark: the screen fades out and back over this many seconds each.
const STALLED_OUT_FADE: float = 0.3
## A follower brought to Álvar stands this far from him. She is set down there at once only while the
## screen is dark or both she and that place are off screen; otherwise she walks there, from the
## last unseen point of her way when she starts off screen.
const BESIDE: float = 1.5
## The step, in metres, at which her way is searched for the point where it comes into view.
const WAY_STEP: float = 0.5
## A figure walked to another figure (`walk("EnemySpawnMalakor", "alvar")`) stops this far short of it.
const WALK_BESIDE: float = 1.2
## A figure this near a dropped piece's landing, flat, in metres, stands under it (`drop()`).
const DROP_CLEAR: float = 1.2
## How far a dropped piece turns as it falls, in radians.
const DROP_TURN: float = 0.5

## A scripted fight ended and the conversation that follows it has been asked for.
signal scene_resumed
## The scene did something the room is heard doing, at `at`: `crack` (a piece cracked), `drop` (a piece
## begins to fall), `land` (it lands), `dust`, `slide` (a bar drawn), `swing` (a leaf swung). For its
## sound (`SoundEvents`).
signal acted(what: StringName, at: Vector3)
## Each frame and each physics tick, for the waits: a wait on the runner's own signal simply ends with
## the runner, where one on the tree's would resume on a freed runner.
signal _drawn
signal _ticked

## The camera, for `shift_view()`; set by `Main`.
var rig: CameraRig
var _party: Party
var _encounter: Encounter
var _world_hold: WorldHold
var _hud: Hud
## Answers the room the party is in.
var _room: Callable
## Starts a conversation: called with the dialogue resource and the cue, as `Main.talk()`.
var _talk: Callable
## Ends the chapter, as `Main.finish_chapter()`.
var _finish_chapter: Callable
## Counts the resets and the conversations' ends: a wait that began before the latest one ends at once.
var _generation: int = 0
## Counts the resets alone (`reset()`: a room entered, a conversation stopped or gone wrong): a run on out
## of view lives until the next, whatever conversations begin and end meanwhile.
var _resets: int = 0
## The figures being walked, each with whether its brain was on.
var _walking: Dictionary = {}  # Unit -> bool
## The camera's distance before a scene brought it closer (`close_view()`), or -1.
var _distance_before: float = -1.0
## The camera's turn before a scene held it at another (`turn_view()`); NAN when none is held.
var _turn_before: float = NAN
## The figures whose weapons the scene put away (`sheathe()`).
var _sheathed: Dictionary = {}  # UnitVisual -> true
## What the conversation running asked for at its end: the fight (its enemies' names, and for a
## scripted one its seconds, its dialogue resource and the cue to go on at), and the chapter's end.
var _fight: Array[StringName] = []
var _scripted: bool = false
var _scripted_seconds: float = 0.0
var _then_resource: Resource
var _then_cue: String = ""
var _chapter_ends: bool = false
## Whether the conversation running asked for the end of the story's first part (`end_story()`).
var _story_ends: bool = false
## Ends the story's first part, as `Main.end_story()`; set by `Main`.
var end_the_story: Callable
## The scripted fight's sequel waits for its end: the resource and the cue.
var _sequel_resource: Resource
var _sequel_cue: String = ""
## The conversation that staged the scripted fight asked for, and its cue: played again on a reload.
var _staging_resource: Resource
var _staging_cue: String = ""
## The figures a scene holds in a pose.
var _posed: Dictionary = {}  # UnitVisual -> true
## Counts the fades begun: a fade gives way to any begun after it.
var _fade_token: int = 0
## Whether the conversation running is a scripted fight's sequel.
var _in_sequel: bool = false
## The figures sent away (`leave()`), each gone the first moment nobody sees it.
var _leaving: Dictionary = {}  # Unit -> true
## Those sent away who reached their mark in view and run on from it (`_run_on_out_of_view()`).
var _running_on: Dictionary = {}  # Unit -> true
## How many times each of those has run on and still been in view.
var _run_ons_failed: Dictionary = {}  # Unit -> int
## The figures a scene keeps at a task in an inviolable place (`keep_in_place()`), each with its place
## and whether its brain was on: kept through the conversations' ends, until `release_place()` or a reset.
var _kept: Dictionary = {}  # Unit -> [InviolablePlace, bool]
## Counts the shakes begun: a shake gives way to any begun after it, and to the scene's end.
var _shake_token: int = 0
## The pieces of the room dropped (`drop()`), each with whether it is still falling.
var _dropped: Dictionary = {}  # Node3D -> bool
## The landing of each piece still falling, where a reset sets it down.
var _landings: Dictionary = {}  # Node3D -> Transform3D
## Game time in seconds, counted by physics ticks: the waits are measured by it, not by the clock, so a
## long gap with no frames (a browser tab hidden, then shown again) is not counted as time waited.
var _clock: float = 0.0


## Gives the story's state (a `GameState`), so the scenes that must outlast a fall or a reload are kept
## in it (`stand_out()`, `keep_in_place()`); unset, they are not kept.
var state_of: Callable = Callable()


## Called once by `Main`, before any room.
func setup(party: Party, encounter: Encounter, world_hold: WorldHold, hud: Hud, room: Callable,
		talk: Callable, finish_chapter: Callable) -> void:
	_party = party
	_encounter = encounter
	_world_hold = world_hold
	_hud = hud
	_room = room
	_talk = talk
	_finish_chapter = finish_chapter
	encounter.scripted_fight_ended.connect(_on_scripted_fight_ended)


## Ends whatever is staged at once and forgets what was asked for: the conversation was stopped or
## went wrong, or a room is being entered.
func reset() -> void:
	_generation += 1
	_resets += 1
	_release_all()
	_release_kept()
	_land_all()
	_leaving.clear()
	_running_on.clear()
	_run_ons_failed.clear()
	_hud.set_fade(0.0)
	_hud.hide_story_card()
	_forget_asked()
	_sequel_resource = null
	_sequel_cue = ""
	_in_sequel = false


## Writes into `state`, the state of the room `room_id`, what the conversation that has just run to its
## end asked for and a reload must keep, before its checkpoint; returns whether that checkpoint is to be
## taken: not when it staged a scripted fight. A sequel run to its end clears the replay.
func record_ending(state: GameState, room_id: StringName) -> bool:
	var was_sequel: bool = _in_sequel
	_in_sequel = false
	# A sequel that stages another scripted fight keeps the first replay point: a reload goes back to
	# the conversation that began the chain, until its last sequel has run.
	if was_sequel and not (_scripted and not _fight.is_empty()):
		state.replay = {}
	# A conversation that ends the chapter takes no checkpoint of its own: the next chapter's first is
	# a frame away, and one taken now would hold the room it ends in, its story over.
	if _chapter_ends or _story_ends:
		return false
	if _fight.is_empty():
		return true
	if not _scripted:
		for marker_name: StringName in _fight:
			state.set_flag(Encounter.woken_flag(room_id, marker_name))
		return true
	if was_sequel and not state.replay.is_empty():
		return false
	if _staging_resource != null and not _staging_resource.resource_path.is_empty():
		state.replay = {"room": String(room_id), "dialogue": _staging_resource.resource_path,
				"cue": _staging_cue}
	return false


## Plays the conversation `state` asks to be played again in `room_id`, if any (`GameState.replay`). One
## whose file is gone, is not a conversation or has lost its cue is not played: that is said once, the
## replay is forgotten, and the game goes on from its checkpoint.
func replay_if_due(state: GameState, room_id: StringName) -> void:
	if state.replay.is_empty() or StringName(state.replay["room"]) != room_id:
		return
	var path: String = state.replay["dialogue"]
	var cue: String = state.replay["cue"]
	var dialogue: DialogueResource = null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		dialogue = load(path) as DialogueResource
	if dialogue == null or not dialogue.cues.has(cue):
		push_warning("The conversation to play again, %s at %s, is not there; going on without it" % [path, cue])
		state.replay = {}
		return
	_talk.call(dialogue, cue)


## The conversation ran to its end: what it staged is undone and what it asked for starts, at the end
## of the frame.
func conversation_ended() -> void:
	_generation += 1
	_release_all()
	# Those sent away walk on with the world now: a pause holds them like anyone.
	for unit: Variant in _leaving.keys():
		if is_instance_valid(unit):
			_world_hold.let_go(unit as Unit, false)
	_hud.hide_story_card()
	var chapter_ends: bool = _chapter_ends
	var story_ends: bool = _story_ends
	var fight: Array[StringName] = _fight.duplicate()
	var scripted: bool = _scripted
	var seconds: float = _scripted_seconds
	_sequel_resource = _then_resource
	_sequel_cue = _then_cue
	_forget_asked()
	# Control comes back to the player: the screen is lifted, whatever follows (a chapter that does
	# not end, in the last chapter or a skirmish, leaves no dark behind; a new room clears it at once).
	if _hud.fade() > 0.0:
		_lift_fade()
	if story_ends:
		if end_the_story.is_valid():
			end_the_story.call_deferred()
		return
	if chapter_ends:
		_finish_chapter.call_deferred()
		return
	if fight.is_empty():
		return
	if scripted:
		_begin_scripted_fight.call_deferred(fight, seconds)
	else:
		_wake.call_deferred(fight)


## Whether something is being walked, faded or shown for the conversation running.
func is_staging() -> bool:
	return not _walking.is_empty() or _hud.fade() > 0.0 or _hud.is_story_card_open()


# --- The calls that take time; each returns when done, or at once on a reset. ---

## Walks the figure `figure_name` to the mark `mark_name`, the world held or not, and returns once it
## is there (set down there if it takes too long). `mark_name` may also name a figure: the walk then
## stops `WALK_BESIDE` short of it, on the walker's side, as Malakor comes to stand over Álvar. It is
## there within `within` metres (`ARRIVED` unless a scene needs a figure on its very mark, as Álvar
## against the arch's jamb).
func walk(figure_name: String, mark_name: String, within: float = ARRIVED) -> void:
	var unit: Unit = figure(figure_name)
	var place: Node3D = mark(mark_name)
	var other: Unit = figure(mark_name) if place == null else null
	if unit == null or (place == null and (other == null or other == unit)):
		push_error("A conversation asked to walk %s to %s: %s" % [figure_name, mark_name,
				"there is no such figure" if unit == null else "there is no such mark"])
		return
	var point: Vector3 = place.global_position if place != null else _beside(other, unit)
	await _walk_to(unit, point, -1.0, within)


## Waits `seconds` of game time (`_clock`): a gap with no frames is not counted.
func linger(seconds: float) -> void:
	var generation: int = _generation
	var until: float = _clock + maxf(seconds, 0.0)
	while generation == _generation and _clock < until:
		await _drawn


## Returns at the next frame, once what was deferred to the end of this one (a follower's arrival) is done.
func next_frame() -> void:
	await _drawn


## Holds the screen black at once, as a room is entered from a scene that went dark in the room before
## (the first lock, through the last door): it is lifted by the next scene's `fade_in()`, or as any
## conversation ends.
func darken() -> void:
	_fade_token += 1
	_hud.set_fade(1.0)


## Fades the screen to black over `seconds`.
func fade_out(seconds: float) -> void:
	await _fade_to(1.0, seconds)


## Fades the screen back from black over `seconds`.
func fade_in(seconds: float) -> void:
	await _fade_to(0.0, seconds)


## Shows the story card with `title` and `body`, English source texts, and returns once it is closed.
func card(title: String, body: String) -> void:
	var generation: int = _generation
	_hud.show_story_card(title, body)
	while generation == _generation and _hud.is_story_card_open():
		await _drawn


## Brings the follower `follower_name` to Álvar's side, as `BESIDE` describes: never seen appearing.
func bring(follower_name: String) -> void:
	var follower: Follower = _party.follower(StringName(follower_name))
	var leader: Unit = _party.leader
	if follower == null or leader == null:
		push_error("A conversation asked to bring %s, who is not following" % follower_name)
		return
	var from: Vector3 = follower.global_position - leader.global_position
	from.y = 0.0
	var side: Vector3 = from.normalized() if from.length() > 0.01 else leader.global_transform.basis.z
	var spot: Vector3 = _on_navmesh(leader.global_position + side * BESIDE)
	if flat(follower.global_position, spot) <= ARRIVED:
		return
	# Nobody sees either place (or the screen is dark): she is simply there.
	if _unseen(follower.global_position, spot):
		follower.global_position = spot
		return
	# Off screen and far, she is first set down where her way comes into view, out of sight still,
	# and walks in from there.
	if _unseen(follower.global_position, follower.global_position):
		follower.global_position = _edge_of_view(follower.global_position, spot)
	await _walk_to(follower, spot, -1.0)


## Holds the figure `figure_name` in the clip `clip_name` (`UnitVisual.posed`), as Álvar on his knees
## (`stagger`, or `death` held on its last frame), until `release()` or the scene's end. Only the
## figure is posed; the unit is as it was.
func pose(figure_name: String, clip_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var visual: UnitVisual = unit.get_node_or_null(^"Visual") as UnitVisual if unit != null else null
	if visual == null or not visual.has_clip(StringName(clip_name)):
		push_error("A conversation asked to pose %s as %s: %s" % [figure_name, clip_name,
				"there is no such figure" if visual == null else "there is no such clip"])
		return
	visual.posed = StringName(clip_name)
	_posed[visual] = true


## Sends the enemy `figure_name` away to the mark `mark_name`, out of the room's fight at once
## (`Encounter.dismiss()`, so the room can be cleared without it): it walks there whatever holds the
## world, the conversation goes on without waiting for it, and it is gone the first moment nobody sees
## it, on its way or once there. Nothing undoes it but a reload.
func leave(figure_name: String, mark_name: String) -> void:
	var unit: Unit = _encounter.enemy_named(StringName(figure_name))
	var place: Node3D = mark(mark_name)
	if unit == null or place == null or not unit.is_alive():
		push_error("A conversation asked %s to leave for %s: %s" % [figure_name, mark_name,
				"there is no such mark" if unit != null and place == null else "there is no such enemy standing"])
		return
	_encounter.dismiss(StringName(figure_name))
	var brain := unit.get_node_or_null(^"Brain") as CombatBrain
	if brain != null:
		brain.enabled = false
	Encounter.stand_down(unit)
	_world_hold.let_go(unit, true)
	unit.order_move(_on_navmesh(place.global_position), Unit.Issuer.SYSTEM)
	_leaving[unit] = true


## Sends the figure `figure_name` off towards the mark `mark_name` at its own pace (a boy runs) and
## returns once nobody sees it (`_unseen()`) and it has gone `RUN_OFF_BEYOND` further (or reached the
## mark), where it is stopped: what follows (a fall, a body lying full length) happens out of view.
## Reaching the mark still in view, or a walk that ends short in view, it runs on, straight off the floor
## (`_run_on_out_of_view()`); never left standing, or falling, in view.
func run_off(figure_name: String, mark_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var place: Node3D = mark(mark_name)
	if unit == null or place == null:
		push_error("A conversation asked to send %s off to %s: %s" % [figure_name, mark_name,
				"there is no such figure" if unit == null else "there is no such mark"])
		return
	var generation: int = _generation
	var point: Vector3 = _on_navmesh(place.global_position)
	if not _walking.has(unit):
		var brain := unit.get_node_or_null(^"Brain") as CombatBrain
		_walking[unit] = brain != null and brain.enabled
		if brain != null:
			brain.enabled = false
	_world_hold.let_go(unit, true)
	unit.order_move(point, Unit.Issuer.SYSTEM)
	var allowed: float = walk_time(unit, point) * WALK_ALLOWANCE + WALK_SPARE
	var until: float = _clock + allowed
	var out_of_view_at: Variant = null
	var still_in_view: bool = false
	while generation == _generation and is_instance_valid(unit) and unit.is_alive():
		if out_of_view_at == null and _unseen(unit.global_position, unit.global_position):
			out_of_view_at = unit.global_position
		if out_of_view_at != null and (flat(unit.global_position, out_of_view_at) >= RUN_OFF_BEYOND
				or flat(unit.global_position, point) <= ARRIVED or unit.current_order() != Unit.Order.MOVE):
			break
		if (flat(unit.global_position, point) <= ARRIVED or unit.current_order() != Unit.Order.MOVE
				or _clock >= until):
			still_in_view = true
			break
		await _ticked
	if generation != _generation or not is_instance_valid(unit):
		return
	if still_in_view and unit.is_alive():
		# The mark is in view (the fight ended near it, or the window is wide): on, off the floor, toward
		# the screen's bottom edge, through the near row of houses the camera cuts, and away from Álvar.
		await _run_on_out_of_view(unit)
		if generation != _generation or not is_instance_valid(unit):
			return
	_release(unit)


## Runs `unit` straight on from where it stands, off the floor one can walk and through nothing, toward
## the camera's side of the room (the screen's bottom edge, where the camera cut leaves no wall drawn)
## and away from Álvar, at its own pace (`carry()`), until nobody sees it and it has gone
## `RUN_OFF_BEYOND` further. Its run is its own: a conversation that begins and ends meanwhile does not
## stop it, only a reset (`_resets`) does. Still in view after the time such a run needs, it is let go
## where it is, with a warning (not an error: the conversation goes on); returns whether it got out of
## view.
func _run_on_out_of_view(unit: Unit) -> bool:
	var life: int = _resets
	var camera: Camera3D = get_viewport().get_camera_3d()
	var toward_camera: Vector3 = camera.global_transform.basis.z if camera != null else Vector3.BACK
	toward_camera.y = 0.0
	var away: Vector3 = unit.global_position - _party.leader.global_position if _party.leader != null else Vector3.ZERO
	away.y = 0.0
	var way: Vector3 = toward_camera.normalized() + (away.normalized() * 0.5 if away.length() > 0.01 else Vector3.ZERO)
	way = way.normalized() if way.length() > 0.01 else Vector3.BACK
	unit.stop()
	var gone: bool = await carry(unit, unit.global_position + way * FAR_ON, _out_of_view_by(RUN_OFF_BEYOND),
			func() -> bool: return life == _resets, RUN_OFF_LIMIT)
	if not gone and life == _resets and is_instance_valid(unit) and unit.is_alive():
		# Let go where it is: not worth ending the conversation over.
		push_warning("%s could not run out of view: it is at %s" % [unit.name, unit.global_position])
	return gone


## A test for `carry()`'s `stop`: true once the figure has gone `beyond` metres on from the first point
## of its way where nobody saw it.
func _out_of_view_by(beyond: float) -> Callable:
	var out_of_view_at: Array[Vector3] = []
	return func(unit: Unit) -> bool:
		if out_of_view_at.is_empty() and _unseen(unit.global_position, unit.global_position):
			out_of_view_at.append(unit.global_position)
		return not out_of_view_at.is_empty() and flat(unit.global_position, out_of_view_at[0]) >= beyond


## The seconds `unit` needs to walk to `point` along the path its navigation would take, at its pace
## there: its speed with its effects, slower where it wades (`Water.speed_at()`), looked at every half
## metre. The straight distance at its pace now where no path is found.
func walk_time(unit: Unit, point: Vector3) -> float:
	var base: float = maxf(unit.move_speed * unit.speed_multiplier(), 0.5)
	var map: RID = unit.get_world_3d().navigation_map
	var path: PackedVector3Array = PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		path = NavigationServer3D.map_get_path(map, unit.global_position, point, true)
	if path.size() < 2:
		return flat(unit.global_position, point) / maxf(unit.walk_speed(), 0.5)
	var seconds: float = 0.0
	for index: int in range(1, path.size()):
		var from: Vector3 = path[index - 1]
		var length: float = flat(from, path[index])
		var steps: int = maxi(ceili(length / 0.5), 1)
		for step: int in steps:
			var middle: Vector3 = from.lerp(path[index], (step + 0.5) / steps)
			seconds += length / steps / maxf(base * Water.speed_at(middle), 0.05)
	return seconds


## Carries `unit` straight over the ground toward `point` at its own walking pace (read again each tick,
## slower in the water), off the floor one can
## walk and through nothing, as one leaves a room or comes into it through a gateway; its own moving is
## held meanwhile and given back at the end. Each tick `stop` (called with the unit) is asked first;
## then the unit steps, and within a step of `point` it is set down there. While the world holds it (a
## pause) it waits. Returns true once `stop` answered true or it is at `point`; false once `alive`
## answers false, it falls or is freed, or it has spent `limit` seconds of game time moving.
func carry(unit: Unit, point: Vector3, stop: Callable, alive: Callable, limit: float = INF) -> bool:
	var speed: float = maxf(unit.walk_speed(), 0.5)
	unit.set_physics_process(false)
	var left: float = limit
	var done: bool = false
	while alive.call() and is_instance_valid(unit) and unit.is_alive():
		if stop.call(unit):
			done = true
			break
		if left <= 0.0:
			break
		# Held with the world (a pause): it waits.
		if not unit.can_process():
			unit.velocity = Vector3.ZERO
			await _ticked
			continue
		var way: Vector3 = point - unit.global_position
		way.y = 0.0
		var delta: float = get_physics_process_delta_time()
		# Its pace where it is now: slower in the water (`Water`).
		speed = maxf(unit.walk_speed(), 0.5)
		if way.length() <= speed * delta:
			unit.global_position = point
			done = true
			break
		# The velocity is what its figure walks by; the body itself is moved here, as nothing holds it.
		unit.velocity = way.normalized() * speed
		unit.rotation.y = atan2(-way.x, -way.z)
		unit.global_position += way.normalized() * speed * delta
		left -= delta
		await _ticked
	if is_instance_valid(unit):
		unit.velocity = Vector3.ZERO
		unit.set_physics_process(true)
	return done


## Whether the figure `figure_name` stands within `metres` of the mark `mark_name`, flat; a name of
## nothing is an error, and answers false.
func is_near(figure_name: String, mark_name: String, metres: float) -> bool:
	var unit: Unit = figure(figure_name)
	var place: Node3D = mark(mark_name)
	if unit == null or place == null:
		push_error("A conversation asked whether %s is near %s: %s" % [figure_name, mark_name,
				"there is no such figure" if unit == null else "there is no such mark"])
		return false
	return flat(unit.global_position, place.global_position) <= metres


## Walks the figure `figure_name` out of the room towards the mark `mark_name`, which lies beyond the
## floor one can walk (as through a gateway into the dark): by the navmesh as far as it goes, then
## straight on at its walking pace, off the navmesh and through nothing (`carry()`), until nobody sees it
## (`_unseen()`); at the mark still in view (the camera turned, or a wide window), on along the same way
## until out of view. Out of view it has left the room: it is no longer drawn, so no later turn of the
## camera finds it standing there (until a reload). Returns then, or, still seen after the time such a
## walk needs, where it is. A walk that stalls in view short of the floor's end (someone in the way)
## takes the figure out in a moment's dark instead (`STALLED_OUT_FADE`): never left standing in the room,
## nor carried through whoever held it up.
func walk_out(figure_name: String, mark_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var place: Node3D = mark(mark_name)
	if unit == null or place == null:
		push_error("A conversation asked to walk %s out to %s: %s" % [figure_name, mark_name,
				"there is no such figure" if unit == null else "there is no such mark"])
		return
	var generation: int = _generation
	var floor_end: Vector3 = _on_navmesh(place.global_position)
	await _walk_to(unit, place.global_position, -1.0, ARRIVED, true)
	if generation != _generation or not is_instance_valid(unit) or not unit.is_alive():
		return
	if flat(unit.global_position, floor_end) > ENDED_NEAR and not _unseen(unit.global_position, unit.global_position):
		# Stalled in view short of the floor's end: never left standing there, nor carried through
		# whoever holds it up; it is gone in a moment's dark.
		await _take_out_in_the_dark(unit, place.global_position, generation)
		return
	_world_hold.let_go(unit, true)
	var there: Vector3 = place.global_position
	var heading: Vector3 = there - unit.global_position
	heading.y = 0.0
	heading = heading.normalized() if heading.length() > 0.01 else Vector3.FORWARD
	var alive := func() -> bool: return generation == _generation
	var out_of_view := func(u: Unit) -> bool: return _unseen(u.global_position, u.global_position)
	await carry(unit, there, func(u: Unit) -> bool: return flat(u.global_position, there) <= ARRIVED or out_of_view.call(u),
			alive)
	if is_instance_valid(unit) and alive.call() and not out_of_view.call(unit):
		await carry(unit, unit.global_position + heading * FAR_ON, out_of_view, alive, RUN_OFF_LIMIT)
	if not is_instance_valid(unit):
		return
	_world_hold.let_go(unit, false)
	# A walk cancelled by a reset (a reload, a new game) leaves the figure as the reset left it.
	if not alive.call():
		return
	var visual := unit.get_node_or_null(^"Visual") as Node3D
	if visual != null:
		if not out_of_view.call(unit):
			# Still seen after the time such a walk needs: not left drawn beyond its mark.
			push_warning("%s could not walk out of view: it is at %s" % [unit.name, unit.global_position])
		visual.visible = false


## Takes `unit`, whose walk out stalled in view, out of the room in a moment's dark: the screen fades
## out, it is set at `point` (beyond the floor) and no longer drawn, and the screen fades back.
func _take_out_in_the_dark(unit: Unit, point: Vector3, generation: int) -> void:
	await fade_out(STALLED_OUT_FADE)
	if generation != _generation or not is_instance_valid(unit):
		return
	unit.velocity = Vector3.ZERO
	unit.global_position = point
	var visual := unit.get_node_or_null(^"Visual") as Node3D
	if visual != null:
		visual.visible = false
	await fade_in(STALLED_OUT_FADE)


## Whether any figure sent away (`leave()`, `withdraw_remaining()`) is still on its way out of the room.
func anyone_leaving() -> bool:
	for unit: Variant in _leaving.keys():
		if is_instance_valid(unit):
			return true
	return false


## Walks the figure `figure_name` `metres` straight away from the figure `from_name`, as one steps
## back from another, and returns once it is there.
func step_away(figure_name: String, from_name: String, metres: float) -> void:
	var unit: Unit = figure(figure_name)
	var other: Unit = figure(from_name)
	if unit == null or other == null or unit == other:
		push_error("A conversation asked %s to step away from %s: there is no such figure" % [figure_name, from_name])
		return
	var away: Vector3 = unit.global_position - other.global_position
	away.y = 0.0
	var side: Vector3 = away.normalized() if away.length() > 0.01 else unit.global_transform.basis.z
	await _walk_to(unit, unit.global_position + side * metres, -1.0)


## Shifts the camera's focus `x` and `z` metres from where it follows Álvar, as a scene frames something
## the dialogue box would hide: in the world's axes for the unturned camera, turned with the camera when
## the player has turned it (`CameraRig.focus_shift`); at once on a dark screen. Put back when the scene
## is over (`_release_all()`) and on a reload or a new game (`reset()`).
func shift_view(x: float, z: float) -> void:
	if rig == null:
		push_error("A conversation asked to shift the view, and there is no camera")
		return
	rig.focus_shift = Vector3(x, 0.0, z)
	if _hud.fade() >= 0.99:
		rig.snap_to_target()


## Centres the view on the mark `mark_name` from where the one the camera follows stands now: the shift
## (`shift_view()`) that brings the focus there, the room's look-ahead counted, at the turn the camera
## has (hold one first with `turn_view()`). The shift stays as the one followed walks; call it again
## after a walk to centre again. `x` and `z` move the point centred off the mark, in metres (the world's
## axes for the unturned camera, +z toward the screen's bottom), as a scene keeps a group standing south
## of a mark clear of the dialogue box. Put back as `shift_view()`'s is.
func view_on(mark_name: String, x: float = 0.0, z: float = 0.0) -> void:
	var place: Node3D = mark(mark_name)
	if rig == null or place == null or not is_instance_valid(rig.target):
		push_error("A conversation asked to centre the view on %s: %s" % [mark_name,
				"there is no camera" if rig == null else "there is no such mark" if place == null else "nobody is followed"])
		return
	var ahead := Vector3(-sin(rig.rotation.y), 0.0, -cos(rig.rotation.y)) * rig.look_ahead
	var shift: Vector3 = place.global_position + Vector3(x, 0.0, z).rotated(Vector3.UP, rig.rotation.y) \
			- rig.target.global_position - ahead
	shift.y = 0.0
	shift_view(0.0, 0.0)
	rig.focus_shift = shift.rotated(Vector3.UP, -rig.rotation.y)
	if _hud.fade() >= 0.99:
		rig.snap_to_target()


## Brings the camera to `metres` from its focus (within its zoom range), as a scene comes in closer on
## two people talking; the distance it had is given back when the scene is over (`_release_all()`) and
## on a reload or a new game (`reset()`).
func close_view(metres: float) -> void:
	if rig == null:
		push_error("A conversation asked to bring the view closer, and there is no camera")
		return
	if _distance_before < 0.0:
		_distance_before = rig.distance
	rig.distance = clampf(metres, rig.min_distance, rig.max_distance)
	rig.snap_to_target()


## Turns the camera to turn `turn` of its four (0 the default, looking north; each next a quarter turn
## as the player's turning key gives) and holds it there while the scene lasts, as a scene that must be
## seen from one side (the first lock's collapse, at the default turn); the turn the player had is given
## back, and turning freed, when the scene is over (`_release_all()`) and on a reload or a new game.
func turn_view(turn: int) -> void:
	if rig == null:
		push_error("A conversation asked to turn the view, and there is no camera")
		return
	if is_nan(_turn_before):
		_turn_before = rig.rotation.y
	rig.turn_held = false
	rig.rotation.y = posmod(turn, 4) * PI / 2.0
	rig.turn_held = true
	rig.snap_to_target()


## Turns the figure `figure_name` to face the figure `toward_name`, where it stands, or the mark of that
## name.
func face(figure_name: String, toward_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var other: Unit = figure(toward_name)
	var place: Node3D = mark(toward_name) if other == null else null
	if unit == null or (other == null and place == null) or unit == other:
		push_error("A conversation asked %s to face %s: there is no such figure" % [figure_name, toward_name])
		return
	unit.face(other.global_position if other != null else place.global_position)


## Fells the enemy `figure_name` where it stands: it falls as anyone falls and lies there, and counts
## as fallen in the room's fight (a scripted fight's floor does not hold it).
func fall(figure_name: String) -> void:
	var unit: Unit = _encounter.enemy_named(StringName(figure_name))
	if unit == null or not unit.is_alive():
		push_error("A conversation asked %s to fall: there is no such enemy standing" % figure_name)
		return
	unit.health_floor = 0
	unit.take_hit(unit.stats.health * 100 + 1000)


## Sends every enemy still standing in the room's fight away to the mark `mark_name`, as `leave()` sends
## one (out of the fight at once, gone the first moment nobody sees it): after a fight won by its clock
## or its centre (`Encounter.remaining()`), the rest withdraw.
func withdraw_remaining(mark_name: String) -> void:
	if mark(mark_name) == null:
		push_error("A conversation asked the rest to withdraw to %s: there is no such mark" % mark_name)
		return
	for enemy: Unit in _encounter.remaining():
		if enemy.has_meta(&"marker"):
			leave(String(enemy.get_meta(&"marker")), mark_name)


## Fells every enemy still standing in the room's fight where it stands, as `fall()` fells one.
func fell_remaining() -> void:
	for enemy: Unit in _encounter.remaining():
		if enemy.has_meta(&"marker"):
			fall(String(enemy.get_meta(&"marker")))


## The figure `figure_name` lets its weapon go: it is no longer drawn (`UnitVisual.drop_weapon()`), as
## the boy throws down his sword. Only what is drawn; until a reload.
func disarm(figure_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var visual: UnitVisual = unit.get_node_or_null(^"Visual") as UnitVisual if unit != null else null
	if visual == null:
		push_error("A conversation asked to disarm %s: there is no such figure" % figure_name)
		return
	visual.drop_weapon()


## The figure `figure_name` puts its weapon away for the scene (`UnitVisual.sheathe()`), as Álvar stands
## at ease by a wounded man; drawn again when the scene is over (`_release_all()`) and on a reset.
func sheathe(figure_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var visual: UnitVisual = unit.get_node_or_null(^"Visual") as UnitVisual if unit != null else null
	if visual == null:
		push_error("A conversation asked to sheathe %s: there is no such figure" % figure_name)
		return
	visual.sheathe(true)
	_sheathed[visual] = true


## Turns the room's node `mark_name` about the vertical to `degrees` (its `rotation_degrees.y`) over
## `seconds`, as a gate's leaf is pulled shut, and returns once it is there.
func swing(mark_name: String, degrees: float, seconds: float) -> void:
	var node: Node3D = mark(mark_name)
	if node == null:
		push_error("A conversation asked to swing %s: there is no such mark" % mark_name)
		return
	var generation: int = _generation
	var from: float = node.rotation_degrees.y
	var start: float = _clock
	acted.emit(&"swing", node.global_position)
	var span: float = maxf(seconds, 0.0)
	while generation == _generation and is_instance_valid(node):
		var done: float = 1.0 if span <= 0.0 else clampf((_clock - start) / span, 0.0, 1.0)
		node.rotation_degrees.y = lerpf(from, degrees, done)
		if done >= 1.0:
			return
		await _drawn


## Slides the room's node `mark_name` along its own parent's x axis to `x` (its `position.x`) over
## `seconds`, as an iron bar is drawn back through its staples, and returns once it is there.
func slide(mark_name: String, x: float, seconds: float) -> void:
	var node: Node3D = mark(mark_name)
	if node == null:
		push_error("A conversation asked to slide %s: there is no such mark" % mark_name)
		return
	var generation: int = _generation
	var from: float = node.position.x
	var start: float = _clock
	acted.emit(&"slide", node.global_position)
	var span: float = maxf(seconds, 0.0)
	while generation == _generation and is_instance_valid(node):
		var done: float = 1.0 if span <= 0.0 else clampf((_clock - start) / span, 0.0, 1.0)
		node.position.x = lerpf(from, x, done)
		if done >= 1.0:
			return
		await _drawn


## Sets the party member `figure_name` standing out of the fight while `on`, or back in it
## (`Party.stand_out()`, `Unit.standing_out`): walk him to his mark first, clear of the fight's ground.
## Not undone by the scene's end: kept in the state (`GameState.aside_flag()`), so a fall or a reload
## finds him aside again (`restore()`), until he stands in or leaves the party.
func stand_out(figure_name: String, on: bool) -> void:
	var unit: Unit = figure(figure_name)
	if unit == null or not _party.members.has(unit) or unit == _party.leader:
		push_error("A conversation asked %s to stand %s: there is no such companion" % [figure_name,
				"out" if on else "in"])
		return
	_party.stand_out(unit, on)
	var state: GameState = _state()
	if state != null:
		state.set_flag(GameState.aside_flag(unit.member_id, _room_id()), on)


## The id of the room the scene plays in; empty with none.
func _room_id() -> StringName:
	var room: Room = _room.call() if _room.is_valid() else null
	return room.room_id if room != null else &""


## Turns a figure set at its task in `place` to face what it works at (`InviolablePlace.faces`), if the
## place says.
func _face_task(unit: Unit, place: InviolablePlace) -> void:
	var task := place.get_node_or_null(place.faces) as Node3D if not place.faces.is_empty() else null
	if task != null:
		unit.face(task.global_position)


## The story's state, as `state_of` gives it; null when none is wired.
func _state() -> GameState:
	return state_of.call() as GameState if state_of.is_valid() else null


## Sets again what the state keeps of the scenes as a room begins (a fall, a reload, a door): each
## member standing aside (`stand_out()`), and each figure kept at a task in a place, in her pose
## (`keep_in_place()`), set down there at once. A flag naming a figure or a place the room does not
## have is left as it is.
func restore(state: GameState) -> void:
	var room: Room = _room.call() if _room.is_valid() else null
	if room == null or _encounter == null or _encounter.is_won() or _encounter.enemies_awake() == 0:
		return
	var here: String = String(room.room_id)
	for key: StringName in state.flags_with_prefix(GameState.ASIDE_PREFIX):
		var parts: PackedStringArray = String(key).trim_prefix(GameState.ASIDE_PREFIX).split(":")
		if parts.size() != 2 or parts[0] != here:
			continue
		var member: Unit = figure(parts[1])
		if member == null or not _party.members.has(member) or member == _party.leader:
			continue
		var aside := mark(String(room.aside_mark)) if not room.aside_mark.is_empty() else null
		if aside != null:
			member.global_position = aside.global_position
			member.rotation.y = aside.global_rotation.y
		_party.stand_out(member, true)
	for key: StringName in state.flags_with_prefix(GameState.KEPT_PREFIX):
		var parts: PackedStringArray = String(key).trim_prefix(GameState.KEPT_PREFIX).split(":")
		if parts.size() != 4 or parts[0] != here:
			continue
		var unit: Unit = figure(parts[1])
		var place := mark(parts[2]) as InviolablePlace
		var visual: UnitVisual = unit.get_node_or_null(^"Visual") as UnitVisual if unit != null else null
		if place == null or visual == null or not visual.has_clip(StringName(parts[3])):
			continue
		var brain := unit.get_node_or_null(^"Brain") as CombatBrain
		_kept[unit] = [place, brain != null and brain.enabled]
		if brain != null:
			brain.enabled = false
		unit.global_position = place.seat_point()
		_face_task(unit, place)
		place.keeper = unit
		unit.stop()
		visual.posed = StringName(parts[3])


## Sets the figure `figure_name` at a task in the room's inviolable place `place_name` (an
## `InviolablePlace`), holding the clip `clip_name`, and returns once she is there: walked to its edge
## by the floor, then carried straight in (set down at once on a dark screen), her brain off, the
## place's keeper, as Elena kneels at the ninth seal. She stays so through the fight and the
## conversations' ends, until `release_place()`, or a reset (a reload, a room entered).
func keep_in_place(figure_name: String, place_name: String, clip_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var place := mark(place_name) as InviolablePlace
	var visual: UnitVisual = unit.get_node_or_null(^"Visual") as UnitVisual if unit != null else null
	if unit == null or place == null or visual == null or not visual.has_clip(StringName(clip_name)):
		push_error("A conversation asked to keep %s at %s as %s: %s" % [figure_name, place_name, clip_name,
				"there is no such figure" if visual == null else "there is no such place" if place == null
				else "there is no such clip"])
		return
	var generation: int = _generation
	var brain := unit.get_node_or_null(^"Brain") as CombatBrain
	if not _kept.has(unit):
		_kept[unit] = [place, brain != null and brain.enabled]
	_forget_kept_in_state(unit)
	var state: GameState = _state()
	if state != null:
		state.set_flag(GameState.kept_flag(StringName(figure_name), _room_id(), StringName(place_name), StringName(clip_name)))
	if brain != null:
		brain.enabled = false
	if _hud.fade() >= 0.99:
		unit.global_position = place.seat_point()
	elif not place.has_point(unit.global_position):
		await _walk_to(unit, place.seat_point(), -1.0)
		if generation != _generation or not is_instance_valid(unit):
			return
		_world_hold.let_go(unit, true)
		await carry(unit, place.seat_point(), func(_u: Unit) -> bool: return false,
				func() -> bool: return generation == _generation)
		if is_instance_valid(unit):
			_world_hold.let_go(unit, false)
		if generation != _generation or not is_instance_valid(unit):
			return
	# Hers once she is in: walking there she was anyone, kept out as anyone.
	place.keeper = unit
	unit.stop()
	_face_task(unit, place)
	visual.posed = StringName(clip_name)


## Ends the task of the figure `figure_name` kept in an inviolable place (`keep_in_place()`): her pose
## lifted, her brain as it was. She is the place's keeper until she has left it. What the state keeps of
## her task is forgotten even when she was not set at it in this room's visit (a room entered after its
## fight was won restores nobody to a place, `restore()`).
func release_place(figure_name: String) -> void:
	var unit: Unit = figure(figure_name)
	if unit == null:
		return
	_forget_kept_in_state(unit)
	if _kept.has(unit):
		_let_go_kept(unit, false)


## Clears every flag that keeps `unit` in a place (`GameState.kept_flag()`).
func _forget_kept_in_state(unit: Unit) -> void:
	var state: GameState = _state()
	if state == null:
		return
	for key: StringName in state.flags_with_prefix(GameState.KEPT_PREFIX):
		var who: String = String(key).trim_prefix(GameState.KEPT_PREFIX).get_slice(":", 1)
		if figure(who) == unit:
			state.set_flag(key, false)


## Whether the figure `figure_name` is kept at a task in an inviolable place.
func is_kept(figure_name: String) -> bool:
	var unit: Unit = figure(figure_name)
	return unit != null and _kept.has(unit)


func _release_kept() -> void:
	for unit: Variant in _kept.keys():
		if is_instance_valid(unit):
			_let_go_kept(unit as Unit, true)
	_kept.clear()


## Lifts `unit`'s pose and gives its brain back; `out` also ends its keeping of the place.
func _let_go_kept(unit: Unit, out: bool) -> void:
	var kept: Array = _kept[unit]
	_kept.erase(unit)
	var visual := unit.get_node_or_null(^"Visual") as UnitVisual
	if visual != null:
		visual.posed = &""
	var brain := unit.get_node_or_null(^"Brain") as CombatBrain
	if brain != null and kept[1]:
		brain.enabled = true
	var place := kept[0] as InviolablePlace
	if out and is_instance_valid(place) and place.keeper == unit:
		place.keeper = null


## Shakes the camera for `seconds` of game time, at most `strength` metres off its place, less and less
## until it rests: the ground giving way. The conversation does not wait for it; the scene's end, a
## later shake or a reset stops it at once, the camera back in its place.
func shake(strength: float, seconds: float) -> void:
	if rig == null:
		push_error("A conversation asked to shake the view, and there is no camera")
		return
	_shake_token += 1
	var token: int = _shake_token
	var generation: int = _generation
	var start: float = _clock
	var span: float = maxf(seconds, 0.01)
	# The same shake each time: a scene plays the same however often it is seen.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	while token == _shake_token and generation == _generation:
		var done: float = (_clock - start) / span
		if done >= 1.0:
			break
		var amount: float = strength * (1.0 - done)
		rig.shake_offset = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5),
				rng.randf_range(-1.0, 1.0)) * amount
		await _drawn
	if token == _shake_token:
		_still()


## Puts the camera back in its place and ends any shake.
func _still() -> void:
	_shake_token += 1
	if rig != null:
		rig.shake_offset = Vector3.ZERO


## Drops the room's piece `piece_name` (any node of the room: a stone of the kit) onto the room's node
## `landing_name` over `seconds`, falling ever faster and turning a little, and returns once it has
## landed, in a puff of dust (`DustPuff`). A piece drops once. From the moment it begins to fall it
## stops nothing (its bodies leave every physics layer), and the floor one walks is the room's baked
## navigation, which it never changes: nobody is trapped or boxed in by it. A living figure standing
## within `DROP_CLEAR` of the landing is an error (a fallen body is not), for the scene drops stones only where nobody stands, or
## after they have gone. A reset sets a falling piece down at its landing at once: nothing is left
## falling (and a reload brings the room back whole).
func drop(piece_name: String, landing_name: String, seconds: float) -> void:
	var piece: Node3D = mark(piece_name)
	var landing: Node3D = mark(landing_name)
	if piece == null or landing == null:
		push_error("A conversation asked to drop %s onto %s: %s" % [piece_name, landing_name,
				"there is no such piece" if piece == null else "there is no such landing"])
		return
	if _dropped.has(piece):
		return
	for unit: Node in get_tree().get_nodes_in_group(&"units") + _party.followers:
		# The fallen lie there: a body under a stone is no one standing in its way.
		if unit is Unit and (unit as Unit).is_alive() and flat((unit as Unit).global_position, landing.global_position) <= DROP_CLEAR:
			push_error("%s stands under %s's landing" % [unit.name, piece_name])
	_dropped[piece] = true
	_unblock(piece)
	var from: Transform3D = piece.global_transform
	var axis: Vector3 = Vector3(1.0, 0.0, 0.6).normalized()
	var to := Transform3D(from.basis.rotated(axis, DROP_TURN), landing.global_position)
	_landings[piece] = to
	acted.emit(&"drop", from.origin)
	var generation: int = _generation
	var start: float = _clock
	var span: float = maxf(seconds, 0.01)
	while generation == _generation and is_instance_valid(piece):
		var done: float = clampf((_clock - start) / span, 0.0, 1.0)
		var fallen: float = done * done
		piece.global_transform = Transform3D(from.basis.slerp(to.basis, fallen),
				from.origin.lerp(to.origin, fallen))
		if done >= 1.0:
			break
		await _ticked
	if generation != _generation or not is_instance_valid(piece):
		return
	_landings.erase(piece)
	acted.emit(&"land", landing.global_position)
	DustPuff.burst(_room.call(), landing.global_position + Vector3.UP * 0.2)


## Cracks the room's piece `piece_name`: it is hidden and its cracked twin, the room's node
## `<piece_name>Cracked` standing in its place hidden, is shown, in a puff of dust (the well's kerb as the
## ninth seal closes); a piece naming a neighbour (`CRACKS_WITH`) cracks with it, the two under one large
## puff. Once; a piece with no twin is an error. What blocks is unchanged: the twin is the
## same stone, broken.
func crack(piece_name: String) -> void:
	var piece: Node3D = mark(piece_name)
	var twin: Node3D = mark(piece_name + "Cracked")
	if piece == null or twin == null:
		push_error("A conversation asked to crack %s: %s" % [piece_name,
				"there is no such piece" if piece == null else "it has no cracked twin"])
		return
	if twin.visible:
		return
	var twins: Array[Node3D] = [twin]
	piece.visible = false
	twin.visible = true
	var with: String = String(piece.get_meta(CRACKS_WITH, &""))
	var other: Node3D = mark(with) if not with.is_empty() else null
	var other_twin: Node3D = mark(with + "Cracked") if other != null else null
	if other_twin != null and not other_twin.visible:
		other.visible = false
		other_twin.visible = true
		twins.append(other_twin)
	var middle := Vector3.ZERO
	for each: Node3D in twins:
		middle += _middle_of(each) / twins.size()
	acted.emit(&"crack", middle)
	DustPuff.burst(_room.call(), middle + Vector3.UP * 0.2, true)


## The middle of what `node` draws, in the world (its own place when it draws nothing): a kit piece's
## origin may lie away from its stone (a kerb stone's, at the well's middle).
static func _middle_of(node: Node3D) -> Vector3:
	var box := AABB()
	var first: bool = true
	for found: Node in [node] + node.find_children("*", "MeshInstance3D", true, false):
		var mesh := found as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var part: AABB = mesh.global_transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return node.global_position if first else box.get_center()


## A puff of dust at the room's node `mark_name` (a dust source the room names): `do dust("Dust_Vault")`.
func dust(mark_name: String) -> void:
	var place: Node3D = mark(mark_name)
	if place == null:
		push_error("A conversation asked for dust at %s: there is no such mark" % mark_name)
		return
	acted.emit(&"dust", place.global_position)
	DustPuff.burst(_room.call(), place.global_position + Vector3.UP * 0.2)


## Whether the room's piece `piece` is falling now.
func is_dropping(piece: Node3D) -> bool:
	return _landings.has(piece)


## Every physics body of `piece` leaves every layer: it stops nothing, and nothing hits it.
static func _unblock(piece: Node) -> void:
	if piece is CollisionObject3D:
		(piece as CollisionObject3D).collision_layer = 0
		(piece as CollisionObject3D).collision_mask = 0
	for child: Node in piece.get_children():
		_unblock(child)


## Sets every piece still falling down at its landing at once.
func _land_all() -> void:
	for piece: Variant in _landings.keys():
		if is_instance_valid(piece):
			(piece as Node3D).global_transform = _landings[piece]
	_landings.clear()
	_dropped.clear()


# --- Sound: the story's own calls to the audio layer (`AudioLayer`), acting at once. ---

## Plays the music cue `cue` of the sound table, fading in over `fade_in` seconds (the table's when
## negative), the cue before fading out (`AudioLayer.music()`): `do music("gate")`. A reload stops it;
## played again with its moment.
func music(cue: String, fade_in: float = -1.0) -> void:
	var audio: AudioLayer = _audio()
	if audio != null:
		audio.music(StringName(cue), fade_in)


## Fades the music out over `fade_out` seconds (the cue's own when negative): `do music_stop(3.0)`.
func music_stop(fade_out: float = -1.0) -> void:
	var audio: AudioLayer = _audio()
	if audio != null:
		audio.music_stop(fade_out)


## Plays the effect `sound_name` of the sound table at the room's mark or figure `at`, or with no place
## when `at` is empty: `do sound("bell", "Mark_Bell")`. A name of no mark or figure is an error, as for
## any call.
func sound(sound_name: String, at: String = "") -> void:
	var place: Variant = null
	if not at.is_empty():
		var node: Node3D = mark(at)
		if node == null:
			node = figure(at)
		if node == null:
			push_error("A conversation asked for the sound %s at %s: there is no such mark" % [sound_name, at])
			return
		place = node.global_position
	var audio: AudioLayer = _audio()
	if audio != null:
		audio.play(StringName(sound_name), place)


func _audio() -> AudioLayer:
	return get_node_or_null(^"/root/Audio") as AudioLayer


## Lets the figure `figure_name` go from its pose.
func release(figure_name: String) -> void:
	var unit: Unit = figure(figure_name)
	var visual: UnitVisual = unit.get_node_or_null(^"Visual") as UnitVisual if unit != null else null
	if visual != null and _posed.has(visual):
		visual.posed = &""
		_posed.erase(visual)


## Ends the scene now, for the lines still to come: the screen clears, the card goes, and every figure
## walked is held with the world again.
func end_scene() -> void:
	_generation += 1
	_release_all()
	_hud.set_fade(0.0)
	_hud.hide_story_card()


# --- What waits for the conversation's end. ---

## Asks for the staged enemies `names` to fight once the conversation ends. A name of no staged enemy
## is an error, which ends the conversation as a refused call does.
func fight(names: Array[StringName]) -> void:
	if not _all_staged(names) or not _fight_allowed():
		return
	_fight = names
	_scripted = false


## Asks for a scripted fight of the staged enemies `names` once the conversation ends, lasting at most
## `seconds`, after which the conversation at `cue` of `resource` begins.
## `staged_from` is the cue the conversation asking for it started at, where a reload begins again.
func scripted_fight(names: Array[StringName], seconds: float, resource: Resource, cue: String,
		staged_from: String = "") -> void:
	if not _all_staged(names) or not _fight_allowed():
		return
	var dialogue := resource as DialogueResource
	if dialogue == null or not dialogue.cues.has(cue):
		push_error("A conversation asked for a scripted fight followed by the cue %s, which its file does not have" % cue)
		return
	_fight = names
	_scripted = true
	_scripted_seconds = seconds
	_then_resource = resource
	_then_cue = cue
	_staging_resource = resource
	_staging_cue = staged_from


## Whether every one of `names` is a staged enemy of the room; an error naming the others when not.
func _all_staged(names: Array[StringName]) -> bool:
	var unknown: Array[String] = []
	for marker_name: StringName in names:
		var enemy: Unit = _encounter.enemy_named(marker_name)
		if enemy == null or not _encounter.is_staged(enemy):
			unknown.append(String(marker_name))
	if names.is_empty() or not unknown.is_empty():
		push_error("A conversation asked for a fight with %s, who %s no enemy waiting in this room"
				% [", ".join(unknown) if not unknown.is_empty() else "nobody", "is" if unknown.size() <= 1 else "are"])
		return false
	return true


## Asks for the chapter to end once the conversation ends. A conversation that also asks for a fight
## is a writer's error, refused at once.
func end_chapter() -> void:
	if not _fight.is_empty():
		_refuse_both()
		return
	_chapter_ends = true


## Asks for the end of the story's first part once the conversation ends (`Main.end_story()`): the state
## rests after the end and the closing screen shows. Asked with a fight, it is refused at once.
func end_story() -> void:
	if not _fight.is_empty():
		_refuse_both()
		return
	_story_ends = true


## One conversation asked for both a fight and the end of the chapter: a writer's error.
static func _refuse_both() -> void:
	push_error("A conversation asked for both a fight and the end of the chapter or the story; only one can follow it")


## Whether a fight may be asked for: not by a conversation that ends the chapter or the story.
func _fight_allowed() -> bool:
	if _chapter_ends or _story_ends:
		_refuse_both()
		return false
	return true


# --- Names ---

## The figure a conversation names `figure_name`: a party member, a follower, or an enemy by its
## marker's name; null for none.
func figure(figure_name: String) -> Unit:
	var key := StringName(figure_name)
	for member: Unit in _party.members:
		if member.member_id == key:
			return member
	var follower: Follower = _party.follower(key)
	if follower != null:
		return follower
	return _encounter.enemy_named(key)


## The node of the room named `mark_name`, at any depth; null for none.
func mark(mark_name: String) -> Node3D:
	var room: Room = _room.call()
	if room == null or mark_name.is_empty():
		return null
	return room.find_child(mark_name, true, false) as Node3D


## Where a figure coming from `walker` stands beside `other`: `WALK_BESIDE` short of it, on the
## walker's side.
func _beside(other: Unit, walker: Unit) -> Vector3:
	var away: Vector3 = walker.global_position - other.global_position
	away.y = 0.0
	var side: Vector3 = away.normalized() if away.length() > 0.01 else other.global_transform.basis.z
	return other.global_position + side * WALK_BESIDE


func _process(_delta: float) -> void:
	_drawn.emit()


## The figures sent away are gone the first moment nobody sees them.
func _physics_process(delta: float) -> void:
	_clock += delta
	_ticked.emit()
	for unit: Variant in _leaving.keys():
		if not is_instance_valid(unit):
			_leaving.erase(unit)
			continue
		var leaver := unit as Unit
		if _unseen(leaver.global_position, leaver.global_position):
			_remove_leaver(leaver)
		elif not leaver.is_alive():
			# Fallen (or felled) in view on its way: nothing is left to send out of view.
			_forget_leaver(leaver)
		elif leaver.current_order() != Unit.Order.MOVE and not _running_on.has(leaver):
			# At its mark and still in view (the fight ended near it, or the window is wide): on, out of
			# view, never left standing there.
			_run_leaver_on(leaver)


## Runs a figure sent away on out of view from its mark (`_run_on_out_of_view()`); one still in view
## after it is run on again from where it stands, up to `RUN_ON_TRIES` times, and then given up on: it
## is hidden and removed, as one that got out of view is.
func _run_leaver_on(leaver: Unit) -> void:
	_running_on[leaver] = true
	var life: int = _resets
	var gone: bool = await _run_on_out_of_view(leaver)
	if gone or life != _resets or not is_instance_valid(leaver):
		return
	if not leaver.is_alive():
		_forget_leaver(leaver)
		return
	var failed: int = int(_run_ons_failed.get(leaver, 0)) + 1
	_run_ons_failed[leaver] = failed
	if failed >= RUN_ON_TRIES:
		push_warning("%s could not be run out of view in %d tries: it is removed at %s" % [leaver.name, failed,
				leaver.global_position])
		_remove_leaver(leaver)
	else:
		_running_on.erase(leaver)


## A figure sent away that is gone: out of view, or given up on in view. It is let go, taken out of the
## room and freed.
func _remove_leaver(leaver: Unit) -> void:
	_forget_leaver(leaver)
	var visual := leaver.get_node_or_null(^"Visual") as Node3D
	if visual != null:
		visual.visible = false
	if leaver.get_parent() != null:
		leaver.get_parent().remove_child(leaver)
	leaver.queue_free()


## Stops tracking a figure sent away.
func _forget_leaver(leaver: Unit) -> void:
	_leaving.erase(leaver)
	_running_on.erase(leaver)
	_run_ons_failed.erase(leaver)
	_world_hold.let_go(leaver, false)


## Whether a figure sent away has been run on out of view from its mark and is still being.
func is_running_on(unit: Unit) -> bool:
	return _running_on.has(unit)


## How many times a figure sent away has been run on and still been in view.
func run_ons_failed(unit: Unit) -> int:
	return int(_run_ons_failed.get(unit, 0))


## Whether a figure sent away (`leave()`) is still on its way, not yet gone.
func is_leaving(unit: Unit) -> bool:
	return _leaving.has(unit)


## Walks `unit` to `point` as the scene's walks go (see the constants above); with `quiet`, a figure
## other than Álvar left standing short of it in view gives no warning (its caller takes it on).
func _walk_to(unit: Unit, point: Vector3, allowed: float, within: float = ARRIVED, quiet: bool = false) -> void:
	var generation: int = _generation
	# A figure kept out of sight until its moment (`QuarterNight`'s ambushers in the gate's dark) is
	# seen once it walks.
	var visual := unit.get_node_or_null(^"Visual") as Node3D
	if visual != null and not visual.visible:
		visual.visible = true
	point = _on_navmesh(point)
	if not _walking.has(unit):
		var brain := unit.get_node_or_null(^"Brain") as CombatBrain
		_walking[unit] = brain != null and brain.enabled
		if brain != null:
			brain.enabled = false
	# On a dark screen nobody sees the walk: the figure is simply there, as `bring` sets her down.
	if _hud.fade() >= 0.99:
		unit.global_position = point
		# Álvar set down in the dark: the view is on him when it lifts, with no glide across the room.
		if rig != null and unit == _party.leader:
			rig.snap_to_target()
		_release(unit)
		return
	_world_hold.let_go(unit, true)
	# The walk's stalls are this runner's to judge: its mover drops them quietly (`Mover.warns_on_stall`).
	var mover := unit.get_node_or_null(^"Mover") as Mover
	if mover != null:
		mover.warns_on_stall = false
	unit.order_move(point, Unit.Issuer.SYSTEM)
	if allowed < 0.0:
		allowed = walk_time(unit, point) * WALK_ALLOWANCE + WALK_SPARE
	var until: float = _clock + allowed
	var retries: int = WALK_RETRIES
	var stalls_left: int = STALL_RETRIES
	var tried_from: Vector3 = unit.global_position
	while generation == _generation and is_instance_valid(unit) and unit.is_alive():
		if flat(unit.global_position, point) <= within:
			break
		var dropped: bool = unit.current_order() != Unit.Order.MOVE
		# A walk its mover dropped short after getting somewhere (a stall: someone in the way for a
		# moment) is taken up again; one that never got going is not.
		if dropped and flat(unit.global_position, point) > ENDED_NEAR \
				and retries > 0 and _clock < until and flat(unit.global_position, tried_from) >= WALK_RETRY_PROGRESS:
			retries -= 1
			tried_from = unit.global_position
			unit.order_move(point, Unit.Issuer.SYSTEM)
			await _ticked
			continue
		# A walk the mover ended a little short of its mark (pressed by someone beside it) has arrived.
		if dropped and flat(unit.global_position, point) <= ENDED_NEAR:
			break
		if dropped and stalls_left > 0 and not _unseen(unit.global_position, point):
			# Dropped in view with no progress: a step back the way it came, and on again.
			stalls_left -= 1
			await _step_back(unit, point, generation)
			if generation != _generation or not is_instance_valid(unit) or not unit.is_alive():
				break
			tried_from = unit.global_position
			unit.order_move(point, Unit.Issuer.SYSTEM)
			until = maxf(until, _clock + walk_time(unit, point) * WALK_ALLOWANCE + WALK_SPARE)
			await _ticked
			continue
		if dropped or _clock >= until:
			var why: String = "its walk ended" if dropped else "out of time"
			if _unseen(unit.global_position, point):
				unit.global_position = point
			elif unit == _party.leader:
				# Álvar's place is what the scene goes on from.
				push_error("%s could not walk to %s in view of the player: %s at %s" % [unit.name, point, why,
						unit.global_position])
			elif not quiet:
				# Left standing where it is: not worth ending the conversation over.
				push_warning("%s could not walk to %s in view of the player (%s); left standing at %s" % [unit.name,
						point, why, unit.global_position])
			break
		await _ticked
	if generation != _generation or not is_instance_valid(unit):
		return
	_release(unit)


## Steps `unit`, whose walk to `point` was dropped, back `STEP_BACK` the way it came (against its last
## heading, or away from `point`), to the nearest point of the navmesh there, for at most
## `STEP_BACK_TIME`; returns once there, stopped, or at once on a reset.
func _step_back(unit: Unit, point: Vector3, generation: int) -> void:
	var mover := unit.get_node_or_null(^"Mover") as Mover
	var ahead: Vector3 = mover.heading() if mover != null else Vector3.ZERO
	if ahead.length() < 0.01:
		ahead = point - unit.global_position
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.01 else unit.global_transform.basis.z
	var back: Vector3 = _on_navmesh(unit.global_position - ahead * STEP_BACK)
	unit.order_move(back, Unit.Issuer.SYSTEM)
	var until: float = _clock + STEP_BACK_TIME
	while generation == _generation and is_instance_valid(unit) and unit.is_alive() \
			and unit.current_order() == Unit.Order.MOVE and _clock < until:
		await _ticked
	if is_instance_valid(unit) and unit.current_order() == Unit.Order.MOVE:
		unit.stop()


## Whether a figure moved from `from` to `to` at once would be seen: not while the screen is dark, nor
## when both places are out of view (`in_view()`).
func _unseen(from: Vector3, to: Vector3) -> bool:
	if _hud.fade() >= 0.99:
		return true
	return not (in_view(from) or in_view(to))


## Whether a figure standing at `at` is in the camera's view, at its feet or its head; false with no
## camera.
func in_view(at: Vector3) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera == null:
		return false
	for height: float in [0.0, 1.8]:
		if camera.is_position_in_frustum(at + Vector3.UP * height):
			return true
	return false


## The last point of the way from `from` to `to` (on the navmesh, by its path) that is still off
## screen, `WAY_STEP` apart; `from` itself when the way is seen at once.
func _edge_of_view(from: Vector3, to: Vector3) -> Vector3:
	var map: RID = get_viewport().world_3d.navigation_map
	var path: PackedVector3Array = [from, to]
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		path = NavigationServer3D.map_get_path(map, from, to, true)
	var last_unseen: Vector3 = from
	for index: int in range(1, path.size()):
		var a: Vector3 = path[index - 1]
		var b: Vector3 = path[index]
		var steps: int = maxi(ceili(a.distance_to(b) / WAY_STEP), 1)
		for step: int in range(1, steps + 1):
			var point: Vector3 = a.lerp(b, float(step) / steps)
			if not _unseen(point, point):
				return last_unseen
			last_unseen = point
	return last_unseen


## Holds `unit` with the world again, stopped, its brain as it was.
func _release(unit: Unit) -> void:
	if not _walking.has(unit):
		return
	var brain_was_on: bool = _walking[unit]
	_walking.erase(unit)
	if not is_instance_valid(unit):
		return
	var mover := unit.get_node_or_null(^"Mover") as Mover
	if mover != null:
		mover.warns_on_stall = true
	if unit.current_order() == Unit.Order.MOVE and unit.order_issuer() == Unit.Issuer.SYSTEM:
		unit.stop()
	_world_hold.let_go(unit, false)
	var brain := unit.get_node_or_null(^"Brain") as CombatBrain
	if brain != null and brain_was_on:
		brain.enabled = true


func _release_all() -> void:
	_still()
	if rig != null:
		rig.focus_shift = Vector3.ZERO
		if _distance_before >= 0.0:
			rig.distance = _distance_before
			# The camera itself is placed only when its distance is set through the rig.
			rig.zoom_by(0)
	_distance_before = -1.0
	if rig != null and not is_nan(_turn_before):
		rig.turn_held = false
		rig.rotation.y = _turn_before
		rig.snap_to_target()
	_turn_before = NAN
	for unit: Variant in _walking.keys():
		_release(unit)
	_walking.clear()
	for visual: Variant in _posed.keys():
		if is_instance_valid(visual):
			(visual as UnitVisual).posed = &""
	_posed.clear()
	for visual: Variant in _sheathed.keys():
		if is_instance_valid(visual):
			(visual as UnitVisual).sheathe(false)
	_sheathed.clear()


## Fades the screen to `alpha` over `seconds`; a later fade, the lifting after a conversation's end
## among them, takes over from it (each has its own token), and so does a reset.
func _fade_to(alpha: float, seconds: float) -> void:
	_fade_token += 1
	var token: int = _fade_token
	var generation: int = _generation
	var from: float = _hud.fade()
	var start: float = _clock
	var span: float = maxf(seconds, 0.0)
	while generation == _generation and token == _fade_token:
		var done: float = 1.0 if span <= 0.0 else clampf((_clock - start) / span, 0.0, 1.0)
		_hud.set_fade(lerpf(from, alpha, done))
		if done >= 1.0:
			return
		await _drawn


## Clears a screen left faded by a conversation that ended, over `LIFT_TIME`.
func _lift_fade() -> void:
	await _fade_to(0.0, LIFT_TIME)


func _forget_asked() -> void:
	_fight = []
	_scripted = false
	_scripted_seconds = 0.0
	_then_resource = null
	_then_cue = ""
	_chapter_ends = false
	_story_ends = false


func _wake(names: Array[StringName]) -> void:
	_encounter.wake(names)


func _begin_scripted_fight(names: Array[StringName], seconds: float) -> void:
	_encounter.begin_scripted_fight(names, seconds)


## The scripted fight is over: the conversation that follows it begins.
func _on_scripted_fight_ended() -> void:
	var resource: Resource = _sequel_resource
	var cue: String = _sequel_cue
	_sequel_resource = null
	_sequel_cue = ""
	if resource == null:
		return
	_in_sequel = true
	_talk.call(resource, cue)
	scene_resumed.emit()


## The point of the navmesh nearest `point`, once the map has one; `point` itself before.
func _on_navmesh(point: Vector3) -> Vector3:
	var map: RID = get_viewport().world_3d.navigation_map if get_viewport() != null else RID()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	return NavigationServer3D.map_get_closest_point(map, point)


## The distance between `a` and `b` over the ground, heights left out.
static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
