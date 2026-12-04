# tests/core/test_standing_out.gd
extends GutTest
## A party member standing out of a fight (`Unit.standing_out`, set and cleared by the scene:
## `SceneRunner.stand_out()`), in the last lock's test room: he cannot be selected (Tab skips him, his
## panel says so and refuses the click with a notice), has no brain, is in nobody's way, is never
## targeted, struck, stilled, healed or raised by the fight's rules, and counts for nothing in it; then
## he leaves the party (`GameState.leave()`), walking out by a mark, and the party of two, and of one,
## is a party: Tab, panels, following, the save and a reload.

const ROOM: PackedScene = preload("res://tests/fixtures/lock_room.tscn")
const RITE_ENEMY: PackedScene = preload("res://tests/fixtures/units/rite_enemy.tscn")
const NAMES: Array[StringName] = [&"EnemySpawnCentre", &"EnemySpawnGuard"]

var main: Main
var encounter: Encounter
var runner: SceneRunner


func after_each() -> void:
	Story.finish(main)


func _boot() -> void:
	var state := GameState.fragua_beginning()
	state.join(&"zahra")
	state.join(&"gonzalo")
	state.room = &"lock_test"
	main = Story.boot(self, state, false, {&"lock_test": ROOM})
	await wait_physics_frames(5)
	encounter = main.find_child("Encounter") as Encounter
	runner = main.find_child("SceneRunner", true, false) as SceneRunner


func _member(id: StringName) -> Unit:
	for member: Unit in main.party:
		if member.member_id == id:
			return member
	return null


func _brain(unit: Unit) -> CombatBrain:
	return unit.get_node("Brain") as CombatBrain


func _panel_of(unit: Unit) -> PartyMemberPanel:
	for panel: PartyMemberPanel in main.hud.panels():
		if panel.unit() == unit:
			return panel
	return null


## Gonzalo out of the fight, at the room's far side.
func _gonzalo_out() -> Unit:
	var gonzalo: Unit = _member(&"gonzalo")
	gonzalo.global_position = Vector3(-7, 0, 7)
	runner.stand_out("gonzalo", true)
	await wait_physics_frames(2)
	return gonzalo


# --- Standing out ---

func test_standing_out_he_cannot_be_selected_by_tab_or_his_panel() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	assert_true(gonzalo.standing_out)
	main.select_next()
	assert_eq(main.selected, _member(&"zahra"))
	main.select_next()
	assert_eq(main.selected, main.player, "Tab skips him")
	main.select(gonzalo)
	assert_eq(main.selected, main.player, "nor is he selected otherwise")
	main.input.press_member(gonzalo)
	await wait_process_frames(1)
	assert_eq(main.selected, main.player, "his panel's click is refused")
	assert_eq(main.hud.notice(), PlayerInput.STANDING_OUT_TEXT, "and says why")
	await wait_process_frames(2)
	assert_eq((_panel_of(gonzalo).find_child("StateLabel") as Label).text, "Stands aside")
	assert_lt(_panel_of(gonzalo).modulate.a, 1.0, "his panel is dimmed")


func test_a_selected_member_who_stands_out_hands_the_selection_back() -> void:
	await _boot()
	main.select(_member(&"gonzalo"))
	await _gonzalo_out()
	assert_eq(main.selected, main.player)


func test_standing_out_he_has_no_brain_whoever_is_selected() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	assert_false(_brain(gonzalo).enabled)
	main.select(_member(&"zahra"))
	main.select(main.player)
	assert_false(_brain(gonzalo).enabled, "selection does not wake him")
	# The Rite bars the selections rebuilt are freed at the frame's end.
	await wait_physics_frames(2)


## Set to stand out while an enemy pursues him, he is pursued no further, at once.
func test_standing_out_while_targeted_ends_the_pursuit() -> void:
	await _boot()
	var gonzalo: Unit = _member(&"gonzalo")
	encounter.wake(NAMES)
	var guard: Unit = encounter.enemy_named(&"EnemySpawnGuard")
	(guard.get_node("Brain") as CombatBrain).enabled = false
	guard.order_attack(gonzalo, Unit.Issuer.BRAIN)
	await wait_physics_frames(2)
	assert_eq(guard.attack_target(), gonzalo, "pursued")
	runner.stand_out("gonzalo", true)
	await wait_physics_frames(2)
	assert_null(guard.attack_target(), "the pursuit ends")
	assert_eq(gonzalo.collision_layer, 0)
	runner.stand_out("gonzalo", false)
	assert_eq(gonzalo.collision_layer, Encounter.UNITS_LAYER, "back on the units' layer")


