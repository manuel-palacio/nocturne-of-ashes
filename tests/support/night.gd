class_name Night
extends RefCounted
## Test helper: plays the burning quarter, the prologue, as a newcomer does. It talks through each
## conversation as it comes (the choices it is given, else the first; a card closed once it answers),
## and between them clicks as a person clicks, only through `PlayerInput.click_at`: every 1.2 s of game
## time, the nearest enemy awake that a click reaches, else a click on the ground on the way to the
## next place the night leads (the pair's corner, the School's door, Elena's marks, the gate). It never
## pauses and never steps back: the plain clicker of the design, against whom the real fights are tuned
## (`test_fight_balance.gd`). Runs on game time, faster than the clock (`VaultFight.speed_up()`).
##
## Each fight is recorded as it ends: won when its enemies are down, lost when Álvar falls first, with
## Álvar's health at its end and its seconds from the first of its enemies waking.

## The night's real fights, in order: their rooms and the markers of their enemies.
const FIGHTS: Array[Dictionary] = [
	{"name": "looter", "room": &"quarter_street", "enemies": [&"EnemySpawnLooter1"]},
	{"name": "pair", "room": &"quarter_street", "enemies": [&"EnemySpawnLooter2", &"EnemySpawnLooter3"]},
	{"name": "two", "room": &"gate_way", "enemies": [&"EnemySpawnLooter1", &"EnemySpawnLooter2"]},
	{"name": "three", "room": &"gate_way", "enemies": [&"EnemySpawnLooter3", &"EnemySpawnLooter4", &"EnemySpawnLooter5"]},
]
## Where the clicker walks to in each room, in order: the first whose `until` does not yet hold.
const WAYS: Dictionary = {
	&"quarter_street": ["Mark_Pair", "Mark_Boy", "SchoolDoor"],
	&"gate_way": ["Mark_Fight1", "Mark_Talk1", "Mark_Talk2", "Mark_Fight2", "Mark_Gate"],
}
## The clicker acts this often, in seconds of game time; the script looks every `STEP`.
const ACT_EVERY: float = 1.2
const STEP: float = 0.1
const BASE_TICKS: int = 60
## A ground click lands at most this far ahead of Álvar, so it lands on screen.
const STRIDE: float = 6.0
## Heights on a unit a click is aimed at, head first.
const AIM: Array[float] = [1.5, 1.1, 0.6]

var main: Main
## The choice taken at each conversation's choices, by its cue; the first where none is given.
var choices: Dictionary = {}
## Each fight's record as it ended, in `FIGHTS` order: {name, outcome ("won"/"lost"), health, time}.
var fights: Array[Dictionary] = []
## Called with this helper every `STEP`, to look at the night as it plays.
var each_step: Callable = Callable()
## Where each click on an enemy aims: varied by the run's generator when set.
var rng: RandomNumberGenerator
## The cues talked through, in order.
var talked: Array[String] = []
## When set, the name of a mark Álvar walks to before he strikes at all, the fight on his heels: an
## escort that drags the fight along.
var drag_to: String = ""

var _clock: float = 0.0
var _next_act: float = 0.0
## The index in `FIGHTS` of the next fight to be recorded: 2 for a play that begins on the way.
var next_fight: int = 0
## The fight under way: its index in `FIGHTS`, and when its first enemy woke; -1 when none.
var _fight: int = -1
var _fight_began: float = 0.0
## Álvar's health at the last look while the fight under way was still on.
var _health_in_fight: int = 1 << 30


func _init(on: Main, with_choices: Dictionary = {}) -> void:
	main = on
	choices = with_choices


## A state at the start of the night, mortal in the quarter's street, with `flags` set.
static func beginning(flags: Array[StringName] = []) -> GameState:
	var state: GameState = Chapters.beginning(Chapters.QUARTER)
	for flag: StringName in flags:
		state.set_flag(flag)
	return state


## A state at the School's door on the way to the gate, the street behind (Alma 8, the boy let run),
## Elena met and following unless `meeting`, with `flags` set.
static func at_the_way(meeting: bool = false, flags: Array[StringName] = []) -> GameState:
	var state: GameState = beginning([&"night_begun", &"boy_answered", &"boy_spared", &"quarter_street_cleared"])
	state.change_conscience(1)
	state.room = &"gate_way"
	state.entry = &"from_school"
	if not meeting:
		state.set_flag(&"met_elena")
		state.follow(&"elena")
	for flag: StringName in flags:
		state.set_flag(flag)
	return state


## Plays on until `done(self)` holds, Álvar falls in a fight, the chapter leaves the quarter, or
## `limit` seconds of game time pass. Returns why it stopped: "done", "fall", "left" or "timeout".
func play(test: GutTest, limit: float, done: Callable) -> String:
	var ticks: int = roundi(STEP * BASE_TICKS)
	for step: int in roundi(limit / STEP):
		# A fight that ended this step is recorded even if a conversation begins at once (the gate's,
		# when the three fall within reach of it).
		_watch_fights()
		if done.call(self):
			return "done"
		if main.state.chapter != Chapters.QUARTER:
			return "left"
		if not main.player.is_alive():
			_end_fight("lost")
			return "fall"
		if main.is_talking():
			await talk_on(test)
		else:
			decide()
		if each_step.is_valid():
			each_step.call(self)
		await test.wait_physics_frames(ticks)
		_clock += STEP
	return "timeout"


## Seconds of game time played.
func clock() -> float:
	return _clock


