# tests/core/test_room_tools.gd
extends GutTest
## The tools that make the rooms keep up with the rooms the game has.


## `ops/bake-light.sh` bakes the rooms its plugin lists: every room the game can enter.
func test_the_light_bake_takes_every_room() -> void:
	var tool: String = FileAccess.get_file_as_string("res://tools/bake_light/bake_light.gd")
	for room_id: StringName in Main.ROOMS:
		var path: String = (Main.ROOMS[room_id] as PackedScene).resource_path
		assert_true(tool.contains("\"%s\"" % path), "%s is in the bake tool's rooms" % path)
