# tests/story/test_quarter.gd
extends GutTest
## The burning quarter, the prologue, played headless as a newcomer plays it (`Night`): from New game to
## the Fragua for each of the boy's answers and both of the gate's, Alma and flags as the night left
## them and the save otherwise a new game's at the Fragua; mortal throughout until the Turning; Elena
## kept out of every fight and at Álvar's side at the gate; the ambush that cannot be won, lost or
## reloaded into; a fall in each real fight restarting its room; the hints once each and in order; the
## boy never struck as he kneels; the man-at-arms changing nothing; old saves untouched.

const FIXTURES: String = "res://tests/fixtures/saves/"
## The night's flags each answer leaves, beyond those every night sets.
const ALWAYS: Array[StringName] = [&"night_begun", &"boy_answered", &"quarter_street_cleared", &"met_elena",
	&"elena_spoke_of_the_letter", &"elena_spoke_of_the_south", &"gate_way_fought"]
## Elena keeps at least this far from every enemy awake while a fight is on, flat.
const ELENA_CLEAR: float = 4.0
## At the gate's first line she stands this near Álvar.
const ELENA_BESIDE: float = 2.5

var main: Main
## The window's size before a test that sets its own, given back in `after_each()`.
var _window_size: Vector2i = Vector2i.ZERO


func after_each() -> void:
	if _window_size != Vector2i.ZERO:
		get_tree().root.size = _window_size
		_window_size = Vector2i.ZERO
	VaultFight.slow_down()
	Story.finish(main)
	# The game takes some nodes out of the tree and frees them at the frame's end (the choice buttons
	# once one is taken, a figure gone out of view, Elena once she has left). A test that stops in that
	# frame would leave them to GUT's orphan count, which runs before the frame ends: hold the game
	# still and let the frame end first.
	if is_instance_valid(main):
		main.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(2)
	main = null


func _encounter() -> Encounter:
	return main.find_child("Encounter") as Encounter


## Boots the story at `state`, waits for its map, and speeds the game up.
func _boot(state: GameState) -> void:
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	VaultFight.speed_up()


## Plays the night from New game, taking `choices` (by cue) at its choices, until the Fragua begins.
func _play_night(choices: Dictionary, each: Callable = Callable()) -> Night:
	main = Story.boot(self)
	await wait_physics_frames(3)
	main.new_game()
	await VaultFight.settle(self, main)
	VaultFight.speed_up()
	var night := Night.new(main, choices)
	night.each_step = each
	var why: String = await night.play(self, 900.0, func(_n: Night) -> bool: return false)
	VaultFight.slow_down()
	assert_eq(why, "left", "the night ended by leaving the quarter: talked %s, fights %s" % [night.talked, night.fights])
	await wait_physics_frames(5)
	return night


## What a new game's first save at the Fragua held before the prologue was written.
func _fragua_save() -> Dictionary:
	var reference: Main = Story.boot(self, Chapters.beginning(Chapters.FRAGUA))
	await wait_physics_frames(5)
	var saved: Dictionary = reference.store.load_state().to_dict()
	Story.finish(reference)
	reference.queue_free()
	await wait_physics_frames(2)
	return saved


## `data` without what the night is meant to change: the Alma and the flags.
static func _without_the_night(data: Dictionary) -> Dictionary:
	var rest: Dictionary = data.duplicate(true)
	rest.erase("conscience")
	rest.erase("flags")
	return rest


func _assert_at_the_fragua(alma: int, flags: Array[StringName], not_flags: Array[StringName]) -> void:
	var saved: Dictionary = main.store.load_state().to_dict()
	assert_eq(main.state.chapter, Chapters.FRAGUA)
	assert_eq(main.room.room_id, &"haven")
	assert_false(main.state.mortal, "turned")
	assert_false(main.player.mortal, "turned")
	assert_eq(main.state.conscience, alma, "the Alma he wakes with")
	for flag: StringName in ALWAYS + flags:
		assert_true(main.state.has_flag(flag), "%s is set" % flag)
	for flag: StringName in not_flags:
		assert_false(main.state.has_flag(flag), "%s is not set" % flag)
	assert_eq(main.followers().size(), 0, "Elena stays behind")
	assert_true(main.store.has_finished(Chapters.PROLOGUE), "the prologue is recorded as finished")
	var fragua: Dictionary = await _fragua_save()
	assert_eq(_without_the_night(saved), _without_the_night(fragua), "otherwise the save is a new game's at the Fragua")


func test_letting_the_boy_run_and_telling_her_to_run() -> void:
	var mortal_lapses: Array[String] = []
	var elena_last: Array[Dictionary] = []
	var running: Dictionary = {}
	var watch := func(n: Night) -> void:
		if n.main.state.chapter == Chapters.QUARTER and not (n.main.state.mortal and n.main.player.mortal):
			mortal_lapses.append("%s at %.1f s" % [n.main.room.room_id, n.clock()])
		_watch_her_go(n, elena_last)
		_watch_her_run(n, running)
	var night: Night = await _play_night({"boy": 0, "gate": 0}, watch)
	_assert_she_went_out_of_view(elena_last)
	_assert_she_ran_while_they_were_busy_with_him(running)
	assert_eq(night.talked, ["opening", "boy", "meeting", "way_letter", "way_south", "gate", "fallen"] as Array[String])
	assert_eq(mortal_lapses, [] as Array[String], "mortal through the whole night")
	await _assert_at_the_fragua(8, [&"boy_spared", &"told_elena_to_run"] as Array[StringName],
			[&"boy_at_gate", &"boy_cut_down"] as Array[StringName])
	# On to the vault's fight: its pause hint, taught in the street, does not come again.
	var hints := main.find_child("Hints") as Hints
	var shown: Array[StringName] = []
	hints.shown.connect(func(id: StringName) -> void: shown.append(id))
	main.enter_room(&"vault", &"from_haven")
	await wait_seconds(Hints.GAP + 1.0)
	assert_true(main.enemies_alive() > 0, "the vault's guard stands")
	assert_false(shown.has(&"pause"), "the vault's pause hint is not shown again")
	gut.p("the night in %.0f s of game time; fights %s" % [night.clock(), night.fights])


func test_sending_the_boy_to_the_gate_and_keeping_her_behind() -> void:
	var leaves: Array[Array] = []
	var boy_in_the_yard: Array[String] = []
	var elena_last: Array[Dictionary] = []
	var armed_at_the_gate: Array[bool] = []
	var running: Dictionary = {}
	var watch := func(n: Night) -> void:
		if n.main.room.room_id != &"gate_way":
			return
		_watch_her_go(n, elena_last)
		_watch_her_run(n, running)
		if n.talked.has("fallen") and not n.main.dialogue.line_text().is_empty() and armed_at_the_gate.is_empty():
			var gate_boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
			armed_at_the_gate.append((gate_boy.get_node("Visual") as UnitVisual).shows_weapon())
		var west := n.main.room.find_child("GateLeafWest", true, false) as Node3D
		var east := n.main.room.find_child("GateLeafEast", true, false) as Node3D
		leaves.append([west.rotation_degrees.y, east.rotation_degrees.y])
		var boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
		if boy != null and not n.talked.has("fallen") and boy.global_position.z > -5.0:
			boy_in_the_yard.append("%.1f s at %s" % [n.clock(), boy.global_position])
	await _play_night({"boy": 1, "gate": 1}, watch)
	await _assert_at_the_fragua(8, [&"boy_spared", &"boy_at_gate"] as Array[StringName],
			[&"told_elena_to_run", &"boy_cut_down"] as Array[StringName])
	assert_eq(boy_in_the_yard, [] as Array[String], "the boy waits beyond the gate until the fall")
	assert_eq(armed_at_the_gate, [false] as Array[bool], "the sword stayed in the street: he carries none at the gate")
	assert_almost_eq(leaves[0][0], -120.0, 0.5, "the west leaf stands open")
	assert_almost_eq(leaves[0][1], -60.0, 0.5, "the east leaf stands open")
	assert_almost_eq(leaves[-1][0], 0.0, 0.5, "the boy shut the west leaf after her")
	assert_almost_eq(leaves[-1][1], -180.0, 0.5, "and the east")
	_assert_she_went_out_of_view(elena_last)
	_assert_she_ran_while_they_were_busy_with_him(running)


## Watches Elena at the fall once she moves: her fastest pace and the clip it showed, and, as she sets
## off, how squarely each Blood-Forged faced Álvar (1 is straight at him).
func _watch_her_run(n: Night, into: Dictionary) -> void:
	# The fall begins with Álvar laid down (on the run answer its first line comes after she has gone).
	if n.main.followers().is_empty() or (n.main.player.get_node("Visual") as UnitVisual).posed != &"death":
		return
	var elena: Follower = n.main.followers()[0]
	var speed: float = Vector2(elena.velocity.x, elena.velocity.z).length()
	if speed < 1.0:
		return
	into["speed"] = maxf(into.get("speed", 0.0), speed)
	var clips: Array = into.get("clips", [])
	var clip: StringName = (elena.get_node("Visual") as UnitVisual).get("_clip")
	if not clips.has(clip):
		clips.append(clip)
	into["clips"] = clips
	if not into.has("facing"):
		var facing: Array[float] = []
		for marker_name: StringName in [&"EnemySpawnForged1", &"EnemySpawnForged2"]:
			var forged: Unit = _encounter().enemy_named(marker_name)
			var toward: Vector3 = n.main.player.global_position - forged.global_position
			toward.y = 0.0
			facing.append((-forged.global_transform.basis.z).normalized().dot(toward.normalized()))
		into["facing"] = facing


