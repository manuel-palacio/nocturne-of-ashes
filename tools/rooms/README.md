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

## The cellars

`cellars/` keeps the scripts the vault and the haven were built with, for reference only: the rooms
were edited by hand and by later scripts since, so they will not rebuild them as they stand. Edit
`vault_room.tscn` and `forge_haven.tscn` in the editor, then rebake as in step 3; their navmeshes are
rebaked from the editor's NavigationRegion3D ("Bake NavigationMesh"), with agent radius 0.4 and
0.2 m cells.
