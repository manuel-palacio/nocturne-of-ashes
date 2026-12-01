extends SceneTree
## Builds the two streets of the burning quarter from the stone kit, `scenes/rooms/quarter_street.tscn`
## and `scenes/rooms/gate_way.tscn`, and bakes their navmeshes into them:
##
##     godot --headless --path . -s tools/rooms/build_streets.gd -- [quarter|gate|both]
##
## Everything a street holds is laid down here: its floor of setts (and the ground beyond its walls, so
## a cut row leaves ground, not a hole), its house fronts by side under `CameraCut`s, its props, fires,
## torches and moonlight, its markers and doors, its camera. The light is not baked here: rebake it
## afterwards with `ops/bake-light.sh` (see `tools/rooms/README.md`). A second run writes the same
## scenes byte for byte: the ids Godot would draw at random for the scenes' resources and nodes are
## replaced by ones made from their order and their paths (`_normalise()`).

const KIT := "res://assets/kit/%s.glb"
const CUT := "res://src/rooms/camera_cut.gd"
const ROOM := "res://src/rooms/room.gd"
const DOOR := "res://scenes/rooms/door.tscn"
const NPC := "res://scenes/rooms/npc.tscn"
const NIGHT := "res://dialogue/quarter.dialogue"
const DRESS := "res://resources/dress/%s.tres"
const ENV := "res://resources/environment/cellar.tres"
## How far a piece's centre stands behind the face line it is placed by.
const DEPTH := {"river_wall": 0.75, "gate_arch": 0.75}
const WIDTH := {"house_front": 4.0, "house_front_b": 4.0, "school_door": 4.0, "gate_arch": 4.0}
const NO_EAVE := ["river_wall", "gate_arch"]
const CAMERA_DISTANCE := 36.0
const CAMERA_LOOK_AHEAD := 1.0
## Rotation (degrees about y) that turns a piece's +z face toward each side's room.
const FACING := {"N": 0.0, "S": 180.0, "W": 90.0, "E": -90.0}

var room: Node3D
var _flame_mesh: SphereMesh
var _spark_mesh: SphereMesh
var _fade: Curve
var _done := false
var _lights: Node3D


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var which: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "both"
	_shared()
	if which in ["quarter", "both"]:
		_quarter()
	if which in ["gate", "both"]:
		_gate()
	quit()
	return true


func _shared() -> void:
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color(1, 0.55, 0.2)
	flame.roughness = 0.95
	flame.emission_enabled = true
	flame.emission = Color(1, 0.5, 0.15)
	flame.emission_energy_multiplier = 3.0
	flame.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	flame.texture_repeat = false
	_flame_mesh = SphereMesh.new()
	_flame_mesh.material = flame
	_flame_mesh.radius = 0.08
	_flame_mesh.height = 0.16
	_spark_mesh = SphereMesh.new()
	_spark_mesh.material = flame
	_spark_mesh.radius = 0.025
	_spark_mesh.height = 0.05
	_spark_mesh.radial_segments = 4
	_spark_mesh.rings = 2
	_fade = Curve.new()
	_fade.add_point(Vector2(0, 0.3))
	_fade.add_point(Vector2(0.15, 1))
	_fade.add_point(Vector2(1, 0))


# ---- building blocks -----------------------------------------------------------------------------

func _own(node: Node, parent: Node) -> Node:
	parent.add_child(node)
	node.owner = room
	return node


func _place(parent: Node, piece: String, node_name: String, at: Vector3, turn_deg: float = 0.0) -> Node3D:
	var node := (load(KIT % piece) as PackedScene).instantiate() as Node3D
	node.name = node_name
	node.position = at
	node.rotation.y = deg_to_rad(turn_deg)
	_own(node, parent)
	return node


func _group(parent: Node, node_name: String, outward: Variant = null) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	if outward != null:
		node.set_script(load(CUT))
		node.set("outward", outward)
	_own(node, parent)
	return node


