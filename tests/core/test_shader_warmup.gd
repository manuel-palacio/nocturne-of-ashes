# tests/core/test_shader_warmup.gd
extends GutTest
## The rooms are drawn off screen behind the title, a few kinds of thing a frame, and nothing of them
## is left once the game starts.

const GAME := preload("res://scenes/game.tscn")
const HAVEN := preload("res://scenes/rooms/forge_haven.tscn")
const VAULT := preload("res://scenes/rooms/vault_room.tscn")

var main: Main


func before_each() -> void:
	Main.forget_loaded_rooms()


func after_each() -> void:
	if main != null:
		Story.finish(main)
	main = null


## What the off-screen view shows now: its room, whether it has a world of its own, its rings beside
## the room, and how many of the room's drawn things and shadows are showing; "" for no view.
func _describe(warmup: ShaderWarmup) -> String:
	var view: SubViewport = warmup.view()
	if view == null:
		return ""
	var room := view.get_child(0) as Room
	var showing: int = room.find_children("*", "GeometryInstance3D", true, false).filter(
			func(node: Node) -> bool: return (node as GeometryInstance3D).visible).size()
	var shadows: int = room.find_children("*", "Light3D", true, false).filter(
			func(node: Node) -> bool: return (node as Light3D).shadow_enabled).size()
	var rings: int = view.get_children().filter(func(node: Node) -> bool: return node is FloorRing).size()
	return "%s own=%s rings=%d showing=%s shadows=%d" % [room.room_id, view.own_world_3d, rings,
			"none" if showing == 0 else "some", shadows]


func test_each_room_is_shown_a_kind_at_a_time_in_its_own_world_then_freed() -> void:
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	watch_signals(warmup)
	warmup.start([HAVEN, VAULT])
	assert_true(warmup.is_warming())
	assert_null(warmup.view(), "the title is drawn first")
	# Frame by frame, what the last frame drew: the tree's `process_frame` comes before any node's
	# `_process`.
	var frames: Array[String] = []
	var record := func() -> void:
		var now: String = _describe(warmup)
		if now != "":
			frames.append(now)
	get_tree().process_frame.connect(record)
	await wait_until(func() -> bool: return not warmup.is_warming(), 3.0)
	get_tree().process_frame.disconnect(record)
	var haven: Array[String] = frames.filter(func(line: String) -> bool: return line.begins_with("haven"))
	var vault: Array[String] = frames.filter(func(line: String) -> bool: return line.begins_with("vault"))
	assert_eq(haven.size(), 6, "the haven over six frames: %s" % [haven])
	assert_eq(vault.size(), 6, "the vault over six frames: %s" % [vault])
	assert_eq(frames.size(), 12, "nothing else drawn")
	assert_eq(haven.front(), "haven own=true rings=1 showing=none shadows=0", "first only the ring")
	assert_eq(haven.back(), "haven own=true rings=1 showing=some shadows=1", "at last all of it")
	assert_eq(vault.front(), "vault own=true rings=1 showing=none shadows=0")
	assert_eq(vault.back(), "vault own=true rings=1 showing=some shadows=2")
	assert_false(warmup.is_warming())
	assert_signal_emit_count(warmup, "finished", 1)
	assert_signal_emit_count(warmup, "ended", 1, "ended, by finishing")
	assert_null(warmup.view())
	assert_eq(warmup.get_child_count(), 0)


## The people who will be drawn in a room are drawn there in its warm-up, under its own lights (the hall's
## shaft is the only spot light of the game, whose light on a figure is a program of its own): the party
## and one of each kind its markers put on its floor, standing in its middle, at the people's step.
func test_a_room_is_warmed_with_the_party_and_its_kinds_standing_in_its_light() -> void:
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	warmup.start([load("res://scenes/rooms/hall_of_locks.tscn")])
	var dresses: Array[String] = []
	var shown_at_people_step: Array[bool] = []
	var record := func() -> void:
		var view: SubViewport = warmup.view()
		if view == null:
			return
		for figure: Node in view.get_child(0).find_children("*", "UnitVisual", true, false):
			var dress: String = (figure as UnitVisual).dress.resource_path.get_file().get_basename()
			if not dresses.has(dress):
				dresses.append(dress)
	get_tree().process_frame.connect(record)
	await wait_until(func() -> bool: return not warmup.is_warming(), 3.0)
	get_tree().process_frame.disconnect(record)
	dresses.sort()
	assert_eq(dresses, ["alvar", "captain", "crusader", "elena", "gonzalo", "warden", "zahra"] as Array[String],
			"the party, the hall's captain, men-at-arms and wardens, and Elena in its last door")


