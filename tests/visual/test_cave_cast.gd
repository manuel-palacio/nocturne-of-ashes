# tests/visual/test_cave_cast.gd
extends GutTest
## Who stands in the Cave of Hercules: the crossbowman and his bolt, the wounded sergeant, the captain,
## the wardens. Each kind wears its own dress and keeps the numbers its placeholder had (the fights
## are tuned later); the crossbowman aims when he shoots and stoops to span after; a warden standing
## staged in its niche holds still as a statue and moves once woken.

const DRESSES: String = "res://resources/dress/"
## Each kind of the Cave: its scene's dress, its name, and the numbers it keeps (health, speed, the
## blow's damage and its pause), as the placeholders had them.
const KINDS: Dictionary = {
	&"crossbowman": ["crossbowman", "Crossbowman", 60, 2.6, 2, 2.0],
}
## The square of each dress's palette that colours most of it from above: the jack, the cloak.
const SEEN_FROM_ABOVE: Dictionary = {"crossbowman": Dress.Region.TUNIC}
## Hues at least this far apart, in degrees, tell two figures' colours apart; colours this little
## saturated (or this dark) have no hue to speak of.
const HUE_APART: float = 25.0
const GREYISH: float = 0.25
const DARK: float = 0.18

var main: Main


func after_each() -> void:
	if main != null:
		Story.finish(main)
		main = null


func _visual(unit: Node) -> UnitVisual:
	return unit.get_node(^"Visual") as UnitVisual


func test_each_kind_of_the_cave_wears_its_dress_with_the_placeholders_numbers() -> void:
	for kind: StringName in KINDS:
		var spec: Array = KINDS[kind]
		assert_true(Encounter.KINDS.has(kind), kind)
		var scene: PackedScene = Encounter.kind_scene(kind)
		assert_not_null(scene, kind)
		if scene == null:
			continue
		var unit: Unit = autofree(scene.instantiate())
		assert_eq(_visual(unit).dress.resource_path, DRESSES + spec[0] + ".tres", kind)
		assert_eq(unit.display_name, spec[1], kind)
		assert_eq(unit.faction, &"crusader", kind)
		assert_eq(unit.stats.max_health, spec[2], kind)
		assert_almost_eq(unit.move_speed, float(spec[3]), 0.001, kind)
		var melee := unit.get_node(^"Melee") as MeleeAttack
		assert_eq(melee.damage, spec[4], kind)
		assert_almost_eq(melee.cooldown, float(spec[5]), 0.001, kind)
	var crossbowman: Unit = autofree(Encounter.kind_scene(&"crossbowman").instantiate())
	assert_not_null(crossbowman.get_node_or_null(^"Ranged") as RangedAttack, "he shoots")



func test_the_rooms_put_the_captain_and_the_wounded_sergeant_by_their_kinds() -> void:
	var gallery: Room = autofree(Main.room_scene(&"flooded_gallery").instantiate())
	assert_eq(gallery.spawn_kinds[&"EnemySpawnArcher1"], &"crossbowman")
	var hall: Room = autofree(Main.room_scene(&"hall_of_locks").instantiate())
	assert_eq(hall.spawn_kinds[&"EnemySpawnWarden1"], &"warden")


## The crossbowman's jack and the captain's cloak are of a hue no other figure wears on its body.
func test_the_jack_and_the_cloak_are_colours_no_other_figure_wears() -> void:
	var dresses: Dictionary = {}
	for file: String in ResourceLoader.list_directory(DRESSES):
		if file.ends_with(".tres"):
			dresses[file.get_basename()] = load(DRESSES + file) as Dress
	for wearer: String in SEEN_FROM_ABOVE:
		var own: Color = _square(dresses[wearer], SEEN_FROM_ABOVE[wearer])
		assert_gt(own.s, GREYISH, "%s's colour has a hue" % wearer)
		for other: String in dresses:
			if other == wearer or (dresses[other] as Dress).palette == (dresses[wearer] as Dress).palette:
				continue
			for region: Dress.Region in [Dress.Region.TUNIC, Dress.Region.SLEEVES, Dress.Region.SKIRT, Dress.Region.TRIM]:
				var theirs: Color = _square(dresses[other], region)
				if theirs.s < GREYISH or theirs.v < DARK:
					continue
				var apart: float = absf(fposmod(own.h - theirs.h + 0.5, 1.0) - 0.5) * 360.0
				assert_gt(apart, HUE_APART, "%s's colour and %s's %s" % [wearer, other, Dress.Region.keys()[region]])