func _assert_she_ran_while_they_were_busy_with_him(running: Dictionary) -> void:
	assert_gte(running.get("speed", 0.0), UnitVisual.RUN_ABOVE, "she runs: %s" % [running])
	assert_true((running.get("clips", []) as Array).has(&"run"), "with the run clip: %s" % [running])
	for dot: float in running.get("facing", [] as Array[float]):
		assert_gt(dot, 0.8, "the Blood-Forged face Álvar as she goes: %s" % [running])
	assert_eq((running.get("facing", []) as Array).size(), 2)


## Watches for Elena's going in the way to the gate: where she was, and whether the camera saw her, when
## she was taken away.
func _watch_her_go(n: Night, into: Array[Dictionary]) -> void:
	var elena: Follower = n.main.followers()[0] if not n.main.followers().is_empty() else null
	if elena != null and not elena.tree_exiting.is_connected(_remember_where.bind(elena, into)):
		elena.tree_exiting.connect(_remember_where.bind(elena, into))


func _remember_where(figure: Node3D, into: Array[Dictionary]) -> void:
	if main.room == null or main.room.room_id != &"gate_way":
		return
	var camera: Camera3D = main.rig.camera()
	var at: Vector3 = figure.global_position
	into.append({"at": at, "seen": camera.is_position_in_frustum(at) or camera.is_position_in_frustum(at + Vector3.UP * 1.8)})


## She went through the arch and on out of the camera's view before she was taken away.
func _assert_she_went_out_of_view(elena_last: Array[Dictionary]) -> void:
	assert_eq(elena_last.size(), 1, "she was taken away once, at the gate")
	if elena_last.is_empty():
		return
	assert_lt((elena_last[0]["at"] as Vector3).z, -6.5, "through the arch and beyond: %s" % elena_last[0])
	assert_false(elena_last[0]["seen"], "out of view before she is gone: %s" % elena_last[0])


func test_cutting_the_boy_down() -> void:
	await _play_night({"boy": 2, "gate": 0})
	await _assert_at_the_fragua(6, [&"boy_cut_down", &"told_elena_to_run"] as Array[StringName],
			[&"boy_spared", &"boy_at_gate"] as Array[StringName])


## The street, played to the boy's choice: he waits apart, unstruck, until it; cut down, he runs from
## Álvar and falls only once the camera no longer sees him (the ground near the well and the burning cart
## is all in their light), and no one strikes him: his body is not on show when Álvar's line comes.
func test_the_boy_is_never_struck_as_he_kneels() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	var boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
	var blows: Array[Unit] = []
	var seen_as_he_fell: Array[bool] = []
	boy.was_hit.connect(func(_amount: int, source: Unit) -> void:
		blows.append(source)
		seen_as_he_fell.append(_any_of_him_in_view(boy.global_position)))
	var night := Night.new(main, {"boy": 2})
	var struck_as_he_kneels: Array[bool] = [false]
	var knelt: Array[Vector3] = []
	var body_on_show: Array[bool] = []
	night.each_step = func(n: Night) -> void:
		if n.main.player.attack_target() == boy:
			struck_as_he_kneels[0] = true
		if knelt.is_empty() and n.main.dialogue.line_text() == "There is blood on that blade, boy.":
			knelt.append(boy.global_position)
	main.dialogue.line_shown.connect(func(_speaker: String, text: String, _choices: Array[String]) -> void:
		if text == "He was the age of our novices.":
			body_on_show.append(_any_of_him_in_view(boy.global_position)))
	await night.play(self, 200.0, func(n: Night) -> bool: return n.talked.has("boy") and not n.main.is_talking())
	assert_true(night.talked.has("boy"))
	assert_false(struck_as_he_kneels[0], "Álvar never went for him")
	assert_eq(blows, [null] as Array[Unit], "the one blow is the fall the scene gives him, from no one")
	assert_false(boy.is_alive())
	assert_eq(knelt.size(), 1, "he came to beg beside Álvar")
	assert_lt(Arena.flat(knelt[0], main.player.global_position), 2.0, "beside Álvar")
	assert_eq(seen_as_he_fell, [false] as Array[bool], "he fell where the camera does not see him")
	assert_eq(body_on_show, [false] as Array[bool], "his body is not on show at Álvar's line")
	await wait_physics_frames(10)
	assert_true(main.is_cleared(), "the street is quiet")


## Cut down after the street's fights ended far to the west, where the mark he runs for is in view, at
## 16:9 and on a 21:9 window: he runs on out of view before he falls, and nothing is refused (a pushed
## error fails the test).
func test_the_boy_cut_down_far_west_still_falls_out_of_view_on_a_wide_window() -> void:
	_window_size = get_tree().root.size
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2520, 1080)]:
		get_tree().root.size = size
		await _boot(Night.beginning([&"night_begun"]))
		var start: Vector3 = main.player.global_position
		main.player.global_position = Vector3(-9.0, start.y, 0.5)
		main.rig.snap_to_target()
		await wait_physics_frames(2)
		var runs := main.room.find_child("Mark_BoyRuns") as Node3D
		assert_true(main.rig.camera().is_position_in_frustum(runs.global_position),
				"the mark he runs for is in view at %s" % size)
		var boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
		var seen_as_he_fell: Array[bool] = []
		boy.was_hit.connect(func(_amount: int, _source: Unit) -> void:
			seen_as_he_fell.append(_any_of_him_in_view(boy.global_position)))
		var body_on_show: Array[bool] = []
		main.dialogue.line_shown.connect(func(_speaker: String, text: String, _choices: Array[String]) -> void:
			if text == "He was the age of our novices.":
				body_on_show.append(_any_of_him_in_view(boy.global_position)))
		for marker_name: StringName in [&"EnemySpawnLooter1", &"EnemySpawnLooter2", &"EnemySpawnLooter3"]:
			var looter: Unit = _encounter().enemy_named(marker_name)
			looter.health_floor = 0
			looter.take_hit(looter.stats.health + 1000)
		var night := Night.new(main, {"boy": 2})
		for step: int in 600:
			if night.talked.has("boy") and not main.is_talking():
				break
			if main.is_talking():
				await night.talk_on(self)
			await wait_physics_frames(6)
		assert_true(night.talked.has("boy"), "the boy's answer was taken at %s" % size)
		assert_true(is_instance_valid(boy) and not boy.is_alive(), "he fell at %s" % size)
		assert_eq(seen_as_he_fell, [false] as Array[bool], "he fell where the camera does not see him at %s" % size)
		assert_eq(body_on_show, [false] as Array[bool], "his body is not on show at Álvar's line at %s" % size)
		VaultFight.slow_down()
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)


## Whether the camera sees any of a body lying full length in any direction from `at`.
func _any_of_him_in_view(at: Vector3) -> bool:
	var camera: Camera3D = main.rig.camera()
	for offset: Vector3 in [Vector3.ZERO, Vector3(1.8, 0, 0), Vector3(-1.8, 0, 0), Vector3(0, 0, 1.8), Vector3(0, 0, -1.8)]:
		if camera.is_position_in_frustum(at + offset + Vector3.UP * 0.2):
			return true
	return false


func test_the_boy_let_go_runs_off_and_is_gone() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	var night := Night.new(main, {"boy": 0})
	await night.play(self, 200.0, func(n: Night) -> bool: return n.talked.has("boy") and not n.main.is_talking())
	await wait_physics_frames(10)
	assert_null(_encounter().enemy_named(&"EnemySpawnBoy"), "out of the room's fight")
	assert_true(main.is_cleared(), "the street is quiet without him")
	var boys := func() -> int:
		return main.find_child("Units").get_children().filter(func(u: Node) -> bool: return u.name == "Boy").size()
	assert_eq(boys.call(), 1, "he runs off down the street, seen")
	await wait_until(func() -> bool: return boys.call() == 0, 10.0)
	assert_eq(boys.call(), 0, "gone once out of sight")


## His lines, in English and in Spanish: he welcomes the friar, unless the boy was cut down; then he
## says he saw it and goes on to the door without the welcome.
func test_the_man_at_arms_saw_what_was_done_to_the_boy() -> void:
	var cases: Array[Array] = [
		[[] as Array[StringName], "en", "Calatrava's cross. Late, brother, but welcome."],
		[[&"boy_cut_down"] as Array[StringName], "en", "I saw what you did to the boy. I have no word for it, brother. Not tonight."],
		[[&"boy_cut_down"] as Array[StringName], "es", "He visto lo que has hecho con el muchacho. No tengo palabra para eso, hermano. Esta noche no."],
	]
	for case: Array in cases:
		var flags: Array[StringName] = [&"night_begun"]
		flags.append_array(case[0])
		await _boot(Night.beginning(flags))
		VaultFight.slow_down()
		TranslationServer.set_locale(case[1])
		var said: Array[String] = []
		main.talk(QuarterNight.DIALOGUE, "man_at_arms")
		await wait_physics_frames(2)
		while main.is_talking() and said.size() < 10:
			said.append(main.dialogue.line_text())
			main.dialogue.advance()
			await wait_physics_frames(2)
		TranslationServer.set_locale("en")
		assert_eq(said.front(), case[2], "%s" % [case])
		assert_eq(said.size(), 5, "five lines: %s" % [said])
		if not case[0].is_empty():
			assert_false(said.has("Calatrava's cross. Late, brother, but welcome."), "no welcome")
			assert_true(said.any(func(line: String) -> bool: return line.contains("Alcázar")), "the defence is still told: %s" % [said])
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)


