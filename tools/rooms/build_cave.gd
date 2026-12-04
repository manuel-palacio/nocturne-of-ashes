extends "res://tools/rooms/build_streets.gd"
## Builds the two rooms of the Cave of Hercules below the first hall from the stone kit,
## `scenes/rooms/flooded_gallery.tscn` and `scenes/rooms/hall_of_locks.tscn`, and bakes their navmeshes
## and their water's regions into them:
##
##     godot --headless --path . -s tools/rooms/build_cave.gd -- [gallery|hall|both] [out=<dir>]
##
## With `out=` the scenes are written into that directory instead of over the rooms (a test builds them
## so and compares the bytes). It uses the streets' building blocks (`build_streets.gd`): kit pieces
## placed by name, markers, torches, doors, and the same normalising of ids, so a second run writes the
## same files byte for byte. The light is not baked here: rebake it afterwards with
## `ops/bake-light.sh` (see `tools/rooms/README.md`).
##
## The water: each `Water` is an unturned box whose edges lie on the 0.2 m cells (`Water.bake()`
## refuses any other); the room's own navmesh is baked with each box carved out (`Water.carve()`), and
## each water's region from the room's geometry clipped to its box (`Water.bake()`), so the two join
## along the box's edges where steps go down into it, and the piers and fallen arches standing in it
## are not walkable.

const WATER_SCRIPT := "res://src/rooms/water.gd"
const WHEEL_SCRIPT := "res://src/rooms/wheel.gd"
const LOCK_SCRIPT := "res://src/rooms/wheel_lock.gd"
## The water's face lies this far below the floor (the kit's `WATER_FACE`: two pale steps of each flight
## show over it); the bed is the kit's `BED`.
const WATER_LEVEL := -0.30
const BED := -0.55
const WATER_MATERIAL := "res://resources/materials/water.tres"
const DRIFT_SCRIPT := "res://src/rooms/water_drift.gd"
## A wall bay's face stands this far in front of its middle.
const WALL_HALF := 0.25
## The round hall: its walls' faces this far from its middle, and how far a corner is.
const APOTHEM := 7.0
## How far a wheel's plinth reaches from its middle, flat, in metres (its stepped base).
const PLINTH_RADIUS := 0.75
## The health of the gallery's men-at-arms (a crusader has 120): see `_gallery()`.
const MEN_HEALTH: int = 170
## The Blood a feed on anyone below the first hall gives (`Room.enemy_feed_value`).
const CAVE_FEED := 10

var _out_dir: String = ""
## The room being built's banks: the bare drops beside the open ends of its water's steps (`_bank()`),
## kept out of both bakes (`Water.add_banks()`).
var _banks: Array[PackedVector3Array] = []


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var which: String = "both"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("out="):
			_out_dir = argument.trim_prefix("out=")
		else:
			which = argument
	_shared()
	if which in ["gallery", "both"]:
		_gallery()
	if which in ["hall", "both"]:
		_hall()
	quit()
	return true


# ---- building blocks -----------------------------------------------------------------------------

## A kit piece at `at`, turned `turn_deg` about y, and lowered or raised to `y`.
func _piece(parent: Node, piece: String, node_name: String, at: Vector3, turn_deg: float = 0.0) -> Node3D:
	return _place(parent, piece, node_name, at, turn_deg)


## Floor slabs over the 2 m squares whose middles are (x, z) for x in `xs`, z in `zs`, their tops at `y`.
func _slabs(parent: Node3D, prefix: String, xs: Array, zs: Array, y: float = 0.0) -> void:
	var n := 1
	for z: float in zs:
		for x: float in xs:
			_place(parent, "floor_slab", "%s%d" % [prefix, n], Vector3(x, y, z))
			n += 1


## A rotation about y (degrees) that turns a piece's +z face to look along the flat `toward`.
static func _facing(toward: Vector3) -> float:
	return rad_to_deg(atan2(toward.x, toward.z))


## A marker turned to look along the flat `toward` (a unit placed by it faces that way).
func _facing_marker(node_name: String, at: Vector3, toward: Vector3) -> Marker3D:
	var marker := _marker(room, node_name, at)
	marker.rotation.y = atan2(-toward.x, -toward.z)
	return marker


func _water(node_name: String, rect: Rect2) -> Node3D:
	var water := Node3D.new()
	water.set_script(load(WATER_SCRIPT))
	water.name = node_name
	water.set("size", Vector3(rect.size.x, 0.6, rect.size.y))
	water.position = Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	_own(water, room)
	return water


## A small warm light that flickers, without embers: the candle's.
func _candle_light(node_name: String, at: Vector3) -> OmniLight3D:
	var light := _light(node_name, at, Color(1.0, 0.7, 0.4), 1.1, 2.6, 0.9, false)
	light.omni_attenuation = 1.8
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var small := _flame_mesh.duplicate() as SphereMesh
	small.radius = 0.025
	small.height = 0.06
	flame.mesh = small
	_own(flame, light)
	return light


## A cold light that is baked only, never drawn in real time: the Cave's dim blue fill.
func _cold_fill(node_name: String, at: Vector3, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = at
	light.light_bake_mode = Light3D.BAKE_STATIC
	light.light_color = Color(0.5, 0.62, 0.95)
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 0.8
	_own(light, _lights)


## The room's setup shared by both: the room node, its navigation region (the units' radius, 0.2 m
## cells, only the floor's height band), its lights' node, and the Cave's camera and notices.
func _begin_cave(node_name: String, room_id: StringName, rect: Rect2, distance: float, ahead: float) -> NavigationRegion3D:
	var region := _begin(node_name, room_id, rect)
	room.set("camera_far_fraction", 0.3)
	room.set("camera_distance", distance)
	room.set("camera_look_ahead", ahead)
	room.set("tiring_notice", "")
	room.set("cleared_notice", "")
	# Whether a fall here keeps the vitals the party entered with is the story's to decide (Task 4's
	# scripted players): left as every cellar has it.
	room.set("fall_restarts_whole", false)
	# Its fights come one after another: a fight won stays won (`Room.remembers_fallen`).
	room.set("remembers_fallen", true)
	# A fight here may be met as it is meant to be played or not at all: its guard tires from the first
	# fall (`Room.tires_from_fall`), so nobody needs more than a few.
	room.set("tires_from_fall", 1)
	(region.navigation_mesh as NavigationMesh).filter_baking_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 3, 80))
	return region