## A run of fronts along one side's face line. `side` N/S face a line of z, W/E of x; `line` is that
## coordinate; each entry is [piece, centre along the run, tag]. Returns the pieces by tag.
func _run(group: Node3D, side: String, line: float, entries: Array, prefix: String) -> Dictionary:
	var tagged := {}
	var turn: float = FACING[side]
	var basis := Basis(Vector3.UP, deg_to_rad(turn))
	var inward: Vector3 = basis * Vector3.BACK  # the direction the face looks, into the room
	var n := 1
	for entry: Array in entries:
		var piece: String = entry[0]
		var along: float = entry[1]
		var depth: float = DEPTH.get(piece, 0.25)
		var at: Vector3
		if side in ["N", "S"]:
			at = Vector3(along, 0, line) - inward * depth
		else:
			at = Vector3(line, 0, along) - inward * depth
		var node := _place(group, piece, "%s%d" % [prefix, n], at, turn)
		if piece not in NO_EAVE:
			var width: float = WIDTH.get(piece, 2.0)
			var offsets: Array = [-1.0, 1.0] if width > 2.0 else [0.0]
			var k := 1
			for offset: float in offsets:
				_place(group, "eave", "%s%dEave%d" % [prefix, n, k], at + basis * Vector3(offset, 0, 0), turn)
				k += 1
		if entry.size() > 2:
			tagged[entry[2]] = node
		n += 1
	return tagged


## The street's floor under `region` (walkable, in the navmesh) from `tiles`, and the ground beyond
## its walls, out of the navmesh, over `ground` less the tiles and anything `keep_out` says (x, z).
## Each square is one of the three sett variants, turned a quarter turn or not by where it lies; the
## squares down the middle of the street (z = 0) carry the drain.
func _floor(region: Node3D, tiles: Array, ground: Rect2, keep_out: Callable) -> void:
	var floor_node := _group(region, "Floor")
	var n := 1
	for tile: Vector2 in tiles:
		_sett(floor_node, "Tile%d" % n, tile, tile.y == 0.0)
		n += 1
	var ground_node := _group(room, "Ground")
	n = 1
	for tile: Vector2 in _tiles(ground.position.x, ground.end.x, ground.position.y, ground.end.y):
		if tile in tiles or keep_out.call(tile):
			continue
		_sett(ground_node, "Ground%d" % n, tile, false)
		n += 1


func _sett(parent: Node3D, node_name: String, at: Vector2, drain: bool) -> void:
	var mix: int = posmod(int(at.x) * 7 + int(at.y) * 13, 3)
	var turn: int = posmod(int(at.x) * 3 + int(at.y) * 5, 4)
	if drain:
		_place(parent, "street_drain", node_name, Vector3(at.x, 0, at.y), 180.0 * (turn % 2))
	else:
		_place(parent, ["street_floor", "street_floor_b", "street_floor_c"][mix], node_name, Vector3(at.x, 0, at.y), 90.0 * turn)


func _tiles(x0: float, x1: float, z0: float, z1: float) -> Array:
	var found := []
	var x := x0 + 1.0
	while x < x1:
		var z := z0 + 1.0
		while z < z1:
			found.append(Vector2(x, z))
			z += 2.0
		x += 2.0
	return found


func _marker(parent: Node, node_name: String, at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = node_name
	# Markers stand at the navmesh's height above the floor (0.3 m, as in the cellars); an entry's
	# children are placed relative to it.
	marker.position = at + (Vector3(0, 0.3, 0) if parent == room else Vector3.ZERO)
	_own(marker, parent)
	return marker


func _entry(entry_name: String, at: Vector3, c1: Vector3, c2: Vector3, follower: Vector3) -> void:
	var entry := _marker(room, "Entry_" + entry_name, at)
	_marker(entry, "Companion1", c1 - at)
	_marker(entry, "Companion2", c2 - at)
	_marker(entry, "Follower", follower - at)


func _flicker(light: OmniLight3D, base: float, length: float) -> void:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath(".:light_energy"))
	var times := [0.0, 0.2, 0.45, 0.6, 0.8, 1.0]
	var factors := [1.0, 1.12, 0.9, 1.08, 0.86, 1.0]
	for i: int in times.size():
		animation.track_insert_key(track, times[i] * length, base * factors[i])
	var library := AnimationLibrary.new()
	library.add_animation(&"flicker", animation)
	var player := AnimationPlayer.new()
	player.name = "Flicker"
	player.add_animation_library(&"", library)
	player.autoplay = &"flicker"
	_own(player, light)


func _embers(light: Node3D, at: Vector3, amount: int, extents: Vector3, lifetime: float, speed: Vector2) -> void:
	var embers := CPUParticles3D.new()
	embers.name = "Embers"
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.amount = amount
	embers.mesh = _spark_mesh
	embers.lifetime = lifetime
	embers.randomness = 0.5
	embers.local_coords = false
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = extents
	embers.direction = Vector3.UP
	embers.spread = 18.0
	embers.gravity = Vector3(0, 0.35, 0)
	embers.initial_velocity_min = speed.x
	embers.initial_velocity_max = speed.y
	embers.angular_velocity_min = -1.0
	embers.angular_velocity_max = 1.0
	embers.tangential_accel_min = -0.4
	embers.tangential_accel_max = 0.4
	embers.damping_min = 0.2
	embers.damping_max = 0.4
	embers.scale_amount_min = 0.5
	embers.scale_amount_max = 1.2
	embers.scale_amount_curve = _fade
	_own(embers, light)
	embers.position = at - light.position