## In the quarter's streets the notices speak of looters and the street, not of a guard or the vault:
## after a second fall, "The looters are tiring." (Spanish "Los saqueadores se cansan."); once a street
## is cleared, "The street is quiet". Chosen by the room, not by which room it is.
func test_the_streets_notices_speak_of_looters() -> void:
	assert_eq(main_room_texts(&"quarter_street"), ["The looters are tiring.", "The street is quiet"])
	assert_eq(main_room_texts(&"gate_way"), ["The looters are tiring.", "The street is quiet"])
	await _boot(Night.beginning([&"night_begun"]))
	VaultFight.slow_down()
	for fall: int in 2:
		main.player.take_hit(9999)
		await wait_physics_frames(2)
		main.reload_checkpoint()
		await wait_physics_frames(3)
	assert_eq(main.hud.notice(), "The looters are tiring.")
	Language.apply("es")
	await wait_physics_frames(2)
	assert_eq((main.hud.find_child("NoticeLabel") as Label).text, "Los saqueadores se cansan.")
	TranslationServer.set_locale("en")
	await wait_physics_frames(2)


static func main_room_texts(room_id: StringName) -> Array[String]:
	var room := Main.room_scene(room_id).instantiate() as Room
	var texts: Array[String] = [room.tiring_notice, room.cleared_notice]
	room.free()
	return texts


## The boy let go runs off with the world: once the conversation is over a pause holds him like anyone
## else; and he is gone, never left standing in view, even when the fight ended far west on a wide
## window and the mark he runs for is in view: there, Álvar standing by it, he runs on out of view from
## it, and that run is what the test watches.
func test_the_boy_let_go_stops_for_a_pause_and_never_stands_in_view() -> void:
	_window_size = get_tree().root.size
	for far_west: bool in [false, true]:
		get_tree().root.size = Vector2i(2520, 1080) if far_west else Vector2i(1280, 720)
		await _boot(Night.beginning([&"night_begun"]))
		if far_west:
			var start: Vector3 = main.player.global_position
			main.player.global_position = Vector3(-13.5, start.y, 0.5)
			main.rig.snap_to_target()
			await wait_physics_frames(2)
			for marker_name: StringName in [&"EnemySpawnLooter1", &"EnemySpawnLooter2", &"EnemySpawnLooter3"]:
				var looter: Unit = _encounter().enemy_named(marker_name)
				looter.health_floor = 0
				looter.take_hit(looter.stats.health + 1000)
		var night := Night.new(main, {"boy": 0})
		if far_west:
			# Álvar stays where the fight ended, by the mark the boy runs for: only the conversation is
			# talked through, so the boy reaches his mark in view and must run on from it.
			for step: int in 600:
				if night.talked.has("boy") and not main.is_talking():
					break
				if main.is_talking():
					await night.talk_on(self)
				await wait_physics_frames(6)
		else:
			await night.play(self, 200.0, func(n: Night) -> bool: return n.talked.has("boy") and not n.main.is_talking())
		VaultFight.slow_down()
		var boys := func() -> Array[Node]:
			return main.find_child("Units").get_children().filter(func(u: Node) -> bool: return u.name == "Boy")
		if far_west:
			# The run on out of view carries him (his own moving held): it was used.
			var carried := func() -> bool:
				var found: Array = boys.call()
				return found.is_empty() or not (found[0] as Unit).is_physics_processing()
			await wait_until(carried, 15.0)
			assert_false((boys.call() as Array).is_empty(), "he reached his mark in view")
			if not (boys.call() as Array).is_empty():
				assert_false(((boys.call() as Array)[0] as Unit).is_physics_processing(), "he runs on out of view")
		if not (boys.call() as Array).is_empty():
			var boy := (boys.call() as Array)[0] as Unit
			main.set_paused(true)
			var at: Vector3 = boy.global_position
			await wait_seconds(0.8)
			assert_lt(Arena.flat(boy.global_position, at), 0.05, "a pause holds him (far west %s)" % far_west)
			main.set_paused(false)
		await wait_until(func() -> bool: return (boys.call() as Array).is_empty(), 15.0)
		assert_eq((boys.call() as Array).size(), 0, "he is gone, not standing in view (far west %s)" % far_west)
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)


func test_talking_to_the_man_at_arms_changes_nothing() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	VaultFight.slow_down()
	var before: Dictionary = main.state.to_dict()
	main.talk(QuarterNight.DIALOGUE, "man_at_arms")
	await wait_physics_frames(2)
	var lines: int = 0
	while main.is_talking() and lines < 10:
		main.dialogue.advance()
		lines += 1
		await wait_physics_frames(2)
	assert_eq(lines, 5)
	var after: Dictionary = main.state.to_dict()
	assert_eq(after["flags"], before["flags"])
	assert_eq(after["conscience"], before["conscience"])


