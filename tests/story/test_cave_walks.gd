# tests/story/test_cave_walks.gd
extends GutTest
## The staged walks of the gallery's conversations from wherever the companions stand when its fight
## ends, the water included (companions end fights there all the time: the wading route is designed):
## `faith`, `candle` and `sergeant` played with Zahra and Gonzalo set down where the browser runs found
## them stuck, and on a grid of the water's cells; no conversation ends in an error and everyone walked
## arrives where the scene sends them.

const GALLERY: StringName = &"flooded_gallery"
## Where the browser runs found them when a walk stuck: Zahra by the ledge's steps, Gonzalo at the
## walk's steps by the east end.
const ZAHRA_LOGGED := Vector3(6.24, -0.55, -1.1)
const GONZALO_LOGGED := Vector3(7.74, -0.11, 1.71)
## How near its mark a walked figure must end, flat, in metres: a mark taken by someone else ends a
## walk a little short (`SceneRunner.ENDED_NEAR`).
const THERE: float = 1.3

var main: Main
var failures: int = 0


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	main = null


## The gallery with its stair's word said and its fight felled, the party standing about; failures of
## conversations counted.
func _gallery_won() -> void:
	failures = 0
	main = Story.boot(self, CaveWay.below(GALLERY))
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	(main.find_child("Conversation") as Conversation).failed.connect(func() -> void: failures += 1)
	await CaveWay.talk_through(self, main)
	await CaveWay.fell_the_awake(self, main)
	await wait_physics_frames(5)
	VaultFight.speed_up()


func _member(id: StringName) -> Unit:
	for unit: Unit in main.party:
		if unit.member_id == id:
			return unit
	return null


func _mark(mark_name: String) -> Vector3:
	return (main.room.find_child(mark_name) as Node3D).global_position


## Where each companion stood at the last line of each conversation, by cue: { cue: { id: Vector3 } }.
var stood: Dictionary = {}
## Where Zahra and the sergeant stood when each conversation's first choice showed, by cue.
var at_choice: Dictionary = {}
## Where the companions are set down again the moment a conversation ends (so the next starts from
## there), while armed: { id: Vector3 }.
var again_at: Dictionary = {}


## The conversation's cue on show, "" with none.
func _cue() -> String:
	var hooks: StoryHooks = main.dialogue.get("_hooks")
	return hooks.cue if hooks != null else ""


## Talks through what comes, as `CaveWay.talk_through()` does but taking the choice `choice` (the
## sergeant left in peace keeps the gallery as it was), noting where the companions stand at each line.
func _talk_through(choice: int = 2) -> void:
	var quiet_frames: int = 0
	while quiet_frames < 10:
		await wait_physics_frames(2)
		if not main.is_talking():
			quiet_frames += 1
			continue
		quiet_frames = 0
		if main.dialogue.line_text().is_empty():
			continue
		stood[_cue()] = {&"zahra": _member(&"zahra").global_position, &"gonzalo": _member(&"gonzalo").global_position,
				&"alvar": main.player.global_position}
		var choices: Array = main.dialogue.choice_texts()
		if not choices.is_empty() and not at_choice.has(_cue()):
			var sergeant: Unit = (main.find_child("Encounter") as Encounter).enemy_named(CaveDescent.SERGEANT)
			at_choice[_cue()] = {&"zahra": _member(&"zahra").global_position,
					&"sergeant": sergeant.global_position if sergeant != null else Vector3.INF}
		if not choices.is_empty():
			main.dialogue.choose(mini(choice, choices.size() - 1))
		else:
			main.dialogue.advance()


## Sets the two companions down at `zahra` and `gonzalo` and Álvar at `alvar`, all at once (and again
## at each conversation's end), then plays what comes to its end.
func _stand_and_talk(alvar: Vector3, zahra: Vector3, gonzalo: Vector3) -> void:
	again_at = {&"zahra": zahra, &"gonzalo": gonzalo}
	_set_down()
	main.player.global_position = alvar
	await wait_physics_frames(2)
	await _talk_through()
	again_at = {}


func _set_down() -> void:
	for id: StringName in again_at:
		var unit: Unit = _member(id)
		unit.stop()
		unit.global_position = again_at[id]


func _assert_stood(cue: String, id: StringName, mark_name: String, why: String) -> void:
	assert_true(stood.has(cue), "%s: %s was said" % [why, cue])
	if not stood.has(cue):
		return
	var at: Vector3 = stood[cue][id]
	assert_lt(SceneRunner.flat(at, _mark(mark_name)), THERE, "%s, %s: %s stands by %s (at %s)" % [why, cue, id, mark_name, at])


## faith, candle and sergeant with the companions set down at `zahra` and `gonzalo` before each: no
## error, and each walked figure arrives.
func _play_the_three(zahra: Vector3, gonzalo: Vector3, why: String) -> void:
	stood = {}
	at_choice = {}
	for flag: StringName in [CaveDescent.FAITH_ASKED, CaveDescent.WALL_READ, CaveDescent.SERGEANT_ANSWERED,
			&"sergeant_left", CaveDescent.GONZALO_ASKED]:
		main.state.set_flag(flag, false)
	# faith: Álvar past Mark_Talk2 on the walk; Zahra walks to him.
	await _stand_and_talk(_mark("Mark_Talk2") + Vector3(0.5, 0, 0), zahra, gonzalo)
	assert_true(main.state.has_flag(CaveDescent.FAITH_ASKED), "%s: faith said" % why)
	if stood.has("faith"):
		assert_lt(SceneRunner.flat(stood["faith"][&"zahra"], stood["faith"][&"alvar"]), 2.0,
				"%s: Zahra comes to within 2 m of Álvar for faith (at %s)" % [why, stood["faith"][&"zahra"]])
	# candle, then the sergeant: Álvar past Mark_Talk3 at the east end, the companions set down again
	# when the candle's conversation ends; Zahra walks to the candle, then both to the bay.
	(main.find_child("Conversation") as Conversation).ended.connect(_set_down)
	await _stand_and_talk(_mark("Mark_Talk3") + Vector3(0.5, 0, 0), zahra, gonzalo)
	(main.find_child("Conversation") as Conversation).ended.disconnect(_set_down)
	_assert_stood("candle", &"zahra", "Mark_CandleZahra", why)
	_assert_stood("sergeant", &"zahra", "Mark_SergeantZahra", why)
	_assert_stood("sergeant", &"gonzalo", "Mark_SergeantGonzalo", why)
	if at_choice.has("sergeant"):
		assert_lt(SceneRunner.flat(at_choice["sergeant"][&"zahra"], at_choice["sergeant"][&"sergeant"]), 2.5,
				"%s: Zahra within 2.5 m of the sergeant at his choice" % why)
	else:
		fail_test("%s: the sergeant's choice was shown" % why)
	assert_eq(failures, 0, "%s: no conversation ended in an error" % why)


func test_the_gallerys_walks_from_where_the_companions_were_found_stuck() -> void:
	await _gallery_won()
	await _play_the_three(ZAHRA_LOGGED, GONZALO_LOGGED, "the logged spots")


## The same from a grid of the water's cells, Zahra in one and Gonzalo across from her.
func test_the_gallerys_walks_from_anywhere_in_the_water() -> void:
	await _gallery_won()
	for x: float in [-11.0, -8.0, -5.0, -3.0, 0.0, 3.0, 5.0, 7.0]:
		for z: float in [-1.1, 1.1]:
			await _play_the_three(Vector3(x, -0.55, z), Vector3(x + 0.6, -0.55, -z), "Zahra at (%.0f, %.1f)" % [x, z])

