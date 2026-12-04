extends "res://tools/rooms/build_cave.gd"
## Builds the well of the first lock, `scenes/rooms/first_lock.tscn`, the room beyond the hall of the
## locks' last door, from the stone kit, and bakes its navmesh into it:
##
##     godot --headless --path . -s tools/rooms/build_lock.gd -- [out=<dir>]
##
## With `out=` the scene is written into that directory instead of over the room (a test builds it so
## and compares the bytes). It uses the Cave's and the streets' building blocks (`build_cave.gd`), and
## their normalising of ids, so a second run writes the same file byte for byte. The light is not baked
## here: rebake it afterwards with `ops/bake-light.sh` (see `tools/rooms/README.md`).
##
## The inviolable place inside the seals' ring (`InviolablePlace`, `Place_Seal`) is carved out of the
## navmesh at bake, with the agents' margin round it (`PLACE_HOLE`), so no path ends or passes inside the
## ring; the kerb and the seals stand outside the region the bake reads.

const PLACE_SCRIPT := "res://src/rooms/inviolable_place.gd"
const GLOW_SCRIPT := "res://src/rooms/fight_clock_glow.gd"
const SHOWN_SCRIPT := "res://src/rooms/shown_while_kept.gd"
## The vault's sixteen sides, their faces `VAULT_APOTHEM` from its middle (the kit's).
const SIDES: int = 16
const VAULT_APOTHEM: float = 9.0
const WALL_LINE: float = VAULT_APOTHEM + WALL_HALF
## The sides (by index: side k looks out along the angle k * 22.5 degrees, from +x toward +z) with the
## way in from the hall's stair (south), the recess where a companion stands aside (south-west) and the
## conduit's mouth (north).
const ENTRY_SIDE: int = 4
const ASIDE_SIDE: int = 6
const CONDUIT_SIDE: int = 12
## The corners whose ribs fall in the collapse (nearest the conduit's arch), by the side they follow.
const FALLING_RIBS: Array[int] = [10, 11, 12, 13]
## The seals' ring: nine seal-stones this far from the well's middle; the ninth, open, at the south, on
## the camera's side at the default turn: it sits mid-frame seen from the fight's south band and stays on
## screen from anywhere on it (at the west or the east it falls off the frame's side from the band's far
## end: the view is about 16 m wide).
const SEAL_RING: float = 3.0
## The inviolable place: the ring and its seals; the navmesh's hole a little wider still (the bake adds
## the agents' margin to it), so a path's end at its edge stands outside the place.
const PLACE_RADIUS: float = 3.4
const PLACE_HOLE: float = 3.5
## The glow of the eight closed seals is the seal material's own (energy 1); the ninth's fills from
## nothing to this, plainly gold, beyond the others, as the fight's clock runs (`FightClockGlow`), and
## drives a light of its own that pools round it as the eight's baked lights do (`SEAL_POOL`), to a
## little beyond theirs.
const NINTH_GLOW: float = 3.0
const SEAL_POOL: float = 0.7
const NINTH_POOL: float = 0.9
## The conduit runs north from its mouth this many 2 m lengths, dark, to where those who go by it are
## out of every view (`Mark_Out`); its first length is walkable.
const CONDUIT_LENGTHS: int = 8
## The stair's passage from the hall runs south from the way in this many 2 m lengths.
const STAIR_LENGTHS: int = 3
## The fight's clock, in seconds (the plan's 90, tuned within 75-105 by the scripted players of the
## balance file's rows L1-L4: at 75 a party of two that answers Doña Sancha holds to the end).
const FIGHT_CLOCK: float = 75.0
## The Blood-Forged here are the ambush's, mortal now to a vampire's blade: ordinary enemies, not the
## prologue's unbeatable ones (their scene's health).
## Each fall here takes this share of the guard's strength (the game's is a fifth): a party of two that
## falls to Doña Sancha is through at the second fall, not only at the tiring floor (balance rows L3, L4).
const TIRING_STEP: float = 0.3
const FORGED_HEALTH: int = 40
## Their blow, the same: an ordinary man's (the scene's 7 is the prologue's, against a mortal).
const FORGED_BLOW: int = 3
const SEAL_COLOUR := Color(1.0, 0.82, 0.5)
## Where Elena kneels at the ninth seal, inside the ring: beside it, to its north-west, so the camera
## from the south sees the seal's sign fill in front of her, not hidden by her, and her face as she works.
const ELENA := Vector3(-0.8, 0, 2.45)


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("out="):
			_out_dir = argument.trim_prefix("out=")
	_shared()
	_first_lock()
	quit()
	return true