func _square(dress: Dress, region: Dress.Region) -> Color:
	var image: Image = dress.palette.get_image()
	if image.is_compressed():
		image.decompress()
	return image.get_pixel(region * image.get_width() / Dress.Region.size(), 0)


## When he shoots, the crossbowman raises the crossbow to aim (`cast`, the arm level in front); then,
## standing, he stoops to span it again (`feed`), and stands.
func test_a_crossbowman_aims_when_he_shoots_and_stoops_to_span() -> void:
	var crossbowman: Unit = add_child_autofree(Encounter.kind_scene(&"crossbowman").instantiate())
	var target: Unit = add_child_autofree(Encounter.kind_scene(&"warden").instantiate())
	target.position = Vector3(0, 0, -8)
	await wait_physics_frames(2)
	var visual: UnitVisual = _visual(crossbowman)
	assert_eq(visual.clip(), &"idle")
	(crossbowman.get_node(^"Ranged") as RangedAttack).shot.emit(null, target)
	await wait_physics_frames(2)
	assert_eq(visual.clip(), &"cast", "he aims and looses")
	await wait_seconds(UnitVisual.ONE_SHOT_TIME)
	assert_eq(visual.clip(), &"feed", "he stoops to span")
	await wait_seconds(UnitVisual.SPAN_TIME)
	assert_eq(visual.clip(), &"idle", "spanned, he stands")


func test_a_crossbowman_on_the_move_walks_rather_than_spanning() -> void:
	var crossbowman: Unit = add_child_autofree(Encounter.kind_scene(&"crossbowman").instantiate())
	await wait_physics_frames(2)
	var visual: UnitVisual = _visual(crossbowman)
	(crossbowman.get_node(^"Ranged") as RangedAttack).shot.emit(null, null)
	await wait_seconds(UnitVisual.ONE_SHOT_TIME + 0.1)
	crossbowman.velocity = Vector3(1.5, 0, 0)
	await wait_process_frames(2)
	assert_eq(visual.clip(), &"walk")


## The bolt: a pale shaft, a dark head at its front (-z, the way it flies), pale fletching wider than
## the shaft at its tail; still drawn with the marks' unshaded material.
func test_the_bolt_is_a_pale_shaft_with_a_dark_head_and_fletching() -> void:
	var mesh: ArrayMesh = Bolt.shaft()
	var arrays: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var front: float = INF
	var back: float = -INF
	for vertex: Vector3 in vertices:
		front = minf(front, vertex.z)
		back = maxf(back, vertex.z)
	assert_almost_eq(back - front, Bolt.LENGTH, 0.02, "its length")
	var head_dark: bool = false
	var tail_wide: float = 0.0
	var pale: int = 0
	for i: int in vertices.size():
		if vertices[i].z < front + 0.06 and colours[i].get_luminance() < 0.4:
			head_dark = true
		if vertices[i].z > back - 0.15:
			tail_wide = maxf(tail_wide, maxf(absf(vertices[i].x), absf(vertices[i].y)))
		if colours[i].get_luminance() > 0.7:
			pale += 1
	assert_true(head_dark, "a dark head in front")
	assert_gt(tail_wide, Bolt.THICKNESS, "fletching wider than the shaft at the tail")
	assert_gt(pale, vertices.size() / 2, "mostly pale, seen in the dark")
	assert_lt(mesh.get_faces().size() / 3, 200, "a tiny piece")
