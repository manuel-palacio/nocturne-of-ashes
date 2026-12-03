# tests/visual/test_kit.gd
extends GutTest
## The stone kit made by `tools/blender/kit.py`: every piece loads, stays under the triangle cap, fills
## the footprint it is made for, blocks movement only where it should, and is drawn only with the seven
## shared materials.

const KIT_DIR: String = "res://assets/kit/"
const MAX_TRIANGLES: int = 2000
const TOLERANCE: float = 0.05
## Each piece's drawn bounds, smallest and largest corner, in metres: the origin is at floor level in the
## middle of the piece's footprint, and the side that faces the room is +z.
const BOUNDS: Dictionary = {
	"floor_slab": [Vector3(-1, -0.1, -1), Vector3(1, 0, 1)],
	"wall": [Vector3(-1, 0, -0.25), Vector3(1, 4, 0.25)],
	"wall_brick": [Vector3(-1, 0, -0.25), Vector3(1, 4, 0.25)],
	"wall_corner": [Vector3(-0.25, 0, -0.25), Vector3(0.25, 4, 0.25)],
	"pillar": [Vector3(-0.4, 0, -0.4), Vector3(0.4, 4, 0.4)],
	"arch_horseshoe": [Vector3(-1, 0, -0.4), Vector3(1, 4, 0.4)],
	"arch_round": [Vector3(-2, 0, -0.4), Vector3(2, 4, 0.4)],
	"arch_segmental": [Vector3(-3, 0, -0.4), Vector3(3, 4, 0.4)],
	"vault_barrel": [Vector3(-2, 4, -1), Vector3(2, 6, 1)],
	"door_frame": [Vector3(-1, 0, -0.25), Vector3(1, 4, 0.3)],
	"door_leaf": [Vector3(-0.7, 0, -0.05), Vector3(0.7, 2.4, 0.09)],
	"stair_down": [Vector3(-1, -2.4, -2), Vector3(1, 0, 2)],
	"forge": [Vector3(-1.3, 0, -0.7), Vector3(1.3, 4, 0.7)],
	"embers": [Vector3(-0.75, 0.72, -0.35), Vector3(0.75, 0.81, 0.35)],
	"anvil": [Vector3(-0.42, 0, -0.25), Vector3(0.3, 0.82, 0.25)],
	"rack": [Vector3(-1, 0, -0.25), Vector3(1, 1.9, 0.25)],
	"barrel": [Vector3(-0.33, 0, -0.33), Vector3(0.33, 0.9, 0.33)],
	"bench": [Vector3(-0.8, 0, -0.2), Vector3(0.8, 0.5, 0.2)],
	"bars": [Vector3(-1, 0, -0.03), Vector3(1, 2.4, 0.03)],
	"sconce": [Vector3(-0.08, 1.9, -0.2), Vector3(0.08, 2.6, 0.2)],
	"lock_seal": [Vector3(-0.7, 0, -0.15), Vector3(0.7, 2.4, 0.15)],
	"house_front": [Vector3(-2, 0, -0.25), Vector3(2, 4, 0.33)],
	"house_front_b": [Vector3(-2, 0, -0.25), Vector3(2, 4, 0.33)],
	"window_glow": [Vector3(-0.45, 2.75, 0), Vector3(0.45, 3.5, 0)],
	"street_floor": [Vector3(-1, -0.1, -1), Vector3(1, 0, 1)],
	"street_floor_b": [Vector3(-1, -0.1, -1), Vector3(1, 0, 1)],
	"street_floor_c": [Vector3(-1, -0.1, -1), Vector3(1, 0, 1)],
	"street_drain": [Vector3(-1, -0.1, -1), Vector3(1, 0, 1)],
	"eave": [Vector3(-1, 3.85, -1.0), Vector3(1, 4.9, 0.65)],
	"well": [Vector3(-0.8, 0, -0.8), Vector3(0.8, 2.2, 0.8)],
	"cart": [Vector3(-1.6, 0, -0.85), Vector3(1.6, 1.0, 0.85)],
	"school_door": [Vector3(-2, 0, -0.25), Vector3(2, 4, 0.33)],
	"river_wall": [Vector3(-1, 0, -0.75), Vector3(1, 6.8, 0.9)],
	"gate_arch": [Vector3(-2, 0, -0.78), Vector3(2, 6.8, 0.78)],
	"gate_leaf": [Vector3(0, 0, -0.07), Vector3(1.3, 3.0, 0.07)],
	"cistern_pier": [Vector3(-0.505, -0.6, -0.505), Vector3(0.505, 4.0, 0.505)],
	"cistern_arch": [Vector3(-1.96, 2.46, -0.35), Vector3(1.96, 4.41, 0.35)],
	"collapsed_arch": [Vector3(-1.04, -0.6, -2.005), Vector3(1.28, 2.0, 1.79)],
	"water_surface": [Vector3(-2, 0, -2), Vector3(2, 0, 2)],
	"water_steps": [Vector3(-1, -0.55, -0.5), Vector3(1, 0, 0.5)],
	"ledge": [Vector3(-1, -0.6, -0.3), Vector3(1, 0.005, 0)],
	"lock_plinth": [Vector3(-0.45, 0, -0.45), Vector3(0.45, 1.0, 0.45)],
	"wheel_goth": [Vector3(-0.45, 0, -0.45), Vector3(0.46, 0.42, 0.45)],
	"wheel_moor": [Vector3(-0.48, 0, -0.48), Vector3(0.48, 0.36, 0.48)],
	"wheel_castile": [Vector3(-0.45, 0, -0.45), Vector3(0.46, 0.38, 0.45)],
	"wheel_glow": [Vector3(-0.42, 0.01, -0.42), Vector3(0.42, 0.01, 0.42)],
	"last_door": [Vector3(-3, 0, -0.45), Vector3(3, 4.6, 0.53)],
	"last_door_leaf": [Vector3(0, 0, -0.1), Vector3(1.56, 3.6, 0.6)],
	"last_door_leaf_east": [Vector3(-1.49, 0, -0.1), Vector3(0, 3.6, 0.6)],
	"door_bar": [Vector3(-1.7, -0.07, -0.07), Vector3(1.7, 0.07, 0.07)],
	"door_bar_iron": [Vector3(-1.7, -0.07, -0.07), Vector3(1.7, 0.07, 0.07)],
	"hung_locks_west": [Vector3(-1.45, 0.31, 0), Vector3(-0.02, 3.37, 0.12)],
	"hung_locks_east": [Vector3(0.02, 0.31, 0), Vector3(1.48, 3.37, 0.14)],
	"niche": [Vector3(-1, 0, -0.75), Vector3(1, 4, 0.28)],
	"inscribed_wall": [Vector3(-1, 0, -0.25), Vector3(1, 4, 0.26)],
	"candle": [Vector3(-0.08, 0, -0.08), Vector3(0.08, 0.12, 0.08)],
	"lamp": [Vector3(-0.1, 0, -0.075), Vector3(0.14, 0.075, 0.075)],
	"hall_floor": [Vector3(-7, -0.1, -7), Vector3(7, 0, 7)],
	"stepping_stone": [Vector3(-0.25, -0.12, -0.25), Vector3(0.25, 0.115, 0.25)],
	"flotsam": [Vector3(-0.9, -0.025, -0.75), Vector3(0.78, 0.05, 0.78)],
	"water_ring": [Vector3(-0.6, 0.004, -0.6), Vector3(0.6, 0.004, 0.6)],
	"screen_wall": [Vector3(-1.04, 0, -0.29), Vector3(1.04, 2.28, 0.29)],
	"doorway_block": [Vector3(-1, 0, -1.52), Vector3(1, 3, 1.52)],
	"fallen_block": [Vector3(-0.65, 0, -0.25), Vector3(0.65, 0.5, 0.25)],
	"vault_floor": [Vector3(-9, -0.1, -9), Vector3(9, 0, 9)],
	"vault_wall": [Vector3(-1.79, 0, -0.25), Vector3(1.79, 3, 0.29)],
	"vault_door": [Vector3(-1.79, -0.1, -0.25), Vector3(1.79, 3, 0.31)],
	"vault_pier": [Vector3(-0.51, 0, -0.51), Vector3(0.51, 3.25, 0.53)],
	"vault_rib": [Vector3(-0.18, -0.72, -0.8), Vector3(0.18, 0.86, 0.81)],
	"vault_block": [Vector3(-0.32, -0.17, -0.22), Vector3(0.32, 0.24, 0.22)],
	"rubble": [Vector3(-0.68, 0, -0.38), Vector3(0.6, 0.18, 0.38)],
	"well_shaft": [Vector3(-0.83, -1.6, -0.83), Vector3(0.83, 0, 0.83)],
	"kerb_stone": [Vector3(-0.46, 0, 0.79), Vector3(0.46, 0.62, 1.24)],
	"kerb_stone_cracked": [Vector3(-0.46, 0, 0.79), Vector3(0.49, 0.62, 1.5)],
	"seal_stone": [Vector3(-0.36, -0.04, -0.36), Vector3(0.36, 0.025, 0.36)],
	"seal_stone_open": [Vector3(-0.36, -0.04, -0.36), Vector3(0.36, 0.025, 0.36)],
	"seal_glow": [Vector3(-0.21, 0, -0.21), Vector3(0.21, 0, 0.21)],
	"casket_open": [Vector3(-0.105, 0, -0.125), Vector3(0.105, 0.245, 0.07)],
	"conduit_mouth": [Vector3(-1.79, -0.1, -0.25), Vector3(1.79, 3, 0.3)],
	"arch_stone": [Vector3(-0.34, -0.21, -0.25), Vector3(0.34, 0.12, 0.29)],
	"passage": [Vector3(-1.65, 0, -1), Vector3(1.65, 3, 1)],
	"passage_end": [Vector3(-1.65, 0, -1.4), Vector3(1.65, 3, 1)],
	"passage_floor": [Vector3(-1.25, -0.1, -1), Vector3(1.25, 0, 1)],
}
## Pieces that block nothing (in the first lock: its ribs and loose blocks are overhead and fall, the
## rubble is a hand high, and the well's shaft, the seals, the arch's stones and the open casket on the
## kerb stand where no one walks): the vault and the eaves are overhead, the sconce, the seal and a burning
## window's glow lie flat on a wall, the embers lie in the forge's pan, and a door's own body
## (`scenes/rooms/door.tscn`) does the door's blocking. In the Cave: the arch between cistern piers is
## overhead, the water's face and the ledge's edge are drawn over what blocks (the bed, the floor), a
## wheel and its glow are a `Wheel`'s (its own shape is clicked), and the bars, the hung locks, the
## candle and the lamp lie on what holds them.
const OPEN: Array[String] = ["vault_barrel", "door_leaf", "sconce", "lock_seal", "embers", "eave", "window_glow",
	"cistern_arch", "water_surface", "ledge", "wheel_goth", "wheel_moor", "wheel_castile", "wheel_glow", "door_bar", "door_bar_iron",
	"hung_locks_west", "hung_locks_east", "candle", "lamp", "fallen_block", "stepping_stone", "flotsam", "water_ring",
	"vault_rib", "vault_block", "rubble", "well_shaft", "seal_stone", "seal_stone_open", "seal_glow", "arch_stone", "casket_open"]