## A room whose scenes raise dust (it names dust sources, `Dust_*`: the first lock's collapse) has a puff
## of it drawn in its warm-up, emitting, at the air step, under its own lights: its first sight in
## Firefox held the collapse's frames under 30 a second. A room with none has no puff.
func test_a_room_that_raises_dust_is_warmed_with_a_puff_of_it() -> void:
	for case: Array in [["res://scenes/rooms/first_lock.tscn", true], ["res://scenes/rooms/hall_of_locks.tscn", false]]:
		var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
		warmup.start([load(case[0])])
		var seen: Dictionary = {"puffs": 0, "drawn": false}
		var record := func() -> void:
			var view: SubViewport = warmup.view()
			if view == null:
				return
			var puffs: Array[Node] = view.get_child(0).find_children("*", "DustPuff", true, false)
			seen.puffs = maxi(int(seen.puffs), puffs.size())
			for puff: Node in puffs:
				if (puff as DustPuff).visible and (puff as DustPuff).emitting:
					seen.drawn = true
		get_tree().process_frame.connect(record)
		await wait_until(func() -> bool: return not warmup.is_warming(), 3.0)
		get_tree().process_frame.disconnect(record)
		if case[1]:
			assert_eq(seen.puffs, 1, "%s: a puff of its dust" % case[0])
			assert_true(seen.drawn, "%s: drawn, emitting" % case[0])
		else:
			assert_eq(seen.puffs, 0, "%s: no dust, no puff" % case[0])


## What a room hides until a scene's moment (the first lock's cracked kerb stones, its open casket) is
## drawn in its warm-up too, in its place under its lights: its first sight held a frame in Firefox
## as the second kerb cracked.
func test_what_a_room_shows_only_at_a_moment_is_drawn_in_its_warm_up() -> void:
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	warmup.start([load("res://scenes/rooms/first_lock.tscn")])
	var drawn: Dictionary = {}
	var record := func() -> void:
		var view: SubViewport = warmup.view()
		if view == null:
			return
		for name: String in ["Kerb4Cracked", "Kerb8Cracked", "CasketOpen"]:
			var node := view.get_child(0).find_child(name, true, false) as Node3D
			if node == null:
				continue
			for mesh: Node in node.find_children("*", "GeometryInstance3D", true, false):
				if (mesh as GeometryInstance3D).is_visible_in_tree():
					drawn[name] = true
	get_tree().process_frame.connect(record)
	await wait_until(func() -> bool: return not warmup.is_warming(), 3.0)
	get_tree().process_frame.disconnect(record)
	assert_eq(drawn.keys().size(), 3, "drawn: %s" % [drawn.keys()])


func test_stop_frees_the_room_being_drawn() -> void:
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	warmup.start([HAVEN, VAULT])
	await wait_until(func() -> bool: return warmup.view() != null, 2.0)
	assert_not_null(warmup.view())
	watch_signals(warmup)
	warmup.stop()
	assert_signal_not_emitted(warmup, "finished")
	assert_signal_emit_count(warmup, "ended", 1, "ended, by the stop")
	warmup.stop()
	assert_signal_emit_count(warmup, "ended", 1, "a stop with nothing warming ends nothing")
	assert_false(warmup.is_warming())
	assert_null(warmup.view())
	assert_eq(warmup.get_child_count(), 0)
	await wait_process_frames(3)
	assert_null(warmup.view(), "nothing more is drawn")


