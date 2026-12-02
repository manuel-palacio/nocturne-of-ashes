# tests/rooms/test_doors.gd
extends GutTest

var main: Main

func after_each() -> void:
	Story.finish(main)

func _boot(state: GameState = null) -> void:
	main = Story.boot(self, state)
	await wait_physics_frames(3)

func _door(node_name: String) -> Door:
	return main.room.find_child(node_name) as Door

func test_the_stair_is_barred_until_the_order_is_given() -> void:
	await _boot()
	_door("StairDoor").use(main.player)
	await wait_physics_frames(2)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.hud.notice(), "The stair is barred until Malakor says otherwise")

func test_with_the_order_the_stair_leads_to_the_vault() -> void:
	var state := GameState.fragua_beginning()
	state.set_flag(&"order_given")
	await _boot(state)
	main.player.order_interact(_door("StairDoor"))
	await wait_for_signal(main.room_started, 10.0)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.state.entry, &"from_haven")
	assert_eq(main.enemies_alive(), 6)
	assert_eq(main.store.load_state().room, &"vault")

## An enemy `metres` from Álvar, flat, in a fight already begun: it is attacking Zahra, its brain taken
## out so it stays where it is put.
func _fight_with_an_enemy_at(metres: float, state: GameState = GameState.skirmish()) -> Unit:
	await _boot_in_a_calm_vault(state)
	var enemy: Unit = main.enemies[0]
	enemy.global_position = main.player.global_position + Vector3(metres, 0, 0)
	enemy.order_attack(main.party[1])
	await wait_physics_frames(1)
	assert_true(main.fight_is_on(), "the fight is on")
	return enemy


func test_no_leaving_with_an_enemy_within_three_metres_of_alvar() -> void:
	var enemy: Unit = await _fight_with_an_enemy_at(2.0)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(2)
	assert_lt(Arena.flat(enemy.global_position, main.player.global_position), 3.0)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "Not while they are upon you")


func test_the_party_breaks_away_mid_fight_with_no_enemy_within_three_metres_of_alvar() -> void:
	await _fight_with_an_enemy_at(4.0)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	assert_eq(main.party.size(), 3, "the whole party goes through")


func test_the_distance_is_measured_to_alvar_whoever_is_selected() -> void:
	await _fight_with_an_enemy_at(4.0)
	var zahra: Unit = main.party[1]
	main.select(zahra)
	zahra.global_position = main.player.global_position + Vector3(5.0, 0, 0)
	main.enemies[0].global_position = zahra.global_position + Vector3(1.0, 0, 0)
	await wait_physics_frames(1)
	assert_gt(Arena.flat(main.enemies[0].global_position, main.player.global_position), 3.0)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven", "an enemy upon Zahra does not hold Álvar at the door")


func test_a_vault_left_mid_fight_has_its_guard_whole_again_and_says_so() -> void:
	await _fight_with_an_enemy_at(4.0, PageBoot.haven_finished())
	Arena.weaken(main.enemies[1], 0.5)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	_door("StairDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.enemies_alive(), 6)
	for enemy: Unit in main.enemies:
		assert_eq(enemy.stats.health, enemy.stats.max_health)
	assert_eq(main.hud.notice(), "The vault's guard has closed ranks again.")

func test_the_way_back_to_the_haven_arrives_on_the_stairs_side_clear_of_it() -> void:
	var state := GameState.skirmish()
	await _boot(state)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"haven")
	# Moved west of the stair so that, on arrival, nobody stands under the party panels.
	var from_stair: float = Arena.flat(main.player.global_position, _door("StairDoor").global_position)
	assert_lt(from_stair, 9.0)
	assert_gt(from_stair, 1.5, "far enough not to use the stair again")
	assert_gt(main.player.global_position.x, 0.0, "on the stair's side of the forge")

func test_the_last_lock_never_opens() -> void:
	var state := GameState.skirmish()
	await _boot(state)
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	await wait_physics_frames(3)
	_door("LastLock").use(main.player)
	await wait_physics_frames(2)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "The last lock does not yield from this side. The way on is the stair down.")

