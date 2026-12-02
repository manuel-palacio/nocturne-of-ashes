# tests/visual/test_cave_cast.gd
extends GutTest
## Who stands in the Cave of Hercules: the crossbowman and his bolt, the wounded sergeant, the captain,
## the wardens. Each kind wears its own dress and keeps the numbers its placeholder had (the fights
## are tuned later); the crossbowman aims when he shoots and stoops to span after; a warden standing
## staged in its niche holds still as a statue and moves once woken.

const DRESSES: String = "res://resources/dress/"
## Each kind of the Cave: its scene's dress, its name, and the numbers it keeps (health, speed, the
## blow's damage and its pause), as the placeholders had them; the warden's as the descent's balance
## set them (`tests/story/test_fight_balance.gd`, rows C3).
const KINDS: Dictionary = {
	&"crossbowman": ["crossbowman", "Crossbowman", 60, 2.6, 2, 2.0],
	&"warden": ["warden", "Warden", 120, 1.6, 16, 3.4],
	&"captain": ["captain", "Captain", 1200, 2.0, 16, 3.0],
	&"sergeant_wounded": ["sergeant_wounded", "Sergeant", 1200, 2.0, 16, 3.0],
}
## The square of each dress's palette that colours most of it from above: the jack, the cloak.
const SEEN_FROM_ABOVE: Dictionary = {"crossbowman": Dress.Region.TUNIC, "captain": Dress.Region.TRIM}
## Hues at least this far apart, in degrees, tell two figures' colours apart; colours this little
## saturated (or this dark) have no hue to speak of.
const HUE_APART: float = 25.0
const GREYISH: float = 0.25
const DARK: float = 0.18
## The warden: his height, and how wide he stands (he fits a niche 1.3 m wide).
const WARDEN_HEIGHT: float = 2.1
const NICHE_HALF_WIDTH: float = 0.6

## The wardens' stone against the party's greys and white: at most this share of their brightness;
## at least this saturation, and a hue in this range of degrees (umber); the mace's grip, in metres.
const STONE_DARKER: float = 0.8
const STONE_WARMTH: Vector3 = Vector3(0.12, 12.0, 50.0)
const MACE_GRIP: float = 0.06
## At least this many violet pixels in the captain's 256 px portrait (his sash and crest).
const PORTRAIT_VIOLET: int = 600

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
	var warden: Unit = autofree(Encounter.kind_scene(&"warden").instantiate())
	assert_false(warden.gives_blood, "a warden gives no Blood")
	assert_true(_visual(warden).stands_as_statue)


func test_the_rooms_put_the_captain_and_the_wounded_sergeant_by_their_kinds() -> void:
	var gallery: Room = autofree(Main.room_scene(&"flooded_gallery").instantiate())
	assert_eq(gallery.spawn_kinds[&"EnemySpawnSergeantWounded"], &"sergeant_wounded")
	assert_eq(gallery.spawn_kinds[&"EnemySpawnArcher1"], &"crossbowman")
	var hall: Room = autofree(Main.room_scene(&"hall_of_locks").instantiate())
	assert_eq(hall.spawn_kinds[&"EnemySpawnCaptain"], &"captain")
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


func test_a_warden_stands_taller_than_a_man_and_fits_his_niche() -> void:
	var dress: Dress = load(DRESSES + "warden.tres")
	assert_almost_eq(dress.height, WARDEN_HEIGHT, 0.001)
	var figure := UnitVisual.new()
	figure.dress = dress
	add_child_autofree(figure)
	var box := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in figure.model().find_children("*", "MeshInstance3D", true, false):
		var part: AABB = mesh.global_transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	assert_almost_eq(box.end.y, WARDEN_HEIGHT, 0.12, "his top")
	# In idle, arms down: his hands and the rigid pieces, the bar in his hand among them, within the
	# niche's width (the body's own bounds are its rest pose's, arms out, so the hands are measured by
	# their bones).
	await wait_physics_frames(2)
	var skeleton := figure.model().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var reach: float = 0.0
	for bone: StringName in [&"DEF-hand.L", &"DEF-hand.R"]:
		reach = maxf(reach, absf((skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone))).origin.x))
	for attachment: Node in figure.model().find_children("*", "BoneAttachment3D", true, false):
		for mesh: MeshInstance3D in attachment.find_children("*", "MeshInstance3D", true, false):
			if (mesh.mesh as ArrayMesh).get_blend_shape_count() > 0:
				continue  # cloth: its bounds hold its stretched shapes too; the skirt hangs within the arms
			var part: AABB = mesh.global_transform * mesh.get_aabb()
			reach = maxf(reach, maxf(-part.position.x, part.end.x))
	assert_lt(reach, NICHE_HALF_WIDTH, "his reach either side")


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