## A New game pressed before the warm-up is over does not stop it: the street is the game's to draw
## now, and the rooms still to come are warmed while the world is held (the opening card, a
## conversation, a pause), never while the player has control; nothing of them can be used meanwhile.
func test_a_new_game_keeps_warming_the_other_rooms_while_the_world_is_held() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_warmup_%d.json" % randi()
	main.store.clear()
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var title := main.find_child("TitleScreen") as TitleScreen
	assert_true(warmup.is_warming(), "warming behind the title")
	assert_true(title.is_preparing_shown(), "the title says so")
	var drawn: Array[StringName] = []
	var drawn_free: Array[StringName] = []
	warmup.stepped.connect(func(_done: int, _total: int) -> void:
		var view: SubViewport = warmup.view()
		if view == null:
			return
		var id: StringName = (view.get_child(0) as Room).room_id
		if drawn.is_empty() or drawn.back() != id:
			drawn.append(id)
		if not main.find_child("WorldHold").is_held():
			drawn_free.append(id))
	title.new_game_chosen.emit()
	await wait_physics_frames(2)
	assert_eq(main.room.room_id, &"quarter_street", "a new game begins in the burning quarter")
	assert_false(title.is_preparing_shown(), "the title's line is gone with the title")
	assert_true(main.hud.is_story_card_open(), "the opening card is up")
	await wait_until(func() -> bool: return not warmup.is_warming(), 5.0)
	assert_false(warmup.is_warming(), "the rest are warmed while the card is up")
	assert_true(main.hud.is_story_card_open(), "before it is dismissed")
	assert_eq(drawn, [&"gate_way", &"haven", &"vault", &"flooded_gallery", &"hall_of_locks", &"first_lock"] as Array[StringName],
			"all but the street the game draws")
	assert_eq(drawn_free, [] as Array[StringName], "nothing drawn while the player has control")
	assert_null(warmup.view())


## While the player has control the warm-up waits, drawing nothing; it goes on once the world is held.
func test_the_warm_up_waits_while_the_player_has_control() -> void:
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	var held: Array[bool] = [false]
	warmup.start([HAVEN])
	warmup.only_while = func() -> bool: return held[0]
	await wait_process_frames(ShaderWarmup.TITLE_FRAMES + 10)
	assert_true(warmup.is_warming())
	assert_null(warmup.view(), "nothing drawn while not held")
	held[0] = true
	await wait_until(func() -> bool: return not warmup.is_warming(), 3.0)
	assert_false(warmup.is_warming(), "done once held")


## A warm-up room's doors and people take no part in the game: none is among the interactables.
func test_a_warm_up_rooms_doors_and_people_are_not_the_games() -> void:
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	warmup.start([HAVEN])
	await wait_until(func() -> bool: return warmup.view() != null, 2.0)
	var theirs: Array[Node] = warmup.view().find_children("*", "Interactable", true, false)
	assert_gt(theirs.size(), 0, "the haven has people and doors")
	for node: Node in theirs:
		assert_false(node.is_in_group(&"interactables"), "%s is not the game's" % node.name)


## Behind the title the street a new game begins in is warmed first, so a New game pressed early finds
## it ready soonest; then the way to the gate, the Fragua and the vault.
func test_the_title_warms_the_street_first_then_the_others_the_rooms_below_last() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_warmup_%d.json" % randi()
	main.store.clear()
	main.opening_enabled = false
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var order: Array[StringName] = []
	warmup.stepped.connect(func(_done: int, _total: int) -> void:
		var view: SubViewport = warmup.view()
		if view != null:
			var id: StringName = (view.get_child(0) as Room).room_id
			if order.is_empty() or order.back() != id:
				order.append(id))
	await wait_until(func() -> bool: return not warmup.is_warming(), 8.0)
	assert_eq(order, [&"quarter_street", &"gate_way", &"haven", &"vault", &"flooded_gallery", &"hall_of_locks", &"first_lock"] as Array[StringName])


## The rooms below the first hall are given by path and loaded only when the warm-up reaches them (or
## the party enters one): nothing of them is loaded while the title first answers.
func test_the_rooms_below_load_only_when_the_warm_up_reaches_them() -> void:
	for room_id: StringName in [&"flooded_gallery", &"hall_of_locks", &"first_lock"]:
		assert_true(Main.ROOMS[room_id] is String, "%s by path" % room_id)
	for room_id: StringName in [&"quarter_street", &"gate_way", &"haven", &"vault"]:
		assert_true(Main.ROOMS[room_id] is PackedScene, "%s with the game" % room_id)
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_warmup_%d.json" % randi()
	main.store.clear()
	main.opening_enabled = false
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	await wait_process_frames(2)
	for path: String in [Main.ROOMS[&"flooded_gallery"], Main.ROOMS[&"hall_of_locks"], Main.ROOMS[&"first_lock"]]:
		assert_false(ResourceLoader.has_cached(path), "%s not loaded while the title answers" % path)
		assert_true(warmup._waiting.has(path), "waiting, as a path")


