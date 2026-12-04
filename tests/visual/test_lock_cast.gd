# tests/visual/test_lock_cast.gd
extends GutTest
## Who stands at the well of the first lock: Doña Sancha, the first Malakor forged, of the Blood-Forged
## and above them (their near-black, a long mantle lined in a pale cold silver-grey that no one else
## wears, shown as a collar, a broad band down her back and a hem, iron-grey hair under a bright circlet,
## a head of her own), fighting with Task 1's Rite brain; and Elena at
## the ninth seal, kneeling at her task (`kneel`), the casket set down open on the kerb while she kneels
## and shut in her hand again once she rises.

const DRESSES: String = "res://resources/dress/"
const SANCHA: String = "res://scenes/units/sancha.tscn"
## The square of her palette that lines her mantle, and the squares of every dress that colour cloth.
const LINING: Dress.Region = Dress.Region.STUBBLE
const CLOTH_SQUARES: Array[Dress.Region] = [Dress.Region.TUNIC, Dress.Region.SLEEVES, Dress.Region.SKIRT,
		Dress.Region.HOSE, Dress.Region.TRIM, Dress.Region.HAIR]
## Her lining against every other figure's cloth: at least this far apart in colour (RGB distance), and a
## cold colour (more blue than red) and pale (at least this luminance).
const LINING_APART: float = 0.12
const LINING_PALE: float = 0.55
## Her near-black: the Blood-Forged's, within this of their surcoat's luminance.
const NEAR_BLACK: float = 0.04
## In her 256 px portrait, found from the top of her head down the middle third of the picture: her face
## sampled `PORTRAIT_FACE` rows below the top of her head (its cheeks, for their brightness); under her
## crown (`PORTRAIT_CROWN` rows from the top) at least `PORTRAIT_HAIR` pixels of her iron-grey hair, grey
## (saturation under `PORTRAIT_GREY`, where skin is warmer) and darker than her face by `PORTRAIT_STEP`, so
## her head reads as hair, not bare; and within `PORTRAIT_BAND` rows of the top at least `PORTRAIT_CIRCLET`
## pixels of the circlet, grey and paler than her face by as much.
const PORTRAIT_FACE: Vector2i = Vector2i(85, 97)
const PORTRAIT_CROWN: Vector2i = Vector2i(3, 20)
const PORTRAIT_BAND: int = 45
const PORTRAIT_GREY: float = 0.18
const PORTRAIT_STEP: float = 0.08
const PORTRAIT_HAIR: int = 300
const PORTRAIT_CIRCLET: int = 100

var main: Main


func after_each() -> void:
	if main != null:
		Story.finish(main)
		main = null


func _visual(unit: Node) -> UnitVisual:
	return unit.get_node(^"Visual") as UnitVisual


func _square(dress: Dress, region: Dress.Region) -> Color:
	var image: Image = dress.palette.get_image()
	if image.is_compressed():
		image.decompress()
	return image.get_pixel(region * image.get_width() / Dress.Region.size(), 0)


func _files(dress: Dress) -> Array:
	return dress.gear.map(func(piece: GearPiece) -> String: return piece.scene.resource_path.get_file())


func test_her_kind_is_registered_and_fights_with_the_rite_brain() -> void:
	assert_true(Encounter.KINDS.has(&"sancha"))
	var scene: PackedScene = Encounter.kind_scene(&"sancha")
	assert_not_null(scene)
	if scene == null:
		return
	assert_eq(scene.resource_path, SANCHA)
	var her: Unit = autofree(scene.instantiate())
	assert_eq(her.display_name, "Doña Sancha")
	assert_true(her.named, "the fight's centre")
	assert_eq(her.faction, &"crusader", "she fights the party")
	assert_true(her.get_node(^"Brain") is RiteBrain)
	var gifts := her.get_node(^"Gifts") as GiftUser
	assert_false(gifts.pays_blood)
	var ids: Array = gifts.gifts.map(func(gift: Gift) -> StringName: return gift.id)
	assert_eq(ids, [&"baleful_eye", &"iron_sinew"])
	assert_true(gifts.gifts[0] is BalefulEye and gifts.gifts[1] is IronSinew)
	assert_gt((her.get_node(^"Melee") as MeleeAttack).windup, 0.0, "her heavy blow is wound up")
	assert_eq(_visual(her).dress.resource_path, DRESSES + "sancha.tres")
	var forged: Unit = autofree(Encounter.kind_scene(&"blood_forged").instantiate())
	assert_gt(her.move_speed, forged.move_speed, "fast, faster than the Blood-Forged")