## Ten walks of the way to the gate, clicked a little differently each time, through both fights, the
## gate's conversation and the ambush: Elena never within `ELENA_CLEAR` of an enemy awake while a fight
## is on, never anyone's target, and beside Álvar when the gate's conversation begins.
func test_elena_keeps_out_of_every_fight_and_reaches_the_gate_beside_him() -> void:
	for run: int in 10:
		if is_instance_valid(main):
			Story.finish(main)
			main.queue_free()
			await wait_physics_frames(2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2000 + run
		await _boot(Night.at_the_way())
		# Everyone who walks the way stands a little off his mark; the ambushers wait in the gate's shadow.
		for unit: Unit in main.party + main.enemies.filter(func(e: Unit) -> bool: return not _encounter().is_staged(e)):
			var angle: float = rng.randf() * TAU
			unit.global_position += Vector3(cos(angle), 0.0, sin(angle)) * sqrt(rng.randf()) * VaultFight.JITTER
		var night := Night.new(main, {"gate": run % 2})
		night.rng = rng
		var nearest: Array[float] = [INF]
		var where: Array[String] = [""]
		var targeted: Array[bool] = [false]
		var beside: Array[float] = []
		night.each_step = func(n: Night) -> void:
			var elena: Follower = n.main.followers()[0] if not n.main.followers().is_empty() else null
			if elena == null:
				return
			if n.talked.has("gate") and beside.is_empty():
				beside.append(Arena.flat(elena.global_position, n.main.player.global_position))
			for enemy: Unit in n.main.enemies:
				if not enemy.is_alive() or _encounter().is_staged(enemy):
					continue
				if enemy.attack_target() == elena:
					targeted[0] = true
				var gap: float = Arena.flat(enemy.global_position, elena.global_position)
				if n.main.fight_is_on() and gap < nearest[0]:
					nearest[0] = gap
					where[0] = "%s (%s) at %.1f s, Elena at %s, Álvar at %s, scripted %s, talking %s" % [enemy.get_meta(&"marker"),
							enemy.name, n.clock(), elena.global_position, n.main.player.global_position,
							_encounter().is_scripted_fight_on(), n.main.is_talking()]
		var why: String = await night.play(self, 400.0, func(n: Night) -> bool: return n.talked.has("fallen"))
		assert_eq(why, "done", "run %d reached the end of the ambush: %s" % [run, night.talked])
		assert_gte(nearest[0], ELENA_CLEAR, "run %d: Elena kept clear of the fights" % run)
		assert_false(targeted[0], "run %d: nobody went for her" % run)
		assert_false(beside.is_empty(), "run %d: the gate's conversation began" % run)
		if not beside.is_empty():
			assert_lte(beside[0], ELENA_BESIDE, "run %d: she is beside him at the gate" % run)
		gut.p("run %d: Elena at least %.1f m from a fight (%s); at the gate %.1f m from him" % [run, nearest[0], where[0],
				beside[0] if not beside.is_empty() else -1.0])


## At the gate, the way's fights behind the party: the state a reload there comes back to.
static func _at_the_gate() -> GameState:
	var state: GameState = Night.at_the_way(false, [&"elena_spoke_of_the_letter", &"elena_spoke_of_the_south",
			QuarterNight.FOUGHT])
	state.entry = QuarterNight.GATE_ENTRY
	return state


## Talks through the gate's conversation, taking `choice`, until the scripted fight is on.
func _to_the_ambush(choice: int = 0) -> Night:
	var night := Night.new(main, {"gate": choice})
	await night.play(self, 60.0, func(_n: Night) -> bool: return _encounter().is_scripted_fight_on())
	assert_true(_encounter().is_scripted_fight_on(), "the ambush is on")
	return night


func test_the_ambush_cannot_be_won_in_a_minute_of_trying_nor_lost() -> void:
	await _boot(_at_the_gate())
	await _to_the_ambush()
	var blade: MeleeAttack = main.player.get_node("Melee")
	blade.damage = 100000
	var forged: Array[Unit] = [_encounter().enemy_named(&"EnemySpawnForged1"), _encounter().enemy_named(&"EnemySpawnForged2")]
	var night := Night.new(main)
	var lowest: Array[int] = [1 << 30]
	var fallen_shown: Array[bool] = [false]
	var ended_at: Array[float] = [-1.0]
	for step: int in 600:
		main.player.stats.heal(1000)
		if not main.is_talking():
			night.decide()
		for enemy: Unit in forged:
			lowest[0] = mini(lowest[0], enemy.stats.health)
		fallen_shown[0] = fallen_shown[0] or main.hud.is_fallen_shown()
		if ended_at[0] < 0.0 and not _encounter().is_scripted_fight_on():
			ended_at[0] = step * Night.STEP
		await wait_physics_frames(6)
	assert_true(forged.all(func(enemy: Unit) -> bool: return enemy.is_alive()), "they do not fall")
	assert_gte(lowest[0], ceili(forged[0].stats.max_health * Encounter.SCRIPTED_FLOOR), "no lower than their floor")
	assert_true(main.player.is_alive())
	assert_false(fallen_shown[0], "no fall prompt")
	assert_between(ended_at[0], 15.0, 21.5, "it ends by time")
	assert_true(main.is_talking(), "the scene takes over")


func test_the_ambush_ends_by_health_and_by_time() -> void:
	await _boot(_at_the_gate())
	await _to_the_ambush()
	var lowest: int = main.player.stats.health
	var seconds: float = 0.0
	while _encounter().is_scripted_fight_on() and seconds < 40.0:
		lowest = mini(lowest, main.player.stats.health)
		await wait_physics_frames(6)
		seconds += Night.STEP
	assert_lt(seconds, 20.0, "left to them, he is worn down before the time is up")
	assert_true(main.player.is_alive(), "never lost")
	assert_lte(main.player.stats.health, ceili(main.player.stats.max_health * Encounter.SCRIPTED_FLOOR))
	assert_false(main.hud.is_fallen_shown())
	# And by time: held up, it ends after its twenty seconds.
	Story.finish(main)
	main.queue_free()
	await wait_physics_frames(2)
	await _boot(_at_the_gate())
	await _to_the_ambush()
	seconds = 0.0
	while _encounter().is_scripted_fight_on() and seconds < 40.0:
		main.player.stats.heal(1000)
		await wait_physics_frames(6)
		seconds += Night.STEP
	assert_between(seconds, 15.0, 21.5, "it ends by time")


## Once the way's fights are over Álvar has caught his breath: he is whole, and so is the gate's
## checkpoint he would come back to.
func test_at_the_gate_he_has_caught_his_breath() -> void:
	await _boot(Night.at_the_way())
	var night := Night.new(main, {})
	night.next_fight = 2
	# Hurt in the last fight, whatever the three manage.
	var hurt: Array[bool] = [false]
	var last_health: Array[int] = [0]
	night.each_step = func(n: Night) -> void:
		var three: Unit = _encounter().enemy_named(&"EnemySpawnLooter3")
		if not hurt[0] and three != null and three.is_alive() and not _encounter().is_staged(three):
			hurt[0] = true
			n.main.player.stats.take_damage(60)
		if not n.main.state.has_flag(QuarterNight.FOUGHT):
			last_health[0] = n.main.player.stats.health
	var why: String = await night.play(self, 200.0, func(n: Night) -> bool: return n.main.state.has_flag(QuarterNight.FOUGHT))
	assert_eq(why, "done")
	assert_lt(last_health[0], main.player.stats.max_health, "hurt in the last fight")
	assert_eq(main.store.load_state().vitals(GameState.LEADER).x, main.player.stats.max_health, "the gate's checkpoint holds him whole")
	why = await night.play(self, 60.0, func(n: Night) -> bool: return n.main.is_talking())
	assert_eq(why, "done")
	assert_eq(main.player.stats.health, main.player.stats.max_health, "whole as the gate's conversation begins")


## The ambush, for the plain clicker who comes to it whole, lasts long enough to be a fight: 10 to 14 s
## to its end by his health, in each of ten runs.
func test_the_ambush_lasts_ten_to_fourteen_seconds_for_the_plain_clicker() -> void:
	var lengths: Array[float] = []
	for run: int in 10:
		await _boot(_at_the_gate())
		var rng := RandomNumberGenerator.new()
		rng.seed = 2000 + run
		var night := Night.new(main, {"gate": run % 2})
		night.rng = rng
		await night.play(self, 60.0, func(_n: Night) -> bool: return _encounter().is_scripted_fight_on())
		var began: float = night.clock()
		await night.play(self, 40.0, func(_n: Night) -> bool: return not _encounter().is_scripted_fight_on())
		lengths.append(snappedf(night.clock() - began, 0.1))
		VaultFight.slow_down()
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)
	gut.p("the ambush lasted %s s" % [lengths])
	for length: float in lengths:
		assert_between(length, 10.0, 14.0, "each ambush: %s" % [lengths])


## Around the chapter's end, at every frame, the save is one a player can come back to: the gate's
## conversation to play again, or the Fragua. Never the quarter with the ambush behind and no Elena.
func test_closing_the_page_around_the_chapters_end_resumes_where_it_can_go_on() -> void:
	await _boot(_at_the_gate())
	var night := Night.new(main, {"gate": 0})
	var why: String = await night.play(self, 200.0, func(n: Night) -> bool: return n.main.hud.is_story_card_open())
	assert_eq(why, "done")
	VaultFight.slow_down()
	var card := main.hud.find_child("StoryCard", true, false) as StoryCard
	await wait_until(func() -> bool: return card.accepts_answer(), 5.0)
	var seen: Array[String] = []
	var bad: Array[String] = []
	# Each save as it is written: the page closed right after it would come back to it.
	main.checkpoint_saved.connect(func() -> void:
		var saved: GameState = main.store.load_state()
		var where: String = "%s/%s" % [saved.chapter, saved.room]
		seen.append(where)
		var at_gate_again: bool = saved.room == &"gate_way" and not saved.replay.is_empty()
		if not (at_gate_again or saved.chapter == Chapters.FRAGUA):
			bad.append("%s, replay %s, following %s" % [where, saved.replay, saved.following()]))
	card.close()
	await wait_physics_frames(30)
	assert_eq(main.room.room_id, &"haven", "the Fragua began")
	assert_eq(bad, [] as Array[String], "every save resumable: %s" % [seen])


## A reload at five points inside the ambush (its conversation's first line and its choice, the fight,
## the scene after it, its last line) comes back each time to the gate's conversation from its start,
## with what it set undone.
func test_a_reload_inside_the_ambush_returns_to_the_gate_conversation() -> void:
	await _boot(_at_the_gate())
	var first_line: String = "The gate is open. Where are the guards?"
	var points: Array[Callable] = [
		func() -> bool: return main.dialogue.line_text() == first_line,
		func() -> bool: return not main.dialogue.choice_texts().is_empty(),
		func() -> bool: return _encounter().is_scripted_fight_on() and _encounter().fight_is_on(),
		func() -> bool: return main.is_talking() and not _encounter().is_scripted_fight_on() and main.dialogue.speaker() == "Malakor",
		func() -> bool: return main.dialogue.line_text() == "Lie still, friar. Dying is the easy part.",
	]
	for index: int in points.size():
		var night := Night.new(main, {"gate": 0})
		var why: String = await night.play(self, 120.0, func(_n: Night) -> bool: return points[index].call())
		assert_eq(why, "done", "point %d reached" % index)
		main.reload_checkpoint()
		await wait_physics_frames(3)
		await wait_until(func() -> bool: return main.dialogue.line_text() == first_line, 10.0)
		assert_eq(main.room.room_id, &"gate_way", "point %d" % index)
		assert_eq(main.state.chapter, Chapters.QUARTER)
		assert_eq(main.dialogue.line_text(), first_line, "point %d: the gate's conversation from its start" % index)
		assert_false(main.state.has_flag(&"told_elena_to_run"), "point %d: the answer is asked again" % index)
		assert_false(_encounter().is_scripted_fight_on())
		assert_eq(main.followers().size(), 1, "point %d: Elena is there" % index)


## A fall in each of the night's real fights restarts its room: back at its entry, its enemies whole,
## the fight's staged enemies waiting again, and no conversation played again.
func test_a_fall_in_each_real_fight_restarts_its_room() -> void:
	await _each_fall_restarts_its_room(-1)


## As above, having come into the room hurt: the fall gives him back the health he came in with, not
## his whole health.
func test_a_fall_restarts_the_room_with_the_hurt_health_he_came_in_with() -> void:
	await _each_fall_restarts_its_room(70)