func test_through_a_whole_fight_he_is_neither_targeted_struck_nor_in_the_way() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	var health: int = gonzalo.stats.health
	encounter.wake(NAMES)
	var targeted: Array[bool] = [false]
	var watch := func() -> void:
		for enemy: Unit in encounter.enemies:
			if enemy.attack_target() == gonzalo:
				targeted[0] = true
	get_tree().physics_frame.connect(watch)
	await wait_seconds(5.0)
	get_tree().physics_frame.disconnect(watch)
	assert_false(targeted[0], "nobody went for him")
	assert_eq(gonzalo.stats.health, health)
	assert_eq(gonzalo.take_hit(50, encounter.enemies[0]), 0, "a blow does nothing")
	assert_eq(gonzalo.collision_layer, 0, "no click, no bolt finds him")
	assert_false(gonzalo.is_in_group(&"units"), "no brain sees him")
	assert_eq(gonzalo.current_order(), Unit.Order.NONE, "he did nothing")


func test_he_neither_pushes_nor_is_pushed() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	var zahra: Unit = _member(&"zahra")
	_brain(zahra).enabled = false
	zahra.global_position = gonzalo.global_position + Vector3(0.2, 0, 0)
	var gonzalo_at: Vector3 = gonzalo.global_position
	var zahra_at: Vector3 = zahra.global_position
	await wait_physics_frames(10)
	assert_lt(Arena.flat(zahra.global_position, zahra_at), 0.05, "she is not pushed off him")
	assert_lt(Arena.flat(gonzalo.global_position, gonzalo_at), 0.05, "nor he off her")


func test_he_is_not_healed_raised_or_stilled_by_the_fights_rules() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	var zahra: Unit = _member(&"zahra")
	var mend: Gift = (zahra.get_node("Gifts") as GiftUser).gift(0)
	gonzalo.global_position = zahra.global_position + Vector3(1, 0, 0)
	await wait_physics_frames(2)
	assert_false(mend.can_target(zahra, gonzalo), "no Rite reaches him")
	var her: Unit = RITE_ENEMY.instantiate()
	main.find_child("Units").add_child(her)
	her.global_position = main.player.global_position + Vector3(0, 0, 3)
	await wait_physics_frames(2)
	var brain: RiteBrain = her.get_node("Brain")
	assert_false(brain.may_still(gonzalo))
	zahra.take_hit(Arena.LETHAL)
	await wait_physics_frames(2)
	assert_false(brain.may_still(main.player), "with Zahra down Álvar is the last free: he does not count")


func test_standing_in_again_he_is_one_of_the_party() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	runner.stand_out("gonzalo", false)
	await wait_physics_frames(2)
	assert_false(gonzalo.standing_out)
	assert_true(gonzalo.is_in_group(&"units"))
	assert_eq(gonzalo.collision_layer, Encounter.UNITS_LAYER)
	assert_true(_brain(gonzalo).enabled)
	main.select(gonzalo)
	assert_eq(main.selected, gonzalo)


## A fall mid-fight restarts the fight with him still aside (the state keeps it: `GameState.aside_flag()`):
## not selectable, no brain, untargeted.
func test_a_fall_mid_fight_restarts_with_him_still_aside() -> void:
	await _boot()
	await _gonzalo_out()
	for marker: StringName in NAMES:
		main.state.set_flag(Encounter.woken_flag(&"lock_test", marker))
	main.checkpoint()
	encounter.wake(NAMES)
	main.player.take_hit(99999)
	await wait_physics_frames(3)
	main.reload_checkpoint()
	await wait_physics_frames(4)
	var gonzalo: Unit = _member(&"gonzalo")
	assert_true(gonzalo.standing_out, "aside again after the fall")
	var aside: Vector3 = (main.room.find_child("Mark_Aside") as Node3D).global_position
	assert_lt(Arena.flat(gonzalo.global_position, aside), 0.3, "at the room's aside mark, not where the entry put him")
	assert_false(_brain(gonzalo).enabled, "no brain")
	main.select(gonzalo)
	assert_eq(main.selected, main.player, "not selectable")
	assert_false(gonzalo.is_in_group(&"units"), "no brain of theirs sees him")
	await wait_seconds(2.0)
	for enemy: Unit in encounter.enemies:
		assert_ne(enemy.attack_target(), gonzalo, "%s does not go for him" % enemy.name)