func test_the_first_lock_spawns_her_at_her_marker() -> void:
	var room: Room = autofree(Main.room_scene(&"first_lock").instantiate())
	assert_eq(room.spawn_kinds[&"EnemySpawnSancha"], &"sancha")
	assert_eq(room.fight_centre, &"EnemySpawnSancha")
	for k: int in 4:
		assert_eq(room.spawn_kinds[StringName("EnemySpawnForged%d" % (k + 1))], &"blood_forged", "the four with her")


## She wears a head of her own, the Blood-Forged's near-black, and marks that no one else wears: the
## lined mantle and the circlet; the lining is pale and cold and unlike any other figure's cloth.
func test_her_dress_is_theirs_with_a_mark_no_one_else_wears() -> void:
	var dress: Dress = load(DRESSES + "sancha.tres")
	assert_eq(dress.head.scene.resource_path.get_file(), "head_sancha.glb")
	var files: Array = _files(dress)
	for piece: String in ["mantle_lined.glb", "circlet.glb", "sword.glb"]:
		assert_has(files, piece)
	var forged: Dress = load(DRESSES + "blood_forged.tres")
	assert_almost_eq(_square(dress, Dress.Region.TUNIC).get_luminance(), _square(forged, Dress.Region.TUNIC).get_luminance(),
			NEAR_BLACK, "their near-black")
	var lining: Color = _square(dress, LINING)
	assert_gt(lining.get_luminance(), LINING_PALE, "pale")
	assert_gt(lining.b, lining.r, "cold")
	for file: String in ResourceLoader.list_directory(DRESSES):
		if not file.ends_with(".tres") or file == "sancha.tres":
			continue
		var other: Dress = load(DRESSES + file)
		for piece: String in ["mantle_lined.glb", "circlet.glb"]:
			assert_does_not_have(_files(other), piece, "%s wears no %s" % [file, piece])
		for region: Dress.Region in CLOTH_SQUARES:
			var theirs: Color = _square(other, region)
			var apart: float = Vector3(lining.r - theirs.r, lining.g - theirs.g, lining.b - theirs.b).length()
			assert_gt(apart, LINING_APART, "her lining and %s's %s" % [file, Dress.Region.keys()[region]])


## Her mantle shows its lining from above: faces looking up (over her shoulders) are of the lining's square.
func test_her_mantles_lining_shows_from_above() -> void:
	var piece: GearPiece = load("res://resources/gear/mantle_lined.tres")
	assert_true(piece.cloth and piece.own_squares)
	var worn: Node = autofree(piece.scene.instantiate())
	var mesh := worn.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var up_lining: int = 0
	var up_other: int = 0
	for i: int in normals.size():
		if normals[i].y > 0.5:
			if int(uvs[i].x * UnitVisual.PALETTE_SQUARES) == LINING:
				up_lining += 1
			else:
				up_other += 1
	assert_gt(up_lining, up_other, "seen from above it is the lining")


func test_she_speaks_with_her_own_portrait_showing_her_mark() -> void:
	var dress: Dress = load(DRESSES + "sancha.tres")
	assert_not_null(Portraits.of_speaker("Sancha"))
	assert_eq(Portraits.of_speaker("Sancha"), Portraits.of_dress(dress))
	var texture: Texture2D = Portraits.of_dress(dress)
	if texture == null:
		return
	assert_eq(texture.get_size(), Vector2(256, 256))
	var image: Image = texture.get_image()
	if image.is_compressed():
		image.decompress()
	var columns: Vector2i = Vector2i(image.get_width() / 3, image.get_width() * 2 / 3)
	var top: int = 0
	while top < image.get_height() and image.get_pixel(image.get_width() / 2, top).v <= 0.25:
		top += 1
	var face: float = 0.0
	var count: int = 0
	for y: int in range(top + PORTRAIT_FACE.x, top + PORTRAIT_FACE.y):
		for x: int in range(image.get_width() / 2 - 12, image.get_width() / 2 + 12):
			face += image.get_pixel(x, y).v
			count += 1
	face /= maxf(count, 1)
	var hair: int = 0
	var circlet: int = 0
	for y: int in range(top, top + PORTRAIT_BAND):
		for x: int in range(columns.x, columns.y):
			var pixel: Color = image.get_pixel(x, y)
			if pixel.s >= PORTRAIT_GREY:
				continue
			if y >= top + PORTRAIT_CROWN.x and y < top + PORTRAIT_CROWN.y and pixel.v < face - PORTRAIT_STEP:
				hair += 1
			elif pixel.v > face + PORTRAIT_STEP:
				circlet += 1
	assert_gt(hair, PORTRAIT_HAIR, "her grey hair, darker than her face (%.2f): %d pixels" % [face, hair])
	assert_gt(circlet, PORTRAIT_CIRCLET, "her circlet, paler than her face: %d pixels" % circlet)