func test_only_alvar_opens_doors() -> void:
	var state := GameState.skirmish()
	await _boot(state)
	assert_false(_door("WestDoor").can_be_used_by(main.party[1]))
	_door("WestDoor").use(main.party[1])
	await wait_physics_frames(2)
	assert_eq(main.room.room_id, &"vault")

func test_a_notice_fades() -> void:
	await _boot()
	main.hud.show_notice("The stair is barred until Malakor says otherwise")
	assert_eq(main.hud.notice(), "The stair is barred until Malakor says otherwise")
	await wait_seconds(2.8)
	assert_eq(main.hud.notice(), "")

func test_every_door_stands_within_reach_of_the_navmesh() -> void:
	await _boot()
	for room_id: StringName in Main.ROOMS:
		main.enter_room(room_id)
		await wait_physics_frames(3)
		var map := main.get_world_3d().navigation_map
		for door: Node in main.room.find_children("*", "Door", true, false):
			var at: Vector3 = (door as Door).global_position
			var on_mesh: Vector3 = NavigationServer3D.map_get_closest_point(map, at)
			assert_lt(Arena.flat(at, on_mesh), (door as Door).reach - 0.3, "%s/%s" % [room_id, door.name])

func test_doors_do_nothing_in_the_skirmish() -> void:
	main = add_child_autofree(load("res://scenes/main.tscn").instantiate())
	await wait_physics_frames(3)
	# The first hint, shown on entering; the door must add nothing of its own.
	main.hud.hide_notice()
	(main.room.find_child("WestDoor") as Door).use(main.player)
	await wait_physics_frames(2)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "")

## The skirmish's state in the story, with the enemies' brains taken out, so no fight starts.
func _boot_in_a_calm_vault(state: GameState = GameState.skirmish()) -> void:
	await _boot(state)
	for enemy: Unit in main.enemies:
		var brain: Node = enemy.get_node("Brain")
		enemy.remove_child(brain)
		brain.free()

func test_no_leaving_while_alvar_is_in_the_fury() -> void:
	await _boot_in_a_calm_vault()
	main.player.stats.spend_blood(main.player.stats.blood - 5)
	assert_true(main.player.is_in_fury())
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "Not while they are upon you")

## A companion's brain takes a meal when its Blood runs low; a hurt player at the door must not be held
## for it: the door calls the companion off and the party goes through.
func test_a_door_calls_a_companion_off_a_walk_to_a_feed_and_the_party_goes_through() -> void:
	await _boot_in_a_calm_vault()
	var meal: Unit = main.enemies[0]
	var zahra: Unit = main.party[1]
	Arena.weaken(meal, zahra.feed_threshold * 0.5)
	zahra.order_feed(meal, Unit.Issuer.BRAIN)
	assert_eq(zahra.feed_target(), meal)
	# Zahra is freed with the room, so the call-off is noted as it happens.
	var called_off: Array[bool] = [false]
	zahra.feed_broken.connect(func() -> void: called_off[0] = true)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_true(called_off[0], "called off")
	assert_eq(main.room.room_id, &"haven")


func test_a_door_calls_a_feeding_companion_off_and_the_party_goes_through() -> void:
	await _boot_in_a_calm_vault()
	var meal: Unit = main.enemies[0]
	var zahra: Unit = main.party[1]
	Arena.weaken(meal, zahra.feed_threshold * 0.5)
	meal.global_position = zahra.global_position + Vector3(1.2, 0, 0)
	zahra.order_feed(meal, Unit.Issuer.BRAIN)
	await wait_until(func() -> bool: return zahra.is_feeding(), 3.0)
	assert_true(zahra.is_feeding())
	# Álvar stands clear of the meal, so nothing is upon him.
	main.player.global_position = zahra.global_position + Vector3(0, 0, -4.5)
	await wait_physics_frames(1)
	assert_gt(Arena.flat(meal.global_position, main.player.global_position), Travel.BREAK_AWAY, "the meal is not upon Álvar")
	var called_off: Array[bool] = [false]
	zahra.feed_broken.connect(func() -> void: called_off[0] = true)
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_true(called_off[0], "called off")
	assert_eq(main.room.room_id, &"haven")