## The warm-up loads the kinds a room puts on its floor as it draws the room, so the first spawn
## loads nothing.
func test_the_warm_up_loads_a_rooms_kinds_before_their_first_spawn() -> void:
	Encounter._loaded_kinds.erase(&"crossbowman")
	assert_false(Encounter.is_kind_loaded(&"crossbowman"))
	var warmup: ShaderWarmup = add_child_autofree(ShaderWarmup.new())
	warmup.start([CaveBench.scene(func(bench: Room) -> void:
			bench.spawn_kinds = {&"EnemySpawnArcher1": &"crossbowman"})])
	await wait_until(func() -> bool: return not warmup.is_warming(), 5.0)
	assert_true(Encounter.is_kind_loaded(&"crossbowman"), "loaded by the warm-up")


func test_the_title_says_the_rooms_are_being_prepared_until_they_are_and_its_buttons_work() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_warmup_%d.json" % randi()
	main.store.clear()
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var title := main.find_child("TitleScreen") as TitleScreen
	var line := title.find_child("PreparingLabel") as Label
	assert_eq(line.text, "Preparing Toledo…")
	assert_true(line.visible)
	assert_false((title.find_child("NewGameButton") as Button).disabled, "New game works meanwhile")
	await wait_until(func() -> bool: return not warmup.is_warming(), 3.0)
	assert_false(line.visible, "gone once the rooms are ready")
	assert_true(title.is_open(), "the title stays")


func test_without_the_title_nothing_is_warmed() -> void:
	main = add_child_autofree(preload("res://scenes/main.tscn").instantiate())
	await wait_physics_frames(2)
	assert_false((main.find_child("ShaderWarmup") as ShaderWarmup).is_warming())


## A room below that the warm-up drew stays loaded: entering it later loads nothing at the door.
func test_a_warmed_room_below_stays_loaded_for_its_door() -> void:
	main = GAME.instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_warmup_%d.json" % randi()
	main.store.clear()
	main.opening_enabled = false
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	await wait_until(func() -> bool: return not warmup.is_warming(), 8.0)
	await wait_process_frames(3)
	for room_id: StringName in [&"flooded_gallery", &"hall_of_locks", &"first_lock"]:
		var path: String = Main.ROOMS[room_id]
		assert_true(ResourceLoader.has_cached(path), "%s kept after the warm-up drew it" % room_id)
		assert_true(Main.has_loaded_room(room_id), "%s kept by the game" % room_id)


## Continue pressed at once, before the warm-up has drawn the save's room: that room is drawn next,
## the title stays up saying the rooms are being prepared, and the game enters the room only once it
## has been drawn whole; the other rooms are left to follow behind the game as before.
func test_a_continue_at_once_warms_the_saves_room_first_and_enters_it_warm() -> void:
	var saved: GameState = CaveWay.below(&"flooded_gallery")
	var store := SaveStore.new()
	store.path = "user://test_warmup_%d.json" % randi()
	store.clear()
	store.save(saved)
	main = GAME.instantiate()
	main.store = store
	main.opening_enabled = false
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var title := main.find_child("TitleScreen") as TitleScreen
	var order: Array[StringName] = []
	var gallery_steps: Array[int] = [0]
	var entered_after: Array[int] = [-1]
	warmup.stepped.connect(func(_done: int, _total: int) -> void:
		var view: SubViewport = warmup.view()
		if view == null:
			return
		var id: StringName = (view.get_child(0) as Room).room_id
		if order.is_empty() or order.back() != id:
			order.append(id)
		if id == &"flooded_gallery":
			gallery_steps[0] += 1)
	main.room_started.connect(func() -> void: entered_after[0] = gallery_steps[0], CONNECT_ONE_SHOT)
	title.continue_chosen.emit()
	await wait_process_frames(2)
	assert_true(title.is_open(), "the title stays up while the save's room is drawn")
	assert_true(title.is_preparing_shown(), "saying the rooms are being prepared")
	await wait_until(func() -> bool: return main.room != null, 10.0)
	assert_eq(main.room.room_id, &"flooded_gallery", "continued into the gallery")
	assert_eq(entered_after[0], ShaderWarmup.STEPS_PER_ROOM, "entered once the gallery was drawn whole")
	assert_lte(order.find(&"flooded_gallery"), 1, "the gallery drawn first, or second after the room begun before")
	assert_false(title.is_open())
	assert_true(warmup.is_warming(), "the other rooms are still to come, behind the game")
	store.clear()