## Blocking pieces a click passes through, to whatever lies beyond: the wall nearest the camera is
## not drawn, a grille is seen through, and a click on the stairwell means the floor. The others stop a
## click where they stand.
## The house fronts, the School's door, the river wall, its gate and the gate's open leaves are walls
## too, cut like them.
## In the Cave the walls are the niche's, the inscription's, the last door's and the deep doorway's
## blocks, cut like walls; a click on a lock's plinth reaches its wheel.
const CLICK_THROUGH: Array[String] = ["wall", "wall_brick", "wall_corner", "door_frame", "bars", "stair_down",
	"house_front", "house_front_b", "school_door", "river_wall", "gate_arch", "gate_leaf", "lock_plinth", "last_door", "last_door_leaf", "last_door_leaf_east",
	"niche", "inscribed_wall", "doorway_block", "vault_wall", "vault_door", "vault_pier", "conduit_mouth", "passage", "passage_end"]
## The click ray tests only this layer (`Picker`).
const WORLD_LAYER: int = 0b001
const WALLS_LAYER: int = 0b100
## What a unit bumps into (`unit_base.tscn`), and the size of one.
const UNIT_MASK: int = 0b101
const UNIT_RADIUS: float = 0.35
const UNIT_HEIGHT: float = 1.8
## Where the pieces stand in the physics tests, one per spot, far enough apart not to touch.
const SPACING: float = 12.0
const MATERIALS: Array[String] = ["stone", "brick", "plaster", "wood", "iron", "ember", "water", "brass", "seal"]
## The water's effective glow at most: its emission's brightness times its energy.
const WATER_GLOW: float = 0.25
const MAX_TEXTURE: int = 1024


