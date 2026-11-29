# Kept for reference: one of the scripts the cellars (vault_room.tscn, forge_haven.tscn) were built with,
# copied as it was. Later work edited the rooms by hand and by other scripts, so running it will not
# rebuild them as they now stand, and the scratch scenes it may read are not in the repository.
extends SceneTree
## Scratch: rebuilds scenes/rooms/forge_haven.tscn from the stone kit, keeping its markers, people,
## door, lights and environment, and rebakes the navmesh. Args after --: [out_path]

const KIT := "res://assets/kit/%s.glb"
const SRC := "res://.superpowers/scratch/t7_haven_ed07ab7.tscn"
const OUT := "res://scenes/rooms/forge_haven.tscn"
const CUT := "res://src/rooms/camera_cut.gd"

var room: Node3D
var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_build()
	return true


func _place(parent: Node, piece: String, node_name: String, at: Vector3, turn_deg: float = 0.0) -> Node3D:
	var node := (load(KIT % piece) as PackedScene).instantiate() as Node3D
	node.name = node_name
	node.position = at
	node.rotation.y = deg_to_rad(turn_deg)
	parent.add_child(node)
	node.owner = room
	return node


func _group(parent: Node, node_name: String, outward: Variant = null) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	if outward != null:
		node.set_script(load(CUT))
		node.set("outward", outward)
	parent.add_child(node)
	node.owner = room
	return node


