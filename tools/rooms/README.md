# Room generators

The rooms in `scenes/rooms/` are made by scripts that lay down kit pieces (`assets/kit/`, made by
`tools/blender/kit.py`), markers, doors, lights and the camera's settings, and bake the navmesh.

## The streets

`build_streets.gd` builds `quarter_street.tscn` and `gate_way.tscn`. To change a street, change the
script, not the scene, then, in this order:

1. **Rebuild the street and its navmesh** (the script bakes the navmesh into the scene as it saves it):

       godot --headless --path . -s tools/rooms/build_streets.gd -- quarter   # or gate, or both

   A second run writes the same files byte for byte: the ids Godot draws at random for a scene's
   resources and nodes are replaced by ones made from their order and paths. Run it twice and compare
   to check a change keeps that.
2. **Import**, so new or changed pieces are known: `godot --headless --path . --import`.
3. **Rebake the light**, whenever a piece, a prop or a light moved: `ops/bake-light.sh` (it opens the
   editor, so it needs the desktop session). It bakes every room in its list, which a test holds to
   `Main.ROOMS`; the cellars' bakes come out unchanged. A new room's first bake takes two runs (see the
   script's header). Until the light is rebaked, loading the street warns that the LightmapGI needs a
   rebake, and the streets' tests fail on that warning.
4. Run `tests/visual/test_quarter_look.gd`, and look at the street from the game's camera.

## The Cave of Hercules

`build_cave.gd` builds `flooded_gallery.tscn` and `hall_of_locks.tscn`, the two rooms below the first
hall, with the streets' building blocks (it extends `build_streets.gd`). The steps are the streets':

    godot --headless --path . -s tools/rooms/build_cave.gd -- gallery   # or hall, or both

then import, rebake the light (`ops/bake-light.sh`) and run `tests/visual/test_cave_look.gd`, which
also runs the generator into a directory of its own (`out=<dir>`) and checks it writes both scenes as
committed, byte for byte.

The gallery's water is a `Water` (`src/rooms/water.gd`): an unturned box whose edges lie on the 0.2 m
cells (`Water.bake()` refuses any other). The script bakes the water's own region from the room's
geometry clipped to the box, and the room's navmesh with every water's box carved out, so the two
join along the box's edges where steps go down into it. Neither navmesh keeps ground standing more
than 0.75 m up: the bakes look only a metre or two high and would leave the tops of the fallen arches
and the doorway's blocks walkable. The kit's tall pieces wider than a unit have their bodies cut in two
at 0.9 m for the same reason (`stacked()` in `tools/blender/kit.py`). Where a flight of steps ends
in open water the script lays a sloped cheek from its side down to the bed (`_cheek()`), so a body in
the water beside it walks up onto it; and along each bare drop beside a flight's top corner a bank
(`_bank()`), kept out of both bakes with the agents' margin, so neither navmesh joins over the lip
there, lower than the floor, that a body cannot climb. `WaterCheck.walk_problems()` walks a real body
over every join both ways.

To look at the rooms from the game's camera, `cave_frames.gd` writes frames into `build/shots/`
(it draws, so it needs a window):

    godot --path . -s tools/rooms/cave_frames.gd -- hall_of_locks Mark_Door Mark_Wheels@0 turned=1

## The cellars

`cellars/` keeps the scripts the vault and the haven were built with, for reference only: the rooms
were edited by hand and by later scripts since, so they will not rebuild them as they stand. Edit
`vault_room.tscn` and `forge_haven.tscn` in the editor, then rebake as in step 3; their navmeshes are
rebaked from the editor's NavigationRegion3D ("Bake NavigationMesh"), with agent radius 0.4 and
0.2 m cells.