## Standing in again clears what the state keeps: a reload then finds him in the fight.
func test_standing_in_clears_it_for_a_reload() -> void:
	await _boot()
	await _gonzalo_out()
	runner.stand_out("gonzalo", false)
	main.checkpoint()
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_false(_member(&"gonzalo").standing_out)
	assert_false(main.state.has_flag(GameState.aside_flag(&"gonzalo", &"lock_test")))


## What the state keeps of him standing aside belongs to the room he stood aside in, and to its fight while
## it is woken and not won: in another room he is himself; in that room before its fight is woken, or
## once it is won, he is in the party as ever.
func test_standing_aside_is_kept_only_in_its_room_while_its_fight_is_on() -> void:
	for case: String in ["another room", "not woken", "won"]:
		var state := GameState.fragua_beginning()
		state.join(&"zahra")
		state.join(&"gonzalo")
		state.set_flag(GameState.aside_flag(&"gonzalo", &"lock_test"))
		state.room = &"haven" if case == "another room" else &"lock_test"
		if case != "not woken":
			for marker: StringName in NAMES:
				state.set_flag(Encounter.woken_flag(&"lock_test", marker))
		if case == "won":
			state.set_flag(Encounter.won_flag(&"lock_test"))
		main = Story.boot(self, state, false, {&"lock_test": ROOM})
		await wait_physics_frames(5)
		var gonzalo: Unit = _member(&"gonzalo")
		assert_false(gonzalo.standing_out, "%s: himself" % case)
		main.select(gonzalo)
		assert_eq(main.selected, gonzalo, "%s: selectable" % case)
		Story.finish(main)
		main.queue_free()
		main = null
		await wait_physics_frames(2)


# --- Leaving ---

## Gonzalo walks out by the mark and leaves the party.
func _gonzalo_leaves() -> void:
	await runner.walk_out("gonzalo", "Mark_Withdraw")
	await wait_physics_frames(1)
	main.state.leave(&"gonzalo")
	await wait_physics_frames(3)


