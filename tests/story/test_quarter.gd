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


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)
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
	var watch := func(n: Night) -> void:
		if n.main.state.chapter == Chapters.QUARTER and not (n.main.state.mortal and n.main.player.mortal):
			mortal_lapses.append("%s at %.1f s" % [n.main.room.room_id, n.clock()])
	var night: Night = await _play_night({"boy": 0, "gate": 0}, watch)
	assert_eq(night.talked, ["opening", "boy", "meeting", "way_letter", "way_south", "gate", "fallen"] as Array[String])
	assert_eq(mortal_lapses, [] as Array[String], "mortal through the whole night")
	await _assert_at_the_fragua(8, [&"boy_spared", &"told_elena_to_run"] as Array[StringName],
			[&"boy_at_gate", &"boy_cut_down"] as Array[StringName])
	gut.p("the night in %.0f s of game time; fights %s" % [night.clock(), night.fights])


func test_sending_the_boy_to_the_gate_and_keeping_her_behind() -> void:
	var leaf_turn: Array[float] = []
	var watch := func(n: Night) -> void:
		if n.main.room.room_id == &"gate_way":
			var leaf := n.main.room.find_child("GateLeafEast", true, false) as Node3D
			leaf_turn.append(leaf.rotation_degrees.y)
	await _play_night({"boy": 1, "gate": 1}, watch)
	await _assert_at_the_fragua(8, [&"boy_spared", &"boy_at_gate"] as Array[StringName],
			[&"told_elena_to_run", &"boy_cut_down"] as Array[StringName])
	assert_almost_eq(leaf_turn[0], -60.0, 0.5, "the east leaf stands open")
	assert_almost_eq(leaf_turn[-1], -180.0, 0.5, "the boy pulled it shut after her")


func test_cutting_the_boy_down() -> void:
	await _play_night({"boy": 2, "gate": 0})
	await _assert_at_the_fragua(6, [&"boy_cut_down", &"told_elena_to_run"] as Array[StringName],
			[&"boy_spared", &"boy_at_gate"] as Array[StringName])


## The street, played to the boy's choice: he waits apart, unstruck, until it; cut down, he steps back
## out of the light and falls there, and no one strikes him.
func test_the_boy_is_never_struck_as_he_kneels() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	var boy: Unit = _encounter().enemy_named(&"EnemySpawn4")
	var blows: Array[Unit] = []
	boy.was_hit.connect(func(_amount: int, source: Unit) -> void: blows.append(source))
	var night := Night.new(main, {"boy": 2})
	var struck_as_he_kneels: Array[bool] = [false]
	night.each_step = func(n: Night) -> void:
		if n.main.player.attack_target() == boy:
			struck_as_he_kneels[0] = true
	await night.play(self, 200.0, func(n: Night) -> bool: return n.talked.has("boy") and not n.main.is_talking())
	assert_true(night.talked.has("boy"))
	assert_false(struck_as_he_kneels[0], "Álvar never went for him")
	assert_eq(blows, [null] as Array[Unit], "the one blow is the fall the scene gives him, from no one")
	assert_false(boy.is_alive())
	var falls: Vector3 = main.room.find_child("Mark_BoyFalls").global_position
	assert_lt(Arena.flat(boy.global_position, falls), SceneRunner.ARRIVED + 0.3, "he fell where he stepped back to")
	assert_gt(Arena.flat(boy.global_position, main.room.find_child("Mark_Boy").global_position), 1.5, "a step away from where he knelt")
	await wait_physics_frames(10)
	assert_true(main.is_cleared(), "the street is quiet")


func test_the_boy_let_go_runs_off_and_is_gone() -> void:
	await _boot(Night.beginning([&"night_begun"]))
	var night := Night.new(main, {"boy": 0})
	await night.play(self, 200.0, func(n: Night) -> bool: return n.talked.has("boy") and not n.main.is_talking())
	await wait_physics_frames(10)
	assert_null(_encounter().enemy_named(&"EnemySpawn4"), "out of the room's fight")
	assert_true(main.is_cleared(), "the street is quiet without him")
	var boys := func() -> int:
		return main.find_child("Units").get_children().filter(func(u: Node) -> bool: return u.name == "Boy").size()
	assert_eq(boys.call(), 1, "he runs off down the street, seen")
	await wait_until(func() -> bool: return boys.call() == 0, 10.0)
	assert_eq(boys.call(), 0, "gone once out of sight")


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
	assert_eq(lines, 4)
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
	var forged: Array[Unit] = [_encounter().enemy_named(&"EnemySpawn6"), _encounter().enemy_named(&"EnemySpawn7")]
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


## A reload at five points inside the ambush (its conversation's first line and its choice, the fight,
## the scene after it, its last line) comes back each time to the gate's conversation from its start,
## with what it set undone.
func test_a_reload_inside_the_ambush_returns_to_the_gate_conversation() -> void:
	await _boot(_at_the_gate())
	var first_line: String = "The gate is open, and nobody guards it."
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
	for index: int in Night.FIGHTS.size():
		if is_instance_valid(main):
			Story.finish(main)
			main.queue_free()
			await wait_physics_frames(2)
		var fight: Dictionary = Night.FIGHTS[index]
		await _boot(Night.beginning([&"night_begun"]) if fight["room"] == &"quarter_street" else Night.at_the_way())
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
		assert_eq(main.player.stats.health, main.player.stats.max_health,
				"%s: with the health he entered the room with, whole" % fight["name"])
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
	await night.play(self, 200.0, func(n: Night) -> bool: return n.fights.size() >= 2)
	assert_eq(shown.slice(0, 2), [&"move", &"pause"] as Array[StringName], "walk and strike, then the pause")
	assert_eq(texts.slice(0, 2), ["Click the ground to walk. Click a foe to strike.",
		"Space pauses: look, give an order, let it run."] as Array[String])
	for id: StringName in shown:
		assert_eq(shown.count(id), 1, "%s once" % id)
	assert_false(shown.has(&"door"), "no door hint for a mortal")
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