func _finish_cave(scene_path: String) -> void:
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = load(ENV)
	_own(world, room)
	var bake := LightmapGI.new()
	bake.name = "LightmapGI"
	bake.quality = LightmapGI.BAKE_QUALITY_MEDIUM
	bake.environment_mode = LightmapGI.ENVIRONMENT_MODE_CUSTOM_COLOR
	var environment := load(ENV) as Environment
	bake.environment_custom_color = environment.ambient_light_color
	bake.environment_custom_energy = environment.ambient_light_energy
	var data_path: String = scene_path.get_basename() + ".lmbake"
	if not ResourceLoader.exists(data_path):
		ResourceSaver.save(LightmapGIData.new(), data_path)
	bake.light_data = load(data_path)
	_own(bake, room)


## Bakes each water's region from the room (`Water.bake()`), then the room's own navmesh with every
## water's box carved out (`Water.carve()`).
func _bake_and_report() -> void:
	var waters: Array[Node] = room.find_children("*", "", false, false).filter(
			func(node: Node) -> bool: return node.get_script() == load(WATER_SCRIPT))
	for water: Node in waters:
		var mesh: NavigationMesh = water.call(&"bake", room, 5, _banks)
		if mesh == null:
			push_error("build_cave: %s did not bake" % water.name)
			continue
		print("%s/%s: water %d polygons" % [room.name, water.name, mesh.get_polygon_count()])
	var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
	var nav := region.navigation_mesh
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, region)
	for water: Node in waters:
		water.call(&"carve", data)
	Water.add_banks(data, _banks)
	# The wheels stand outside the region the bake reads: their plinths are left out of the floor one
	# walks, with the units' radius round them, so nobody paths into a plinth and sticks there.
	var lock := room.get_node_or_null("Wheels") as Node3D
	if lock != null:
		for wheel: Node in lock.get_children():
			var at: Vector3 = lock.position + (wheel as Node3D).position
			var ring := PackedVector3Array()
			for k: int in 8:
				var angle: float = TAU * k / 8.0
				ring.append(at + Vector3(cos(angle), 0, sin(angle)) * PLINTH_RADIUS)
			data.add_projected_obstruction(ring, -0.5, 2.5, false)
	NavigationServer3D.bake_from_source_geometry_data(nav, data)
	# Nothing standing high is walkable: not the tops the bake leaves on the fallen arches and the deep
	# doorway's blocks, cut off where it stops looking (`filter_baking_aabb`).
	Water.drop_high_ground(nav)
	print("%s: navmesh %d vertices, %d polygons" % [room.name, nav.get_vertices().size(), nav.get_polygon_count()])


## A flight of water steps' cheek (`_cheek()`) reaches this far past its open end, flat, down to the bed:
## its slope under 36 degrees. A bank (`_bank()`) runs along a drop from a flight's top corner as far as
## the cheek and a little, and is this wide either side of the drop.
const CHEEK: float = 1.2
const BANK_LENGTH: float = 1.6
const BANK_HALF_WIDTH: float = 0.1


## How far in front of the last door's face its bars lie (`LAST_DOOR_BAR_OUT` in `tools/blender/kit.py`).
const BAR_OUT := 0.16


## Where the wounded sergeant sits: on a fallen block against the bay's west wall near its mouth, facing
## east, where the camera from his mark sees him level with Álvar; his marker stands `SERGEANT_SEAT_OUT`
## in front of the block's middle, so seated (`sit`) his hips, 0.34 m behind the marker, come over it.
const SERGEANT_SEAT := Vector3(10.5, 0, 7.4)
const SERGEANT_SEAT_OUT := 0.38
## The lamp his men left him, on the floor by his right hand, in front of him, its spout toward him
## (the piece's spout is along its +x, turned to -x), and where its wick burns.
const SERGEANT_LAMP := Vector3(11.4, 0, 7.95)
const LAMP_WICK := Vector3(-0.135, 0.08, 0.0)


## Saves the room to `scene_path`, or into the `out=` directory under the same file name.
func _save_cave(scene_path: String) -> void:
	_bake_and_report()
	var target: String = scene_path if _out_dir.is_empty() else _out_dir.path_join(scene_path.get_file())
	var packed := PackedScene.new()
	print("pack ", packed.pack(room))
	print("saved ", target, " ", ResourceSaver.save(packed, target))
	_normalise(target)
	room.queue_free()
	_banks = []


