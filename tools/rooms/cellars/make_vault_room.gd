# Kept for reference: one of the scripts the cellars (vault_room.tscn, forge_haven.tscn) were built with,
# copied as it was. Later work edited the rooms by hand and by other scripts, so running it will not
# rebuild them as they now stand, and the scratch scenes it may read are not in the repository.
extends SceneTree
## Throwaway: builds scenes/rooms/vault_room.tscn with a baked navmesh.

const LENGTH := 24.0
const WIDTH := 16.0
const WALL_HEIGHT := 4.0
const WALL_THICKNESS := 0.5
const PILLAR_XS := [-6.0, 0.0, 6.0]
const PILLAR_ZS := [-3.5, 3.5]

var room: Node3D


var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_build()
	return true


func _build() -> void:
	room = Node3D.new()
	room.name = "VaultRoom"
	get_root().add_child(room)

	var stone := _material(Color(0.33, 0.3, 0.27))
	var wall_stone := _material(Color(0.25, 0.23, 0.21))
	var pillar_stone := _material(Color(0.4, 0.37, 0.33))

	var region := NavigationRegion3D.new()
	region.name = "NavigationRegion3D"
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.4
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	region.navigation_mesh = nav
	_add(room, region)

	_block(region, "Floor", Vector3(LENGTH, 0.2, WIDTH), Vector3(0, -0.1, 0), stone)
	var walls := Node3D.new()
	walls.name = "Walls"
	_add(region, walls)
	var half_l := LENGTH / 2.0 + WALL_THICKNESS / 2.0
	var half_w := WIDTH / 2.0 + WALL_THICKNESS / 2.0
	var y := WALL_HEIGHT / 2.0
	_block(walls, "North", Vector3(LENGTH + 2 * WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), Vector3(0, y, -half_w), wall_stone)
	_block(walls, "South", Vector3(LENGTH + 2 * WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS), Vector3(0, y, half_w), wall_stone)
	_block(walls, "West", Vector3(WALL_THICKNESS, WALL_HEIGHT, WIDTH), Vector3(-half_l, y, 0), wall_stone)
	_block(walls, "East", Vector3(WALL_THICKNESS, WALL_HEIGHT, WIDTH), Vector3(half_l, y, 0), wall_stone)

	var pillars := Node3D.new()
	pillars.name = "Pillars"
	_add(region, pillars)
	var n := 1
	for z: float in PILLAR_ZS:
		for x: float in PILLAR_XS:
			_block(pillars, "Pillar%d" % n, Vector3(1, WALL_HEIGHT, 1), Vector3(x, y, z), pillar_stone)
			n += 1

	region.bake_navigation_mesh(false)
	var surface := _floor_height(nav)
	print("navmesh vertices: ", nav.get_vertices().size(), " polygons: ", nav.get_polygon_count(), " floor surface y: ", surface)
	var ys := {}
	for v: Vector3 in nav.get_vertices():
		ys[snappedf(v.y, 0.01)] = true
	print("vertex heights: ", ys.keys())

	_torches()
	_environment()

	var spawns := {
		"PlayerSpawn": Vector3(-10, surface, 0),
		"EnemySpawn1": Vector3(8, surface, 0),
		"EnemySpawn2": Vector3(9.5, surface, -2.5),
		"EnemySpawn3": Vector3(9.5, surface, 2.5),
	}
	for spawn_name: String in spawns:
		var marker := Marker3D.new()
		marker.name = spawn_name
		marker.position = spawns[spawn_name]
		_add(room, marker)

	var packed := PackedScene.new()
	var err := packed.pack(room)
	assert(err == OK)
	err = ResourceSaver.save(packed, "res://scenes/rooms/vault_room.tscn")
	print("saved: ", err)
	quit()


func _torches() -> void:
	var torches := Node3D.new()
	torches.name = "Torches"
	_add(room, torches)
	# Corner pillars, the torch hung on the aisle face. Shadows on the north-west and south-east ones.
	var spots := [
		[Vector3(-6, 2.6, -2.85), true, 1.3],
		[Vector3(-6, 2.6, 2.85), false, 1.1],
		[Vector3(6, 2.6, -2.85), false, 1.2],
		[Vector3(6, 2.6, 2.85), true, 1.4],
	]
	var flame := _material(Color(1.0, 0.55, 0.2))
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.5, 0.15)
	flame.emission_energy_multiplier = 3.0
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.08
	flame_mesh.height = 0.16
	flame_mesh.material = flame
	for i in spots.size():
		var light := OmniLight3D.new()
		light.name = "Torch%d" % (i + 1)
		light.position = spots[i][0]
		light.light_color = Color(1.0, 0.58, 0.28)
		light.light_energy = 2.0
		light.omni_range = 9.0
		light.shadow_enabled = spots[i][1]
		_add(torches, light)
		var flame_node := MeshInstance3D.new()
		flame_node.name = "Flame"
		flame_node.mesh = flame_mesh
		flame_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(light, flame_node)
		var player := AnimationPlayer.new()
		player.name = "Flicker"
		var anim := Animation.new()
		var length: float = spots[i][2]
		anim.length = length
		anim.loop_mode = Animation.LOOP_LINEAR
		var track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(track, NodePath(".:light_energy"))
		anim.track_insert_key(track, 0.0, 2.0)
		anim.track_insert_key(track, length * 0.2, 2.3)
		anim.track_insert_key(track, length * 0.45, 1.8)
		anim.track_insert_key(track, length * 0.6, 2.2)
		anim.track_insert_key(track, length * 0.8, 1.7)
		anim.track_insert_key(track, length, 2.0)
		var library := AnimationLibrary.new()
		library.add_animation(&"flicker", anim)
		player.add_animation_library(&"", library)
		player.autoplay = &"flicker"
		_add(light, player)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.13, 0.17)
	env.fog_density = 0.03
	env.fog_sky_affect = 0.0
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add(room, world_env)


func _block(parent: Node, block_name: String, size: Vector3, at: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.name = block_name
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	_add(parent, body)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	_add(body, collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	_add(body, instance)


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	return m


func _floor_height(nav: NavigationMesh) -> float:
	var lowest := INF
	for v: Vector3 in nav.get_vertices():
		lowest = minf(lowest, v.y)
	return lowest


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = room
