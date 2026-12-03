# tests/story/test_way_down.gd
extends GutTest
## The way down from the first hall, and the closing card's place: the vault's west door is the retreat
## to the haven while its fight is on and the stair down once it is cleared; the card belongs to the
## room the story rests in (`Room.story_rests`, after its `Room.rests_after` flag), not to the vault by
## name: the hall of the locks, once the wardens its wheels wake are down and the voice behind its last
## door has been heard; the stair up from below goes back to the haven; and the Fragua's script owns
## the rooms below.

const TALK: Resource = preload("res://tests/fixtures/test_place_lines.dialogue")

const STAIR_SHUT: String = "Not with the hall's guard at your back."

var main: Main


func after_each() -> void:
	Story.finish(main)
	main = null


func _door(node_name: String) -> Door:
	return main.room.find_child(node_name) as Door


func test_the_west_door_is_the_retreat_until_the_hall_is_cleared() -> void:
	main = Story.boot(self, PageBoot.haven_finished())
	await wait_physics_frames(3)
	assert_eq(_door("WestDoor").destination(main.state), [&"haven", &"from_vault"] as Array[StringName])
	assert_eq(_door("WestDoor").shown_name(), "The west door")
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	assert_eq(_door("WestDoor").destination(main.state), [&"flooded_gallery", &"from_vault"] as Array[StringName])
	assert_eq(_door("WestDoor").shown_name(), "The stair down")
	TranslationServer.set_locale("es")
	assert_eq(FightMarks._use_text(_door("WestDoor")), "La escalera de bajada — usar")
	TranslationServer.set_locale("en")
	# The HUD rebuilt for each language frees its old panels at the end of the frame.
	await wait_process_frames(2)


## From below, the stair up leads to the first hall, arriving by its west door; from there the stair
## up goes on to the Fragua, and the Fragua's stair down comes back to the first hall, still quiet.
func test_from_below_the_stair_up_leads_to_the_first_hall_and_on_to_the_fragua() -> void:
	var state: GameState = CaveWay.below(&"flooded_gallery")
	state.entry = &"from_vault"
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	assert_eq(_door("StairUp").destination(main.state), [&"vault", &"from_below"] as Array[StringName])
	_door("StairUp").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.state.entry, &"from_below")
	assert_true(main.is_cleared(), "the first hall is quiet")
	var west: Vector3 = _door("WestDoor").global_position
	assert_lt(main.player.global_position.distance_to(west), 3.0, "arriving by its west door")
	assert_eq(_door("StairUp").destination(main.state), [&"haven", &"from_vault"] as Array[StringName])
	_door("StairUp").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"haven")
	_door("StairDoor").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"vault", "and down again")
	assert_true(main.is_cleared())
	_door("WestDoor").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"flooded_gallery", "and on down")


## Nobody arrives in a room mid-fight where they could not be before: below a first hall whose fight is
## still on (an old save's state), the stair up leads past it to the Fragua.
func test_below_an_unquiet_first_hall_the_stair_up_leads_to_the_fragua() -> void:
	var store := SaveStore.new()
	store.path = "user://test_way_down_mid_%d.json" % randi()
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string(FileAccess.get_file_as_string("res://tests/fixtures/saves/vault_end/mid_vault.json"))
	file.close()
	var state: GameState = store.load_state()
	store.clear()
	assert_false(state.has_flag(&"vault_cleared"))
	state.room = &"flooded_gallery"
	state.entry = &"from_vault"
	CaveWay.quiet(state)
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	_door("StairUp").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"haven", "not into the first hall's fight")


## The story rests in no room now: the hall of the locks rested at its last door until it opened; the
## story's first part ends on the closing screen (`Main.end_story()`), not on a resting card.
func test_no_room_of_the_story_rests_now() -> void:
	var resting: Array[StringName] = []
	for room_id: StringName in Main.ROOMS:
		var room: Room = Main.room_scene(room_id).instantiate()
		if room.story_rests:
			resting.append(room_id)
		room.free()
	assert_eq(resting, [] as Array[StringName], "the last door opens: nowhere rests")


func _in_the_hall(state: GameState) -> void:
	state.set_flag(&"vault_cleared")
	state.room = &"hall_of_locks"
	state.entry = &"from_gallery"
	main = Story.boot(self, state)
	await wait_physics_frames(4)