## A frozen figure holds one pose, as a statue; released, it moves again.
func test_a_frozen_figure_holds_still_and_moves_again_once_released() -> void:
	var warden: Unit = add_child_autofree(Encounter.kind_scene(&"warden").instantiate())
	await wait_physics_frames(2)
	var visual: UnitVisual = _visual(warden)
	visual.frozen = true
	await wait_process_frames(2)
	var still: Array[Transform3D] = []
	for sample: int in 3:
		still.append(_hand(visual))
		await wait_seconds(0.4)
	assert_true(still[0].is_equal_approx(still[1]) and still[1].is_equal_approx(still[2]), "the pose holds")
	visual.frozen = false
	var first: Transform3D = _hand(visual)
	await wait_seconds(0.6)
	assert_false(first.is_equal_approx(_hand(visual)), "the idle moves again")


func _hand(visual: UnitVisual) -> Transform3D:
	var skeleton := visual.model().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return skeleton.get_bone_global_pose(skeleton.find_bone(&"DEF-hand.R"))


## In the hall the four wardens stand frozen in their niches; the wheels, once the opening is heard,
## wake them, and they move.
func test_the_hall_s_wardens_stand_as_statues_until_the_wheels_wake_them() -> void:
	var state := CaveWay.quiet(PageBoot.haven_finished())
	state.set_flag(&"vault_cleared")
	state.room = &"hall_of_locks"
	state.entry = &"from_gallery"
	main = Story.boot(self, state)
	await wait_physics_frames(4)
	var encounter := main.find_child("Encounter") as Encounter
	var wardens: Array[Unit] = []
	for marker: StringName in CaveDescent.WARDENS:
		var warden: Unit = encounter.enemy_named(marker)
		wardens.append(warden)
		assert_true(_visual(warden).frozen, "%s stands as a statue" % marker)
	for unit: Unit in main.enemies:
		if not unit in wardens:
			assert_false(_visual(unit).frozen, "%s is no statue" % unit.name)
	await CaveWay.fell_the_awake(self, main)
	await CaveWay.open_the_lock(self, main)
	for warden: Unit in wardens:
		assert_false(_visual(warden).frozen, "%s is woken" % warden.name)


## In the gallery the wounded sergeant sits in his bay, against its back wall, while he stands staged;
## a scene's pose is shown over it, and released, he sits again.
func test_the_wounded_sergeant_sits_in_his_bay_while_staged() -> void:
	var state := PageBoot.haven_finished()
	state.set_flag(&"vault_cleared")
	state.room = &"flooded_gallery"
	state.entry = &"start"
	main = Story.boot(self, state)
	await wait_physics_frames(4)
	var encounter := main.find_child("Encounter") as Encounter
	var sergeant: Unit = encounter.enemy_named(&"EnemySpawnSergeantWounded")
	assert_true(encounter.is_staged(sergeant))
	var visual: UnitVisual = _visual(sergeant)
	assert_eq(visual.clip(), &"sit")
	assert_false(visual.frozen, "he is no statue")
	var seat := main.room.find_child("SergeantsSeat", true, false) as Node3D
	assert_not_null(seat, "the block he sits on")
	if seat != null:
		# Along his back (he faces into the bay from its west wall).
		var behind: float = (seat.global_position - sergeant.global_position).dot(sergeant.global_basis.z)
		assert_between(behind, 0.25, 0.5, "the seat under his hips, behind his feet")
	visual.posed = &"talk"
	await wait_process_frames(2)
	assert_eq(visual.clip(), &"talk")
	visual.posed = &""
	await wait_process_frames(2)
	assert_eq(visual.clip(), &"sit", "seated again")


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


