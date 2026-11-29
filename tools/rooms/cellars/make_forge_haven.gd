# Kept for reference: one of the scripts the cellars (vault_room.tscn, forge_haven.tscn) were built with,
# copied as it was. Later work edited the rooms by hand and by other scripts, so running it will not
# rebuild them as they now stand, and the scratch scenes it may read are not in the repository.
extends SceneTree
## Throwaway: builds scenes/rooms/forge_haven.tscn, an empty lit box with a baked navmesh.

const LENGTH := 18.0
const WIDTH := 12.0
const WALL_HEIGHT := 4.0
const WALL_THICKNESS := 0.5
const ROOM_SCRIPT := preload("res://src/rooms/room.gd")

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
	room.name = "ForgeHaven"
	room.set_script(ROOM_SCRIPT)
	room.set(&"room_id", &"haven")
	get_root().add_child(room)

	var stone := _material(Color(0.36, 0.31, 0.27))
	var wall_stone := _material(Color(0.27, 0.23, 0.2))

	var region := NavigationRegion3D.new()
	region.name = "NavigationRegion3D"
	var nav := NavigationMesh.new()
	nav.agent_radius = 0.4
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 5
	region.navigation_mesh = nav
	_add(room, region)

	var floor_body := _body(region, "Floor", Vector3(0, -0.1, 0), 1, Vector3(LENGTH, 0.2, WIDTH))
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(LENGTH, 0.2, WIDTH)
	floor_mesh.material = stone
	_mesh(floor_body, floor_mesh, Transform3D.IDENTITY)

	var walls := Node3D.new()
	walls.name = "Walls"
	_add(region, walls)
	var half_l := LENGTH / 2.0 + WALL_THICKNESS / 2.0
	var half_w := WIDTH / 2.0 + WALL_THICKNESS / 2.0
	var y := WALL_HEIGHT / 2.0
	var long_size := Vector3(LENGTH + 2 * WALL_THICKNESS, WALL_HEIGHT, WALL_THICKNESS)
	var short_size := Vector3(WALL_THICKNESS, WALL_HEIGHT, WIDTH)
	# Each wall is drawn as a quad on its inner face, facing in, so the wall nearest the camera is not
	# drawn from outside, as in the vault.
	_wall(walls, "North", Vector3(0, y, -half_w), long_size, LENGTH,
			Transform3D(Basis.IDENTITY, Vector3(0, 0, WALL_THICKNESS / 2.0)), wall_stone)
	_wall(walls, "South", Vector3(0, y, half_w), long_size, LENGTH,
			Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -WALL_THICKNESS / 2.0)), wall_stone)
	_wall(walls, "West", Vector3(-half_l, y, 0), short_size, WIDTH,
			Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(WALL_THICKNESS / 2.0, 0, 0)), wall_stone)
	_wall(walls, "East", Vector3(half_l, y, 0), short_size, WIDTH,
			Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(-WALL_THICKNESS / 2.0, 0, 0)), wall_stone)

	region.bake_navigation_mesh(false)
	var surface := _floor_height(nav)
	print("navmesh vertices: ", nav.get_vertices().size(), " polygons: ", nav.get_polygon_count(), " floor y: ", surface)

	var lights := Node3D.new()
	lights.name = "Lights"
	_add(room, lights)
	for i: int in 2:
		var light := OmniLight3D.new()
		light.name = "Hearth%d" % (i + 1)
		light.position = Vector3(-4.0 + 8.0 * i, 2.8, 0)
		light.light_color = Color(1.0, 0.62, 0.32)
		light.light_energy = 2.0
		light.omni_range = 10.0
		light.shadow_enabled = i == 0
		_add(lights, light)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.18, 0.26)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	_add(room, world_env)

	for entry: Array in [["Entry_start", -7.0], ["Entry_from_vault", 7.0]]:
		var marker := Marker3D.new()
		marker.name = entry[0]
		marker.position = Vector3(entry[1], surface, 0)
		_add(room, marker)
		for c: int in 2:
			var companion := Marker3D.new()
			companion.name = "Companion%d" % (c + 1)
			companion.position = Vector3(0, 0, 1.5 if c == 0 else -1.5)
			_add(marker, companion)

	var packed := PackedScene.new()
	var err := packed.pack(room)
	assert(err == OK)
	err = ResourceSaver.save(packed, "res://scenes/rooms/forge_haven.tscn")
	print("saved: ", err)
	quit()


func _wall(parent: Node, wall_name: String, at: Vector3, size: Vector3, length: float, face: Transform3D, material: Material) -> void:
	var body := _body(parent, wall_name, at, 4, size)
	var quad := QuadMesh.new()
	quad.size = Vector2(length, WALL_HEIGHT)
	quad.material = material
	var instance := _mesh(body, quad, face)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _body(parent: Node, body_name: String, at: Vector3, layer: int, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = at
	body.collision_layer = layer
	body.collision_mask = 0
	_add(parent, body)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	_add(body, collider)
	return body


func _mesh(parent: Node, mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	instance.transform = at
	_add(parent, instance)
	return instance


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