func _piece(piece_name: String) -> Node3D:
	var scene := load(KIT_DIR + piece_name + ".glb") as PackedScene
	return add_child_autofree(scene.instantiate()) as Node3D


## `piece_name` placed `SPACING` metres along x per `slot`, in the physics world.
func _placed(piece_name: String, slot: int) -> Node3D:
	var piece: Node3D = _piece(piece_name)
	piece.position = Vector3(slot * SPACING, 0, 0)
	return piece


## Whether a unit standing at `at` (relative to `piece`) touches anything it would bump into.
func _unit_blocked(piece: Node3D, at: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = UNIT_RADIUS
	shape.height = UNIT_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = UNIT_MASK
	query.transform = Transform3D(Basis(), piece.position + at + Vector3(0, UNIT_HEIGHT / 2 + 0.05, 0))
	return not piece.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Whether a unit walking from `from` to `to` (relative to `piece`, 5 cm steps) is stopped on the way.
func _walk_blocked(piece: Node3D, from: Vector3, to: Vector3) -> bool:
	var steps: int = ceili(from.distance_to(to) / 0.05)
	for i: int in steps + 1:
		if _unit_blocked(piece, from.lerp(to, float(i) / steps)):
			return true
	return false


## What a straight-down ray at `at` (relative to `piece`) hits on `mask`, or an empty dictionary.
func _ray_down(piece: Node3D, at: Vector3, mask: int) -> Dictionary:
	var origin: Vector3 = piece.position + Vector3(at.x, 20.0, at.z)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 40.0, mask)
	return piece.get_world_3d().direct_space_state.intersect_ray(query)


