# tests/story/test_declared_hints.gd
extends GutTest
## A room's own hints, declared by its chapter's script (`Hints.declare()`, `HintRule`): taught as the
## game's own, once, at their moment, in their place by urgency; forgotten when another room is
## entered; one about the Blood never for a mortal, one of the fight only while it is on. The Cave's
## three (the archers, the doorway, the scarce Blood) are declared so, below the first hall only.

var main: Main


func after_each() -> void:
	VaultFight.slow_down()
	Story.finish(main)


func _hints() -> Hints:
	return main.find_child("Hints") as Hints


## The story in the vault, its fight on, every game hint seen.
func _vault() -> void:
	VaultFight.speed_up()
	var state: GameState = PageBoot.haven_finished()
	for id: StringName in Hints.ORDER:
		state.set_flag(Hints.flag(id))
	main = Story.boot(self, state)
	await wait_physics_frames(3)


func test_a_declared_hint_is_taught_once_at_its_moment() -> void:
	await _vault()
	var due: Array[bool] = [false]
	_hints().declare(HintRule.make(&"test_hint", "Mind the well.", func() -> bool: return due[0]))
	var shown: Array[StringName] = []
	_hints().shown.connect(func(id: StringName) -> void: shown.append(id))
	await wait_seconds(Hints.GAP + 1.0)
	assert_eq(shown, [] as Array[StringName], "not before its moment")
	due[0] = true
	await wait_until(func() -> bool: return shown.has(&"test_hint"), Hints.GAP + 2.0)
	assert_eq(main.hud.notice(), "Mind the well.")
	await wait_seconds(Hints.SHOW_TIME + Hints.GAP + 1.0)
	assert_eq(shown, [&"test_hint"] as Array[StringName], "once")
	assert_true(main.state.has_flag(Hints.flag(&"test_hint")), "kept seen as any")


func test_declared_hints_take_their_place_by_urgency() -> void:
	await _vault()
	_hints().declare(HintRule.make(&"late", "Later.", func() -> bool: return true))
	_hints().declare(HintRule.make(&"early", "Sooner.", func() -> bool: return true, &"door"))
	var order: Array[StringName] = _hints().order()
	assert_eq(order.find(&"early"), order.find(&"door") - 1, "just before the one it names")
	assert_eq(order.back(), &"late", "last when it names none")
	var shown: Array[StringName] = []
	_hints().shown.connect(func(id: StringName) -> void: shown.append(id))
	await wait_until(func() -> bool: return shown.size() >= 1, Hints.GAP + 2.0)
	assert_eq(shown.front(), &"early")


func test_declarations_are_forgotten_in_the_next_room() -> void:
	await _vault()
	_hints().declare(HintRule.make(&"test_hint", "Mind the well.", func() -> bool: return true))
	main.enter_room(&"haven", &"from_vault")
	await wait_physics_frames(3)
	assert_false(_hints().order().has(&"test_hint"))


func test_a_hint_known_already_cannot_be_declared_again() -> void:
	await _vault()
	_hints().declare(HintRule.make(&"stone", "Again.", func() -> bool: return true))
	assert_push_error("already known")
	assert_eq(_hints().text_of(&"stone"), Hints.TEXTS[&"stone"])


func test_a_blood_hint_is_not_for_a_mortal_and_a_fight_hint_waits_for_a_fight() -> void:
	await _vault()
	main.player.mortal = true
	_hints().declare(HintRule.make(&"blood_hint", "Blood.", func() -> bool: return true, &"", true))
	_hints().declare(HintRule.make(&"fight_hint", "Fight.", func() -> bool: return true, &"", false, true))
	for enemy: Unit in main.enemies:
		enemy.take_hit(Arena.LETHAL)
	var shown: Array[StringName] = []
	_hints().shown.connect(func(id: StringName) -> void: shown.append(id))
	await wait_seconds(Hints.GAP + 2.0)
	assert_eq(shown, [] as Array[StringName], "neither: a mortal, and the fight is over")


func test_the_caves_hints_are_declared_below_and_nowhere_else() -> void:
	await _vault()
	for id: StringName in [&"archers", &"doorway", &"scarce"]:
		assert_false(_hints().order().has(id), "%s not in the first hall" % id)
	Story.finish(main)
	main.free()
	main = Story.boot(self, CaveWay.below(&"flooded_gallery"))
	await wait_physics_frames(3)
	var order: Array[StringName] = _hints().order()
	assert_eq(order.slice(order.find(&"sergeant"), order.find(&"stone") + 1),
			[&"sergeant", &"archers", &"doorway", &"stone"] as Array[StringName], "where they always stood")
	assert_eq(order.find(&"scarce"), order.find(&"fury") - 1)
	assert_eq(_hints().text_of(&"scarce"), "Below the first hall a feed gives less Blood. Spend it where it counts.")


## A room the Cave's script comes to own beyond its two (the last lock's) inherits none of their hints.
func test_the_caves_hints_stay_in_the_caves_two_rooms() -> void:
	var state: GameState = CaveWay.below(&"flooded_gallery")
	main = Story.boot(self, state, false, {&"lock_test": load("res://tests/fixtures/lock_room.tscn")})
	await wait_physics_frames(3)
	var cave: ChapterScript = main._scripts[Chapters.FRAGUA]
	cave.rooms.append(&"lock_test")
	main.enter_room(&"lock_test")
	await wait_physics_frames(3)
	for id: StringName in [&"archers", &"doorway", &"scarce"]:
		assert_false(_hints().order().has(id), "%s not declared in another room" % id)