## One step of the conversation on show: a card closed once it answers, the choice for its cue taken,
## a plain line gone on from; nothing while the conversation stages (no line on show).
func talk_on(test: GutTest) -> void:
	var card := main.hud.find_child("StoryCard", true, false) as StoryCard
	if card != null and card.is_open():
		if card.accepts_answer():
			card.close()
		return
	if main.dialogue.line_text().is_empty():
		return
	var cue: String = _cue()
	if talked.is_empty() or talked[-1] != cue:
		talked.append(cue)
	if not main.dialogue.choice_texts().is_empty():
		main.dialogue.choose(int(choices.get(cue, 0)))
	else:
		main.dialogue.advance()
	await test.wait_physics_frames(1)


## The cue the conversation running began at.
func _cue() -> String:
	var hooks: StoryHooks = main.dialogue.get("_hooks")
	return hooks.cue if hooks != null else ""


## Called every `STEP` out of a conversation: acts when the next moment has come.
func decide() -> void:
	var alvar: Unit = main.player
	if alvar == null or not alvar.is_alive() or _clock < _next_act:
		return
	_next_act = _clock + ACT_EVERY
	var dragged_to := main.room.get_node_or_null(NodePath(drag_to)) as Node3D if not drag_to.is_empty() else null
	if dragged_to != null and alvar.global_position.x < dragged_to.global_position.x - 1.0:
		_walk_towards(dragged_to.global_position)
		return
	var enemy: Unit = nearest_awake(alvar.global_position)
	if enemy != null and click_unit(enemy):
		return
	if enemy != null:
		_walk_towards(enemy.global_position)
		return
	var goal: Node3D = _goal()
	if goal == null:
		return
	if goal is Door:
		_click_door(goal as Door)
	else:
		_walk_towards(goal.global_position)


## The nearest living enemy awake (not waiting for the story) to `from`.
func nearest_awake(from: Vector3) -> Unit:
	var best: Unit = null
	var best_distance: float = INF
	var encounter: Encounter = main.find_child("Encounter") as Encounter
	for enemy: Unit in main.enemies:
		if not enemy.is_alive() or encounter.is_staged(enemy):
			continue
		var distance: float = Arena.flat(enemy.global_position, from)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


## Clicks `target` where the click reaches it; whether it was clicked.
func click_unit(target: Unit) -> bool:
	var camera: Camera3D = _settled_camera()
	var aims: Array[float] = AIM.duplicate()
	if rng != null:
		aims.shuffle()
	for up: float in aims:
		var point: Vector3 = target.global_position + Vector3.UP * up
		if camera.is_position_behind(point):
			continue
		var at: Vector2 = camera.unproject_position(point)
		if Picker.unit_at(camera, at) == target:
			main.input.click_at(at)
			return true
	return false


## The first place of the room's way not yet reached: a door is always ahead; a mark is behind once
## Álvar is east of it (the streets run west to east), the last one once he stands at it.
func _goal() -> Node3D:
	var way: Array = WAYS.get(main.room.room_id, [])
	for index: int in way.size():
		var place := main.room.find_child(way[index], true, false) as Node3D
		if place == null:
			continue
		if place is Door or main.player.global_position.x < place.global_position.x - 0.5:
			return place
		if index == way.size() - 1 and Arena.flat(place.global_position, main.player.global_position) > 1.5:
			return place
	return null


## A click on the ground towards `point`, at most `STRIDE` ahead, a little off line when varied.
func _walk_towards(point: Vector3) -> void:
	var from: Vector3 = main.player.global_position
	var way: Vector3 = point - from
	way.y = 0.0
	if way.length() > STRIDE:
		way = way.normalized() * STRIDE
	var at: Vector3 = from + way
	if rng != null:
		at += Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
	var camera: Camera3D = _settled_camera()
	main.input.click_at(camera.unproject_position(at))


func _click_door(door: Door) -> void:
	var camera: Camera3D = _settled_camera()
	for up: float in [1.0, 1.6, 0.4]:
		var at: Vector2 = camera.unproject_position(door.global_position + Vector3.UP * up)
		if Picker.interactable_at(camera, at) == door:
			main.input.click_at(at)
			return
	_walk_towards(door.global_transform * door.use_mark_position())


## Keeps the record of the fights: one begins when its first enemy wakes, ends when all have fallen.
func _watch_fights() -> void:
	var encounter: Encounter = main.find_child("Encounter") as Encounter
	if _fight < 0:
		if next_fight >= FIGHTS.size() or FIGHTS[next_fight]["room"] != main.room.room_id:
			return
		for marker_name: StringName in FIGHTS[next_fight]["enemies"]:
			var enemy: Unit = encounter.enemy_named(marker_name)
			if enemy != null and enemy.is_alive() and not encounter.is_staged(enemy) and enemy.attack_target() != null:
				_fight = next_fight
				_fight_began = _clock
				_health_in_fight = main.player.stats.health
				return
		return
	var all_down: bool = true
	for marker_name: StringName in FIGHTS[_fight]["enemies"]:
		var enemy: Unit = encounter.enemy_named(marker_name)
		if enemy != null and enemy.is_alive():
			all_down = false
	if all_down:
		_end_fight("won")
	else:
		_health_in_fight = main.player.stats.health


func _end_fight(outcome: String) -> void:
	if _fight < 0:
		return
	fights.append({"name": FIGHTS[_fight]["name"], "outcome": outcome,
			# His health as the fight ended: the lower of now and the last look while it was on, as the gate
			# lets him catch his breath the moment the three before it fall.
			"health": mini(main.player.stats.health, _health_in_fight) if outcome == "won" else 0,
			"time": _clock - _fight_began})
	_fight = -1
	next_fight += 1


func _settled_camera() -> Camera3D:
	main.rig.snap_to_target()
	return main.rig.camera()
