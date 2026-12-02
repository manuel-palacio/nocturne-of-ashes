# tests/units/test_wardens.gd
extends GutTest
## The wardens of the locks: slow, with heavy blows seen coming that can be walked away from
## (`MeleeAttack.windup`), and of stone that turns most of a blow aside (`Unit.blow_share`) but not one
## struck with Iron Sinew (`Unit.cut_through_by`).

const WARDEN: String = "res://scenes/units/warden.tscn"

var arena: Arena
var warden: Unit
var alvar: Unit


func before_each() -> void:
	arena = Arena.new(self)
	alvar = arena.spawn(Arena.ALVAR, Vector3.ZERO)
	warden = arena.spawn(load(WARDEN), Vector3(0, 0, 1.4))
	await wait_physics_frames(3)


func _melee() -> MeleeAttack:
	return warden.get_node("Melee") as MeleeAttack


func test_a_wardens_blow_is_wound_up_and_lands_after_its_windup() -> void:
	var melee: MeleeAttack = _melee()
	assert_gt(melee.windup, 0.5, "a blow seen coming")
	watch_signals(melee)
	assert_false(melee.try_hit(alvar), "begun, not landed")
	assert_signal_emitted(melee, "swung")
	assert_true(melee.is_winding())
	assert_eq(alvar.stats.health, alvar.stats.max_health, "nothing yet")
	await wait_seconds(melee.windup * 0.5)
	assert_eq(alvar.stats.health, alvar.stats.max_health, "still nothing halfway")
	await wait_seconds(melee.windup * 0.5 + 0.1)
	assert_eq(alvar.stats.health, alvar.stats.max_health - melee.damage, "it lands")
	assert_false(melee.is_winding())
	assert_false(melee.ready_to_swing(), "and the next waits out the cooldown")


func test_a_blow_walked_away_from_lands_on_nothing() -> void:
	var melee: MeleeAttack = _melee()
	watch_signals(melee)
	melee.try_hit(alvar)
	alvar.global_position = Vector3(0, 0, -1.5)
	await wait_seconds(melee.windup + 0.1)
	assert_eq(alvar.stats.health, alvar.stats.max_health, "walked away from")
	assert_signal_not_emitted(melee, "hit")
	assert_false(melee.ready_to_swing(), "the blow is spent")


func test_a_warden_stilled_mid_blow_strikes_nothing() -> void:
	var melee: MeleeAttack = _melee()
	melee.try_hit(alvar)
	var stun := StatusEffect.new()
	stun.id = &"baleful_eye"
	stun.duration = 2.0
	stun.stuns = true
	warden.add_effect(stun)
	await wait_seconds(melee.windup + 0.1)
	assert_eq(alvar.stats.health, alvar.stats.max_health, "stilled, the blow is lost")


func test_stone_turns_most_of_a_blow_aside_but_not_iron_sinew() -> void:
	assert_lt(warden.blow_share, 0.6, "most of a plain blow turned aside")
	assert_eq(warden.cut_through_by, &"iron_sinew")
	var plain: int = warden.take_hit(20, alvar)
	assert_eq(plain, roundi(20 * warden.blow_share), "a plain blow")
	(alvar.get_node("Gifts") as GiftUser).use(0, null)
	assert_true(alvar.has_effect(&"iron_sinew"))
	var cut: int = warden.take_hit(20, alvar)
	assert_eq(cut, 20, "a blow with Iron Sinew cuts through")


## Rites cut through stone: Zahra's Blood Lance and Gonzalo's Hammerfall wound a warden whole, while a
## companion's plain blow is turned as Álvar's is.
func test_rites_cut_through_stone_and_a_companions_plain_blow_is_turned() -> void:
	var zahra: Unit = arena.spawn(load("res://scenes/units/zahra.tscn"), Vector3(-3, 0, 1.4))
	var gonzalo: Unit = arena.spawn(load("res://scenes/units/gonzalo.tscn"), Vector3(1, 0, 2.4))
	await wait_physics_frames(2)
	assert_eq(warden.take_hit(20, gonzalo), roundi(20 * warden.blow_share), "Gonzalo's plain blow is turned")
	var lance: BloodLance = load("res://resources/gifts/blood_lance.tres")
	var health: int = warden.stats.health
	lance.apply(zahra, warden)
	assert_eq(health - warden.stats.health, lance.damage, "the Blood Lance whole")
	var hammer: Hammerfall = load("res://resources/gifts/hammerfall.tres")
	health = warden.stats.health
	hammer.apply(gonzalo, null)
	assert_eq(health - warden.stats.health, hammer.damage, "Hammerfall whole")
	assert_true(warden.is_stunned(), "and stilled")


func test_a_crusader_takes_every_blow_whole() -> void:
	var crusader: Unit = arena.spawn(Arena.CRUSADER, Vector3(3, 0, 0))
	assert_eq(crusader.blow_share, 1.0)
	assert_eq(crusader.take_hit(20, alvar), 20)


func test_the_wardens_figure_swings_as_the_blow_is_wound_up() -> void:
	var visual := warden.get_node("Visual") as UnitVisual
	_melee().try_hit(alvar)
	await wait_physics_frames(2)
	assert_eq(visual.clip(), &"attack", "the swing is seen from the start")


## A felled warden falls as a made thing: its pose held as it was when it broke (not a man's fall),
## and the figure toppled stiff onto its back, lying flat, within a second.
func test_a_felled_warden_topples_stiff_in_the_pose_it_held() -> void:
	var visual := warden.get_node("Visual") as UnitVisual
	_melee().try_hit(alvar)
	await wait_physics_frames(4)
	assert_eq(visual.clip(), &"attack", "felled mid-swing")
	warden.take_hit(Arena.LETHAL, null, true)
	await wait_physics_frames(2)
	assert_false(warden.is_alive())
	assert_ne(visual.clip(), &"death", "no man's fall")
	var model: Node3D = visual.model()
	var held: float = (model.get_node("AnimationPlayer") as AnimationPlayer).current_animation_position \
			if model.has_node("AnimationPlayer") else -1.0
	await wait_seconds(1.0)
	assert_almost_eq(absf(model.rotation.x), PI / 2.0, 0.05, "lying flat")
	if held >= 0.0:
		assert_almost_eq((model.get_node("AnimationPlayer") as AnimationPlayer).current_animation_position, held, 0.001,
				"the pose held")
	var head: Vector3 = model.global_transform * Vector3(0, 1.6, 0)
	assert_lt(head.y, 0.5, "its head down on the floor")