## A new game begun while Continue waits for its room is never thrown back to the old save once the
## warm-up draws that room.
func test_a_new_game_while_continue_waits_is_not_reloaded_by_the_warm_up() -> void:
	var store := SaveStore.new()
	store.path = "user://test_warmup_%d.json" % randi()
	store.clear()
	store.save(CaveWay.below(&"flooded_gallery"))
	main = GAME.instantiate()
	main.store = store
	main.opening_enabled = false
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var title := main.find_child("TitleScreen") as TitleScreen
	title.continue_chosen.emit()
	await wait_process_frames(2)
	assert_null(main.room, "Continue waits for the gallery")
	main.new_game()
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"quarter_street", "a new game begun")
	var reloads: Array[int] = [0]
	main.room_started.connect(func() -> void: reloads[0] += 1)
	await wait_until(func() -> bool: return not warmup.is_cold(Main.ROOMS[&"flooded_gallery"]), 10.0)
	await wait_process_frames(5)
	assert_eq(main.room.room_id, &"quarter_street", "not thrown back to the old save")
	assert_eq(reloads[0], 0, "nothing reloaded once the warm-up drew the gallery")
	store.clear()


## A returning player's commonest way: Continue into the hall at the last door and click through the
## door's talk at once. The first lock is drawn next while the door's moment holds the world; entered
## before its turn all the same, it is warmed behind the game during the talk at the well (dropped, its
## dust and cracked stones would be drawn first at the collapse). Never while the player has control.
func test_the_first_lock_is_warmed_in_the_talks_when_clicked_through_from_the_hall() -> void:
	var store := SaveStore.new()
	store.path = "user://test_warmup_%d.json" % randi()
	store.clear()
	store.save(PageBoot.at_the_last_door())
	main = GAME.instantiate()
	main.store = store
	main.opening_enabled = false
	add_child_autofree(main)
	var warmup := main.find_child("ShaderWarmup") as ShaderWarmup
	var title := main.find_child("TitleScreen") as TitleScreen
	var lock: Variant = Main.ROOMS[&"first_lock"]
	var drawn_free: Array[StringName] = []
	var lock_steps: Array[int] = [0]
	warmup.stepped.connect(func(_done: int, _total: int) -> void:
		var view: SubViewport = warmup.view()
		if view == null:
			return
		var id: StringName = (view.get_child(0) as Room).room_id
		if id == &"first_lock":
			lock_steps[0] += 1
		if not main.find_child("WorldHold").is_held():
			drawn_free.append(id))
	title.continue_chosen.emit()
	await wait_until(func() -> bool: return main.room != null and main.is_talking(), 20.0)
	assert_eq(main.room.room_id, &"hall_of_locks", "Continue into the hall, the door's moment on")
	assert_eq(warmup._waiting.front() if not warmup._waiting.is_empty() else null, lock, "the first lock next")
	# Clicked through at once: every line gone on from the frame it shows.
	await wait_until(func() -> bool:
		if main.is_talking():
			main.dialogue.advance()
		return main.room.room_id == &"first_lock" and main.state.has_flag(LastLock.WELL_SPOKEN) and not main.is_talking(), 60.0)
	assert_true(main.state.has_flag(LastLock.WELL_SPOKEN), "through the well's talk")
	assert_false(warmup.is_cold(lock), "the first lock warmed by then")
	assert_eq(lock_steps[0], ShaderWarmup.STEPS_PER_ROOM, "drawn whole, once")
	assert_eq(drawn_free, [] as Array[StringName], "nothing drawn while the player has control")
	store.clear()


## A room entered before its turn that shows nothing later is dropped from the warm-up, as before: the
## game draws it.
func test_a_room_with_nothing_shown_later_is_dropped_when_entered() -> void:
	for case: Array in [[&"first_lock", true], [&"vault", false], [&"hall_of_locks", false]]:
		var room: Node = Main.room_scene(case[0]).instantiate()
		assert_eq(ShaderWarmup.shows_later(room), case[1], String(case[0]))
		room.free()