func test_the_sergeant_and_the_captain_speak_with_their_own_portraits() -> void:
	var speakers: Dictionary = {"The sergeant": "sergeant_wounded", "The captain": "captain"}
	for speaker: String in speakers:
		var dress: Dress = load(DRESSES + speakers[speaker] + ".tres")
		assert_not_null(Portraits.of_speaker(speaker), speaker)
		assert_eq(Portraits.of_speaker(speaker), Portraits.of_dress(dress), speaker)
	assert_ne(Portraits.of_speaker("The sergeant"), Portraits.BY_NAME["sergeant"], "his own face, bare-headed")


func _boot_below(room_id: StringName) -> Encounter:
	var state := CaveWay.quiet(PageBoot.haven_finished())
	state.set_flag(&"vault_cleared")
	state.room = room_id
	state.entry = &"start"
	main = Story.boot(self, state)
	await wait_physics_frames(4)
	return main.find_child("Encounter") as Encounter


## Dismissed (sent away by a scene), a staged figure is staged no longer: the seated sergeant stands
## and walks, a statue thaws.
func test_a_dismissed_figure_stands_and_moves_again() -> void:
	var encounter: Encounter = await _boot_below(&"flooded_gallery")
	var sergeant: Unit = encounter.dismiss(&"EnemySpawnSergeantWounded")
	await wait_process_frames(2)
	assert_false(_visual(sergeant).staged, "the sergeant is no longer staged")
	assert_ne(_visual(sergeant).clip(), &"sit", "he stands")
	sergeant.velocity = Vector3(1.0, 0, 0)
	await wait_process_frames(3)
	assert_eq(_visual(sergeant).clip(), &"walk", "and walks")
	Story.finish(main)
	encounter = await _boot_below(&"hall_of_locks")
	var warden: Unit = encounter.dismiss(&"EnemySpawnWarden1")
	await wait_process_frames(2)
	assert_false(_visual(warden).frozen, "the statue thaws")
	assert_false(_visual(warden).staged)


## A scripted fight's end stands its enemies where they are, staged again, out of the fight: a warden
## so left in the middle of the hall stands as a figure at rest, not frozen as a statue out of its
## niche (nor would a seated figure sit on nothing): only the room's own staging, in a figure's set
## place, shows its statue or its staged clip.
func test_a_scripted_fight_ends_with_its_wardens_at_rest_not_frozen() -> void:
	var encounter: Encounter = await _boot_below(&"hall_of_locks")
	var names: Array[StringName] = [&"EnemySpawnWarden1"]
	encounter.begin_scripted_fight(names, 0.5)
	var warden: Unit = encounter.enemy_named(&"EnemySpawnWarden1")
	assert_false(_visual(warden).frozen, "woken into the fight")
	await wait_seconds(1.2)
	assert_false(encounter.is_scripted_fight_on())
	assert_true(encounter.is_staged(warden), "staged again")
	assert_false(_visual(warden).frozen, "not a statue out of its niche")
	assert_false(_visual(warden).staged, "nor posed as staged")
	await wait_process_frames(2)
	assert_eq(_visual(warden).clip(), &"idle")


## The night's staged figures (the boy and the looters in the street; Malakor, the Blood-Forged and
## the looters at the gate) carry neither hook: they stand at rest, breathing, as before.
func test_the_nights_staged_figures_are_untouched_by_the_statue_and_seat() -> void:
	for state: GameState in [Night.beginning([&"night_begun"]), Night.at_the_way()]:
		main = Story.boot(self, state)
		await wait_physics_frames(4)
		var encounter := main.find_child("Encounter") as Encounter
		var staged: int = 0
		for enemy: Unit in main.enemies:
			if not encounter.is_staged(enemy):
				continue
			staged += 1
			var visual: UnitVisual = _visual(enemy)
			assert_false(visual.stands_as_statue, enemy.name)
			assert_eq(visual.staged_clip, &"", enemy.name)
			assert_false(visual.frozen, enemy.name)
			assert_eq(visual.clip(), &"idle", enemy.name)
		assert_gt(staged, 0, "%s has staged figures" % main.room.room_id)
		Story.finish(main)
		main = null