## A fire's light: `colour`, `energy`, `reach`, flickering over `length` seconds; with shadows if asked.
func _light(node_name: String, at: Vector3, colour: Color, energy: float, reach: float, length: float, shadow: bool) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = at
	light.light_color = colour
	light.light_energy = energy
	light.light_indirect_energy = 0.55
	light.omni_range = reach
	light.omni_attenuation = 1.3
	if shadow:
		light.shadow_enabled = true
		light.shadow_opacity = 0.55
		light.shadow_blur = 2.5
	_own(light, _lights)
	_flicker(light, energy, length)
	return light


## A burning house: the glow in its open window, embers out of it, and its light in front.
func _house_fire(house: Node3D, node_name: String, shadow: bool, length: float, embers: int) -> void:
	var glow := _place(house.get_parent(), "window_glow", house.name + "Glow",
			house.position + house.basis * Vector3(-1.0, 0, 0.11), rad_to_deg(house.rotation.y))
	var window: Vector3 = glow.position + house.basis * Vector3(0, 3.1, 0.25)
	var light := _light(node_name, window + house.basis * Vector3(0, -0.3, 0.7), Color(1.0, 0.45, 0.16), 3.4, 8.0, length, shadow)
	_embers(light, window + house.basis * Vector3(0, 0.3, 0.1), embers, Vector3(0.35, 0.05, 0.08), 2.2, Vector2(0.5, 1.2))


## A torch on a wall (its sconce in `group`, cut with it), its light 0.32 m out from the wall's face.
func _torch(group: Node3D, node_name: String, face: Vector3, turn_deg: float, length: float) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(turn_deg))
	var sconce := _place(group, "sconce", node_name + "Sconce", face + basis * Vector3(0, 0, 0.2), turn_deg)
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.mesh = _flame_mesh
	flame.position = Vector3(0, 2.7, 0.12)
	_own(flame, sconce)
	var light := _light(node_name, face + basis * Vector3(0, 2.7, 0.32), Color(1.0, 0.6, 0.3), 2.2, 6.5, length, false)
	light.omni_attenuation = 1.5
	_embers(light, face + basis * Vector3(0, 2.7, 0.32), 10, Vector3(0.05, 0.03, 0.05), 1.8, Vector2(0.3, 0.8))


func _door(node_name: String, at: Vector3, frame: Node3D, display: String) -> Door:
	var door := (load(DOOR) as PackedScene).instantiate() as Door
	door.name = node_name
	door.position = at
	door.display_name = display
	_own(door, room)
	door.drawn_with = frame
	return door


## Someone of the night to talk to, standing (or sitting) at `at` on the floor and turned `turn_deg`
## about y, with their conversation at the cue `title` of the night's.
func _npc(node_name: String, at: Vector3, turn_deg: float, dress: String, label: String, title: String,
		sitting: bool = false, hidden_if: StringName = &"") -> Node3D:
	var npc := (load(NPC) as PackedScene).instantiate() as Node3D
	npc.name = node_name
	npc.position = at
	npc.rotation.y = deg_to_rad(turn_deg)
	npc.set("dress", load(DRESS % dress))
	npc.set("label", label)
	npc.set("dialogue", load(NIGHT))
	npc.set("title", title)
	npc.set("sitting", sitting)
	npc.set("hidden_if", hidden_if)
	_own(npc, room)
	return npc


func _begin(node_name: String, room_id: StringName, rect: Rect2) -> NavigationRegion3D:
	room = Node3D.new()
	room.name = node_name
	room.set_script(load(ROOM))
	room.set("room_id", room_id)
	room.set("floor_rect", rect)
	# The camera's focus may come close to the row of fronts ahead, so its windows and eaves, and the
	# gate, come into sight as Álvar walks up to them.
	room.set("camera_far_fraction", 0.15)
	# From further off, and looking a little ahead of Álvar, so the row of fronts across the street is
	# seen whole, doors to eaves, from the middle of the street.
	room.set("camera_distance", CAMERA_DISTANCE)
	room.set("camera_look_ahead", CAMERA_LOOK_AHEAD)
	# Its enemies are looters, and the place a street.
	room.set("tiring_notice", "The looters are tiring.")
	room.set("cleared_notice", "The street is quiet")
	# A fall in the night's fights restarts the street as it was entered, not a hurt Álvar against
	# whole enemies.
	room.set("fall_restarts_whole", true)
	get_root().add_child(room)
	var region := NavigationRegion3D.new()
	region.name = "NavigationRegion3D"
	var navmesh := NavigationMesh.new()
	navmesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navmesh.geometry_collision_mask = 5
	navmesh.cell_size = 0.2
	navmesh.agent_radius = 0.4
	# Only the street is walked: not the tops of the river wall or of anything else.
	navmesh.filter_baking_aabb = AABB(Vector3(-40, -1, -40), Vector3(80, 3, 80))
	region.navigation_mesh = navmesh
	_own(region, room)
	_lights = Node3D.new()
	_lights.name = "Lights"
	_own(_lights, room)
	return region