## For each real fight of the night: begun, then fallen in, it restarts its room. `entry_health` is
## Álvar's health on entering the room, whole for -1.
func _each_fall_restarts_its_room(entry_health: int) -> void:
	for index: int in Night.FIGHTS.size():
		if is_instance_valid(main):
			Story.finish(main)
			main.queue_free()
			await wait_physics_frames(2)
		var fight: Dictionary = Night.FIGHTS[index]
		var state: GameState = Night.beginning([&"night_begun"]) if fight["room"] == &"quarter_street" else Night.at_the_way()
		if entry_health > 0:
			state.set_vitals(GameState.LEADER, entry_health, 0)
		await _boot(state)
		var night := Night.new(main)
		night.next_fight = 0 if fight["room"] == &"quarter_street" else 2
		var on := func(n: Night) -> bool:
			if n.fights.size() != index - (0 if fight["room"] == &"quarter_street" else 2):
				return false
			for marker_name: StringName in fight["enemies"]:
				var enemy: Unit = _encounter().enemy_named(marker_name)
				if enemy != null and enemy.is_alive() and enemy.attack_target() != null:
					return true
			return false
		var why: String = await night.play(self, 300.0, on)
		assert_eq(why, "done", "%s: the fight began" % fight["name"])
		var talked: Array[String] = night.talked.duplicate()
		main.player.take_hit(Arena.LETHAL)
		await wait_physics_frames(2)
		assert_true(main.hud.is_fallen_shown(), "%s: the fall prompt, as it is" % fight["name"])
		main.reload_checkpoint()
		await wait_physics_frames(5)
		assert_eq(main.room.room_id, fight["room"])
		var entry: Marker3D = main.room.entry(main.state.entry)
		assert_lt(Arena.flat(main.player.global_position, entry.global_position), 1.0, "%s: back at the entry" % fight["name"])
		assert_eq(main.player.stats.health, main.player.stats.max_health if entry_health < 0 else entry_health,
				"%s: with the health he entered the room with" % fight["name"])
		for other: Dictionary in Night.FIGHTS:
			if other["room"] != fight["room"]:
				continue
			for marker_name: StringName in other["enemies"]:
				var enemy: Unit = _encounter().enemy_named(marker_name)
				assert_not_null(enemy, "%s: %s stands again" % [fight["name"], marker_name])
				if enemy != null:
					assert_eq(enemy.stats.health, enemy.stats.max_health, "%s: %s whole" % [fight["name"], marker_name])
		for marker_name: StringName in fight["enemies"]:
			if (main.room as Room).staged_spawns.has(marker_name):
				assert_true(_encounter().is_staged(_encounter().enemy_named(marker_name)), "%s: %s waits again" % [fight["name"], marker_name])
		await wait_physics_frames(10)
		assert_false(main.is_talking(), "%s: nothing said again (said before: %s)" % [fight["name"], talked])


## The street's hints, once each, in order: how to walk and strike on the first enemy, the pause as the
## pair come; none again after a fall; and the vault's pause hint counts as seen.
func test_the_streets_hints_show_once_each_and_in_order() -> void:
	main = Story.boot(self, Night.beginning([&"night_begun"]))
	var shown: Array[StringName] = []
	var texts: Array[String] = []
	var hints := main.find_child("Hints") as Hints
	hints.shown.connect(func(id: StringName) -> void:
		shown.append(id)
		texts.append(main.hud.notice()))
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	VaultFight.speed_up()
	var night := Night.new(main)
	# In the pair's fight, once the pause has been taught, he is brought under half his health.
	night.each_step = func(n: Night) -> void:
		if shown.has(&"pause") and n.fights.size() == 1 and _encounter().fight_is_on() and n.main.player.stats.health > 50:
			n.main.player.stats.take_damage(n.main.player.stats.health - 50)
	await night.play(self, 200.0, func(n: Night) -> bool: return n.fights.size() >= 2 and shown.has(&"breath"))
	assert_eq(shown.slice(0, 3), [&"move", &"pause", &"breath"] as Array[StringName], "walk and strike, the pause, stepping back")
	assert_eq(texts.slice(0, 3), ["Click the ground to walk. Click a foe to strike.",
		"Space pauses: look, give an order, let it run.", "Step back from a fight to catch your breath."] as Array[String])
	for id: StringName in shown:
		assert_eq(shown.count(id), 1, "%s once" % id)
	assert_false(shown.has(&"door"), "no door hint for a mortal")
	# Read: the last hint on show long enough to count as seen.
	await wait_seconds(Hints.SEEN_AFTER + 0.2)
	# A fall in the pair's fight, and the street again: nothing taught twice.
	var count: int = shown.size()
	main.reload_checkpoint()
	await wait_physics_frames(5)
	await VaultFight.settle(self, main)
	VaultFight.speed_up()
	night = Night.new(main)
	await night.play(self, 200.0, func(n: Night) -> bool: return n.fights.size() >= 2)
	assert_eq(shown.size(), count, "no hint again after a reload")
	assert_true(hints.is_seen(&"pause"), "the vault's pause hint will not come again")


## On a new game the first looter is awake from the street's first frame, but the move hint waits for
## the opening card and Álvar's line, and is then on show where the player can read it.
func test_the_move_hint_comes_after_the_opening_card() -> void:
	main = Story.boot(self)
	var hints := main.find_child("Hints") as Hints
	var held_when_shown: Array[bool] = []
	hints.shown.connect(func(id: StringName) -> void:
		if id == &"move":
			held_when_shown.append(main.is_talking() or main.find_child("StoryCard", true, false).is_open()))
	await wait_physics_frames(3)
	main.new_game()
	await VaultFight.settle(self, main)
	var night := Night.new(main)
	await night.play(self, 60.0, func(_n: Night) -> bool: return not held_when_shown.is_empty())
	assert_eq(held_when_shown, [false] as Array[bool], "shown once, over nothing")
	assert_true(night.talked.has("opening"), "after the opening")
	await wait_physics_frames(3)
	assert_eq(main.hud.notice(), Hints.TEXTS[&"move"], "on show")


func test_the_published_builds_saves_still_load_where_they_were() -> void:
	for file: String in DirAccess.get_files_at(FIXTURES):
		if file.get_extension() != "json":
			continue
		var store := SaveStore.new()
		store.path = "user://test_quarter_published_%d.json" % randi()
		var written := FileAccess.open(store.path, FileAccess.WRITE)
		written.store_string(FileAccess.get_file_as_string(FIXTURES + file))
		written.close()
		var saved: GameState = store.load_state()
		store.clear()
		var room: StringName = saved.room
		main = Story.boot(self, saved)
		await wait_physics_frames(30)
		assert_eq(main.room.room_id, room, file)
		assert_eq(main.state.chapter, Chapters.FRAGUA, file)
		assert_false(main.player.mortal, file)
		assert_false(main.state.has_flag(QuarterNight.BEGUN), "%s: the night does not begin" % file)
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)
	# The save after the end, kept in its own folder: it enters no room, it shows the closing screen.
	for file: String in DirAccess.get_files_at(FIXTURES + "the_end/"):
		if file.get_extension() != "json":
			continue
		var store := SaveStore.new()
		store.path = "user://test_quarter_published_%d.json" % randi()
		var written := FileAccess.open(store.path, FileAccess.WRITE)
		written.store_string(FileAccess.get_file_as_string(FIXTURES + "the_end/" + file))
		written.close()
		var saved: GameState = store.load_state()
		store.clear()
		assert_true(saved.after_the_end, file)
		main = Story.boot(self, saved)
		await wait_physics_frames(30)
		assert_true(main.is_end_open(), "%s: the closing screen" % file)
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)


## The boy is at the gate only if he was sent there.
func test_the_boy_stands_at_the_gate_only_if_he_was_sent_there() -> void:
	for sent: bool in [false, true]:
		var state: GameState = Night.at_the_way()
		if sent:
			state.set_flag(&"boy_at_gate")
		main = Story.boot(self, state)
		await wait_physics_frames(3)
		assert_eq(_encounter().enemy_named(&"EnemySpawnBoy") != null, sent, "sent: %s" % sent)
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)


## A save written between the boy's answer and the street's quiet: the boy is not there again, the
## street's fight is fought out, and the School's door opens.
func test_a_save_after_the_boys_answer_still_leads_to_the_school() -> void:
	var state: GameState = Night.beginning([&"night_begun", &"boy_answered", &"boy_spared"])
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	assert_null(_encounter().enemy_named(&"EnemySpawnBoy"), "the boy is gone")
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(5)
	assert_true(main.is_cleared())
	assert_true(main.state.has_flag(&"quarter_street_cleared"))
	assert_false((main.room.get_node("SchoolDoor") as Door).is_locked(main.state), "the door opens")


## An escort that drags the way's first fight east, up to where the three stand: they wake when the
## fight comes to them, never beside Elena, and she keeps clear of every fight; the night goes on to
## the gate, her two lines said once it is quiet.
func test_dragging_the_first_fight_up_to_the_three_keeps_her_clear() -> void:
	await _boot(Night.at_the_way())
	var night := Night.new(main, {"gate": 0})
	night.drag_to = "Mark_Fight2"
	var nearest: Array[float] = [INF]
	var at_waking: Array[float] = []
	night.each_step = func(n: Night) -> void:
		var elena: Follower = n.main.followers()[0] if not n.main.followers().is_empty() else null
		if elena == null:
			return
		var three: Array = QuarterNight.SECOND_FIGHT.map(func(m: StringName) -> Unit: return _encounter().enemy_named(m))
		if at_waking.is_empty() and three.any(func(e: Unit) -> bool: return e != null and not _encounter().is_staged(e)):
			at_waking.append(three.map(func(e: Unit) -> float: return Arena.flat(e.global_position, elena.global_position)).min())
		for enemy: Unit in n.main.enemies:
			if enemy.is_alive() and not _encounter().is_staged(enemy) and n.main.fight_is_on():
				nearest[0] = minf(nearest[0], Arena.flat(enemy.global_position, elena.global_position))
	var why: String = await night.play(self, 400.0, func(n: Night) -> bool: return n.talked.has("gate"))
	assert_eq(why, "done", "the gate's conversation began: %s" % [night.talked])
	assert_false(at_waking.is_empty(), "the three woke")
	if not at_waking.is_empty():
		assert_gte(at_waking[0], ELENA_CLEAR, "not beside her")
	assert_gte(nearest[0], ELENA_CLEAR, "she kept clear of every fight")
	assert_true(night.talked.has("way_letter") and night.talked.has("way_south"), "her two lines were said")