## A cheek at the open end of a flight of water steps standing in the water: a sloped body from the
## flight's side down to the bed, `CHEEK` beyond it, so a unit in the water beside the flight walks up
## onto it from there and finds no side face to stall on (the kit's steps' body is a ramp with upright
## sides, and a flight's pieces stand side by side). `top` is the flight's top corner at the end, on the
## floor's edge; `down` the flat way its steps go down (a step's depth, 1 m, to the bed); `out` the
## flat way out from the flight's end. It lies in the water, below its face where seen: no mesh.
func _cheek(parent: Node, node_name: String, top: Vector3, down: Vector3, out: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_mask = 0
	_own(body, parent)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var hull := ConvexPolygonShape3D.new()
	var corners: Array[Vector3] = [top, top + down + Vector3(0, BED, 0), top + out * CHEEK + Vector3(0, BED, 0)]
	var points := PackedVector3Array()
	for corner: Vector3 in corners:
		points.append(corner)
	for corner: Vector3 in corners:
		points.append(Vector3(corner.x, BED - 0.1, corner.z))
	hull.points = points
	shape.shape = hull
	_own(shape, body)


## A bank: where a flight of water steps ends against a bare drop, the floor's edge from the flight's
## top corner `corner` along the drop toward `along` (flat), as far as the step's cheek reaches and the
## agents' margin beyond. A unit on the flight's top or its cheek stands lower than the floor there, by
## a lip it cannot climb, so neither bake joins across it.
func _bank(corner: Vector3, along: Vector3) -> void:
	var length: float = BANK_LENGTH
	var across := Vector3(-along.z, 0.0, along.x) * BANK_HALF_WIDTH
	var far: Vector3 = corner + along * length
	_banks.append(PackedVector3Array([corner - across, far - across, far + across, corner + across]))


# ---- the flooded gallery -------------------------------------------------------------------------

## A Roman cistern 32 m long (x from -16 to 16), 10 m across (z from -4 to 6), under the first hall:
##
##     z=-4  +------------------------------- north wall -------------------------------+
##           |##| LEDGE (dry) x -12..8, z -4..-2: the archers    | inscription, candle  |
##     z=-2  |##|~~~~ steps (x -6..4) / ledge edge ~~~~~~~~~~~~~~|  EAST END (dry)      |
##           |##| WATER x -12..8, z -2..2; piers at z = 0       |  x 8..16, z -4..2    |
##     z= 2  +--+~~~~~~~~~~~ steps along the walk ~~~~~~~~~~~~~~~+  door on (east, z=-1)|
##           |stair| WALK (dry) x -16..16, z 2..6; two fallen arches pinch it           |
##     z= 6  +-----+------------------------------------------+ bay +-------------------+
##                                                            | x 10..14, z 6..10: the sergeant
##
## The party comes down the stair at the west end onto the walk. Across the water the crossbowmen stand
## on the ledge, reached by wading (steps down from the walk, steps up to the ledge) or the long way
## round by the dry east end. A row of cistern piers stands in the water at z = 0, two of its arches
## fallen across the walk at x = -4 and 4 (cover from the ledge, and the walk pinched to 2.7 m). Past
## the fight, at the east end: the candle's niche and its three carved bands in the north wall, the dry
## bay in the south wall where the wounded sergeant sits, and the way on to the hall of the locks.
func _gallery() -> void:
	var path := "res://scenes/rooms/flooded_gallery.tscn"
	var region := _begin_cave("FloodedGallery", &"flooded_gallery", Rect2(-16, -4, 32, 14), 38.0, 2.8)
	room.set("cleared_notice", "The gallery is quiet")
	# Below the first hall the Blood is scarce: a feed on anyone here gives this much (the descent's
	# balance, `tests/story/test_fight_balance.gd`).
	room.set("enemy_feed_value", CAVE_FEED)
	# The sergeant waits in his bay for the story (a choice, not a fight); the rest fight when they see
	# the party.
	room.set("staged_spawns", [&"EnemySpawnSergeantWounded"] as Array[StringName])
	# The men-at-arms on the walk are sturdier than the kind (`MEN_HEALTH`): a party that fights them
	# where it meets them, and lets the crossbows be, stands under the bolts longer.
	room.set("spawn_health", {&"EnemySpawnMan1": MEN_HEALTH, &"EnemySpawnMan2": MEN_HEALTH, &"EnemySpawnMan3": MEN_HEALTH})
	room.set("spawn_kinds", {&"EnemySpawnArcher1": &"crossbowman", &"EnemySpawnArcher2": &"crossbowman",
			&"EnemySpawnMan1": &"crusader", &"EnemySpawnMan2": &"crusader", &"EnemySpawnMan3": &"crusader",
			&"EnemySpawnSergeantWounded": &"sergeant_wounded"})
	var floor_node := _group(region, "Floor")
	var odd_x: Array = []
	for i: int in 16:
		odd_x.append(-15.0 + 2.0 * i)
	_slabs(floor_node, "Walk", odd_x, [3.0, 5.0])
	var ledge_x: Array = []
	for i: int in 10:
		ledge_x.append(-11.0 + 2.0 * i)
	_slabs(floor_node, "Ledge", ledge_x, [-3.0])
	_slabs(floor_node, "End", [9.0, 11.0, 13.0, 15.0], [-3.0, -1.0, 1.0])
	_slabs(floor_node, "Bay", [11.0, 13.0], [7.0, 9.0])
	_slabs(floor_node, "Bed", ledge_x, [-1.0, 1.0], BED)

	# The water's edges: steps down from the walk all along it but behind the stair's screen (x -12..-6),
	# where its edge is bare; steps up to the ledge below the archers (x -2..6) and the ledge's bare edge
	# either side; the edge of the dry east end.
	var edges := _group(region, "WaterEdges")
	var n := 1
	for x: float in ledge_x:
		if x < -6.0:
			_piece(edges, "ledge", "WalkEdge%d" % n, Vector3(x, 0, 2.0), 180.0)
		else:
			_piece(edges, "water_steps", "WalkSteps%d" % n, Vector3(x, 0, 1.5))
		if x >= -2.0 and x <= 6.0:
			_piece(edges, "water_steps", "LedgeSteps%d" % n, Vector3(x, 0, -1.5), 180.0)
		else:
			_piece(edges, "ledge", "LedgeEdge%d" % n, Vector3(x, 0, -2.0))
		n += 1
	for z: float in [-1.0, 1.0]:
		_piece(edges, "ledge", "EndEdge%d" % n, Vector3(8.0, 0, z), -90.0)
		n += 1
	# Each flight's open ends: the ledge's flight between its bare edges, the walk's from behind the
	# stair's screen to the east end's drop, which turns south there. A cheek where the water lies
	# beside the end (not at the east end: its floor stands there); a bank along each drop.
	_cheek(edges, "LedgeCheekWest", Vector3(-2.0, 0, -2.0), Vector3.BACK, Vector3.LEFT)
	_cheek(edges, "LedgeCheekEast", Vector3(6.0, 0, -2.0), Vector3.BACK, Vector3.RIGHT)
	_cheek(edges, "WalkCheekWest", Vector3(-6.0, 0, 2.0), Vector3.FORWARD, Vector3.LEFT)
	_bank(Vector3(-2.0, 0, -2.0), Vector3.LEFT)
	_bank(Vector3(6.0, 0, -2.0), Vector3.RIGHT)
	_bank(Vector3(-6.0, 0, 2.0), Vector3.LEFT)
	_bank(Vector3(8.0, 0, 2.0), Vector3.FORWARD)
	var water := _water("Water", Rect2(-12, -2, 20, 4))
	for k: int in 5:
		_piece(water, "water_surface", "Surface%d" % (k + 1), Vector3(-8.0 + 4.0 * k, WATER_LEVEL, 0.0))
	# What is in it: pale stones breaking the surface where it is waded, from the walk's steps to the
	# ledge's below the archers (set dressing: the water is waded over them at the water's pace); planks
	# and a crusader's shield afloat; a pale ring where it laps each footing standing in it.
	var in_it := _group(room, "InTheWater")
	n = 1
	# In a straight line from the foot of the walk's steps to the foot of the ledge's.
	for at: Vector2 in [Vector2(0.7, 0.75), Vector2(0.7, 0.25), Vector2(0.7, -0.25), Vector2(0.7, -0.75)]:
		_piece(in_it, "stepping_stone", "SteppingStone%d" % n, Vector3(at.x, WATER_LEVEL, at.y), 37.0 * n)
		n += 1
	_piece(in_it, "flotsam", "Flotsam1", Vector3(-7.6, WATER_LEVEL, -1.0), 20.0)
	_piece(in_it, "flotsam", "Flotsam2", Vector3(-0.9, WATER_LEVEL, -0.7), -130.0)
	n = 1
	for x: float in [-10.0, -6.0, -4.0, -2.0, 2.0, 4.0, 6.0]:
		_piece(in_it, "water_ring", "Ring%d" % n, Vector3(x, WATER_LEVEL, 0))
		n += 1

	# The cistern: piers in the water, two arches standing between them, two fallen across the walk.
	var cistern := _group(region, "Cistern")
	var piers: Array[Vector3] = []
	n = 1
	for x: float in [-10.0, -6.0, -2.0, 2.0, 6.0]:
		_piece(cistern, "cistern_pier", "Pier%d" % n, Vector3(x, 0, 0))
		piers.append(Vector3(x, 0, 0))
		n += 1
	_piece(cistern, "cistern_arch", "Arch1", Vector3(-8, 0, 0))
	_piece(cistern, "cistern_arch", "Arch2", Vector3(0, 0, 0))
	_piece(cistern, "collapsed_arch", "Fallen1", Vector3(-4, 0, 1.5))
	_piece(cistern, "collapsed_arch", "Fallen2", Vector3(4, 0, 1.5))

	# The walls, cut by side as the camera looks at their backs.
	var walls := _group(region, "Walls")
	var north := _group(walls, "North", Vector3(0, 0, -1))
	var west := _group(walls, "West", Vector3(-1, 0, 0))
	var south := _group(walls, "South", Vector3(0, 0, 1))
	var east := _group(walls, "East", Vector3(1, 0, 0))
	n = 1
	for x: float in [-11.0, -9.0, -7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0, 11.0, 13.0, 15.0]:
		_piece(north, "inscribed_wall" if x == 13.0 else "wall_brick", "Inscription" if x == 13.0 else "North%d" % n,
				Vector3(x, 0, -4.0 - WALL_HALF))
		n += 1
	# The stair's landing is screened from the water and the ledge, from the west wall to 2 m past the
	# first pier (x -16..-6): no bolt reaches the foot of the stair, whichever pier stands in the way, and
	# the fight begins past the screen.
	var screen := _group(walls, "Screen", Vector3(0, 0, -1))
	for x: float in [-15.0, -13.0, -11.0, -9.0, -7.0]:
		_piece(screen, "screen_wall", "Screen%d" % n, Vector3(x, 0, 2.0))
		n += 1
	n = 1
	for z: float in [-3.0, -1.0, 1.0]:
		_piece(west, "wall_brick", "Cistern%d" % n, Vector3(-12.0 - WALL_HALF, 0, z), 90.0)
		n += 1
	_piece(west, "wall_brick", "West1", Vector3(-16.0 - WALL_HALF, 0, 2.0), 90.0)
	var stair_frame := _piece(west, "door_frame", "StairFrame", Vector3(-16.0 - WALL_HALF, 0, 4.0), 90.0)
	_piece(west, "wall_brick", "West2", Vector3(-16.0 - WALL_HALF, 0, 6.0), 90.0)
	_piece(west, "wall_brick", "BayWest1", Vector3(10.0 - WALL_HALF, 0, 7.0), 90.0)
	_piece(west, "wall_brick", "BayWest2", Vector3(10.0 - WALL_HALF, 0, 9.0), 90.0)
	n = 1
	for x: float in [-15.0, -13.0, -11.0, -9.0, -7.0, -5.0, -3.0, -1.0, 1.0, 3.0, 5.0, 7.0, 9.0, 15.0]:
		_piece(south, "wall_brick", "South%d" % n, Vector3(x, 0, 6.0 + WALL_HALF), 180.0)
		n += 1
	_piece(south, "wall_brick", "BayBack1", Vector3(11, 0, 10.0 + WALL_HALF), 180.0)
	_piece(south, "wall_brick", "BayBack2", Vector3(13, 0, 10.0 + WALL_HALF), 180.0)
	_piece(east, "wall_brick", "East1", Vector3(16.0 + WALL_HALF, 0, -3.0), -90.0)
	var on_frame := _piece(east, "door_frame", "OnFrame", Vector3(16.0 + WALL_HALF, 0, -1.0), -90.0)
	n = 2
	for z: float in [1.0, 3.0, 5.0]:
		_piece(east, "wall_brick", "East%d" % n, Vector3(16.0 + WALL_HALF, 0, z), -90.0)
		n += 1
	_piece(east, "wall_brick", "BayEast1", Vector3(14.0 + WALL_HALF, 0, 7.0), -90.0)
	_piece(east, "wall_brick", "BayEast2", Vector3(14.0 + WALL_HALF, 0, 9.0), -90.0)
	n = 1
	for corner: Array in [[north, Vector3(-12.25, 0, -4.25)], [north, Vector3(16.25, 0, -4.25)], [west, Vector3(-16.25, 0, 1.75)],
			[west, Vector3(-12.25, 0, 1.75)], [south, Vector3(-16.25, 0, 6.25)], [south, Vector3(16.25, 0, 6.25)],
			[south, Vector3(9.75, 0, 10.25)], [south, Vector3(14.25, 0, 10.25)]]:
		_place(corner[0], "wall_corner", "Corner%d" % n, corner[1])
		n += 1

	# The candle, burned to a stub in the inscription's niche; the inscription's bay is at x = 13.
	var props := _group(region, "Props")
	_piece(props, "candle", "Candle", Vector3(12.65, 1.0, -4.1))
	_piece(props, "fallen_block", "SergeantsSeat", SERGEANT_SEAT, 90.0)
	_piece(props, "lamp", "SergeantsLamp", SERGEANT_LAMP, 180.0)

	# Light: the crusaders' torches, the candle, and a dim cold fill, baked.
	_torch(west, "TorchStair", Vector3(-16.0, 0, 2.6), 90.0, 1.3)
	_torch(north, "TorchLedge", Vector3(0.0, 0, -4.0), 0.0, 1.2)
	(_lights.get_node("TorchLedge") as OmniLight3D).shadow_enabled = true
	# On the north face of the pier by the wading line: its sheen falls on the water there, seen from the
	# walk.
	_torch(cistern, "TorchWalk", Vector3(2.0, 0, -0.4), 180.0, 1.4)
	(_lights.get_node("TorchWalk") as OmniLight3D).shadow_enabled = true
	# Over the open water west of the arcade, its sheen on the water before the ledge.
	_torch(north, "TorchWater", Vector3(-6.0, 0, -4.0), 0.0, 1.15)
	_torch(east, "TorchEnd", Vector3(16.0, 0, -3.0), -90.0, 1.1)
	_candle_light("Candle", Vector3(12.65, 1.17, -4.08))
	# The lamp on the floor by the wounded sergeant, its warm light baked (the room's real-time lights
	# are spent), so he is seen in his dark bay: the light stands above it for a wider pool, its flame
	# at the wick.
	var stub_light := _candle_light("SergeantsLight", SERGEANT_LAMP + Vector3(0, 0.35, 0))
	(stub_light.get_node(^"Flame") as Node3D).position = SERGEANT_LAMP + LAMP_WICK - stub_light.position
	stub_light.light_bake_mode = Light3D.BAKE_STATIC
	stub_light.light_energy = 1.6
	stub_light.omni_range = 3.2
	_cold_fill("FillWest", Vector3(-8, 3.6, 0), 0.9, 12.0)
	_cold_fill("FillEast", Vector3(8, 3.6, 0), 0.9, 12.0)
	_cold_fill("FillEnd", Vector3(12, 3.0, 4), 0.6, 9.0)
	# The water's ripples drift; held with the world, as the flames' flicker is.
	var drift := Node.new()
	drift.set_script(load(DRIFT_SCRIPT))
	drift.name = "WaterDrift"
	drift.set("material", load(WATER_MATERIAL))
	_own(drift, _lights)
	for light: Node in _lights.get_children():
		if light is OmniLight3D and light.light_bake_mode != Light3D.BAKE_STATIC:
			(light as OmniLight3D).shadow_opacity = 0.6

	# Where people come and stand.
	_entry("start", Vector3(-14.2, 0, 4.0), Vector3(-15.2, 0, 3.0), Vector3(-15.2, 0, 5.0), Vector3(-15.4, 0, 4.0))
	_entry("from_vault", Vector3(-14.2, 0, 4.0), Vector3(-15.2, 0, 3.0), Vector3(-15.2, 0, 5.0), Vector3(-15.4, 0, 4.0))
	_entry("from_hall", Vector3(14.2, 0, -1.0), Vector3(15.0, 0, -2.0), Vector3(15.0, 0, 0.0), Vector3(15.2, 0, -1.0))
	# The archers on the ledge east of the arcade's middle, out of sight of the stair's foot behind its
	# screen; the men-at-arms on the walk beyond the second fallen arch.
	_facing_marker("EnemySpawnArcher1", Vector3(3.0, 0, -3.0), Vector3(0, 0, 1))
	_facing_marker("EnemySpawnArcher2", Vector3(6.4, 0, -3.2), Vector3(0, 0, 1))
	_facing_marker("EnemySpawnMan1", Vector3(2.6, 0, 4.4), Vector3(-1, 0, 0))
	_facing_marker("EnemySpawnMan2", Vector3(3.8, 0, 5.2), Vector3(-1, 0, 0))
	_facing_marker("EnemySpawnMan3", Vector3(4.2, 0, 3.8), Vector3(-1, 0, 0))
	# The wounded sergeant sits on the fallen block against the bay's west wall, facing across it.
	_facing_marker("EnemySpawnSergeantWounded", SERGEANT_SEAT + Vector3(SERGEANT_SEAT_OUT, 0, 0), Vector3(1, 0, 0))
	_marker(room, "Mark_Candle", Vector3(12.65, 0, -2.9))
	# Where Zahra stands to read the wall beside Álvar, east of him under the inscription's bands.
	_marker(room, "Mark_CandleZahra", Vector3(13.9, 0, -2.9))
	_marker(room, "Mark_Sergeant", Vector3(12.5, 0, 7.4))
	# Where Zahra stands by the sergeant's hurt leg, on its south side, south-west of Álvar, and where
	# Gonzalo waits in the mouth: both in view above the dialogue box with Álvar and the sergeant.
	_marker(room, "Mark_SergeantZahra", Vector3(11.8, 0, 8.0))
	_marker(room, "Mark_SergeantGonzalo", Vector3(13.5, 0, 6.5))
	_marker(room, "Mark_Talk2", Vector3(6.5, 0, 4.0))
	_marker(room, "Mark_Talk3", Vector3(10.5, 0, -1.0))
	var stair := _door("StairUp", Vector3(-16.1, 0, 4.0), stair_frame, "The stair up")
	stair.rotation.y = deg_to_rad(90.0)
	# Up to the first hall by its west door, once its fight is won; before that (an old save's state)
	# past it to the Fragua, so nobody arrives in the first hall's fight.
	stair.to_room = &"haven"
	stair.to_entry = &"from_vault"
	stair.then_flag = &"vault_cleared"
	stair.then_to_room = &"vault"
	stair.then_to_entry = &"from_below"
	stair.then_display_name = "The stair up"
	var on := _door("OnDoor", Vector3(16.1, 0, -1.0), on_frame, "On, into the dark")
	on.rotation.y = deg_to_rad(-90.0)
	on.to_room = &"hall_of_locks"
	on.to_entry = &"from_gallery"
	# On only once the gallery's fight is over and the wall and the sergeant are behind the party (the
	# descent's conversations at the east end, `CaveDescent`).
	on.needs_flags = [&"sergeant_answered"] as Array[StringName]
	on.locked_text = "Not with the gallery's guard at your back."
	# The fight won, the sergeant still waiting for an answer.
	on.later_flag = &"flooded_gallery_cleared"
	on.later_text = "Not yet. Someone in the bay is still waiting on you."
	_finish_cave(path)
	_save_cave(path)


# ---- the hall of the locks -----------------------------------------------------------------------

## A round Roman chamber: an octagon whose walls stand 7 m from its middle (14 m across its sides, 15.2
## across its corners), a pier at each corner:
##
##                    N: the last door (z = -7), its bars and hung locks
##           NW: niche, wall, niche          NE: niche, wall, niche     (the four wardens)
##                 the three wheels on plinths at z = -4.4 (x -2.2, 0, 2.2)
##           W: wall           the shaft's light at the middle          E: wall
##           SW: wall          the doorway's mouth (z = 7)           SE: wall
##                         S: the deep doorway, 2 m wide, z 7..10
##                         the antechamber x -3..3, z 10..13, the way back (z = 13)
##
## The party comes in at the antechamber, the gallery's side of the doorway, room for three in a line
## behind it; the captain and his four men wait at the hall's mouth, five to press it.
func _hall() -> void:
	var path := "res://scenes/rooms/hall_of_locks.tscn"
	var region := _begin_cave("HallOfLocks", &"hall_of_locks", Rect2(-7, -7, 14, 20), 32.0, 2.0)
	room.set("cleared_notice", "The hall is quiet")
	# The story no longer rests at the last door: it opens from within (`LastLock`) and the story goes on
	# into the first lock.
	room.set("enemy_feed_value", CAVE_FEED)
	# The wardens wait for the wheels; the captain and his four wait in the doorway for his word, held
	# until it has been said (the story wakes them then: `CaveDescent`), so it is never lost to a fight.
	room.set("staged_spawns", [&"EnemySpawnCaptain", &"EnemySpawnMan1", &"EnemySpawnMan2", &"EnemySpawnMan3",
			&"EnemySpawnMan4", &"EnemySpawnWarden1", &"EnemySpawnWarden2", &"EnemySpawnWarden3", &"EnemySpawnWarden4"] as Array[StringName])
	room.set("niche_spawns", [&"EnemySpawnWarden1", &"EnemySpawnWarden2", &"EnemySpawnWarden3", &"EnemySpawnWarden4"] as Array[StringName])
	room.set("spawn_kinds", {&"EnemySpawnCaptain": &"captain", &"EnemySpawnMan1": &"crusader", &"EnemySpawnMan2": &"crusader",
			&"EnemySpawnMan3": &"crusader", &"EnemySpawnMan4": &"crusader", &"EnemySpawnWarden1": &"warden",
			&"EnemySpawnWarden2": &"warden", &"EnemySpawnWarden3": &"warden", &"EnemySpawnWarden4": &"warden"})
	var floor_node := _group(region, "Floor")
	_piece(floor_node, "hall_floor", "Hall", Vector3.ZERO)
	_slabs(floor_node, "Doorway", [0.0], [8.0])
	_slabs(floor_node, "Ante", [-2.0, 0.0, 2.0], [10.0, 12.0])

	var walls := _group(region, "Walls")
	var corner_radius: float = APOTHEM / cos(PI / 8.0)
	var sides: Dictionary = {}
	for side: Array in [["North", Vector3(0, 0, -1)], ["NorthEast", Vector3(1, 0, -1)], ["East", Vector3(1, 0, 0)],
			["SouthEast", Vector3(1, 0, 1)], ["South", Vector3(0, 0, 1)], ["SouthWest", Vector3(-1, 0, 1)],
			["West", Vector3(-1, 0, 0)], ["NorthWest", Vector3(-1, 0, -1)]]:
		sides[side[0]] = _group(walls, side[0], (side[1] as Vector3).normalized())
	var niches: Array[Node3D] = []
	for side_name: String in sides:
		var group: Node3D = sides[side_name]
		var outward: Vector3 = (group.get("outward") as Vector3)
		var turn: float = _facing(-outward)
		var along := Basis(Vector3.UP, deg_to_rad(turn)) * Vector3.RIGHT
		var line: Vector3 = outward * (APOTHEM + WALL_HALF)
		match side_name:
			"North", "South":
				pass
			"NorthEast", "NorthWest":
				niches.append(_piece(group, "niche", side_name + "Niche1", line - along * 2.0, turn))
				_piece(group, "wall", side_name + "Wall", line, turn)
				niches.append(_piece(group, "niche", side_name + "Niche2", line + along * 2.0, turn))
			_:
				for k: int in 3:
					_piece(group, "wall", "%sWall%d" % [side_name, k + 1], line + along * (2.0 * k - 2.0), turn)
	var door_piece := _piece(sides["North"], "last_door", "LastDoorFrame", Vector3(0, 0, -APOTHEM - 0.45))
	var south: Node3D = sides["South"]
	var block_west := _group(walls, "DoorwayWest", Vector3(-1, 0, 0))
	var block_east := _group(walls, "DoorwayEast", Vector3(1, 0, 0))
	_piece(block_west, "doorway_block", "Block", Vector3(-2.0, 0, APOTHEM + 1.5))
	_piece(block_east, "doorway_block", "Block", Vector3(2.0, 0, APOTHEM + 1.5))
	for k: int in 8:
		var angle: float = PI / 8.0 + PI / 4.0 * k
		var at := Vector3(cos(angle), 0, sin(angle)) * corner_radius
		var nearest: Node3D = null
		for group: Node3D in sides.values():
			if nearest == null or (group.get("outward") as Vector3).dot(at) > (nearest.get("outward") as Vector3).dot(at) + 0.001:
				nearest = group
		_piece(nearest, "pillar", "Corner%d" % (k + 1), at, rad_to_deg(-angle))
	# The antechamber, on the gallery's side of the doorway.
	var ante_west := _group(walls, "AnteWest", Vector3(-1, 0, 0))
	var ante_east := _group(walls, "AnteEast", Vector3(1, 0, 0))
	var ante_south := _group(walls, "AnteSouth", Vector3(0, 0, 1))
	for z: float in [11.0, 13.0]:
		_piece(ante_west, "wall", "Wall%d" % int(z), Vector3(-3.0 - WALL_HALF, 0, z), 90.0)
		_piece(ante_east, "wall", "Wall%d" % int(z), Vector3(3.0 + WALL_HALF, 0, z), -90.0)
	_piece(ante_south, "wall", "WallWest", Vector3(-2.0, 0, 13.0 + WALL_HALF), 180.0)
	var back_frame := _piece(ante_south, "door_frame", "BackFrame", Vector3(0, 0, 13.0 + WALL_HALF), 180.0)
	_piece(ante_south, "wall", "WallEast", Vector3(2.0, 0, 13.0 + WALL_HALF), 180.0)
	_place(ante_south, "wall_corner", "CornerWest", Vector3(-3.25, 0, 13.25))
	_place(ante_south, "wall_corner", "CornerEast", Vector3(3.25, 0, 13.25))

	# The last door: its frame (above), its three bars, its two leaves with the kings' locks on them, and
	# the door to use in front of it, which leads on only once the story has opened it.
	var face_z: float = -APOTHEM - 0.45 + 0.1
	var bars := _group(room, "LastDoorBars")
	for k: int in 3:
		# The wheels' two in brass, the third, a hand's, plain iron.
		_piece(bars, "door_bar" if k < 2 else "door_bar_iron", "Bar%d" % (k + 1), Vector3(0, [1.0, 1.8, 2.6][k], -APOTHEM + BAR_OUT))
	# Its two leaves, hung by their hinges at the reveal's back so they swing open, away from the hall
	# (`CaveDescent.LEAVES_OPEN`), each with the kings' locks hung on it.
	var leaves: Array[Node3D] = []
	for spec: Array in [["LastDoorLeafWest", "last_door_leaf", "hung_locks_west", "LocksWest", -1.5],
			["LastDoorLeafEast", "last_door_leaf_east", "hung_locks_east", "LocksEast", 1.5]]:
		var leaf := _piece(sides["North"], spec[1], spec[0], Vector3(spec[4], 0, face_z))
		_place(leaf, spec[2], spec[3], Vector3(-spec[4], 0, 0.005))
		leaves.append(leaf)
	# Beyond it, seen once its leaves stand open: the head of a stair going down into the dark, and a dim
	# baked light on its first treads, so the way on reads as a way and not as a void.
	_piece(sides["North"], "stair_down", "StairBeyond", Vector3(0, 0, -APOTHEM - 0.9 - 2.0))
	_cold_fill("FillBeyond", Vector3(0, 1.4, -APOTHEM - 1.6), 0.45, 3.5)
	# Elena, who opens it from within: seen in the doorway as its leaves swing, and gone once she follows
	# the party (`Npc.show_by()`); nothing to say to her there.
	var elena := (load(NPC) as PackedScene).instantiate() as Node3D
	elena.name = "ElenaInTheDoorway"
	# On the stair's third tread, back from where the leaves' free edges pass as they swing (1.5 m about
	# their hinges): clear of them by more than her body.
	elena.position = Vector3(0, -0.6, -APOTHEM - 1.8)
	elena.set("dress", load(DRESS % "elena"))
	elena.set("label", "Elena")
	elena.set("shown_if", &"last_door_open")
	_own(elena, room)
	var door := _door("LastDoor", Vector3(0, 0, -APOTHEM + 0.1), door_piece, "The last door")
	door.locked_text = "Barred, and hung with the locks of the kings who came after Roderic, and one older than all of them."
	door.later_flag = &"last_door_heard"
	door.later_text = "The bars are drawn. The door does not open."
	door.shows_leaf = false
	door.drawn_also = [bars, leaves[0], leaves[1]] as Array[Node3D]
	# Through it, once the story has opened it (Task 4's scene), to the first lock; until then it stays
	# shut and says what it said.
	door.to_room = &"first_lock"
	door.to_entry = &"start"
	door.needs_flags = [&"last_door_open"] as Array[StringName]

	# The three wheels on their plinths before the door, in no order a glance gives away.
	var lock := Node3D.new()
	lock.set_script(load(LOCK_SCRIPT))
	lock.name = "Wheels"
	lock.set("order", [&"goth", &"moor", &"castile"] as Array[StringName])
	_own(lock, room)
	# 2.9 m apart: a unit passes between two plinths by the navmesh, never squeezed against one.
	for spec: Array in [["Wheel_Castile", &"castile", "wheel_castile", -2.9, "Castile's wheel"],
			["Wheel_Goth", &"goth", "wheel_goth", 0.0, "the Goths' wheel"], ["Wheel_Moor", &"moor", "wheel_moor", 2.9, "the Moors' wheel"]]:
		_wheel(lock, spec[0], spec[1], spec[2], Vector3(spec[3], 0, -4.4), spec[4])

	# Light: the cold shaft from far above, falling on the wheels and the floor before the door, a torch
	# either side of the door, one in the antechamber, and a dim cold fill, baked.
	var shaft := SpotLight3D.new()
	shaft.name = "Shaft"
	shaft.position = Vector3(0, 14, -3.0)
	shaft.rotation_degrees = Vector3(-90, 0, 0)
	shaft.light_color = Color(0.7, 0.8, 1.0)
	shaft.light_energy = 5.0
	shaft.light_indirect_energy = 0.8
	shaft.spot_range = 18.0
	shaft.spot_angle = 24.0
	shaft.spot_attenuation = 0.6
	shaft.shadow_enabled = true
	shaft.shadow_opacity = 0.7
	shaft.shadow_blur = 1.5
	_own(shaft, _lights)
	# The torches either side of the door, on its jambs.
	_torch(sides["North"], "TorchDoorWest", Vector3(-2.3, 0, -APOTHEM), 0.0, 1.2)
	_torch(sides["North"], "TorchDoorEast", Vector3(2.3, 0, -APOTHEM), 0.0, 1.35)
	(_lights.get_node("TorchDoorWest") as OmniLight3D).shadow_enabled = true
	_torch(ante_west, "TorchAnte", Vector3(-3.0, 0, 11.5), 90.0, 1.25)
	_cold_fill("Fill", Vector3(0, 4.0, 0), 1.0, 13.0)
	_cold_fill("FillAnte", Vector3(0, 3.0, 11.5), 0.5, 6.0)

	# Where people come and stand.
	_entry("start", Vector3(0, 0, 11.2), Vector3(-0.9, 0, 12.2), Vector3(0.9, 0, 12.2), Vector3(0, 0, 12.6))
	_entry("from_gallery", Vector3(0, 0, 11.2), Vector3(-0.9, 0, 12.2), Vector3(0.9, 0, 12.2), Vector3(0, 0, 12.6))
	# Back from the first lock, before the last door, between the wheels and the door.
	_entry("from_lock", Vector3(0, 0, -6.0), Vector3(-1.6, 0, -6.1), Vector3(1.6, 0, -6.1), Vector3(-2.5, 0, -6.2))
	_facing_marker("EnemySpawnCaptain", Vector3(0, 0, 4.6), Vector3(0, 0, 1))
	_facing_marker("EnemySpawnMan1", Vector3(-1.6, 0, 5.2), Vector3(0, 0, 1))
	_facing_marker("EnemySpawnMan2", Vector3(1.6, 0, 5.2), Vector3(0, 0, 1))
	_facing_marker("EnemySpawnMan3", Vector3(-2.8, 0, 3.8), Vector3(0, 0, 1))
	_facing_marker("EnemySpawnMan4", Vector3(2.8, 0, 3.8), Vector3(0, 0, 1))
	var k := 1
	for niche: Node3D in niches:
		var inward: Vector3 = niche.basis * Vector3.BACK
		_facing_marker("EnemySpawnWarden%d" % k, niche.position + niche.basis * Vector3(0, 0, -0.05), inward)
		k += 1
	_marker(room, "Mark_Doorway", Vector3(0, 0, 8.5))
	_marker(room, "Mark_Wheels", Vector3(0, 0, -3.0))
	_marker(room, "Mark_Gonzalo", Vector3(-1.6, 0, -2.4))
	_marker(room, "Mark_Door", Vector3(0, 0, -5.9))
	_marker(room, "Mark_Talk2", Vector3(0, 0, 2.0))
	_marker(room, "Mark_Talk3", Vector3(-3.5, 0, -1.5))
	var back := _door("BackDoor", Vector3(0, 0, 13.1), back_frame, "The way back")
	back.rotation.y = PI
	back.to_room = &"flooded_gallery"
	back.to_entry = &"from_hall"
	_finish_cave(path)
	_save_cave(path)


## A wheel of the lock `lock`: a `Wheel` named `node_name` with the id `wheel_id` standing at `at`, its
## plinth, the wheel piece `piece` lying flat on it under a pivot that turns it about the upright (the
## pivot's Z axis, as `Wheel.turns` wants it), the glow shown once turned, and a shape to click; called
## `display` on the pointer's label.
func _wheel(lock: Node3D, node_name: String, wheel_id: StringName, piece: String, at: Vector3,
		display: String) -> void:
	var wheel := StaticBody3D.new()
	wheel.set_script(load(WHEEL_SCRIPT))
	wheel.name = node_name
	wheel.position = at
	wheel.set("wheel_id", wheel_id)
	wheel.set("display_name", display)
	_own(wheel, lock)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.55
	cylinder.height = 1.4
	shape.shape = cylinder
	shape.position = Vector3(0, 0.7, 0)
	_own(shape, wheel)
	_place(wheel, "lock_plinth", "Plinth", Vector3.ZERO)
	var pivot := Node3D.new()
	pivot.name = "Turns"
	pivot.position = Vector3(0, 1.0, 0)
	pivot.rotation.x = -PI * 0.5
	_own(pivot, wheel)
	var flat := _place(pivot, piece, "Wheel", Vector3.ZERO)
	flat.rotation.x = PI * 0.5
	var glow := _place(wheel, "wheel_glow", "Glow", Vector3(0, 1.0, 0))
	glow.visible = false
	wheel.set("turns", pivot)
	wheel.set("shown_turned", glow)