## The flat way out of side `k` of the vault.
static func _outward(k: int) -> Vector3:
	var angle: float = deg_to_rad(22.5 * k)
	return Vector3(cos(angle), 0, sin(angle))


## The room's navmesh, with every inviolable place carved out (`PLACE_HOLE`, the agents' margin added),
## and nothing standing high kept walkable.
func _bake_and_report() -> void:
	var region := room.get_node("NavigationRegion3D") as NavigationRegion3D
	var nav := region.navigation_mesh
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, region)
	for node: Node in room.find_children("*", "", true, false):
		if node.get_script() != load(PLACE_SCRIPT):
			continue
		var at: Vector3 = (node as Node3D).position
		var ring := PackedVector3Array()
		for k: int in SIDES:
			var angle: float = TAU * (k + 0.5) / SIDES
			ring.append(Vector3(at.x, 0, at.z) + Vector3(cos(angle), 0, sin(angle)) * PLACE_HOLE / cos(PI / SIDES))
		data.add_projected_obstruction(ring, -0.5, 2.5, false)
	NavigationServer3D.bake_from_source_geometry_data(nav, data)
	Water.drop_high_ground(nav)
	print("%s: navmesh %d vertices, %d polygons" % [room.name, nav.get_vertices().size(), nav.get_polygon_count()])