## At the gate nobody waiting in its passage is drawn while Elena asks for the letter; Malakor and the
## two come out after; the boy sent to the gate is not drawn until the fall.
func test_the_gate_holds_its_ambush_and_the_boy_out_of_sight_until_their_moments() -> void:
	var state: GameState = _at_the_gate()
	state.set_flag(&"boy_at_gate")
	await _boot(state)
	var drawn := func(marker_name: StringName) -> bool:
		return (_encounter().enemy_named(marker_name).get_node("Visual") as Node3D).visible
	var seen_while_asking: Array[String] = []
	var boy_seen_before_the_fall: Array[bool] = [false]
	var fight: Array[int] = [0]
	var night := Night.new(main, {"gate": 0})
	night.each_step = func(n: Night) -> void:
		var line: String = n.main.dialogue.line_text()
		if line in ["The gate is open. Where are the guards?", "No matter. We are here. Give me the letter, brother.", "Here."]:
			for marker_name: StringName in [&"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnMalakor", &"EnemySpawnBoy"]:
				if drawn.call(marker_name):
					seen_while_asking.append(String(marker_name))
		if _encounter().is_scripted_fight_on():
			fight[0] = 1
		elif fight[0] == 1:
			fight[0] = 2
		if fight[0] < 2 and drawn.call(&"EnemySpawnBoy"):
			boy_seen_before_the_fall[0] = true
	var why: String = await night.play(self, 200.0, func(n: Night) -> bool: return n.talked.has("fallen") and drawn.call(&"EnemySpawnBoy"))
	assert_eq(why, "done")
	assert_eq(seen_while_asking, [] as Array[String], "nobody in the passage is seen while she asks")
	assert_true(drawn.call(&"EnemySpawnMalakor") and drawn.call(&"EnemySpawnForged1") and drawn.call(&"EnemySpawnForged2"), "they came out")
	assert_false(boy_seen_before_the_fall[0], "the boy appears only at the fall")


## Elena's two lines on the way come apart, the second on the walk between the fights, and while she
## speaks no living looter is drawn in the camera's view (the three wait unseen by the gate).
func test_her_two_lines_come_apart_with_no_looter_standing_in_view() -> void:
	await _boot(Night.at_the_way())
	var at_line: Dictionary = {}
	var in_view: Array[String] = []
	main.dialogue.line_shown.connect(func(_speaker: String, text: String, _choices: Array[String]) -> void:
		var cue: String = ""
		if text == "You keep touching your belt. The letter is safe, brother.":
			cue = "way_letter"
		elif text == "When the army rides south, will you ride with it? With them?":
			cue = "way_south"
		if cue.is_empty():
			return
		at_line[cue] = main.player.global_position.x
		var camera: Camera3D = main.rig.camera()
		for enemy: Unit in main.enemies:
			var visual := enemy.get_node("Visual") as Node3D
			if enemy.is_alive() and visual.visible and camera.is_position_in_frustum(enemy.global_position + Vector3.UP):
				in_view.append("%s at %s during %s" % [enemy.get_meta(&"marker"), enemy.global_position, cue]))
	var night := Night.new(main, {"gate": 0})
	var why: String = await night.play(self, 300.0, func(n: Night) -> bool: return n.talked.has("gate"))
	assert_eq(why, "done")
	assert_eq(at_line.size(), 2, "both lines: %s" % [at_line])
	if at_line.size() == 2:
		assert_gte(at_line["way_south"] - at_line["way_letter"], 8.0, "a walk between them: %s" % [at_line])
	assert_eq(in_view, [] as Array[String], "no looter standing in view while she speaks")


## The three ahead, waiting by the gate unseen, never appear in view as they wake, at 16:9 and on a 21:9
## window: none is first drawn where the camera sees it; they come in through the arch, and all three
## reach Álvar.
func test_the_three_ahead_come_in_through_the_gate_and_never_appear_in_view() -> void:
	_window_size = get_tree().root.size
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2520, 1080)]:
		get_tree().root.size = size
		await _boot(Night.at_the_way())
		var encounter: Encounter = _encounter()
		var drawn: Dictionary = {}
		var appeared_in_view: Array[String] = []
		var reached: Dictionary = {}
		var night := Night.new(main, {})
		night.next_fight = 2
		night.each_step = func(n: Night) -> void:
			for marker_name: StringName in [&"EnemySpawnLooter3", &"EnemySpawnLooter4", &"EnemySpawnLooter5"]:
				var enemy: Unit = encounter.enemy_named(marker_name)
				if enemy == null:
					continue
				var shown: bool = (enemy.get_node("Visual") as Node3D).visible
				if shown and not drawn.get(marker_name, false) and _any_of_him_in_view(enemy.global_position):
					appeared_in_view.append("%s at %s" % [marker_name, enemy.global_position])
				drawn[marker_name] = shown
				if enemy.is_alive() and Arena.flat(enemy.global_position, n.main.player.global_position) < 2.0:
					reached[marker_name] = true
		await night.play(self, 200.0, func(_n: Night) -> bool: return reached.size() == 3)
		assert_eq(appeared_in_view, [] as Array[String], "none appeared in view at %s" % size)
		assert_eq(reached.size(), 3, "all three came at Álvar at %s" % size)
		VaultFight.slow_down()
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)


## At the boy's choice, with its three answers open, the boy and Álvar both stand clear above the
## dialogue box (their feet above its top edge), at 16:9.
func test_at_the_boys_choice_he_and_alvar_stand_clear_of_the_box() -> void:
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	await _boot(Night.beginning([&"night_begun"]))
	var night := Night.new(main, {"boy": 0})
	var why: String = await night.play(self, 200.0, func(n: Night) -> bool:
		return not n.main.dialogue.choice_texts().is_empty())
	assert_eq(why, "done")
	VaultFight.slow_down()
	# Once the box has grown to hold its answers and the view has settled.
	await wait_seconds(1.0)
	var camera: Camera3D = main.rig.camera()
	var box := main.find_child("DialogueBox") as Control
	var boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
	var top: float = box.get_global_rect().position.y
	assert_eq(main.dialogue.choice_texts().size(), 3)
	for pair: Array in [["Álvar", main.player], ["the boy", boy]]:
		var feet: float = camera.unproject_position((pair[1] as Unit).global_position).y
		assert_lt(feet, top - 20.0, "%s's feet (%.0f) above the box's top (%.0f)" % [pair[0], feet, top])


## A player who runs west for the whole ambush still sees the fall: when Malakor speaks, Álvar, Malakor
## and the gate are in the camera's view, and Elena was seen as she went.
func test_running_west_through_the_ambush_still_shows_the_fall() -> void:
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1280, 720)
	await _boot(_at_the_gate())
	await _to_the_ambush()
	var night := Night.new(main, {})
	var furthest: Array[float] = [100.0]
	var elena_seen: Array[bool] = [false]
	var at_his_line: Array[Dictionary] = []
	main.dialogue.line_shown.connect(func(_speaker: String, text: String, _choices: Array[String]) -> void:
		if text.begins_with("Gone, and the casket with her."):
			var camera: Camera3D = main.rig.camera()
			var gate := main.room.find_child("Mark_Gate") as Node3D
			at_his_line.append({"alvar": camera.is_position_in_frustum(main.player.global_position + Vector3.UP * 0.3),
					"malakor": camera.is_position_in_frustum(_encounter().enemy_named(&"EnemySpawnMalakor").global_position + Vector3.UP),
					"gate": camera.is_position_in_frustum(gate.global_position)}))
	var why: String = await night.play(self, 120.0, func(n: Night) -> bool:
		if _encounter().is_scripted_fight_on():
			furthest[0] = minf(furthest[0], n.main.player.global_position.x)
			night._walk_towards(Vector3(-16.0, 0.0, 0.0))
		elif not n.main.followers().is_empty():
			var elena: Follower = n.main.followers()[0]
			if n.main.rig.camera().is_position_in_frustum(elena.global_position + Vector3.UP):
				elena_seen[0] = true
		return not at_his_line.is_empty())
	assert_eq(why, "done")
	assert_lt(furthest[0], 2.0, "he ran well west of the gate (to x %.1f)" % furthest[0])
	if at_his_line.is_empty():
		return
	assert_eq(at_his_line[0], {"alvar": true, "malakor": true, "gate": true}, "all in view at Malakor's line")
	assert_true(elena_seen[0], "Elena was seen as she went")


