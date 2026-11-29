# Kept for reference: one of the scripts the cellars (vault_room.tscn, forge_haven.tscn) were built with,
# copied as it was. Later work edited the rooms by hand and by other scripts, so running it will not
# rebuild them as they now stand, and the scratch scenes it may read are not in the repository.
extends SceneTree
## Throwaway: turns the empty haven box into a grey-box forge cellar with its five people, then
## rebakes and stores the navmesh. Run: godot --headless --path . -s .superpowers/scratch/make_haven_props.gd

const PATH := "res://scenes/rooms/forge_haven.tscn"
const NPC := preload("res://scenes/rooms/npc.tscn")
const HAVEN := preload("res://dialogue/haven.dialogue")

var room: Node3D
var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_build()
	return true


func _build() -> void:
	room = (load(PATH) as PackedScene).instantiate()
	get_root().add_child(room)
	var region: NavigationRegion3D = room.get_node("NavigationRegion3D")

	var iron := _material(Color(0.2, 0.2, 0.22), 0.6)
	var wood := _material(Color(0.3, 0.2, 0.12), 0.9)
	var brick := _material(Color(0.32, 0.2, 0.15), 0.95)
	var coals := _material(Color(0.3, 0.08, 0.02), 0.9)
	coals.emission_enabled = true
	coals.emission = Color(1.0, 0.4, 0.1)
	coals.emission_energy_multiplier = 3.0
	var flame := _material(Color(0.4, 0.2, 0.05), 0.9)
	flame.emission_enabled = true
	flame.emission = Color(1.0, 0.65, 0.3)
	flame.emission_energy_multiplier = 2.5

	var props := Node3D.new()
	props.name = "Props"
	_add(region, props)

	# The forge against the north wall: a brick hearth with glowing coals and a hood above.
	var forge := _body(props, "Forge", Vector3(0, 0.6, -5.4), Vector3(3.0, 1.2, 1.2))
	_mesh(forge, "Mesh", _box(Vector3(3.0, 1.2, 1.2), brick), Vector3.ZERO)
	_mesh(forge, "Coals", _box(Vector3(2.4, 0.08, 0.8), coals), Vector3(0, 0.64, 0.05))
	_mesh(forge, "Hood", _box(Vector3(2.6, 1.4, 0.9), brick), Vector3(0, 2.1, -0.15))

	var anvil := _body(props, "Anvil", Vector3(2.6, 0.4, -2.6), Vector3(1.0, 0.8, 0.5))
	_mesh(anvil, "Mesh", _box(Vector3(1.0, 0.8, 0.5), iron), Vector3.ZERO)

	# A rack of blades on the north wall, east of the forge.
	var rack := _body(props, "Rack", Vector3(6.5, 1.0, -5.65), Vector3(2.4, 2.0, 0.5))
	_mesh(rack, "Mesh", _box(Vector3(2.4, 2.0, 0.5), wood), Vector3.ZERO)
	for i: int in 5:
		_mesh(rack, "Blade%d" % (i + 1), _box(Vector3(0.08, 1.4, 0.04), iron), Vector3(-0.8 + 0.4 * i, 0.1, 0.28))

	# The barred alcove in the south-west corner; its gate stands open at the south end.
	var alcove := Node3D.new()
	alcove.name = "Alcove"
	_add(props, alcove)
	_bars(alcove, "BarsNorth", Vector3(-7.5, 1.2, 3.4), 3.0, true, iron)
	_bars(alcove, "BarsEast", Vector3(-6.0, 1.2, 3.95), 1.1, false, iron)

	# Light: the forge, and two torches.
	var lights: Node3D = room.get_node("Lights")
	for child: Node in lights.get_children():
		lights.remove_child(child)
		child.free()
	var forge_light := OmniLight3D.new()
	forge_light.name = "Forge"
	forge_light.position = Vector3(0, 1.8, -4.2)
	forge_light.light_color = Color(1.0, 0.48, 0.18)
	forge_light.light_energy = 3.5
	forge_light.omni_range = 9.0
	forge_light.shadow_enabled = true
	_add(lights, forge_light)
	for torch: Array in [["Torch1", Vector3(-8.8, 2.2, 1.6)], ["Torch2", Vector3(8.8, 2.2, -1.5)]]:
		var light := OmniLight3D.new()
		light.name = torch[0]
		light.position = torch[1]
		light.light_color = Color(1.0, 0.68, 0.38)
		light.light_energy = 1.4
		light.omni_range = 7.0
		_add(lights, light)
		var flame_mesh := MeshInstance3D.new()
		flame_mesh.name = "Flame"
		flame_mesh.mesh = _box(Vector3(0.15, 0.3, 0.15), flame)
		flame_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add(light, flame_mesh)

	var env: Environment = (room.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.ambient_light_color = Color(0.09, 0.1, 0.15)

	region.bake_navigation_mesh(false)
	var nav := region.navigation_mesh
	print("navmesh vertices: ", nav.get_vertices().size(), " polygons: ", nav.get_polygon_count())

	# The people, after the bake: they are on the interact layer and do not shape the floor.
	_person("Malakor", "Malakor", "malakor", Vector3(-2.2, 0, -4.2), Color(0.24, 0.1, 0.22), &"")
	_person("Smith", "Íñigo", "smith", Vector3(2.6, 0, -3.5), Color(0.38, 0.42, 0.18), &"")
	_person("Captive", "The captive", "captive", Vector3(-7.6, 0, 4.7), Color(0.66, 0.6, 0.44), &"captive_dead")
	_person("ZahraNpc", "Zahra", "zahra", Vector3(6.0, 0, 4.4), Color(0.16, 0.24, 0.62), &"zahra_joined")
	_person("GonzaloNpc", "Gonzalo", "gonzalo", Vector3(6.5, 0, -4.3), Color(0.78, 0.42, 0.12), &"gonzalo_joined")

	var packed := PackedScene.new()
	var err := packed.pack(room)
	assert(err == OK)
	err = ResourceSaver.save(packed, PATH)
	print("saved: ", err)
	quit()


func _person(node_name: String, label: String, cue: String, at: Vector3, colour: Color, hidden_if: StringName) -> void:
	var npc: Npc = NPC.instantiate()
	npc.name = node_name
	npc.label = label
	npc.dialogue = HAVEN
	npc.title = cue
	npc.colour = colour
	npc.hidden_if = hidden_if
	npc.position = at
	# Facing the room's centre.
	npc.rotation.y = atan2(-at.x, -at.z)
	room.add_child(npc)
	npc.owner = room


## A row of bars `length` long along X (`along_x`) or Z, with one collider for the whole row.
func _bars(parent: Node, bars_name: String, at: Vector3, length: float, along_x: bool, material: Material) -> void:
	var size := Vector3(length, 2.4, 0.15) if along_x else Vector3(0.15, 2.4, length)
	var body := _body(parent, bars_name, at, size)
	var count: int = int(length / 0.35)
	for i: int in count + 1:
		var offset: float = -length / 2.0 + length * i / count
		var spot := Vector3(offset, 0, 0) if along_x else Vector3(0, 0, offset)
		_mesh(body, "Bar%d" % (i + 1), _box(Vector3(0.06, 2.4, 0.06), material), spot)
	var rail := Vector3(length, 0.08, 0.08) if along_x else Vector3(0.08, 0.08, length)
	_mesh(body, "Rail", _box(rail, material), Vector3(0, 1.16, 0))


func _body(parent: Node, body_name: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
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
	return body


func _mesh(parent: Node, mesh_name: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.position = at
	_add(parent, instance)
	return instance


func _box(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh


func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = room