## The middle of each collision shape of `piece`, relative to the piece.
func _shape_centres(piece: Node3D) -> Array[Vector3]:
	var centres: Array[Vector3] = []
	for node: Node in piece.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var points: PackedVector3Array = (shape.shape as ConvexPolygonShape3D).points
		var sum := Vector3.ZERO
		for point: Vector3 in points:
			sum += point
		centres.append(piece.global_transform.affine_inverse() * shape.global_transform * (sum / points.size()))
	return centres


func _meshes(piece: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
		found.append(node as MeshInstance3D)
	return found


func test_every_piece_exists_and_loads() -> void:
	var files: Array = Array(DirAccess.get_files_at(KIT_DIR)).filter(
			func(file: String) -> bool: return file.get_extension() == "glb")
	files.sort()
	var expected: Array = BOUNDS.keys().map(func(piece_name: String) -> String: return piece_name + ".glb")
	expected.sort()
	assert_eq(files, expected, "the kit holds exactly the pieces of the table")
	for piece_name: String in BOUNDS:
		assert_true(ResourceLoader.exists(KIT_DIR + piece_name + ".glb"), piece_name)
		var piece: Node3D = _piece(piece_name)
		assert_not_null(piece, piece_name)
		assert_gt(_meshes(piece).size(), 0, "%s has a mesh" % piece_name)


func test_each_piece_is_under_the_triangle_cap() -> void:
	for piece_name: String in BOUNDS:
		var triangles: int = 0
		for mesh: MeshInstance3D in _meshes(_piece(piece_name)):
			for surface: int in mesh.mesh.get_surface_count():
				triangles += mesh.mesh.surface_get_array_index_len(surface) / 3
		assert_gt(triangles, 0, piece_name)
		assert_lt(triangles, MAX_TRIANGLES, piece_name)


func test_each_piece_fits_its_footprint_and_height() -> void:
	for piece_name: String in BOUNDS:
		var piece: Node3D = _piece(piece_name)
		var box := AABB()
		var first: bool = true
		for mesh: MeshInstance3D in _meshes(piece):
			var part: AABB = piece.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
		var expected: Array = BOUNDS[piece_name]
		for axis: int in 3:
			assert_almost_eq(box.position[axis], (expected[0] as Vector3)[axis], TOLERANCE,
					"%s: lowest %s" % [piece_name, "xyz"[axis]])
			assert_almost_eq(box.end[axis], (expected[1] as Vector3)[axis], TOLERANCE,
					"%s: highest %s" % [piece_name, "xyz"[axis]])


func test_blocking_pieces_have_a_collision_shape_and_open_ones_none() -> void:
	for piece_name: String in BOUNDS:
		var piece: Node3D = _piece(piece_name)
		var bodies: Array[Node] = piece.find_children("*", "CollisionObject3D", true, false)
		var shapes: Array[Node] = piece.find_children("*", "CollisionShape3D", true, false)
		if piece_name in OPEN:
			assert_eq(bodies.size(), 0, "%s blocks nothing" % piece_name)
			assert_eq(shapes.size(), 0, "%s has no shape" % piece_name)
			continue
		assert_gt(shapes.size(), 0, "%s has a collision shape" % piece_name)
		for shape: CollisionShape3D in shapes:
			assert_not_null(shape.shape, "%s: %s" % [piece_name, shape.name])
			assert_true(shape.get_parent() is StaticBody3D, "%s: %s hangs from a static body" % [piece_name, shape.name])
		for body: CollisionObject3D in bodies:
			assert_has([WORLD_LAYER, WALLS_LAYER], body.collision_layer, "%s: %s is on world or walls" % [piece_name, body.name])
			assert_eq(body.collision_mask, 0, "%s: %s looks for nothing" % [piece_name, body.name])


func test_clicks_pass_through_walls_grilles_and_stairwells_and_stop_on_the_rest() -> void:
	var slot: int = 0
	for piece_name: String in BOUNDS:
		if piece_name in OPEN:
			continue
		var piece: Node3D = _placed(piece_name, slot)
		slot += 1
		await wait_physics_frames(1)
		for centre: Vector3 in _shape_centres(piece):
			var stops_units: bool = not _ray_down(piece, centre, UNIT_MASK).is_empty()
			assert_true(stops_units, "%s: units bump into its shape at %s" % [piece_name, centre])
			var click: Dictionary = _ray_down(piece, centre, WORLD_LAYER)
			if piece_name in CLICK_THROUGH:
				assert_true(click.is_empty(), "%s: a click at %s passes through" % [piece_name, centre])
			else:
				assert_false(click.is_empty(), "%s: a click at %s stops on it" % [piece_name, centre])


func test_a_click_on_the_stairwell_lands_on_the_floor_plane() -> void:
	var stair: Node3D = _placed("stair_down", 0)
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.position = stair.position + Vector3(0, 10, 4)
	camera.look_at(stair.position + Vector3(0, -1.2, 0))
	camera.make_current()
	await wait_physics_frames(1)
	var screen: Vector2 = camera.unproject_position(stair.position + Vector3(0, -1.2, 0))
	var ground: Variant = Picker.ground_at(camera, screen)
	assert_not_null(ground)
	assert_almost_eq((ground as Vector3).y, 0.0, 0.01, "at floor level, not on a collider over the steps")


func test_a_unit_walks_through_the_openings_and_not_through_walls_piers_bars_or_the_stair() -> void:
	var pieces: Dictionary = {}
	var slot: int = 0
	for piece_name: String in ["arch_horseshoe", "arch_round", "door_frame", "wall", "wall_corner", "pillar", "bars", "stair_down",
			"house_front", "house_front_b", "school_door", "river_wall", "gate_arch", "well", "cart"]:
		pieces[piece_name] = _placed(piece_name, slot)
		slot += 1
	await wait_physics_frames(1)
	for opening: String in ["arch_horseshoe", "arch_round", "door_frame"]:
		assert_false(_walk_blocked(pieces[opening], Vector3(0, 0, 2), Vector3(0, 0, -2)), "through %s" % opening)
	assert_true(_walk_blocked(pieces["arch_horseshoe"], Vector3(-2, 0, 0), Vector3(2, 0, 0)), "not through the horseshoe's jambs")
	assert_true(_walk_blocked(pieces["arch_round"], Vector3(-3, 0, 0), Vector3(3, 0, 0)), "not through the round arch's jambs")
	assert_true(_walk_blocked(pieces["door_frame"], Vector3(-0.85, 0, 2), Vector3(-0.85, 0, -2)), "not through the door frame's wall")
	for solid: String in ["wall", "wall_corner", "pillar"]:
		assert_true(_walk_blocked(pieces[solid], Vector3(0, 0, 2), Vector3(0, 0, -2)), "not through %s" % solid)
	for x: float in [-0.95, -0.5, 0.0, 0.5, 0.95]:
		assert_true(_walk_blocked(pieces["bars"], Vector3(x, 0, 1), Vector3(x, 0, -1)), "the bars stop a unit at x = %.2f" % x)
	assert_true(_unit_blocked(pieces["bars"], Vector3(0.95, 0, 0)), "the bars span their 2 m")
	assert_false(_unit_blocked(pieces["bars"], Vector3(1.4, 0, 0)), "and no further")
	assert_true(_walk_blocked(pieces["stair_down"], Vector3(0, 0, 3), Vector3(0, 0, 0)), "not into the stair's mouth")
	for x: float in [-2.0, 2.0]:
		assert_true(_walk_blocked(pieces["stair_down"], Vector3(x, 0, 0), Vector3(0, 0, 0)), "not in over its side from x = %d" % x)
	assert_true(_walk_blocked(pieces["stair_down"], Vector3(0, 0, -3), Vector3(0, 0, -1)), "not in from behind, over its low end")
	# The street's pieces: a house's door is shut and the School's is a `Door`'s to open, so neither
	# lets a unit through; the gate's passage takes a unit in, under the arch, but not out beyond it.
	for solid: String in ["house_front", "house_front_b", "river_wall"]:
		for x: float in [-0.8, 0.0, 0.8]:
			assert_true(_walk_blocked(pieces[solid], Vector3(x, 0, 2), Vector3(x, 0, -2)), "not through %s at x = %.1f" % [solid, x])
	assert_true(_walk_blocked(pieces["school_door"], Vector3(0, 0, 2), Vector3(0, 0, -2)), "not through the School's doorway")
	assert_false(_walk_blocked(pieces["gate_arch"], Vector3(0, 0, 2), Vector3(0, 0, -0.1)), "into the gate's passage")
	assert_true(_walk_blocked(pieces["gate_arch"], Vector3(0, 0, 2), Vector3(0, 0, -2)), "not out beyond the gate")
	assert_true(_walk_blocked(pieces["gate_arch"], Vector3(-1.7, 0, 2), Vector3(-1.7, 0, -2)), "not through the gate's wall")
	for prop: String in ["well", "cart"]:
		assert_true(_walk_blocked(pieces[prop], Vector3(-3, 0, 0), Vector3(3, 0, 0)), "not through the %s" % prop)


## The Cave's pieces that stand in a unit's way: the cistern's piers, the collapsed arch (cover), the
## last door, the niche's wall and the deep doorway's blocks; a unit walks down the steps into the water.
func test_the_caves_pieces_stop_a_unit_where_they_stand() -> void:
	var pieces: Dictionary = {}
	var slot: int = 0
	for piece_name: String in ["cistern_pier", "collapsed_arch", "last_door", "niche", "doorway_block", "water_steps",
			"last_door_leaf", "last_door_leaf_east"]:
		pieces[piece_name] = _placed(piece_name, slot)
		slot += 1
	await wait_physics_frames(1)
	assert_true(_walk_blocked(pieces["cistern_pier"], Vector3(-2, 0, 0), Vector3(2, 0, 0)), "not through a pier")
	for z: float in [-1.5, 0.0, 1.5]:
		assert_true(_walk_blocked(pieces["collapsed_arch"], Vector3(-3, 0, z), Vector3(3, 0, z)), "not through the fallen arch at z = %.1f" % z)
	for x: float in [-2.5, 2.5]:
		assert_true(_walk_blocked(pieces["last_door"], Vector3(x, 0, 2), Vector3(x, 0, -2)), "not through the last door's jambs at x = %.1f" % x)
	# Its doorway is open in the frame: its leaves, hung by their hinges, shut it (and swing open).
	assert_false(_walk_blocked(pieces["last_door"], Vector3(0, 0, 2), Vector3(0, 0, -2)), "through the frame's doorway")
	for x: float in [0.3, 1.2]:
		assert_true(_walk_blocked(pieces["last_door_leaf"], Vector3(x, 0, 1), Vector3(x, 0, -1)), "not through the west leaf at %.1f" % x)
		assert_true(_walk_blocked(pieces["last_door_leaf_east"], Vector3(-x, 0, 1), Vector3(-x, 0, -1)), "nor the east leaf")
	assert_true(_walk_blocked(pieces["niche"], Vector3(0, 0, 2), Vector3(0, 0, -2)), "not through the niche's back")
	assert_false(_unit_blocked(pieces["niche"], Vector3(0, 0, -0.05)), "a figure stands in the niche")
	assert_true(_walk_blocked(pieces["doorway_block"], Vector3(-3, 0, 0), Vector3(3, 0, 0)), "not through the doorway's block")
	var down: Dictionary = _ray_down(pieces["water_steps"], Vector3(0, 0, 0), WORLD_LAYER)
	assert_false(down.is_empty(), "the steps' ramp is underfoot")
	if not down.is_empty():
		assert_almost_eq((down["position"] as Vector3).y, (pieces["water_steps"] as Node3D).position.y + BED_HALF, 0.05, "halfway down")


## Halfway down the water's steps, in metres below the floor.
const BED_HALF: float = -0.275


func test_pieces_draw_only_with_the_shared_materials_and_textures() -> void:
	var shared: Array = MATERIALS.map(func(material: String) -> String:
			return "res://resources/materials/%s.tres" % material)
	for piece_name: String in BOUNDS:
		for mesh: MeshInstance3D in _meshes(_piece(piece_name)):
			for surface: int in mesh.mesh.get_surface_count():
				var material := mesh.get_active_material(surface) as BaseMaterial3D
				assert_not_null(material, "%s surface %d" % [piece_name, surface])
				if material == null:
					continue
				assert_has(shared, material.resource_path, "%s surface %d" % [piece_name, surface])
	for path: String in shared:
		var material := load(path) as BaseMaterial3D
		for texture: Texture2D in [material.albedo_texture, material.normal_texture]:
			assert_not_null(texture, path)
			assert_true(texture.resource_path.begins_with("res://assets/textures/"), texture.resource_path)
			assert_lte(maxi(texture.get_width(), texture.get_height()), MAX_TEXTURE, texture.resource_path)
			for side: int in [texture.get_width(), texture.get_height()]:
				assert_eq(side & (side - 1), 0, "%s is a power of two" % texture.resource_path)


## The kit materials share the ember's shader (emission on, multiplied), so that a browser compiles one
## shader for the whole kit; their own emission is black, so they give off no light (the water's is a
## faint glow).
func test_the_kit_materials_share_the_embers_flags_and_give_off_no_light() -> void:
	var ember := load("res://resources/materials/ember.tres") as BaseMaterial3D
	for material_name: String in MATERIALS:
		var material := load("res://resources/materials/%s.tres" % material_name) as BaseMaterial3D
		assert_true(material.emission_enabled, material_name)
		assert_eq(material.emission_operator, ember.emission_operator, material_name)
		assert_eq(material.emission_operator, BaseMaterial3D.EMISSION_OP_MULTIPLY, material_name)
		assert_eq(material.normal_enabled, ember.normal_enabled, material_name)
		assert_eq(material.texture_filter, ember.texture_filter, material_name)
		if material_name == "ember" or material_name == "seal":
			continue
		if material_name == "water":
			# The water's faint glow lifts it off black where no light reaches: its colour times its energy
			# (the effective glow, before the plaster texture it is multiplied by) stays faint. The bake
			# takes it in, but barely: the gallery's lightmap is 0.2 % brighter with it than without
			# (mean 0.0712 against 0.0710, measured in Task 3's fix round), which does not show.
			assert_lt(material.emission.get_luminance() * material.emission_energy_multiplier, WATER_GLOW,
					"the water glows faintly at most")
			continue
		assert_eq(material.emission, Color.BLACK, "%s gives off no light" % material_name)


## Each opening's half-width between its colliders: the arch bays' jambs stand 4 cm into the opening,
## the door frame's reveals do not.
const OPENING_HALF: Dictionary = {"arch_horseshoe": 0.56, "arch_round": 1.56, "arch_segmental": 2.56, "door_frame": 0.7,
	"vault_door": 1.1, "conduit_mouth": 0.8}


func test_a_unit_walks_through_the_openings_off_centre_too() -> void:
	var slot: int = 0
	for opening: String in OPENING_HALF:
		var piece: Node3D = _placed(opening, slot)
		slot += 1
		await wait_physics_frames(1)
		# As far to each side as a unit fits, less a centimetre where it would touch, and a centimetre
		# further, where it is stopped.
		var fits: float = OPENING_HALF[opening] - UNIT_RADIUS
		for side: float in [-1.0, 1.0]:
			var x: float = side * (fits - 0.01)
			assert_false(_walk_blocked(piece, Vector3(x, 0, 2), Vector3(x, 0, -2)), "through %s at x = %.2f" % [opening, x])
			x = side * (fits + 0.01)
			assert_true(_walk_blocked(piece, Vector3(x, 0, 2), Vector3(x, 0, -2)), "not through %s at x = %.2f" % [opening, x])


const KIT_IMPORT: String = "res://tools/kit_import.gd"


## A scene holding one box whose single surface carries a material named `material_name`.
func _scene_with_material(material_name: String) -> Node3D:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	var material := StandardMaterial3D.new()
	material.resource_name = material_name
	mesh.surface_set_material(0, material)
	var root: Node3D = autofree(Node3D.new())
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	root.add_child(instance)
	return root


func test_the_import_swaps_a_shared_material_and_refuses_an_unknown_one() -> void:
	var importer: GDScript = load(KIT_IMPORT)
	var good: Node3D = _scene_with_material("iron")
	assert_eq(importer.swap_materials(good), PackedStringArray(), "iron is a shared material")
	var mesh: Mesh = (good.get_child(0) as MeshInstance3D).mesh
	assert_eq(mesh.surface_get_material(0).resource_path, "res://resources/materials/iron.tres")
	var wrong: PackedStringArray = importer.swap_materials(_scene_with_material("irno"))
	assert_eq(wrong.size(), 1, "the misspelt material is reported")
	assert_string_contains(wrong[0] if not wrong.is_empty() else "", "\"irno\"")


## A piece without the second UV set would be left out of the light bake, so every piece's import
## asks for it (light baking "static lightmaps", 2) and runs the kit's import script.
func test_every_piece_is_imported_for_the_light_bake_by_the_kit_script() -> void:
	for piece_name: String in BOUNDS:
		var config := ConfigFile.new()
		assert_eq(config.load(KIT_DIR + piece_name + ".glb.import"), OK, piece_name)
		assert_eq(config.get_value("params", "meshes/light_baking", -1), 2, "%s: light baking" % piece_name)
		assert_eq(config.get_value("params", "import_script/path", ""), KIT_IMPORT, "%s: import script" % piece_name)