## At the fall Álvar lies with no selection ring, and the camera's focus moves south over the fade so
## the dialogue box does not hide him while Malakor speaks.
func test_at_the_fall_he_lies_clear_of_the_box_with_no_ring() -> void:
	await _boot(_at_the_gate())
	var seen: Array[Dictionary] = []
	main.dialogue.line_shown.connect(func(_speaker: String, text: String, _choices: Array[String]) -> void:
		if text == "Lie still, friar. Dying is the easy part.":
			var camera: Camera3D = main.rig.camera()
			var box := main.find_child("DialogueBox") as Control
			seen.append({"ring": (main.player.get_node("Visual") as UnitVisual).is_selected_mark_shown(),
					# The lowest point on screen of a body lying anywhere within a metre of where he fell.
					"at": [-0.9, 0.0, 0.9].map(func(dz: float) -> Vector2: return camera.unproject_position(
							main.player.global_position + Vector3(0.0, 0.3, dz))).reduce(
							func(low: Vector2, at: Vector2) -> Vector2: return at if at.y > low.y else low),
					"box_top": box.get_global_rect().position.y,
					"height": float(get_viewport().get_visible_rect().size.y)}))
	var night := Night.new(main, {"gate": 1})
	var why: String = await night.play(self, 200.0, func(_n: Night) -> bool: return not seen.is_empty())
	assert_eq(why, "done")
	assert_eq(seen.size(), 1)
	if seen.is_empty():
		return
	assert_false(seen[0]["ring"], "no ring on him lying there")
	assert_lt((seen[0]["at"] as Vector2).y, seen[0]["box_top"] - 30.0, "above the box: %s" % [seen[0]])
	# In the upper half of the view, whatever the window's shape: at 1280 x 720 the box's top is at 0.68.
	assert_lt((seen[0]["at"] as Vector2).y / seen[0]["height"], 0.55, "high in the view: %s" % [seen[0]])


## Told to run, Elena at the fall goes straight for the gate: her first steps once he is laid down are
## toward the way out, and she never goes to him. He lies between her and the arch, so she passes him,
## but never comes to stand at his side: over a metre from him at the nearest (she passes at 1.3-1.7 m);
## before, she walked to the gate's mark at his side first, 0.6 m from him.
func test_told_to_run_she_goes_straight_for_the_gate_never_back_to_him() -> void:
	await _boot(_at_the_gate())
	var start: Array[Vector3] = []
	var nearest: Array[float] = []
	var first_step: Array[Vector3] = []
	var night := Night.new(main, {"gate": 0})
	night.each_step = func(n: Night) -> void:
		if n.main.followers().is_empty() or (n.main.player.get_node("Visual") as UnitVisual).posed != &"death":
			return
		var elena: Follower = n.main.followers()[0]
		var apart: float = Arena.flat(elena.global_position, n.main.player.global_position)
		if start.is_empty():
			start.append(elena.global_position)
			nearest.append(apart)
			return
		nearest[0] = minf(nearest[0], apart)
		if first_step.is_empty() and Arena.flat(elena.global_position, start[0]) > 0.3:
			first_step.append(elena.global_position - start[0])
	var why: String = await night.play(self, 200.0, func(n: Night) -> bool:
		return not start.is_empty() and n.main.followers().is_empty())
	assert_eq(why, "done", "she left")
	assert_eq(first_step.size(), 1, "she moved")
	if start.is_empty() or first_step.is_empty():
		return
	var out := main.room.find_child("Mark_ElenaGone") as Node3D
	var toward: Vector3 = out.global_position - start[0]
	toward.y = 0.0
	var step: Vector3 = first_step[0]
	step.y = 0.0
	assert_gt(step.normalized().dot(toward.normalized()), 0.5, "her first steps are toward the way out: %s" % step)
	assert_gt(nearest[0], 1.0, "she passes him, never coming to his side (%.2f m at the nearest)" % nearest[0])


## The boy let go who runs on out of view from his mark keeps running when another conversation starts
## and ends meanwhile: his run is his own, not the conversation's, and he is gone, never left standing.
func test_the_boy_let_go_runs_on_out_of_view_through_another_conversation() -> void:
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(2520, 1080)
	await _boot(Night.beginning([&"night_begun"]))
	var start: Vector3 = main.player.global_position
	main.player.global_position = Vector3(-9.0, start.y, 0.5)
	main.rig.snap_to_target()
	await wait_physics_frames(2)
	for marker_name: StringName in [&"EnemySpawnLooter1", &"EnemySpawnLooter2", &"EnemySpawnLooter3"]:
		var looter: Unit = _encounter().enemy_named(marker_name)
		looter.health_floor = 0
		looter.take_hit(looter.stats.health + 1000)
	var boy: Array[Unit] = [_encounter().enemy_named(&"EnemySpawnBoy")]
	var night := Night.new(main, {"boy": 0})
	for step: int in 600:
		if night.talked.has("boy") and not main.is_talking():
			break
		if main.is_talking():
			await night.talk_on(self)
		await wait_physics_frames(6)
	assert_true(night.talked.has("boy"), "the boy's answer was taken")
	VaultFight.slow_down()
	# He reaches his mark in view and runs on from it, carried (his own moving held).
	await wait_until(func() -> bool: return not is_instance_valid(boy[0]) or not boy[0].is_physics_processing(), 15.0)
	assert_true(is_instance_valid(boy[0]), "he reached his mark in view and runs on")
	main.talk(QuarterNight.DIALOGUE, "man_at_arms")
	await wait_physics_frames(2)
	var lines: int = 0
	while main.is_talking() and lines < 10:
		main.dialogue.advance()
		lines += 1
		await wait_physics_frames(2)
	assert_false(main.is_talking(), "the other conversation has ended")
	await wait_until(func() -> bool: return not is_instance_valid(boy[0]) or not boy[0].is_inside_tree(), 15.0)
	assert_false(is_instance_valid(boy[0]) and boy[0].is_inside_tree(), "he is gone, not stopped in view")


## An escort that drags the street's first looter east, up to the corner where the pair stand: the pair
## wake when the fight comes within their sight, rather than stand by inert in view; the boy yields only
## once both have fallen, and the street goes on to its end.
func test_dragging_the_first_looter_east_wakes_the_pair() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	var night := Night.new(main, {"boy": 0})
	night.drag_to = "Mark_Boy"
	var looter_up_when_pair_woke: Array[bool] = []
	var boy_before_pair_down: Array[bool] = []
	night.each_step = func(n: Night) -> void:
		var pair: Array = QuarterNight.PAIR.map(func(m: StringName) -> Unit: return _encounter().enemy_named(m))
		var looter: Unit = _encounter().enemy_named(QuarterNight.LOOTER)
		if looter_up_when_pair_woke.is_empty() and pair.any(func(e: Unit) -> bool: return e != null and not _encounter().is_staged(e)):
			looter_up_when_pair_woke.append(looter != null and looter.is_alive())
		if n.talked.has("boy") and boy_before_pair_down.is_empty():
			boy_before_pair_down.append(pair.any(func(e: Unit) -> bool: return e != null and e.is_alive()))
	var why: String = await night.play(self, 300.0, func(n: Night) -> bool: return n.main.is_cleared())
	assert_eq(why, "done", "the street was cleared: fights %s, talked %s" % [night.fights, night.talked])
	assert_eq(looter_up_when_pair_woke, [true] as Array[bool], "the pair woke while the looter he dragged still stood")
	assert_eq(boy_before_pair_down, [false] as Array[bool], "the boy yielded only once both had fallen")


## The camera turned (Q/E) where the beyond of the gate is in view, on a wide window: the three ahead,
## waking as Álvar walks into them, are never seen appearing; each is first drawn out of view, at two
## turns.
func test_with_the_camera_turned_the_three_ahead_never_appear_in_view() -> void:
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1920, 800)
	for turn_degrees: float in [45.0, 270.0]:
		await _boot(Night.at_the_way())
		VaultFight.slow_down()
		for marker_name: StringName in QuarterNight.FIRST_FIGHT:
			_encounter().enemy_named(marker_name).take_hit(Arena.LETHAL)
		await wait_physics_frames(3)
		main.rig.rotation.y = deg_to_rad(turn_degrees)
		var runner := main.get_node(^"SceneRunner") as SceneRunner
		var three: Array = QuarterNight.SECOND_FIGHT.map(func(m: StringName) -> Unit: return _encounter().enemy_named(m))
		var drawn_in_view: Dictionary = {}
		var gate := main.room.find_child("Mark_Fight2") as Node3D
		main.player.global_position = gate.global_position + Vector3(-1.5, 0.0, 0.0)
		main.rig.snap_to_target()
		for frame: int in 240:
			await wait_physics_frames(1)
			for enemy: Unit in three:
				if not drawn_in_view.has(enemy) and (enemy.get_node("Visual") as Node3D).visible:
					drawn_in_view[enemy] = runner.in_view(enemy.global_position)
			if drawn_in_view.size() == three.size():
				break
		assert_eq(drawn_in_view.size(), 3, "the three woke at %s°" % turn_degrees)
		assert_eq(drawn_in_view.values(), [false, false, false], "none was first drawn in view at %s°" % turn_degrees)
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)