## Opening the wheels wakes the wardens standing in their niches, once the opening is heard; with them
## down, Gonzalo's word and the door's moment, the last door opens from within and the party goes through.
func test_the_wheels_wake_the_wardens_and_with_them_down_the_door_opens() -> void:
	await _in_the_hall(CaveWay.quiet(PageBoot.haven_finished()))
	var encounter := main.find_child("Encounter") as Encounter
	var wardens: Array[Unit] = []
	for marker: StringName in CaveDescent.WARDENS:
		wardens.append(encounter.enemy_named(marker))
		assert_true(encounter.is_staged(encounter.enemy_named(marker)), "%s stands as a statue" % marker)
	await CaveWay.fell_the_awake(self, main)
	assert_true(main.is_cleared(), "quiet, the wardens standing as statues (a later fight of the room)")
	assert_false(main.is_closing_open(), "not before the lock is open")
	var lock := main.room.get_node("Wheels") as WheelLock
	await CaveWay.open_the_lock(self, main)
	assert_true(lock.is_open())
	assert_true(main.state.has_flag(CaveDescent.WARDENS_WOKEN), "the opening heard")
	for warden: Unit in wardens:
		assert_false(encounter.is_staged(warden), "the wheels woke %s" % warden.name)
	main.player.health_floor = 1
	var map: RID = main.get_world_3d().navigation_map
	await wait_seconds(3.0)
	for warden: Unit in wardens:
		var on_floor: Vector3 = NavigationServer3D.map_get_closest_point(map, warden.global_position)
		var off: float = Vector2(on_floor.x - warden.global_position.x, on_floor.z - warden.global_position.z).length()
		assert_lt(off, 0.3, "%s stepped out of his niche onto the floor" % warden.name)
	await CaveWay.fell_the_awake(self, main)
	await wait_process_frames(3)
	assert_true(main.is_cleared())
	assert_false(main.is_closing_open(), "not before the voice behind the door")
	main.player.global_position = (main.room.find_child("Mark_Door") as Node3D).global_position
	await CaveWay.talk_through(self, main)
	await wait_process_frames(3)
	assert_true(main.state.has_flag(CaveDescent.GONZALO_SPOKE))
	assert_true(main.state.has_flag(CaveDescent.DOOR_HEARD))
	assert_true(main.state.has_flag(CaveDescent.LAST_DOOR_OPEN), "the door opens from within")
	assert_eq(main.room.room_id, LastLock.FIRST_LOCK, "and the party goes through")
	assert_false(main.is_closing_open(), "the story does not rest there now")


## Coming back to a hall whose lock is open and its opening heard, its wardens are awake (until they
## fall).
func test_a_hall_entered_with_its_lock_open_has_its_wardens_awake() -> void:
	var state: GameState = CaveWay.quiet(PageBoot.haven_finished())
	for wheel_id: StringName in CaveWay.ORDER:
		state.set_flag(WheelLock.turned_flag(CaveWay.LOCK, wheel_id))
	state.set_flag(WheelLock.open_flag(CaveWay.LOCK))
	state.set_flag(CaveDescent.WARDENS_WOKEN)
	for marker: StringName in CaveDescent.WARDENS:
		state.set_flag(Encounter.woken_flag(CaveWay.HALL, marker))
	await _in_the_hall(state)
	var encounter := main.find_child("Encounter") as Encounter
	for marker: StringName in CaveDescent.WARDENS:
		assert_false(encounter.is_staged(encounter.enemy_named(marker)), "%s awake" % marker)


func test_a_room_rests_after_its_flag_set_by_a_conversation() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = CaveBench.ROOM_ID
	state.entry = &"start"
	main = Story.boot(self, state, false, {CaveBench.ROOM_ID: CaveBench.scene(func(bench: Room) -> void:
			bench.story_rests = true
			bench.rests_after = &"said_first"
			bench.rest_notice = "The vault is quiet. The story rests here, for now.")})
	await wait_physics_frames(3)
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	await wait_process_frames(3)
	assert_true(main.is_cleared())
	assert_false(main.is_closing_open(), "not before its flag")
	main.talk(TALK, "first")
	await wait_physics_frames(2)
	while main.is_talking():
		main.dialogue.advance()
		await wait_physics_frames(2)
	await wait_process_frames(3)
	assert_true(main.is_closing_open(), "the conversation that sets it lets the story rest")
	main.hud.hide_closing()
	await wait_physics_frames(2)
	assert_true(main.state.has_flag(Main.rest_shown_flag(CaveBench.ROOM_ID)))
	assert_eq(main.hud.notice(), "The vault is quiet. The story rests here, for now.")


func test_the_fraguas_script_owns_the_rooms_below() -> void:
	var script: ChapterScript = Chapters.script_for(Chapters.FRAGUA)
	assert_true(script is CaveDescent)
	assert_true(script.owns(&"flooded_gallery") and script.owns(&"hall_of_locks"))
	assert_false(script.owns(&"haven") or script.owns(&"vault"), "the haven and the vault play by themselves")
	script.free()


## The first hall's stair up to the Fragua opens only once its fight is won: until then the party
## leaves by the west door, the retreat, as always, and the stair says why it is shut.
func test_the_first_halls_stair_up_waits_for_the_hall_to_be_cleared() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.room = &"vault"
	state.entry = &"start"
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	assert_false(main.is_cleared(), "the hall's fight is on")
	var stair: Door = _door("StairUp")
	assert_true(stair.is_locked(main.state), "shut while the hall's guard stands")
	assert_eq(stair.locked_text, STAIR_SHUT)
	stair.use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"vault", "the party stays")
	assert_eq(main.hud._notice, STAIR_SHUT, "and is told why")
	assert_false(_door("WestDoor").is_locked(main.state), "the west door is the way out")
	TranslationServer.set_locale("es")
	assert_eq(tr(STAIR_SHUT), "No con la guardia de la sala a tu espalda.")
	TranslationServer.set_locale("en")
	# The HUD rebuilt for each language frees its old panels at the end of the frame.
	await wait_process_frames(2)
	main.state.set_flag(&"vault_cleared")
	assert_false(stair.is_locked(main.state), "open once the hall is won")