## Elena has a kneeling clip; held in it she is low (her head well below standing) and her casket is out
## of her hand; any other clip shows it.
func test_elena_kneels_and_her_casket_leaves_her_hand_while_she_kneels() -> void:
	var dress: Dress = load(DRESSES + "elena.tres")
	var figure := UnitVisual.new()
	figure.dress = dress
	add_child_autofree(figure)
	assert_true(figure.has_clip(&"kneel"))
	var casket := figure.model().find_child("casket", true, false) as Node3D
	assert_not_null(casket)
	await wait_physics_frames(2)
	var skeleton := figure.model().find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var standing: float = _head_height(skeleton)
	assert_true(casket.visible, "in her hand, standing")
	figure.resting = &"kneel"
	await wait_seconds(0.5)
	assert_eq(figure.clip(), &"kneel")
	assert_false(casket.visible, "set down while she kneels")
	assert_lt(_head_height(skeleton), standing - 0.45, "kneeling, her head low")
	figure.resting = &"talk"
	await wait_physics_frames(3)
	assert_true(casket.visible, "in her hand again")


func _head_height(skeleton: Skeleton3D) -> float:
	return (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"DEF-head"))).origin.y


## In the first lock the open casket lies on the kerb at `Mark_Casket`, shown only while Elena kneels kept
## at the ninth seal, facing it; let go, it is gone and the casket is in her hand.
func test_the_open_casket_lies_on_the_kerb_while_she_kneels_at_the_seal() -> void:
	var state: GameState = CaveWay.quiet(PageBoot.haven_finished())
	state.set_flag(&"vault_cleared")
	state.follow(&"elena")
	state.room = &"first_lock"
	state.entry = Room.START
	main = Story.boot(self, state)
	await wait_physics_frames(4)
	var open := main.room.find_child("CasketOpen", true, false) as Node3D
	assert_not_null(open, "the open casket")
	if open == null:
		return
	var mark := main.room.find_child("Mark_Casket", true, false) as Node3D
	assert_lt(open.global_position.distance_to(mark.global_position), 0.01, "on the kerb, at its mark")
	await wait_physics_frames(2)
	assert_false(open.is_visible_in_tree(), "not before she kneels")
	var runner := main.find_child("SceneRunner", true, false) as SceneRunner
	await runner.keep_in_place("elena", "Place_Seal", "kneel")
	await wait_physics_frames(3)
	var elena: Unit = runner.figure("elena")
	assert_eq(_visual(elena).clip(), &"kneel")
	var seal: Vector3 = (main.room.find_child("Seal9", true, false) as Node3D).global_position
	var ahead: Vector3 = -elena.global_basis.z
	var to_seal: Vector3 = (seal - elena.global_position) * Vector3(1, 0, 1)
	assert_gt(Vector2(ahead.x, ahead.z).normalized().dot(Vector2(to_seal.x, to_seal.z).normalized()), 0.95,
			"she faces the ninth seal")
	assert_true(open.is_visible_in_tree(), "set down open while she kneels")
	assert_false((_visual(elena).model().find_child("casket", true, false) as Node3D).visible, "not in her hand")
	runner.release_place("elena")
	await wait_physics_frames(3)
	assert_false(open.is_visible_in_tree(), "taken up again")
	assert_true((_visual(elena).model().find_child("casket", true, false) as Node3D).visible, "in her hand")