func _finish(scene_path: String) -> void:
	# The moon: a cool light from high in the south-west, baked only (it is not drawn in real time), so
	# the stretches between the fires are dark but not black.
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_bake_mode = Light3D.BAKE_STATIC
	moon.light_color = Color(0.55, 0.65, 0.95)
	moon.light_energy = 0.35
	moon.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	_own(moon, room)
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


func _bake_and_report() -> void:
	var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
	region.bake_navigation_mesh(false)
	var nav := region.navigation_mesh
	print("%s: navmesh %d vertices, %d polygons" % [room.name, nav.get_vertices().size(), nav.get_polygon_count()])


func _save_room(scene_path: String) -> void:
	_bake_and_report()
	var packed := PackedScene.new()
	print("pack ", packed.pack(room))
	print("saved ", scene_path, " ", ResourceSaver.save(packed, scene_path))
	_normalise(scene_path)
	room.queue_free()


## Rewrites the saved scene's resource ids and node ids, which Godot draws at random on each save, as
## ids made from the resources' order and the nodes' paths, so a second run writes the same file.
func _normalise(scene_path: String) -> void:
	var text: String = FileAccess.get_file_as_string(scene_path)
	var ids := RegEx.create_from_string("^\\[(ext|sub)_resource [^\\n]*? id=\"([^\"]+)\"")
	var renames := {}
	var counts := {"ext": 0, "sub": 0}
	for line: String in text.split("\n"):
		var found := ids.search(line)
		if found == null:
			continue
		var kind: String = found.get_string(1)
		counts[kind] += 1
		renames[found.get_string(2)] = "%s%d" % ["e" if kind == "ext" else "s", counts[kind]]
	for old: String in renames:
		var new_id: String = renames[old]
		text = text.replace("id=\"%s\"" % old, "id=\"%s\"" % new_id)
		text = text.replace("ExtResource(\"%s\")" % old, "ExtResource(\"%s\")" % new_id)
		text = text.replace("SubResource(\"%s\")" % old, "SubResource(\"%s\")" % new_id)
	var nodes := RegEx.create_from_string("\\[node name=\"([^\"]+)\"(?: type=\"[^\"]+\")?(?: parent=\"([^\"]+)\")?[^\\n]*? unique_id=(\\d+)")
	var lines: PackedStringArray = text.split("\n")
	for i: int in lines.size():
		var found := nodes.search(lines[i])
		if found == null:
			continue
		var node_path: String = found.get_string(2) + "/" + found.get_string(1)
		var unique: int = posmod(node_path.hash(), 2000000000) + 1
		lines[i] = lines[i].replace("unique_id=" + found.get_string(3), "unique_id=%d" % unique)
	var file := FileAccess.open(scene_path, FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()


# ---- the quarter's street ------------------------------------------------------------------------

## A 6 m street from the start (west) to the School's side door (east), widening at x 0..10 into a
## square 10 m across with the well and the burning cart. The north row steps back at x = 0: the pair
## of looters stand in the lee of that corner, out of sight of the first looter's door.
func _quarter() -> String:
	var path := "res://scenes/rooms/quarter_street.tscn"
	var region := _begin("QuarterStreet", &"quarter_street", Rect2(-16, -5, 32, 10))
	# The first looter fights when he sees Álvar; the pair round the corner and the boy wait for the
	# night's script (`QuarterNight`).
	room.set("staged_spawns", [&"EnemySpawnLooter2", &"EnemySpawnLooter3", &"EnemySpawnBoy"] as Array[StringName])
	room.set("spawn_kinds", {&"EnemySpawnLooter1": &"looter", &"EnemySpawnLooter2": &"looter", &"EnemySpawnLooter3": &"looter",
			&"EnemySpawnBoy": &"boy"})
	# Once he has answered the boy is gone, even from a save taken before the street was quiet.
	room.set("spawn_unless", {&"EnemySpawnBoy": &"boy_answered"})
	_floor(region, _tiles(-16, 0, -3, 3) + _tiles(0, 10, -5, 5) + _tiles(10, 16, -3, 3), Rect2(-20, -9, 40, 18),
			func(_tile: Vector2) -> bool: return false)
	var walls := _group(region, "Walls")
	var north := _group(walls, "North", Vector3(0, 0, -1))
	var west := _group(walls, "West", Vector3(-1, 0, 0))
	var south := _group(walls, "South", Vector3(0, 0, 1))
	var east := _group(walls, "East", Vector3(1, 0, 0))
	var steps := _steps(north, south)
	var n := {}
	n.merge(_run(north, "N", -3, [["house_front_b", -14, "fire_start"], ["house_front", -10, "looter"], ["wall_brick", -7],
			["house_front_b", -4], ["wall", -1]], "Street"))
	n.merge(_run(north, "N", -5, [["house_front", 2], ["house_front_b", 6, "fire_square"], ["wall", 9]], "Square"))
	n.merge(_run(north, "N", -3, [["school_door", 12, "school"], ["wall", 15]], "School"))
	var s := {}
	s.merge(_run(south, "S", 3, [["house_front", -14], ["house_front_b", -10, "fire_south"], ["wall", -7], ["house_front", -4],
			["wall_brick", -1]], "Street"))
	s.merge(_run(south, "S", 5, [["house_front_b", 2], ["house_front", 6], ["wall", 9]], "Square"))
	s.merge(_run(south, "S", 3, [["house_front", 12], ["wall_brick", 15]], "End"))
	_run(west, "W", -16, [["wall_brick", -2], ["house_front", 1]], "West")
	_run(east, "E", 16, [["wall", -2], ["wall", 0], ["wall", 2]], "East")
	for row: String in ["North", "South"]:
		var z: float = -4.0 if row == "North" else 4.0
		_run(steps[row + "W"], "W", 0, [["wall", z]], "Step")
		_run(steps[row + "E"], "E", 10, [["wall", z]], "Step")
	var k := 1
	for at: Vector3 in [Vector3(-16.25, 0, -3.25), Vector3(-16.25, 0, 3.25)]:
		_place(west, "wall_corner", "Corner%d" % k, at)
		k += 1
	for at: Vector3 in [Vector3(16.25, 0, -3.25), Vector3(16.25, 0, 3.25)]:
		_place(east, "wall_corner", "Corner%d" % k, at)
		k += 1
	for at: Vector3 in [Vector3(-0.25, 0, -5.25), Vector3(10.25, 0, -5.25)]:
		_place(north, "wall_corner", "Corner%d" % k, at)
		k += 1
	for at: Vector3 in [Vector3(-0.25, 0, 5.25), Vector3(10.25, 0, 5.25)]:
		_place(south, "wall_corner", "Corner%d" % k, at)
		k += 1

	# The square: the well, the burning cart; what was dropped in the street.
	var props := _group(region, "Props")
	_place(props, "well", "Well", Vector3(6.5, 0, -3.2))
	var cart := _place(props, "cart", "Cart", Vector3(7.8, 0, 3.2), 8.0)
	_place(props, "barrel", "Barrel1", Vector3(-12.4, 0, -2.55))
	var lying := _place(props, "barrel", "Barrel2", Vector3(1.0, 0.32, 4.3))
	lying.rotation = Vector3(0, deg_to_rad(20.0), deg_to_rad(90.0))
	var bench := _place(props, "bench", "Bench", Vector3(-5.5, 0.5, 2.3), 15.0)
	bench.rotation.x = PI

	# The fires: the cart (shadows), a house at the start (shadows), one in the square and one across
	# the street from the forced door; the torch at the School's door.
	var cart_light := _light("Cart", cart.position + Vector3(-0.6, 1.5, 0.0), Color(1.0, 0.48, 0.15), 4.6, 9.0, 1.7, true)
	_embers(cart_light, cart.position + Vector3(-0.7, 0.85, 0), 80, Vector3(0.8, 0.05, 0.45), 2.4, Vector2(0.7, 1.6))
	_house_fire(n["fire_start"], "HouseFireStart", true, 2.3, 30)
	_house_fire(n["fire_square"], "HouseFireSquare", false, 1.9, 30)
	_house_fire(s["fire_south"], "HouseFireSouth", false, 2.1, 30)
	_torch(north, "SchoolTorch", Vector3(13.4, 0, -3), 0.0, 1.25)

	# Where people come and stand.
	_entry("start", Vector3(-14, 0, 0), Vector3(-14, 0, 1.5), Vector3(-14, 0, -1.5), Vector3(-15.2, 0, 0.7))
	_marker(room, "EnemySpawnLooter1", Vector3(-10.7, 0, -2.0))
	_marker(room, "EnemySpawnLooter2", Vector3(3.0, 0, -4.2))
	_marker(room, "EnemySpawnLooter3", Vector3(4.4, 0, -4.0))
	_marker(room, "Mark_Looter1", Vector3(-10.7, 0, -2.0))
	_marker(room, "Mark_Pair", Vector3(3.7, 0, -4.0))
	_marker(room, "Mark_Boy", Vector3(8.8, 0, -0.6))
	_marker(room, "Mark_Well", Vector3(6.5, 0, -1.8))
	_marker(room, "Mark_SchoolDoor", Vector3(12.0, 0, -1.8))
	# The boy who yields stands apart from the pair; let go, he runs back down the street into the dark;
	# cut down, he steps back from Álvar and falls.
	_marker(room, "EnemySpawnBoy", Vector3(8.8, 0, -0.6))
	_marker(room, "Mark_BoyRuns", Vector3(-15.5, 0, 1.0))
	# The wounded man-at-arms of the city sits on the well's curb, his back to the well, facing the street.
	_npc("ManAtArms", Vector3(6.5, 0.25, -2.45), 180.0, "man_at_arms", "The man-at-arms", "man_at_arms", true)
	var door := _door("SchoolDoor", Vector3(12, 0, -3.1), n["school"], "The School's side door")
	door.to_room = &"gate_way"
	door.to_entry = &"from_school"
	door.needs_flags = [&"quarter_street_cleared"] as Array[StringName]
	door.locked_text = "Barred from within. They will not open with looters at your back."
	_finish(path)
	_save_room(path)
	return path


## Where a street widens or narrows, the short walls across it go with their row (cut with it) and are
## cut also when the camera looks at their backs.
func _steps(north: Node3D, south: Node3D) -> Dictionary:
	var steps := {}
	for row: Node3D in [north, south]:
		steps[row.name + "W"] = _group(row, "StepsOutWest", Vector3(-1, 0, 0))
		steps[row.name + "E"] = _group(row, "StepsOutEast", Vector3(1, 0, 0))
	return steps


# ---- the way to the Tagus gate -------------------------------------------------------------------

## From the School's side door (west) to the river wall (east), 34 m: the School's end, 6 m wide; the
## first widening, 10 m square; a 2 m narrow; then the second widening, 10 m across, which runs on into
## the yard before the gate. From x = 5 the river wall closes the north side, the gate in it at x = 13,
## and the east end.
func _gate() -> String:
	var path := "res://scenes/rooms/gate_way.tscn"
	var region := _begin("GateWay", &"gate_way", Rect2(-17, -5, 34, 10))
	# The first two looters fight when they see Álvar; the three ahead, the ambush (two Blood-Forged and
	# Malakor) and the boy, if he was sent to the gate, wait for the night's script (`QuarterNight`).
	# Once the way's fights are behind the party, its looters are not met again on a reload.
	room.set("staged_spawns", [&"EnemySpawnLooter3", &"EnemySpawnLooter4", &"EnemySpawnLooter5", &"EnemySpawnForged1", &"EnemySpawnForged2",
			&"EnemySpawnMalakor", &"EnemySpawnBoy"] as Array[StringName])
	room.set("spawn_kinds", {&"EnemySpawnLooter1": &"looter", &"EnemySpawnLooter2": &"looter", &"EnemySpawnLooter3": &"looter",
			&"EnemySpawnLooter4": &"looter", &"EnemySpawnLooter5": &"looter", &"EnemySpawnForged1": &"blood_forged",
			&"EnemySpawnForged2": &"blood_forged", &"EnemySpawnMalakor": &"blood_forged", &"EnemySpawnBoy": &"boy"})
	room.set("spawn_dresses", {&"EnemySpawnForged2": load(DRESS % "blood_forged_shorn"), &"EnemySpawnMalakor": load(DRESS % "malakor")})
	room.set("spawn_if", {&"EnemySpawnBoy": &"boy_at_gate"})
	room.set("spawn_unless", {&"EnemySpawnLooter1": &"gate_way_fought", &"EnemySpawnLooter2": &"gate_way_fought",
			&"EnemySpawnLooter3": &"gate_way_fought", &"EnemySpawnLooter4": &"gate_way_fought", &"EnemySpawnLooter5": &"gate_way_fought"})
	var tiles: Array = _tiles(-17, -11, -3, 3) + _tiles(-11, -1, -5, 5) + _tiles(-1, 1, -3, 3) + _tiles(1, 17, -5, 5) \
			+ [Vector2(12, -6), Vector2(14, -6)]
	# Beyond the river wall (north of it from x = 7, east of the east end) is the river: no ground.
	_floor(region, tiles, Rect2(-21, -9, 38, 18), func(tile: Vector2) -> bool: return tile.x > 5.0 and tile.y < -5.0)
	var walls := _group(region, "Walls")
	var north := _group(walls, "North", Vector3(0, 0, -1))
	var west := _group(walls, "West", Vector3(-1, 0, 0))
	var south := _group(walls, "South", Vector3(0, 0, 1))
	var east := _group(walls, "East", Vector3(1, 0, 0))
	var steps := _steps(north, south)
	var n := {}
	n.merge(_run(north, "N", -3, [["school_door", -15, "school"], ["wall", -12]], "School"))
	n.merge(_run(north, "N", -5, [["house_front_b", -9, "fire_first"], ["house_front", -5], ["wall", -2]], "First"))
	n.merge(_run(north, "N", -3, [["wall", 0]], "Narrow"))
	n.merge(_run(north, "N", -5, [["house_front", 3]], "Second"))
	n.merge(_run(north, "N", -5, [["river_wall", 6], ["river_wall", 8], ["river_wall", 10], ["gate_arch", 13, "gate"],
			["river_wall", 16]], "River"))
	var s := {}
	s.merge(_run(south, "S", 3, [["house_front", -15], ["wall_brick", -12]], "School"))
	s.merge(_run(south, "S", 5, [["house_front", -9], ["house_front_b", -5], ["wall_brick", -2]], "First"))
	s.merge(_run(south, "S", 3, [["wall_brick", 0]], "Narrow"))
	s.merge(_run(south, "S", 5, [["house_front_b", 3, "fire_second"], ["house_front", 7], ["house_front", 11], ["house_front_b", 15]],
			"Second"))
	_run(west, "W", -17, [["wall", -2], ["wall", 0], ["wall", 2]], "West")
	_run(east, "E", 17, [["river_wall", -4], ["river_wall", -2], ["river_wall", 0], ["river_wall", 2], ["river_wall", 4]], "River")
	for row: String in ["North", "South"]:
		var z: float = -4.0 if row == "North" else 4.0
		_run(steps[row + "W"], "W", -11, [["wall", z]], "StepA")
		_run(steps[row + "W"], "W", 1, [["wall", z]], "StepB")
		_run(steps[row + "E"], "E", -1, [["wall", z]], "StepA")
	var k := 1
	for at: Vector3 in [Vector3(-17.25, 0, -3.25), Vector3(-17.25, 0, 3.25)]:
		_place(west, "wall_corner", "Corner%d" % k, at)
		k += 1
	_place(east, "river_wall", "RiverCorner", Vector3(17.75, 0, -6.0), -90.0)
	_place(east, "wall_corner", "Corner%d" % k, Vector3(17.25, 0, 5.25))
	k += 1
	for x: float in [-11.25, -0.75, 0.75]:
		_place(north, "wall_corner", "Corner%d" % k, Vector3(x, 0, -5.25))
		k += 1
		_place(south, "wall_corner", "Corner%d" % k, Vector3(x, 0, 5.25))
		k += 1
	# The gate's leaves stand open into the yard, hinged at its jambs, cut with the river wall.
	var gate: Node3D = n["gate"]
	_place(north, "gate_leaf", "GateLeafWest", Vector3(gate.position.x - 1.3, 0, -4.95), -120.0)
	_place(north, "gate_leaf", "GateLeafEast", Vector3(gate.position.x + 1.3, 0, -4.95), -60.0)

	var props := _group(region, "Props")
	_place(props, "barrel", "Barrel1", Vector3(-3.3, 0, 4.4))
	_place(props, "barrel", "Barrel2", Vector3(15.6, 0, 4.4))
	var bench := _place(props, "bench", "Bench", Vector3(9.6, 0.5, 4.3), -10.0)
	bench.rotation.x = PI

	_house_fire(n["fire_first"], "HouseFireFirst", true, 2.3, 40)
	_house_fire(s["fire_second"], "HouseFireSecond", true, 1.9, 40)
	_torch(north, "SchoolTorch", Vector3(-12.8, 0, -3), 0.0, 1.25)
	_torch(north, "RiverTorch", Vector3(10.2, 0, -5), 0.0, 1.35)
	_torch(north, "GateTorch", Vector3(15.7, 0, -5), 0.0, 1.15)

	_entry("start", Vector3(-14.5, 0, -0.3), Vector3(-14.5, 0, 1.2), Vector3(-16, 0, 0.6), Vector3(-15.8, 0, -1.2))
	_entry("from_school", Vector3(-14.5, 0, -0.3), Vector3(-14.5, 0, 1.2), Vector3(-16, 0, 0.6), Vector3(-15.8, 0, -1.2))
	_marker(room, "Mark_SchoolDoor", Vector3(-15, 0, -1.8))
	# The first two looters stand in the narrow between the widenings, out of sight of the School's
	# door, so the meeting has no one watching it; the three stand in the yard before the gate, beyond
	# the view from where Elena speaks (and unseen until they wake, `QuarterNight`).
	_marker(room, "EnemySpawnLooter1", Vector3(0.2, 0, -1.4))
	_marker(room, "EnemySpawnLooter2", Vector3(0.6, 0, 1.2))
	_marker(room, "Mark_Fight1", Vector3(-6, 0, 0))
	_marker(room, "EnemySpawnLooter3", Vector3(12.6, 0, -2.0))
	_marker(room, "EnemySpawnLooter4", Vector3(13.6, 0, 0.4))
	_marker(room, "EnemySpawnLooter5", Vector3(12.7, 0, 2.6))
	_marker(room, "Mark_Fight2", Vector3(12.5, 0, 0))
	# At the gate: Álvar stops at Mark_Gate; the two Blood-Forged come out of the gate's shadow to
	# either side, between him and the gate; Malakor stands back by the east leaf, watching. The way
	# from Mark_Gate to where Elena leaves, straight up x = 13, stays clear of all three.
	_marker(room, "Mark_Gate", Vector3(13, 0, -1.2))
	_marker(room, "Mark_Ambush1", Vector3(15.6, 0, -3.7))
	_marker(room, "Mark_Ambush2", Vector3(11.5, 0, -2.9))
	_marker(room, "Mark_Ambush3", Vector3(14.5, 0, -2.9))
	_marker(room, "EnemySpawnForged1", Vector3(11.5, 0, -2.9))
	_marker(room, "EnemySpawnForged2", Vector3(14.5, 0, -2.9))
	# Malakor (at Mark_Ambush1 when he stands out) and the boy by the barrels, carrying water, if he
	# was sent here; where the three ambushers wait in the passage, unseen, until they come out.
	_marker(room, "EnemySpawnMalakor", Vector3(15.6, 0, -3.7))
	_marker(room, "EnemySpawnBoy", Vector3(12.4, 0, -5.8))
	_marker(room, "Mark_Shadow1", Vector3(13.0, 0, -5.75))
	_marker(room, "Mark_Shadow2", Vector3(12.3, 0, -5.5))
	_marker(room, "Mark_Shadow3", Vector3(13.7, 0, -5.5))
	# Elena speaks as the party passes these, once the first fight is over.
	_marker(room, "Mark_Talk1", Vector3(-6.5, 0, 0))
	_marker(room, "Mark_Talk2", Vector3(5.5, 0, 0))
	# Where Elena steps back to when Álvar faces the ambush: away from it, told to run, or behind him;
	# where the boy pulls the east leaf to, after her.
	_marker(room, "Mark_ElenaRuns", Vector3(9.6, 0, 1.0))
	_marker(room, "Mark_ElenaBehind", Vector3(13.0, 0, 1.8))
	# The boy, sent to the gate with water, waits beyond it (EnemySpawnBoy, in the passage); at the fall he
	# comes to its mouth, then goes out after her and bars it from the far side.
	_marker(room, "Mark_GateMouth", Vector3(13.4, 0, -4.7))
	# Where Elena goes: through the passage and on beyond the gate, off the floor and into the dark
	# past the top of the view (`walk_out`).
	_marker(room, "Mark_ElenaGone", Vector3(13, 0, -10.0))
	_marker(room, "Mark_BoyOutside", Vector3(13.6, 0, -5.8))
	# Once the way's fights are over the party comes back here, at the gate.
	_entry("gate", Vector3(13, 0, -1.2), Vector3(12, 0, -0.2), Vector3(14, 0, -0.2), Vector3(12.2, 0, 0.4))
	# Elena, at the School's door, packing; she follows once the meeting begins.
	_npc("Elena", Vector3(-13.4, 0, -2.0), 147.0, "elena", "Elena", "meeting", false, &"met_elena")
	var school := _door("SchoolDoor", Vector3(-15, 0, -3.1), n["school"], "The School's side door")
	school.locked_text = "The way out is the river gate."
	var tagus := _door("TagusGate", Vector3(13, 0, -5.0), gate, "The Tagus gate")
	tagus.locked_text = "Beyond the gate lie the river and the dark."
	tagus.shows_leaf = false
	_finish(path)
	_save_room(path)
	return path