## The wardens' stone is a warm umber-grey, darker than Gonzalo's grey wool and Álvar's white habit,
## of a hue far from the crossbowman's blue, and not a neutral grey (the hue test above skips greys).
func test_the_wardens_stone_is_warm_and_darker_than_the_greys_and_the_white() -> void:
	var warden: Dress = load(DRESSES + "warden.tres")
	var gonzalo: Dress = load(DRESSES + "gonzalo.tres")
	var alvar: Dress = load(DRESSES + "alvar.tres")
	var crossbowman: Dress = load(DRESSES + "crossbowman.tres")
	for region: Dress.Region in [Dress.Region.TUNIC, Dress.Region.SKIRT]:
		var stone: Color = _square(warden, region)
		var label: String = Dress.Region.keys()[region]
		assert_lt(stone.get_luminance(), _square(gonzalo, Dress.Region.TUNIC).get_luminance() * STONE_DARKER, "%s darker than Gonzalo's" % label)
		assert_lt(stone.get_luminance(), _square(alvar, Dress.Region.TUNIC).get_luminance() * STONE_DARKER, "%s darker than Álvar's" % label)
		assert_gt(stone.s, STONE_WARMTH.x, "%s is no neutral grey" % label)
		assert_between(stone.h * 360.0, STONE_WARMTH.y, STONE_WARMTH.z, "%s is a warm hue" % label)
		var blue: float = _square(crossbowman, Dress.Region.TUNIC).h
		assert_gt(absf(fposmod(stone.h - blue + 0.5, 1.0) - 0.5) * 360.0, 90.0, "%s far from the jack's blue" % label)


## A warden wears bronze that shows from above: a crested helm, a collar across the shoulders, cuffs;
## and his mace is held in his fist in idle, hanging down from it, not away from it.
func test_a_wardens_bronze_and_mace_are_part_of_him() -> void:
	var dress: Dress = load(DRESSES + "warden.tres")
	var files: Array = dress.gear.map(func(piece: GearPiece) -> String: return piece.scene.resource_path.get_file())
	for piece: String in ["warden_helm.glb", "warden_cuff_l.glb", "warden_cuff_r.glb", "warden_bar.glb"]:
		assert_has(files, piece)
	var figure := UnitVisual.new()
	figure.dress = dress
	add_child_autofree(figure)
	await wait_physics_frames(2)
	var skeleton := figure.model().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var fist: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"DEF-hand.R"))).origin
	var bar := figure.model().find_child("warden_bar", true, false) as Node3D
	var mesh := bar.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box: AABB = mesh.global_transform * mesh.get_aabb()
	assert_true(box.grow(MACE_GRIP).has_point(fist), "the fist on the mace")
	assert_lt(box.position.y, fist.y - 0.4, "the mace hangs down from the fist")
	assert_lt(Vector2(box.get_center().x - fist.x, box.get_center().z - fist.z).length(), 0.2, "below the fist, not away from it")