## His walk out held up in view short of the floor's end (walls round him here; men in his way in the
## first lock): he is taken out in a moment's dark, never left standing there, never carried through
## what holds him; the dark lifts and the party is two.
func test_a_walk_out_held_up_in_view_takes_him_out_in_a_moments_dark() -> void:
	await _boot()
	var gonzalo: Unit = await _gonzalo_out()
	var at: Vector3 = main.player.global_position + Vector3(2.5, 0, 0)
	at.y = gonzalo.global_position.y
	gonzalo.global_position = at
	for wall: Array in [[Vector3(0, 1, 0.9), Vector3(2.2, 2, 0.3)], [Vector3(0, 1, -0.9), Vector3(2.2, 2, 0.3)],
			[Vector3(0.9, 1, 0), Vector3(0.3, 2, 2.2)], [Vector3(-0.9, 1, 0), Vector3(0.3, 2, 2.2)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		body.add_child(shape)
		main.room.add_child(body)
		body.global_position = Vector3(at.x, 0, at.z) + (wall[0] as Vector3)
	await wait_physics_frames(3)
	assert_true(runner.in_view(gonzalo.global_position), "he stands in view")
	var seen: Dictionary = {"dark": false, "carried": false}
	var id: int = gonzalo.get_instance_id()
	var watch := func() -> void:
		if main.hud.fade() >= 0.99:
			seen.dark = true
		var him := instance_from_id(id) as Unit
		if him != null and (him.get_node(^"Visual") as Node3D).visible and not him.is_physics_processing():
			seen.carried = true
	get_tree().physics_frame.connect(watch)
	await runner.walk_out("gonzalo", "Mark_Withdraw")
	get_tree().physics_frame.disconnect(watch)
	assert_false((gonzalo.get_node(^"Visual") as Node3D).visible, "not left standing in the room")
	assert_lt(SceneRunner.flat(gonzalo.global_position, (main.room.find_child("Mark_Withdraw") as Node3D).global_position), 0.1,
			"gone beyond, to the mark")
	assert_true(seen.dark, "taken out in a moment's dark")
	assert_false(seen.carried, "never carried through what held him")
	assert_lt(main.hud.fade(), 0.01, "the dark lifted")
	main.state.leave(&"gonzalo")
	await wait_physics_frames(3)
	assert_eq(main.party.size(), 2)


func test_he_walks_out_and_the_party_is_two() -> void:
	await _boot()
	await _gonzalo_out()
	await _gonzalo_leaves()
	assert_eq(main.party.size(), 2)
	assert_null(_member(&"gonzalo"))
	assert_eq(main.hud.panels().size(), 2, "two panels")
	assert_eq(main.state.joined(), [&"alvar", &"zahra"] as Array[StringName])
	assert_eq(main.state.vitals(&"gonzalo"), GameState.NO_VITALS, "his vitals go with him")
	var data: Dictionary = main.state.to_dict()
	assert_false((data["joined"] as Array).has("gonzalo"))
	assert_false((data["vitals"] as Dictionary).has("gonzalo"))
	main.select_next()
	assert_eq(main.selected, _member(&"zahra"))
	main.select_next()
	assert_eq(main.selected, main.player, "Tab goes round two")
	await wait_physics_frames(2)


func test_the_party_of_two_follows_saves_and_reloads() -> void:
	await _boot()
	await _gonzalo_leaves()
	main.checkpoint()
	main.player.order_move(Vector3(5, 0, -6))
	await wait_seconds(3.0)
	assert_lt(Arena.flat(_member(&"zahra").global_position, main.player.global_position), 5.0, "she follows him")
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_eq(main.party.size(), 2)
	assert_eq(main.hud.panels().size(), 2)
	var saved: GameState = main.store.load_state()
	assert_eq(saved.joined(), [&"alvar", &"zahra"] as Array[StringName])
	var companion: Node3D = main.room.entry(&"start").get_node("Companion1")
	assert_lt(Arena.flat(_member(&"zahra").global_position, companion.global_position), 0.5, "she takes the first place")


func test_alvar_alone_is_still_a_party() -> void:
	await _boot()
	await _gonzalo_leaves()
	main.state.leave(&"zahra")
	await wait_physics_frames(3)
	assert_eq(main.party.size(), 1)
	assert_eq(main.hud.panels().size(), 1)
	main.select_next()
	assert_eq(main.selected, main.player)
	main.checkpoint()
	main.reload_checkpoint()
	await wait_physics_frames(4)
	assert_eq(main.party.size(), 1)
	assert_eq(main.state.joined(), [&"alvar"] as Array[StringName])


func test_the_leader_never_leaves() -> void:
	await _boot()
	main.state.leave(&"alvar")
	await wait_physics_frames(2)
	assert_true(main.state.has_joined(&"alvar"))
	assert_eq(main.party.size(), 3)


func test_a_member_selected_as_he_leaves_hands_the_selection_back() -> void:
	await _boot()
	main.select(_member(&"zahra"))
	main.state.leave(&"zahra")
	await wait_physics_frames(3)
	assert_eq(main.selected, main.player)
	assert_eq(main.hud.panels().size(), 2)
	assert_eq(main.rig.target, main.player)


func test_the_hooks_stand_him_out_and_let_him_leave() -> void:
	await _boot()
	var hooks := StoryHooks.new(main.state, func() -> Unit: return main.player, runner)
	hooks.stand_out("gonzalo")
	assert_true(_member(&"gonzalo").standing_out)
	hooks.stand_in("gonzalo")
	assert_false(_member(&"gonzalo").standing_out)
	hooks.leave_party("gonzalo")
	await wait_physics_frames(3)
	assert_eq(main.party.size(), 2)