## Boots the way to the gate, the first fight won, with a camera that sees everything within 30 m of the
## beyond of the gate current (the usual camera is returned), and Álvar walking into the three ahead.
func _where_the_camera_sees_all() -> Camera3D:
	await _boot(Night.at_the_way())
	VaultFight.slow_down()
	for marker_name: StringName in QuarterNight.FIRST_FIGHT:
		_encounter().enemy_named(marker_name).take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	var usual: Camera3D = get_viewport().get_camera_3d()
	var overhead := Camera3D.new()
	overhead.fov = 170.0
	overhead.far = 5000.0
	main.room.add_child(overhead)
	overhead.global_position = (main.room.find_child("Mark_ElenaGone") as Node3D).global_position + Vector3(0.0, 120.0, 0.0)
	overhead.look_at(overhead.global_position + Vector3.DOWN, Vector3.FORWARD)
	overhead.make_current()
	var gate := main.room.find_child("Mark_Fight2") as Node3D
	main.player.global_position = gate.global_position + Vector3(-1.5, 0.0, 0.0)
	return usual


## A camera that sees everything within 30 m beyond the gate: the three ahead, with Álvar walking into
## them, are not drawn in view; they wait unseen, not woken, and come in out of view once the camera
## looks away.
func test_where_the_camera_sees_all_beyond_the_gate_the_three_wait_unseen_until_it_looks_away() -> void:
	var usual: Camera3D = await _where_the_camera_sees_all()
	var runner := main.get_node(^"SceneRunner") as SceneRunner
	var three: Array = QuarterNight.SECOND_FIGHT.map(func(m: StringName) -> Unit: return _encounter().enemy_named(m))
	var drawn_in_view: Array[String] = []
	var woken: bool = false
	for frame: int in 40:
		await wait_physics_frames(1)
		for enemy: Unit in three:
			if (enemy.get_node("Visual") as Node3D).visible and runner.in_view(enemy.global_position):
				drawn_in_view.append("%s at %s" % [enemy.get_meta(&"marker"), enemy.global_position])
		woken = woken or three.any(func(e: Unit) -> bool: return not _encounter().is_staged(e))
	assert_eq(drawn_in_view, [] as Array[String], "none drawn in view while the camera sees it all")
	assert_false(woken, "they wait while the camera sees it all")
	usual.make_current()
	main.rig.snap_to_target()
	var first_drawn_in_view: Dictionary = {}
	for frame: int in 300:
		await wait_physics_frames(1)
		for enemy: Unit in three:
			if not first_drawn_in_view.has(enemy) and (enemy.get_node("Visual") as Node3D).visible:
				first_drawn_in_view[enemy] = runner.in_view(enemy.global_position)
		if first_drawn_in_view.size() == three.size():
			break
	assert_eq(first_drawn_in_view.size(), 3, "they came in once the camera looked away")
	assert_eq(first_drawn_in_view.values(), [false, false, false], "each first drawn out of view")


## The camera never looks away: the three do not wait for ever; after a few seconds they come in from the
## farthest place looked at, and the night goes on.
func test_where_the_camera_never_looks_away_the_three_come_in_after_a_wait() -> void:
	await _where_the_camera_sees_all()
	var three: Array = QuarterNight.SECOND_FIGHT.map(func(m: StringName) -> Unit: return _encounter().enemy_named(m))
	await wait_until(func() -> bool: return three.all(func(e: Unit) -> bool: return not _encounter().is_staged(e)), 20.0)
	assert_true(three.all(func(e: Unit) -> bool: return not _encounter().is_staged(e)), "they woke")


## Makes a camera that sees everything within a hundred metres of `above` current: nothing is ever out
## of view of it. Returns the camera that was current.
func _look_at_all_from(above: Vector3) -> Camera3D:
	var usual: Camera3D = get_viewport().get_camera_3d()
	var overhead := Camera3D.new()
	overhead.fov = 170.0
	overhead.far = 5000.0
	main.room.add_child(overhead)
	overhead.global_position = above + Vector3(0.0, 120.0, 0.0)
	overhead.look_at(overhead.global_position + Vector3.DOWN, Vector3.FORWARD)
	overhead.make_current()
	return usual


## A figure sent away that falls on its way is let go of: it is no longer tracked as leaving, and its run
## on out of view is not begun over and over.
func test_a_figure_sent_away_that_falls_is_dropped_from_those_leaving() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	(main.get_node(^"Chapter_quarter") as ChapterScript).enabled = false
	var runner := main.get_node(^"SceneRunner") as SceneRunner
	_look_at_all_from((main.room.find_child("Mark_BoyRuns") as Node3D).global_position)
	var boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
	runner.leave("EnemySpawnBoy", "Mark_BoyRuns")
	assert_true(runner.is_leaving(boy), "sent away")
	boy.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	assert_false(runner.is_leaving(boy), "fallen, he is no longer tracked")
	assert_false(runner.is_running_on(boy), "nor run on")


## A figure sent away that can never get out of view (a camera that sees all) is run on three times and
## then given up on: hidden and removed, not run on for ever.
func test_a_figure_sent_away_that_cannot_get_out_of_view_is_given_up_on() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	(main.get_node(^"Chapter_quarter") as ChapterScript).enabled = false
	var runner := main.get_node(^"SceneRunner") as SceneRunner
	_look_at_all_from((main.room.find_child("Mark_BoyRuns") as Node3D).global_position)
	var boy: Unit = _encounter().enemy_named(&"EnemySpawnBoy")
	runner.leave("EnemySpawnBoy", "Mark_BoyRuns")
	var id: int = boy.get_instance_id()
	var tries: Array[int] = [0]
	var removed := func() -> bool:
		var left := instance_from_id(id) as Unit
		if left != null:
			tries[0] = maxi(tries[0], runner.run_ons_failed(left))
		return left == null or not left.is_inside_tree()
	await wait_until(removed, 120.0)
	assert_true(removed.call(), "removed after the tries")
	assert_eq(tries[0], SceneRunner.RUN_ON_TRIES - 1, "run on again until the last try")


## Elena walked out where no place is out of view (a camera that sees all): after the time such a walk
## needs she is hidden, not left drawn beyond her mark.
func test_a_walk_out_that_cannot_get_out_of_view_ends_with_the_figure_hidden() -> void:
	main = Story.boot(self, _at_the_gate())
	(main.get_node(^"Chapter_quarter") as ChapterScript).enabled = false
	await wait_physics_frames(3)
	await VaultFight.settle(self, main)
	var gate := main.room.find_child("Mark_Gate") as Node3D
	main.player.global_position = gate.global_position + Vector3(0.0, 0.0, 1.5)
	main.followers()[0].global_position = gate.global_position
	_look_at_all_from((main.room.find_child("Mark_ElenaGone") as Node3D).global_position)
	var out := Marker3D.new()
	out.name = &"Mark_Out"
	main.room.add_child(out)
	out.global_position = (main.room.find_child("Mark_ElenaGone") as Node3D).global_position
	main.talk(load("res://tests/fixtures/test_scene.dialogue"), "walk_out")
	await wait_physics_frames(2)
	main.dialogue.advance()
	await wait_until(func() -> bool: return main.state.has_flag(&"walked_out"), 60.0)
	assert_true(main.state.has_flag(&"walked_out"), "the walk out ended")
	var elena: Follower = main.followers()[0]
	assert_false((elena.get_node("Visual") as Node3D).visible, "she is not left drawn")
	main.dialogue.advance()
	await wait_physics_frames(3)


## Elena walked out through the arch with the camera turned so the mark beyond it is in view, on a wide
## window: she goes on until out of view and is no longer drawn, so no later turn shows her standing
## there; at two turns.
func test_with_the_camera_turned_elena_walks_out_of_view_and_is_gone() -> void:
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1920, 800)
	for turn_degrees: float in [45.0, 270.0]:
		main = Story.boot(self, _at_the_gate())
		# Only the walk out: the night's own moments (the gate's conversation) stay away.
		(main.get_node(^"Chapter_quarter") as ChapterScript).enabled = false
		await wait_physics_frames(3)
		await VaultFight.settle(self, main)
		var gate := main.room.find_child("Mark_Gate") as Node3D
		main.player.global_position = gate.global_position + Vector3(0.0, 0.0, 1.5)
		main.followers()[0].global_position = gate.global_position
		main.rig.rotation.y = deg_to_rad(turn_degrees)
		main.rig.snap_to_target()
		await wait_physics_frames(2)
		var runner := main.get_node(^"SceneRunner") as SceneRunner
		var out := Marker3D.new()
		out.name = &"Mark_Out"
		main.room.add_child(out)
		out.global_position = (main.room.find_child("Mark_ElenaGone") as Node3D).global_position
		assert_true(runner.in_view(out.global_position), "the mark beyond the arch is in view at %s°" % turn_degrees)
		main.talk(load("res://tests/fixtures/test_scene.dialogue"), "walk_out")
		await wait_physics_frames(2)
		main.dialogue.advance()
		await wait_until(func() -> bool: return main.state.has_flag(&"walked_out"), 20.0)
		assert_true(main.state.has_flag(&"walked_out"), "the walk out ended at %s°" % turn_degrees)
		var elena: Follower = main.followers()[0]
		assert_false(runner.in_view(elena.global_position), "out of view at %s°" % turn_degrees)
		assert_false((elena.get_node("Visual") as Node3D).visible, "no longer drawn at %s°" % turn_degrees)
		main.dialogue.advance()
		await wait_physics_frames(3)
		Story.finish(main)
		main.process_mode = Node.PROCESS_MODE_DISABLED
		main.queue_free()
		await wait_process_frames(2)
