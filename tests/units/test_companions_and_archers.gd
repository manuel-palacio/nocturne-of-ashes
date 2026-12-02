# tests/units/test_companions_and_archers.gd
extends GutTest
## Companions left to themselves against archers (`CombatBrain`): one goes for a crossbowman who is
## shooting at the party when a path reaches him, unless a foe is upon her in melee; under fire from
## one she cannot reach she does not stand still, and does not stay in the water: she takes cover. In
## the test room (`CaveBench`).

const ALVAR: PackedScene = preload("res://scenes/units/alvar.tscn")
const ZAHRA: PackedScene = preload("res://scenes/units/zahra.tscn")
const CROSSBOWMAN: PackedScene = preload("res://scenes/units/crossbowman.tscn")
const CRUSADER: PackedScene = preload("res://scenes/units/crusader.tscn")

var room: Room
var alvar: Unit
var zahra: Unit


func after_each() -> void:
	VaultFight.slow_down()


func before_each() -> void:
	# On game time, faster than the clock: every wait here is of game seconds (`VaultFight.speed_up()`).
	VaultFight.speed_up()
	room = await CaveBench.add_to(self)
	alvar = _spawn(ALVAR, Vector3(-8, 0, -2), false)
	zahra = _spawn(ZAHRA, Vector3(-9, 0, 0), true)
	var brain: CombatBrain = zahra.get_node("Brain")
	brain.leader = alvar
	# Her Rites aside: this is about where she goes.
	brain.uses_gifts = false


func _spawn(scene: PackedScene, at: Vector3, thinking: bool) -> Unit:
	var unit: Unit = scene.instantiate()
	var brain := unit.get_node_or_null(^"Brain") as CombatBrain
	if brain != null and not thinking:
		unit.remove_child(brain)
		brain.free()
	room.add_child(unit)
	unit.global_position = at
	if brain != null and thinking:
		brain.enabled = true
	return unit


func _ranged(unit: Unit) -> RangedAttack:
	return unit.get_node("Ranged") as RangedAttack


func test_she_goes_for_an_archer_shooting_at_the_party() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(5, 0, -2), false)
	await wait_physics_frames(3)
	assert_true(_ranged(archer).try_shoot(alvar), "he shoots at Álvar")
	await wait_seconds(0.6)
	assert_eq(zahra.attack_target(), archer, "she goes for him")
	await wait_seconds(8.0)
	assert_lte(Arena.flat(zahra.global_position, archer.global_position), 2.0, "and reaches him")


## Beyond her notice, an archer who shot at the party longer ago than `ANSWER_WINDOW`, or who shot
## lately at someone not of her side, is left to the usual rules.
func test_an_archer_who_shot_long_ago_or_at_no_friend_of_hers_is_left_to_the_usual_rules() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(5, 0, -2), false)
	var weapon: RangedAttack = _ranged(archer)
	weapon.last_target = alvar
	weapon._since_shot = CombatBrain.ANSWER_WINDOW + 1.0
	await wait_seconds(0.6)
	assert_ne(zahra.attack_target(), archer, "he shot at Álvar too long ago")
	var crusader: Unit = _spawn(CRUSADER, Vector3(12, 0, 2), false)
	await wait_physics_frames(2)
	assert_true(weapon.try_shoot(crusader), "he shoots at one of his own side")
	await wait_seconds(0.6)
	assert_ne(zahra.attack_target(), archer, "not at a friend of hers")
	# The same archer shooting at Álvar is gone for at once: the two cases above are the rule's.
	weapon._cooldown_left = 0.0
	assert_true(weapon.try_shoot(alvar))
	await wait_seconds(0.6)
	assert_eq(zahra.attack_target(), archer)


func test_with_a_foe_upon_her_she_fights_him_first() -> void:
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(5, 0, -2), false)
	var crusader: Unit = _spawn(CRUSADER, zahra.global_position + Vector3(1.2, 0, 0), false)
	await wait_physics_frames(3)
	crusader.order_attack(zahra)
	await wait_seconds(0.5)
	assert_true(_ranged(archer).try_shoot(alvar))
	await wait_seconds(1.0)
	assert_eq(zahra.attack_target(), crusader)


## Fires a bolt at her from `shooter`, standing where no path reaches him.
func _shoot_at_her(shooter: Unit, offset: Vector3 = Vector3(4, 0, 0)) -> void:
	var weapon: RangedAttack = _ranged(shooter)
	weapon.last_target = zahra
	var bolt := Bolt.new()
	var from: Vector3 = zahra.global_position + offset + Vector3.UP * 1.3
	bolt.loose(shooter, from, zahra.global_position + Vector3.UP * 1.3, 14.0, 8.0, 5)
	room.add_child(bolt)
	bolt.global_position = from


func test_under_fire_from_one_she_cannot_reach_she_takes_cover_out_of_the_water() -> void:
	zahra.global_position = Vector3(0, 0, -4)
	alvar.global_position = Vector3(-1, 0, -6)
	# On the wall block's top, where the floor does not go.
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(8, 2.05, -7), false)
	await wait_physics_frames(5)
	var started: Vector3 = zahra.global_position
	_shoot_at_her(archer)
	await wait_seconds(0.5)
	assert_ne(zahra.attack_target(), archer, "she cannot reach him")
	await wait_seconds(4.0)
	assert_gt(Arena.flat(zahra.global_position, started), 1.5, "she does not stand still under fire")
	assert_false(zahra.is_wading(), "nor in the water")


## Behind the pier, the nearest cover is in the water; dry cover lies a little farther, on the bank
## behind it: she takes the dry one.
func test_under_fire_she_prefers_dry_cover_to_nearer_cover_in_the_water() -> void:
	zahra.global_position = Vector3(0.3, 0, -3.5)
	alvar.global_position = Vector3(-6, 0, 6)
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(8, 2.05, -7), false)
	await wait_physics_frames(5)
	_shoot_at_her(archer)
	await wait_seconds(4.0)
	assert_false(zahra.is_wading(), "out of the water")
	var brain: CombatBrain = zahra.get_node("Brain")
	assert_true(brain._covered(zahra.global_position, [archer] as Array[Unit]), "and in cover")


## Covered where she stands but in the water, she steps out to dry cover when there is some to reach.
func test_covered_in_the_water_she_steps_out_to_dry_cover() -> void:
	zahra.global_position = Vector3(-1.1, 0, -6.1)
	alvar.global_position = Vector3(-6, 0, 6)
	var archer: Unit = _spawn(CROSSBOWMAN, Vector3(8, 2.05, -7), false)
	await wait_physics_frames(5)
	var brain: CombatBrain = zahra.get_node("Brain")
	assert_true(brain._covered(zahra.global_position, [archer] as Array[Unit]), "the pier covers her")
	assert_true(zahra.is_wading())
	_shoot_at_her(archer, Vector3(-4, 0, 0))
	await wait_seconds(4.0)
	assert_false(zahra.is_wading(), "she stepped out")
	assert_true(brain._covered(zahra.global_position, [archer] as Array[Unit]))