func test_no_leaving_while_alvar_himself_feeds() -> void:
	await _boot_in_a_calm_vault()
	var meal: Unit = main.enemies[0]
	Arena.weaken(meal, main.player.feed_threshold * 0.5)
	meal.global_position = main.player.global_position + Vector3(0, 0, -1.2)
	main.player.order_feed(meal)
	await wait_until(func() -> bool: return main.player.is_feeding(), 3.0)
	assert_true(main.player.is_feeding())
	# The drinking holds on wherever the meal stands; set 5 m off, only his feeding can refuse.
	meal.global_position = main.player.global_position + Vector3(0, 0, -5.0)
	await wait_physics_frames(1)
	assert_true(main.player.is_feeding())
	_door("WestDoor").use(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "Not while they are upon you")

func test_a_door_is_inert_during_a_conversation() -> void:
	await _boot(GameState.skirmish())
	main.talk(preload("res://tests/fixtures/test_talk.dialogue"), "start")
	await wait_physics_frames(2)
	assert_true(main.is_talking())
	watch_signals(_door("WestDoor"))
	assert_false(_door("WestDoor").use(main.player))
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.hud.notice(), "")
	assert_signal_not_emitted(_door("WestDoor"), "travel_requested")

func test_a_door_is_inert_while_the_title_shows() -> void:
	main = preload("res://scenes/game.tscn").instantiate()
	main.store = SaveStore.new()
	main.store.path = "user://test_doors_%d.json" % randi()
	main.store.clear()
	add_child_autoqfree(main)
	await wait_physics_frames(3)
	assert_true(main.is_title_open())
	# There is no room on the title, so a room's doors are handed to the travel by hand.
	var vault: Room = add_child_autoqfree(Main.room_scene(&"vault").instantiate())
	(main.get_node("Travel") as Travel).begin_room(vault, main.state)
	var door: Door = vault.find_child("WestDoor")
	var alvar: Unit = autofree(Party.SCENES[&"alvar"].instantiate())
	watch_signals(door)
	assert_false(door.use(alvar))
	await wait_physics_frames(3)
	assert_null(main.room)
	assert_eq(main.hud.notice(), "")
	assert_signal_not_emitted(door, "travel_requested")

func test_a_door_used_just_before_an_enemy_comes_upon_alvar_does_not_travel() -> void:
	await _boot_in_a_calm_vault()
	assert_true(_door("WestDoor").use(main.player))
	# In the same frame, before the party would go through at its end.
	main.enemies[0].global_position = main.player.global_position + Vector3(2.0, 0, 0)
	main.enemies[0].order_attack(main.player)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")

func test_a_click_on_a_door_with_a_companion_selected_sends_alvar() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.set_flag(&"order_given")
	await _boot(state)
	var zahra: Unit = main.party[1]
	main.select(zahra)
	main.rig.snap_to_target()
	await wait_physics_frames(3)
	var door: Door = _door("StairDoor")
	var cam: Camera3D = main.rig.camera()
	var at: Vector2 = cam.unproject_position(door.global_position + Vector3(0, 1.0, 0))
	assert_eq(Picker.interactable_at(cam, at), door)
	main.input.click_at(at)
	assert_eq(main.player.current_order(), Unit.Order.INTERACT)
	assert_ne(zahra.current_order(), Unit.Order.INTERACT)
	await wait_physics_frames(5)
	assert_eq(main.selected, zahra)
	assert_eq(main.rig.target, zahra)
	await wait_for_signal(main.room_started, 10.0)
	await wait_physics_frames(3)
	assert_eq(main.room.room_id, &"vault")
	assert_eq(main.selected, main.player)