func _build() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else OUT
	room = (load(SRC) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	get_root().add_child(room)
	var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
	for child: Node in region.get_children():
		region.remove_child(child)
		child.free()

	# Floor: 2 m flagstones over 18 x 12, and one under each alcove.
	var floor_node := _group(region, "Floor")
	var n := 1
	for iz: int in 6:
		for ix: int in 9:
			var at := Vector3(-8 + 2 * ix, 0, -5 + 2 * iz)
			if at.z == 5 and (at.x == -8 or at.x == -6):
				continue  # the captive's cell, below
			_place(floor_node, "floor_slab", "Slab%d" % n, at)
			n += 1
	for x: float in [-4.0, 4.0]:
		_place(floor_node, "floor_slab", "Slab%d" % n, Vector3(x, 0, -7))
		n += 1

	# Stone walls facing the room, each side under a cut so the one nearest the camera is not drawn.
	var walls := _group(region, "Walls")
	var north := _group(walls, "North", Vector3(0, 0, -1))
	var west := _group(walls, "West", Vector3(-1, 0, 0))
	var south := _group(walls, "South", Vector3(0, 0, 1))
	var east := _group(walls, "East", Vector3(1, 0, 0))
	# North: two horseshoe bays flanking the forge, each opening onto a shallow alcove.
	var w := 1
	for x: float in [-8.0, -6.0, -2.0, 0.0, 2.0, 6.0, 8.0]:
		_place(north, "wall", "North%d" % w, Vector3(x, 0, -6.25))
		w += 1
	var a := 1
	for x: float in [-4.0, 4.0]:
		# The bay's room face flush with the wall's (z = -6), its back face at -6.74.
		_place(north, "arch_horseshoe", "Arch%d" % a, Vector3(x, 0, -6.37))
		_place(north, "wall", "AlcoveBack%d" % a, Vector3(x, 0, -8.25))
		_place(north, "wall", "AlcoveWest%d" % a, Vector3(x - 1.25, 0, -7.5), 90)
		_place(north, "wall", "AlcoveEast%d" % a, Vector3(x + 1.25, 0, -7.5), -90)
		a += 1
	_place(north, "wall_corner", "Corner1", Vector3(-9.25, 0, -6.25))
	w = 1
	for z: float in [-5.0, -3.0, -1.0, 1.0, 3.0, 5.0]:
		_place(west, "wall", "West%d" % w, Vector3(-9.25, 0, z), 90)
		w += 1
	w = 1
	for x: float in [-8.0, -6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0, 8.0]:
		_place(south, "wall", "South%d" % w, Vector3(x, 0, 6.25), 180)
		w += 1
	_place(south, "wall_corner", "Corner2", Vector3(-9.25, 0, 6.25))
	_place(south, "wall_corner", "Corner3", Vector3(9.25, 0, 6.25))
	# East: laid out from the stair door (z = 2.5), so its run starts at the north-east corner
	# (z = -6.5) and a corner post fills its last half metre.
	w = 1
	for z: float in [-5.5, -3.5, -1.5, 0.5, 4.5]:
		_place(east, "wall", "East%d" % w, Vector3(9.25, 0, z), -90)
		w += 1
	_place(east, "wall_corner", "EastPost", Vector3(9.25, 0, 5.75))
	_place(east, "door_frame", "StairFrame", Vector3(9.25, 0, 2.5), -90)
	_place(east, "door_leaf", "StairLeaf", Vector3(9.1, 0, 2.5), -90)

	# The stair door stands in its frame; its own leaf is not drawn, the east wall's is, so the
	# two are cut together.
	var door := room.get_node("StairDoor") as Node3D
	door.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(-90)), Vector3(9.1, 0, 2.5))
	room.set_editable_instance(door, true)
	(door.get_node("Leaf") as Node3D).visible = false

	# The stair down, beyond the door, its fenced mouth at the wall.
	var props := _group(region, "Props")
	_place(props, "stair_down", "StairDown", Vector3(11.5, 0, 2.5), -90)

	# The forge against the north wall, its embers in the pan; the anvil and the rack.
	_place(props, "forge", "Forge", Vector3(0, 0, -5.3))
	_place(props, "embers", "Embers", Vector3(0, 0, -5.3))
	_place(props, "anvil", "Anvil", Vector3(2.6, 0, -2.6))
	_place(props, "rack", "Rack", Vector3(6.5, 0, -5.75))
	# Benches and barrels along the walls.
	_place(props, "bench", "Bench1", Vector3(-8.55, 0, -3.5), 90)
	_place(props, "bench", "Bench2", Vector3(2.5, 0, 5.55), 180)
	_place(props, "barrel", "Barrel1", Vector3(8.4, 0, -5.4))
	_place(props, "barrel", "Barrel2", Vector3(8.45, 0, -4.65))
	_place(props, "barrel", "Barrel3", Vector3(-8.5, 0, -5.4))
	# In the alcoves: barrels in the west one, a bench in the east one; cut with the north wall.
	_place(north, "barrel", "AlcoveBarrel1", Vector3(-4.45, 0, -7.55))
	_place(north, "barrel", "AlcoveBarrel2", Vector3(-3.65, 0, -7.5))
	_place(north, "bench", "AlcoveBench", Vector3(4, 0, -7.7))

	# The captive's cell: grilles on its north and east sides, the north one with a gap too narrow to
	# pass (0.5 m) in front of him, each cut when it stands between the camera and the captive.
	var cell := _group(props, "Cell")
	var bars_north := _group(cell, "North", Vector3(0, 0, -1))
	_place(bars_north, "bars", "Bars1", Vector3(-8.25, 0, 3.8))
	_place(bars_north, "bars", "Bars2", Vector3(-5.75, 0, 3.8))
	var bars_east := _group(cell, "East", Vector3(1, 0, 0))
	_place(bars_east, "bars", "Bars", Vector3(-4.75, 0, 4.8), 90)
	# Its floor lies outside the navigation region, so no walkable island is baked behind the bars:
	# Álvar, sent to the captive, stops on the floor in front of them.
	var cell_floor := _group(room, "CellFloor")
	_place(cell_floor, "floor_slab", "Slab1", Vector3(-8, 0, 5))
	_place(cell_floor, "floor_slab", "Slab2", Vector3(-6, 0, 5))

	# The captive's stool: a bench, sunk so its seat is where the stool's top was (0.42 m).
	var captive := room.get_node("Captive") as Node3D
	var stool := captive.get_node("Stool")
	captive.remove_child(stool)
	stool.free()
	var seat := (load(KIT % "bench") as PackedScene).instantiate() as Node3D
	seat.name = "Seat"
	seat.position = Vector3(0, -0.08, 0.3)
	captive.add_child(seat)
	seat.owner = room

	# Sconces where the torches hang, on the walls; the lights move to the torch heads, and the
	# flames become spheres.
	var flame_material := StandardMaterial3D.new()
	flame_material.albedo_color = Color(1, 0.55, 0.2)
	flame_material.roughness = 0.95
	flame_material.emission_enabled = true
	flame_material.emission = Color(1, 0.5, 0.15)
	flame_material.emission_energy_multiplier = 3.0
	var flame_mesh := SphereMesh.new()
	flame_mesh.material = flame_material
	flame_mesh.radius = 0.08
	flame_mesh.height = 0.16
	# Each sconce and its flame go with their wall, so neither is left standing when the wall is cut.
	var s := 1
	for torch_name: String in ["Torch1", "Torch2"]:
		var light := room.get_node("Lights/" + torch_name) as OmniLight3D
		var side: float = -1.0 if light.position.x < 0 else 1.0
		var wall_x: float = side * 9.0
		var sconce := _place(west if side < 0 else east, "sconce", "Sconce%d" % s, Vector3(wall_x - side * 0.2, 0, light.position.z), -90 * side)
		light.position = Vector3(wall_x - side * 0.32, 2.7, light.position.z)
		var flame := light.get_node("Flame") as MeshInstance3D
		light.remove_child(flame)
		flame.mesh = flame_mesh
		flame.position = Vector3(0, 2.7, 0.12)
		sconce.add_child(flame)
		flame.owner = room
		s += 1

	# The forge's light in front of the hood, above its lower edge, so the hood does not throw the
	# north wall and its arches into shadow.
	(room.get_node("Lights/Forge") as Node3D).position = Vector3(0, 2.4, -3.8)

	region.bake_navigation_mesh(false)
	var nav := region.navigation_mesh
	print("navmesh vertices ", nav.get_vertices().size(), " polygons ", nav.get_polygon_count())

	var packed := PackedScene.new()
	print("pack ", packed.pack(room))
	print("saved ", out, " ", ResourceSaver.save(packed, out))
	quit()
