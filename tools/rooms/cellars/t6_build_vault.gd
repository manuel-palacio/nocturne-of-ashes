# Kept for reference: one of the scripts the cellars (vault_room.tscn, forge_haven.tscn) were built with,
# copied as it was. Later work edited the rooms by hand and by other scripts, so running it will not
# rebuild them as they now stand, and the scratch scenes it may read are not in the repository.
extends SceneTree
## Scratch: rebuilds scenes/rooms/vault_room.tscn from the stone kit, keeping its markers, doors,
## lights and environment, and rebakes the navmesh. Args after --: [out_path]

const KIT := "res://assets/kit/%s.glb"
const SRC := "res://.superpowers/scratch/t6_vault_a20a5e0.tscn"
const OUT := "res://scenes/rooms/vault_room.tscn"

var room: Node3D
var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_build()
	return true


func _piece(name: String) -> PackedScene:
	return load(KIT % name) as PackedScene


func _place(parent: Node, piece: String, node_name: String, at: Vector3, turn_deg: float = 0.0) -> Node3D:
	var node := _piece(piece).instantiate() as Node3D
	node.name = node_name
	node.position = at
	node.rotation.y = deg_to_rad(turn_deg)
	parent.add_child(node)
	node.owner = room
	return node


func _group(parent: Node, node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	parent.add_child(node)
	node.owner = room
	return node


func _build() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else OUT
	room = (load(SRC) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	get_root().add_child(room)
	room.set("floor_rect", Rect2(-12, -8, 24, 16))
	var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
	for child: Node in region.get_children():
		region.remove_child(child)
		child.free()

	# Floor: 2 m flagstone slabs over 24 x 16.
	var floor_node := _group(region, "Floor")
	var n := 1
	for iz: int in 8:
		for ix: int in 12:
			_place(floor_node, "floor_slab", "Slab%d" % n, Vector3(-11 + 2 * ix, 0, -7 + 2 * iz))
			n += 1

	# Walls of Roman brick, facing the room; door frames for the west door and the last lock.
	var walls := _group(region, "Walls")
	for ix: int in 12:
		var x := -11.0 + 2 * ix
		_place(walls, "wall_brick", "North%d" % (ix + 1), Vector3(x, 0, -8.25), 0)
		_place(walls, "wall_brick", "South%d" % (ix + 1), Vector3(x, 0, 8.25), 180)
	for iz: int in 8:
		var z := -7.0 + 2 * iz
		var west := "door_frame" if is_equal_approx(z, 3.0) else "wall_brick"
		var east := "door_frame" if is_equal_approx(z, -5.0) else "wall_brick"
		_place(walls, west, "West%d" % (iz + 1), Vector3(-12.25, 0, z), 90)
		_place(walls, east, "East%d" % (iz + 1), Vector3(12.25, 0, z), -90)
	var c := 1
	for x: float in [-12.25, 12.25]:
		for z: float in [-8.25, 8.25]:
			_place(walls, "wall_corner", "Corner%d" % c, Vector3(x, 0, z))
			c += 1

	# Two rows of piers at the grey box's pillar spots, carrying segmental arches along the length.
	var pillars := _group(region, "Pillars")
	var arcades := _group(region, "Arcades")
	var p := 1
	var a := 1
	var v := 1
	for z: float in [-3.5, 3.5]:
		for x: float in [-6.0, 0.0, 6.0]:
			_place(pillars, "pillar", "Pillar%d" % p, Vector3(x, 0, z))
			p += 1
		var row := _group(arcades, "North" if z < 0 else "South")
		row.set_script(load("res://src/rooms/camera_cut.gd"))
		row.set("outward", Vector3(0, 0, signf(z)))
		for x: float in [-3.0, 3.0]:
			_place(row, "arch_segmental", "Arch%d" % a, Vector3(x, 0, z), 0 if z < 0 else 180)
			a += 1
		# The aisle's barrel vault over the arcaded stretch, springing from the arcade and the wall,
		# seen from below only; cut with its arcade, as its lower edge would hide the nave.
		for x: float in [-5.0, -3.0, -1.0, 1.0, 3.0, 5.0]:
			_place(row, "vault_barrel", "Vault%d" % v, Vector3(x, 0, signf(z) * 5.95), 90)
			v += 1


	# Doors into their frames; the last lock shows its seal instead of a leaf.
	var west_door := room.get_node("WestDoor") as Node3D
	west_door.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(90)), Vector3(-12.1, 0, 3))
	var lock := room.get_node("LastLock") as Node3D
	lock.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90)), Vector3(12.1, 0, -5))
	room.set_editable_instance(lock, true)
	(lock.get_node("Leaf") as Node3D).visible = false
	var seal := _piece("lock_seal").instantiate() as Node3D
	seal.name = "Seal"
	lock.add_child(seal)
	seal.owner = room

	# Sconces where the torches hang, on the piers' nave faces; the lights move to their heads.
	var sconces := _group(room, "Sconces")
	var s := 1
	for torch: Node in room.get_node("Torches").get_children():
		var light := torch as OmniLight3D
		var side: float = 1.0 if light.position.z > 0 else -1.0
		var face_z: float = side * (3.5 - 0.37)  # the arcade's nave face
		var sconce := _place(sconces, "sconce", "Sconce%d" % s, Vector3(light.position.x, 0, face_z - side * 0.2), 180 if side > 0 else 0)
		light.position = Vector3(light.position.x, 2.7, face_z - side * 0.32)
		s += 1

	region.bake_navigation_mesh(false)
	var nav := region.navigation_mesh
	print("navmesh vertices ", nav.get_vertices().size(), " polygons ", nav.get_polygon_count())
	var lo := INF
	for vert: Vector3 in nav.get_vertices():
		lo = minf(lo, vert.y)
	print("navmesh lowest y ", lo)

	var packed := PackedScene.new()
	var err := packed.pack(room)
	print("pack ", err)
	err = ResourceSaver.save(packed, out)
	print("saved ", out, " ", err)
	quit()
