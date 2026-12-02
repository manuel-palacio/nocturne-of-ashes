# tests/story/test_way_down.gd
extends GutTest
## The way down from the first hall, and the closing card's place: the vault's west door is the retreat
## to the haven while its fight is on and the stair down once it is cleared; the card belongs to the
## room the story rests in (`Room.story_rests`, after its `Room.rests_after` flag), not to the vault by
## name; the stair up from below goes back to the haven; and the Fragua's script owns the rooms below.

const TALK: Resource = preload("res://tests/fixtures/test_place_lines.dialogue")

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


func test_from_below_the_stair_up_leads_back_to_the_haven() -> void:
	var state: GameState = PageBoot.haven_finished()
	state.set_flag(&"vault_cleared")
	state.room = &"flooded_gallery"
	state.entry = &"from_vault"
	main = Story.boot(self, state)
	await wait_physics_frames(3)
	main.hud.hide_closing()
	await wait_physics_frames(2)
	_door("StairUp").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"haven")
	_door("StairDoor").use(main.player)
	await wait_physics_frames(4)
	assert_eq(main.room.room_id, &"vault", "and down again")
	assert_true(main.is_cleared())


func test_the_card_is_a_property_of_one_room_the_last_built() -> void:
	var resting: Array[StringName] = []
	for room_id: StringName in Main.ROOMS:
		var room: Room = (Main.ROOMS[room_id] as PackedScene).instantiate()
		if room.story_rests:
			resting.append(room_id)
		room.free()
	assert_eq(resting, [&"flooded_gallery"] as Array[StringName], "the stand-in below the first hall, for now")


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