## The well of the first lock: a round vault of undressed stone 18 m across (sixteen sides 9 m from its
## middle), older than the hall above:
##
##                          N: the conduit's mouth under its low arch (z = -9),
##                             the dark conduit beyond, to Mark_Out (z = -24)
##               the ribs and blocks that fall: the four corners round the arch
##                       the ninth seal, open (0, -3); Elena kneels inside it, beside it (-0.8, -2.45)
##          W            the well and its kerb at the middle; the nine seals round it at 3 m          E
##                       the inviolable place: the ring, r 3.4 (the navmesh's hole, r 3.9)
##                       the fight's ground: the band from the ring to the walls, 5 m wide
##    SW: a recess (Mark_GonzaloAside)
##                          S: the way in from the hall's stair (z = 9); Entry_start (0, 7.4)
##                             the stair's passage, 2.5 m wide, z 9.5 to 15.5, where Sancha and the
##                             Blood-Forged wait staged; the way back up at its end
func _first_lock() -> void:
	var path := "res://scenes/rooms/first_lock.tscn"
	var region := _begin_cave("FirstLock", &"first_lock", Rect2(-9.5, -9.5, 19, 25), 38.0, 2.0)
	# Drawn back as far as the gallery's, so the ring is seen whole from the fight's ground round it.
	room.set("cleared_notice", "")
	room.set("enemy_feed_value", CAVE_FEED)
	# A fall or a reload restarts the fight whole (its clock with it): nobody fallen is remembered.
	room.set("remembers_fallen", false)
	room.set("fight_clock", FIGHT_CLOCK)
	room.set("fight_centre", &"EnemySpawnSancha")
	room.set("tiring_step", TIRING_STEP)
	# After a fall to her, it is her people who tire; and a door refused in her fight says why.
	room.set("tiring_notice", "Doña Sancha's people are tiring.")
	room.set("clock_text", "Not now. Elena is at the well.")
	# A companion standing out of the fight stands in the recess off the south-west, again after a fall.
	room.set("aside_mark", &"Mark_GonzaloAside")
	var staged: Array[StringName] = [&"EnemySpawnSancha", &"EnemySpawnForged1", &"EnemySpawnForged2", &"EnemySpawnForged3",
			&"EnemySpawnForged4"]
	room.set("staged_spawns", staged)
	room.set("spawn_kinds", {&"EnemySpawnSancha": &"sancha", &"EnemySpawnForged1": &"blood_forged",
			&"EnemySpawnForged2": &"blood_forged", &"EnemySpawnForged3": &"blood_forged", &"EnemySpawnForged4": &"blood_forged"})
	room.set("spawn_health", {&"EnemySpawnForged1": FORGED_HEALTH, &"EnemySpawnForged2": FORGED_HEALTH,
			&"EnemySpawnForged3": FORGED_HEALTH, &"EnemySpawnForged4": FORGED_HEALTH})
	room.set("spawn_blow", {&"EnemySpawnForged1": FORGED_BLOW, &"EnemySpawnForged2": FORGED_BLOW,
			&"EnemySpawnForged3": FORGED_BLOW, &"EnemySpawnForged4": FORGED_BLOW})
	room.set("spawn_dresses", {&"EnemySpawnForged2": load(DRESS % "blood_forged_shorn"),
			&"EnemySpawnForged4": load(DRESS % "blood_forged_shorn")})
	# With the letter kept Sancha comes with two: the other two never stand in the stair's passage, where,
	# unseen, they would hold the stair after the win.
	room.set("spawn_unless", {&"EnemySpawnForged3": &"kept_letter", &"EnemySpawnForged4": &"kept_letter"})
	var floor_node := _group(region, "Floor")
	_piece(floor_node, "vault_floor", "Vault", Vector3.ZERO)

	# The sixteen sides, each cut with its own outward, with the piers at their corners and the ribs
	# springing from them (those nearest the arch fall in the collapse, cut with their side as the rest);
	# the ways out of it go with their side, their floors stay.
	var walls := _group(region, "Walls")
	var sides: Array[Node3D] = []
	var falling: Array[Node3D] = []
	for k: int in SIDES:
		var outward: Vector3 = _outward(k)
		var group := _group(walls, "Side%d" % k, outward)
		sides.append(group)
		var turn: float = _facing(-outward)
		var piece: String = "vault_wall"
		if k == ENTRY_SIDE or k == ASIDE_SIDE:
			piece = "vault_door"
		elif k == CONDUIT_SIDE:
			piece = "conduit_mouth"
		_piece(group, piece, "Wall", outward * WALL_LINE, turn)
		var corner: Vector3 = _outward(k).rotated(Vector3.UP, -deg_to_rad(11.25))
		var pier_turn: float = _facing(-corner)
		_piece(group, "vault_pier", "Pier", corner * 9.3, pier_turn)
		var rib := _piece(group, "vault_rib",
				"Rib%d" % (k + 1) if not FALLING_RIBS.has(k) else "Fall%d" % (FALLING_RIBS.find(k) + 1),
				corner * 8.25 + Vector3(0, 3.1, 0), pier_turn)
		if FALLING_RIBS.has(k):
			falling.append(rib)
	# The stair's passage south, its far end the way back up.
	var stair: Node3D = sides[ENTRY_SIDE]
	for i: int in STAIR_LENGTHS:
		var along := Vector3(0, 0, WALL_LINE + 0.25 + 1.0 + 2.0 * i)
		_piece(stair, "passage", "Stair%d" % (i + 1), along, 180.0)
		_piece(floor_node, "passage_floor", "Stair%d" % (i + 1), along, 180.0)
	var stair_end: float = WALL_LINE + 0.25 + 2.0 * STAIR_LENGTHS
	var back_frame := _piece(stair, "vault_door", "StairTop", Vector3(0, 0, stair_end + WALL_HALF), 180.0)
	# The recess off the south-west side, where a companion who stands out of the fight waits.
	var aside: Vector3 = _outward(ASIDE_SIDE)
	_piece(sides[ASIDE_SIDE], "passage_end", "Recess", aside * (WALL_LINE + 0.25 + 1.0), _facing(-aside))
	# Its floor is cut with its side (unlike the stair's and the conduit's, which are the way in and out):
	# at the turns that cut that side away, a companion standing aside reads as a figure stepped back into
	# the dark beyond the room, not on a lit square floating in it. Only its drawing stops.
	_piece(sides[ASIDE_SIDE], "passage_floor", "RecessFloor", aside * (WALL_LINE + 0.25 + 1.0), _facing(-aside))
	# The conduit north: its first length walkable, under the arch's stones' landings; the rest dark,
	# off the floor one walks, cut with the north side.
	_piece(sides[CONDUIT_SIDE], "passage", "Conduit1", Vector3(0, 0, -(WALL_LINE + 0.25 + 1.0)))
	_piece(floor_node, "passage_floor", "Conduit1", Vector3(0, 0, -(WALL_LINE + 0.25 + 1.0)))
	var conduit := _group(room, "Conduit", Vector3(0, 0, -1))
	var conduit_floor := _group(room, "ConduitFloor")
	for i: int in range(1, CONDUIT_LENGTHS):
		var along := Vector3(0, 0, -(WALL_LINE + 0.25 + 1.0 + 2.0 * i))
		_piece(conduit, "passage", "Conduit%d" % (i + 1), along)
		_piece(conduit_floor, "passage_floor", "Conduit%d" % (i + 1), along)

	# The arch over the conduit's mouth, stone by stone, so each can fall; cut with its side.
	var arch := _group(sides[CONDUIT_SIDE], "Arch")
	arch.position = Vector3(0, 0, -WALL_LINE)
	var mid_r: float = (0.8 + 1.15) / 2.0
	for k: int in 5:
		var angle: float = deg_to_rad(180.0 - 36.0 * (k + 0.5))
		var stone := _place(arch, "arch_stone", "ArchStone%d" % (k + 1), Vector3(cos(angle), 0, 0) * mid_r
				+ Vector3(0, 1.25 + sin(angle) * mid_r, 0))
		stone.rotation.z = angle - PI / 2.0
	# Loose blocks of the vault's web on the walls' tops either side of the arch.
	for k: int in [CONDUIT_SIDE - 1, CONDUIT_SIDE + 1]:
		var block := _piece(sides[k], "vault_block", "Fall%d" % (5 + (0 if k < CONDUIT_SIDE else 1)),
				_outward(k) * WALL_LINE + Vector3(0, 3.17, 0), _facing(-_outward(k)) + 12.0)
		falling.append(block)

	# The well: its shaft, its kerb of eight stones, each with its cracked twin hidden in its place.
	var well := _group(room, "Well")
	_piece(well, "well_shaft", "Shaft", Vector3.ZERO)
	for k: int in 8:
		_piece(well, "kerb_stone", "Kerb%d" % (k + 1), Vector3.ZERO, 22.5 + 45.0 * k)
		# Each cracks with the next (`SceneRunner.crack()`): two stones at once, which reads from above.
		well.get_node("Kerb%d" % (k + 1)).set_meta(&"cracks_with", StringName("Kerb%d" % ((k + 1) % 8 + 1)))
		var cracked := _piece(well, "kerb_stone_cracked", "Kerb%dCracked" % (k + 1), Vector3.ZERO, 22.5 + 45.0 * k)
		cracked.visible = false
	# The nine seals round it; the ninth, at the south, open, its sign unlit until the clock runs.
	var seals := _group(room, "Seals")
	for k: int in 9:
		var at: Vector3 = _seal_at(k)
		var open: bool = k == 8
		var seal := _place(seals, "seal_stone_open" if open else "seal_stone", "Seal%d" % (k + 1), at, rad_to_deg(0.7 * k))
		_place(seal, "seal_glow", "Glow", Vector3(0, 0.012, 0))
	var glow_mesh: Node = room.get_node("Seals/Seal9/Glow").find_children("*", "MeshInstance3D", true, false)[0]
	var fill := Node.new()
	fill.set_script(load(GLOW_SCRIPT))
	fill.name = "Seal9Fill"
	fill.set("energy", NINTH_GLOW)
	fill.set("light", NodePath("../Lights/Seal9Light"))
	fill.set("light_energy", NINTH_POOL)
	fill.set("mesh", NodePath("../Seals/Seal9/Glow/" + String(glow_mesh.name)))
	_own(fill, room)
	var place := Marker3D.new()
	place.set_script(load(PLACE_SCRIPT))
	place.name = "Place_Seal"
	place.set("radius", PLACE_RADIUS)
	# Elena is set at her task at the ninth seal, not at the well in the place's middle.
	place.set("seat", ELENA)
	place.set("faces", NodePath("../Seals/Seal9"))
	_own(place, room)

	# Rubble spilled at the walls' feet, here and there, a hand high: it blocks nothing.
	var spills := _group(room, "Rubble")
	var n := 1
	for k: int in [1, 3, 7, 9, 14, 15]:
		_piece(spills, "rubble", "Rubble%d" % n, _outward(k) * 8.3, 37.0 * k)
		n += 1

	# Light: the eight closed seals' low glow (baked), and their glow on the people round the ring (one
	# real-time light at the well); one cold shaft from far above onto the well (shadows); a torch by
	# the arch (shadows), so the way out is found, and one by the way in; a dim cold fill, baked.
	var shaft := SpotLight3D.new()
	shaft.name = "Shaft"
	shaft.position = Vector3(0, 14, 0)
	shaft.rotation_degrees = Vector3(-90, 0, 0)
	shaft.light_color = Color(0.7, 0.8, 1.0)
	shaft.light_energy = 6.0
	shaft.light_indirect_energy = 0.8
	shaft.spot_range = 18.0
	shaft.spot_angle = 9.0
	shaft.spot_attenuation = 0.6
	shaft.shadow_enabled = true
	shaft.shadow_opacity = 0.7
	shaft.shadow_blur = 1.5
	_own(shaft, _lights)
	var ring_light := OmniLight3D.new()
	ring_light.name = "SealsGlow"
	ring_light.position = Vector3(0, 1.8, 0)
	ring_light.light_color = SEAL_COLOUR
	ring_light.light_energy = 1.3
	ring_light.light_indirect_energy = 0.4
	ring_light.omni_range = 10.5
	ring_light.omni_attenuation = 0.9
	_own(ring_light, _lights)
	for k: int in 8:
		var low := OmniLight3D.new()
		low.name = "Seal%dLight" % (k + 1)
		low.position = _seal_at(k) + Vector3(0, 0.35, 0)
		low.light_bake_mode = Light3D.BAKE_STATIC
		low.light_color = SEAL_COLOUR
		low.light_energy = SEAL_POOL
		low.omni_range = 1.8
		low.omni_attenuation = 1.4
		_own(low, _lights)
	# The ninth's pool, drawn (its glow drives it), dark until the clock runs; no shadow.
	var ninth := OmniLight3D.new()
	ninth.name = "Seal9Light"
	ninth.position = _seal_at(8) + Vector3(0, 0.35, 0)
	ninth.light_bake_mode = Light3D.BAKE_DISABLED
	ninth.light_color = SEAL_COLOUR
	ninth.light_energy = 0.0
	ninth.omni_range = 1.8
	ninth.omni_attenuation = 1.4
	ninth.visible = false
	_own(ninth, _lights)
	var arch_side: int = CONDUIT_SIDE - 1
	_torch(sides[arch_side], "TorchArch", _outward(arch_side) * VAULT_APOTHEM, _facing(-_outward(arch_side)), 1.3)
	(_lights.get_node("TorchArch") as OmniLight3D).shadow_enabled = true
	var door_side: int = ENTRY_SIDE - 1
	_torch(sides[door_side], "TorchDoor", _outward(door_side) * VAULT_APOTHEM, _facing(-_outward(door_side)), 1.15)
	_cold_fill("Fill", Vector3(0, 4.0, 0), 0.9, 13.0)
	_cold_fill("FillStair", Vector3(0, 2.6, 12.0), 0.35, 5.0)
	for light: Node in _lights.get_children():
		if light is OmniLight3D and light.light_bake_mode != Light3D.BAKE_STATIC and light.name != "SealsGlow":
			(light as OmniLight3D).shadow_opacity = 0.6

	# Where people come and stand.
	_entry("start", Vector3(0, 0, 7.4), Vector3(-0.9, 0, 8.3), Vector3(0.9, 0, 8.3), Vector3(0, 0, 8.7))
	# Elena kneels inside the ring at the ninth seal, facing it; the casket on the kerb beside her.
	_facing_marker("Mark_Elena", ELENA, _seal_at(8) - ELENA)
	var casket := Marker3D.new()
	casket.name = "Mark_Casket"
	casket.position = Vector3(ELENA.x, 0, ELENA.z).normalized() * 1.05 + Vector3(0, 0.62, 0)
	_own(casket, room)
	# The casket set down open on the kerb, the ninth seal in it, its front toward her: shown only while
	# she kneels at her task (`ShownWhileKept`, which also keeps it out of the light's bake).
	var open := Node3D.new()
	open.set_script(load(SHOWN_SCRIPT))
	open.name = "CasketOpen"
	open.position = casket.position
	var toward: Vector3 = ELENA - casket.position
	open.rotation.y = atan2(toward.x, toward.z)
	open.set("place", NodePath("../Place_Seal"))
	open.set("clip", &"kneel")
	_own(open, room)
	_place(open, "casket_open", "Casket", Vector3.ZERO)
	_marker(room, "Mark_Talk1", Vector3(1.3, 0, -4.4))
	_marker(room, "Mark_Talk2", Vector3(-1.6, 0, -4.4))
	_marker(room, "Mark_Talk3", Vector3(0, 0, 4.6))
	# Where Elena stands among the stones for the middle of her talk, just outside the ring's hole.
	_marker(room, "Mark_Ring", Vector3(-2.3, 0, 3.4))
	# The conduit: where those who go by it make for (before its mouth, on the fight's ground), where
	# Álvar holds the arch (at its south foot: whichever way he comes, he stands 1.5 m or more from where
	# its stones land), and where they are gone (beyond every view).
	_marker(room, "Mark_Conduit", Vector3(0, 0, -8.3))
	# Where Alvar holds the arch: in its opening against its east jamb, bracing it (walked to closely).
	_facing_marker("Mark_Arch", Vector3(0.45, 0, -9.2), Vector3(0, 0, 1))
	# Where Elena waits as the others go out, west of the conduit's mouth on the room's side; then where
	# she stands in the mouth beyond him, turned back, for their last words (gone before the arch falls).
	_facing_marker("Mark_ElenaWait", Vector3(-1.4, 0, -7.8), Vector3(0, 0, 1))
	_facing_marker("Mark_ElenaBack", Vector3(-0.3, 0, -9.75), Vector3(0, 0, 1))
	# The arch's east jamb, which he braces against (`face`).
	_marker(room, "Mark_ArchJamb", Vector3(1.0, 0, -9.25))
	_marker(room, "Mark_Out", Vector3(0, 0, -24.0))
	# Where a companion stands out of the fight: in the recess, off its ground and every path.
	_facing_marker("Mark_GonzaloAside", aside * (WALL_LINE + 1.4), -aside)
	# Up the stair, out of every view: where one who leaves by it is gone.
	_marker(room, "Mark_StairOut", Vector3(0, 0, stair_end + 7.0))
	# Sancha and the Blood-Forged wait staged in the stair's passage, out of the room, and come in by
	# its way in.
	_facing_marker("EnemySpawnSancha", Vector3(0, 0, 11.0), Vector3(0, 0, -1))
	_facing_marker("EnemySpawnForged1", Vector3(-0.5, 0, 12.1), Vector3(0, 0, -1))
	_facing_marker("EnemySpawnForged2", Vector3(0.5, 0, 12.1), Vector3(0, 0, -1))
	_facing_marker("EnemySpawnForged3", Vector3(-0.5, 0, 13.2), Vector3(0, 0, -1))
	_facing_marker("EnemySpawnForged4", Vector3(0.5, 0, 13.2), Vector3(0, 0, -1))
	# The collapse: where each falling piece lands, clear of every mark where someone stands, and the
	# dust's sources: the kerb, the vault by the arch, the arch.
	var landings := [Vector3(-3.4, 0.55, -5.4), Vector3(-1.3, 0.55, -6.3), Vector3(1.3, 0.55, -6.3), Vector3(3.4, 0.55, -5.4),
			Vector3(-2.9, 0.17, -7.1), Vector3(2.9, 0.17, -7.1)]
	for i: int in falling.size():
		var landing := Marker3D.new()
		landing.name = "Landing_%s" % falling[i].name
		landing.position = landings[i]
		_own(landing, room)
	for k: int in 5:
		var landing := Marker3D.new()
		landing.name = "Landing_ArchStone%d" % (k + 1)
		# Into the conduit behind the man holding the arch, more than 1.5 m from him, once Elena has gone.
		landing.position = Vector3(-0.6 + 0.3 * k, 0.2, -10.95 - 0.25 * (k % 2))
		_own(landing, room)
	for spec: Array in [["Dust_Kerb", Vector3(0, 0.62, -1.05)], ["Dust_Vault", Vector3(0, 0.3, -6.0)], ["Dust_Arch", Vector3(0, 0.3, -9.3)]]:
		var source := Marker3D.new()
		source.name = spec[0]
		source.position = spec[1]
		_own(source, room)
	var back := _door("BackDoor", Vector3(0, 0, stair_end - 0.1), back_frame, "The stair up")
	back.rotation.y = PI
	back.to_room = &"hall_of_locks"
	back.to_entry = &"from_lock"
	# Up only once the collapse has played, which ends the story: it never opens to the party (nobody
	# leaves Elena at the well, nor goes up after the win while the collapse waits on a Fury). Gonzalo's
	# going up is a scene's walk, not this door.
	back.needs_flags = [&"lock_collapsed"] as Array[StringName]
	back.locked_text = "Not now. Elena is at the well."
	_finish_cave(path)
	_save_cave(path)


## Where seal `k` (0 to 8) lies: the ninth at the south, the eight others 40 degrees apart round the ring.
static func _seal_at(k: int) -> Vector3:
	var angle: float = deg_to_rad(90.0 + 40.0 * (k + 1))
	return Vector3(cos(angle), 0, sin(angle)) * SEAL_RING