## The captain's rank shows from the front and from above, not only from behind: a violet sash across
## his chest and a violet crest on his helmet, besides the cloak; and his portrait shows the violet.
func test_the_captains_rank_shows_from_the_front_and_in_his_portrait() -> void:
	var dress: Dress = load(DRESSES + "captain.tres")
	var files: Array = dress.gear.map(func(piece: GearPiece) -> String: return piece.scene.resource_path.get_file())
	for piece: String in ["captain_chest.glb", "captain_crest.glb", "mantle.glb", "helmet.glb"]:
		assert_has(files, piece)
	var violet: Color = _square(dress, Dress.Region.TRIM)
	var image: Image = (load("res://assets/portraits/captain.png") as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	var seen: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.s > 0.3 and pixel.v > 0.15 and absf(fposmod(pixel.h - violet.h + 0.5, 1.0) - 0.5) * 360.0 < 20.0:
				seen += 1
	assert_gt(seen, PORTRAIT_VIOLET, "violet pixels in his portrait: %d" % seen)


## At rest the crossbowman carries his crossbow slung across his shoulders, wider than his hat's brim,
## so it shows from above; he takes it in hand to aim and to span it (`cast`, `feed`), and slings it
## again after.
func test_the_crossbow_is_slung_at_rest_and_in_hand_to_shoot() -> void:
	var crossbowman: Unit = add_child_autofree(Encounter.kind_scene(&"crossbowman").instantiate())
	await wait_physics_frames(2)
	var visual: UnitVisual = _visual(crossbowman)
	var held := visual.model().find_child("crossbow", true, false) as Node3D
	var slung := visual.model().find_child("crossbow_slung", true, false) as Node3D
	assert_not_null(held)
	assert_not_null(slung)
	if held == null or slung == null:
		return
	assert_true(slung.visible and not held.visible, "slung at rest")
	var mesh := slung.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box: AABB = mesh.global_transform * mesh.get_aabb()
	var hat := visual.model().find_child("kettle_hat", true, false) as Node3D
	var brim: AABB = (hat.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
	assert_gt(box.size.x, brim.size.x * hat.global_transform.basis.get_scale().x + 0.1, "wider than the brim")
	assert_gt(box.end.y, 1.3, "across the shoulders")
	(crossbowman.get_node(^"Ranged") as RangedAttack).shot.emit(null, null)
	await wait_process_frames(2)
	assert_true(held.visible and not slung.visible, "in hand to aim")
	await wait_seconds(UnitVisual.ONE_SHOT_TIME)
	assert_eq(visual.clip(), &"feed")
	assert_true(held.visible and not slung.visible, "in hand to span")
	await wait_seconds(UnitVisual.SPAN_TIME)
	assert_eq(visual.clip(), &"idle")
	assert_true(slung.visible and not held.visible, "slung again")


## The wounded sergeant reads as a hurt man sitting: a linen bandage round his bare head, a pale splint,
## and by him on the floor the lamp his men left him (the `lamp` piece, its flame at the spout), whose
## warm light, baked, falls on him and his bay.
func test_the_wounded_sergeant_has_his_bandage_and_a_light_by_him() -> void:
	var dress: Dress = load(DRESSES + "sergeant_wounded.tres")
	assert_eq(dress.head.scene.resource_path.get_file(), "head_sergeant_wounded.glb", "a head of his own, bandaged")
	assert_gt(_square(dress, Dress.Region.EYE_WHITE).get_luminance(), 0.8, "pale linen")
	var encounter: Encounter = await _boot_below(&"flooded_gallery")
	var sergeant: Unit = encounter.enemy_named(&"EnemySpawnSergeantWounded")
	var candle := main.room.find_child("SergeantsLamp", true, false) as Node3D
	assert_not_null(candle, "a lamp by him")
	assert_null(main.room.find_child("SergeantsCandle", true, false), "not a candle")
	if candle != null:
		assert_eq(candle.scene_file_path.get_file(), "lamp.glb", "the kit's lamp")
	var light := main.room.find_child("SergeantsLight", true, false) as OmniLight3D
	assert_not_null(light, "its light")
	if candle == null or light == null:
		return
	assert_lt(candle.global_position.distance_to(sergeant.global_position), 1.0)
	assert_lt(light.global_position.distance_to(sergeant.global_position + Vector3(0, 0.8, 0)), 1.2)
	assert_eq(light.light_bake_mode, Light3D.BAKE_STATIC, "baked: the room's real-time lights are spent")
	assert_gt(light.light_color.r, light.light_color.b, "warm")
	var flame := light.get_node_or_null(^"Flame") as Node3D
	assert_not_null(flame, "its flame")
	if flame != null:
		var spout: Vector3 = candle.global_transform * Vector3(0.135, 0.08, 0.0)
		assert_lt(flame.global_position.distance_to(spout), 0.05, "the flame burns at the lamp's spout")
