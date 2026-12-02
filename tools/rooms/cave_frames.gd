extends SceneTree
## Captures frames of the Cave's rooms from the game's camera, into `build/shots/`, for judging their
## look:
##
##     godot --path . -s tools/rooms/cave_frames.gd -- <room> <mark>[@<turns>] ... [wet] [turned=<n>] [open]
##
## Boots the story in `<room>` (`flooded_gallery` or `hall_of_locks`) with the whole party, every brain
## stilled, and for each `<mark>` (a node of the room: `Mark_Door`, `EnemySpawnArcher1`,
## `Entry_start`…) puts Álvar there, his companions a step behind, turns the camera `<turns>` quarter
## turns from the default (0 to 3; all four when left out) and saves `build/shots/cave-<room>-<mark>-<turn>.png`.
## `turned=<n>` shows the first `n` wheels of the lock turned (in its order); `open` shows the lock open.
## `pose=<marker>:<clip>` holds the enemy that stood at `<marker>` in `<clip>` (`UnitVisual.posed`),
## as a scene would (`cast` for an archer's aim). `wake` fells the hall's guard, wakes its wardens and
## lets everyone move for `WAKE_FRAMES` before stilling them again. `lineup` stands one of each kind
## of enemy (`LINEUP`, in order) in a row two metres beyond the party (north), for telling them apart
## at the game's camera. `fell=<n>` (after `wake`) fells the first `n` wardens before the frames;
## `hover=<node>` puts the pointer over that node of the room (a wheel: `Wheel_Goth`) for its label.
## It draws, so it needs a window (not `--headless`).

const OUT: String = "res://build/shots/"
## How long the woken wardens move before the frame, and the kinds `lineup` stands in a row.
const WAKE_FRAMES: int = 150
const LINEUP: Array[StringName] = [&"crusader", &"sergeant", &"captain", &"crossbowman", &"warden",
		&"sergeant_wounded", &"blood_forged", &"boy"]

var _main: Main
## The node the pointer is put over before each frame (`hover=<node>`), or empty.
var _hover: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: godot --path . -s tools/rooms/cave_frames.gd -- <room> <mark>[@turns] ...")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1280, 720)
	var room_id := StringName(args[0])
	var state: GameState = PageBoot.haven_finished()
	state.set_flag(&"vault_cleared")
	state.room = room_id
	state.entry = &"start"
	var turned: int = 0
	for arg: String in args:
		if arg.begins_with("hover="):
			_hover = arg.trim_prefix("hover=")
		if arg.begins_with("turned="):
			turned = int(arg.trim_prefix("turned="))
		elif arg == "open":
			turned = 3
	if Array(args).any(func(arg: String) -> bool: return arg.begins_with("hover=")):
		# The hall's doorway won and its words said, so nothing holds the pointer's frame.
		for flag: StringName in [CaveDescent.CAPTAIN_SPOKE, CaveDescent.HIS_MEN, &"hall_of_locks_cleared"]:
			state.set_flag(flag)
		for marker: StringName in CaveDescent.DOORWAY_FIGHT:
			state.set_flag(Encounter.fallen_flag(CaveDescent.HALL_OF_LOCKS, marker))
	if args.has("wake"):
		# The hall's earlier words said, so none holds the frames.
		for flag: StringName in [CaveDescent.CAPTAIN_SPOKE, CaveDescent.HIS_MEN, CaveDescent.WARDENS_WOKEN]:
			state.set_flag(flag)
	var order: Array[StringName] = [&"goth", &"moor", &"castile"]
	for k: int in turned:
		state.set_flag(WheelLock.turned_flag(&"hall_of_locks_wheels", order[k]))
	if turned == 3:
		state.set_flag(WheelLock.open_flag(&"hall_of_locks_wheels"))
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_main.show_title = false
	_main.opening_enabled = false
	_main.store = SaveStore.new()
	_main.store.path = "user://cave_frames.json"
	_main.store.clear()
	_main.state = state
	root.add_child(_main)
	for frame: int in 40:
		await process_frame
	_main.hud.hide_closing()
	var encounter := _main.find_child("Encounter", true, false) as Encounter
	if args.has("wake"):
		for enemy: Unit in _main.enemies:
			if enemy.is_alive() and not encounter.is_staged(enemy):
				enemy.take_hit(99999)
		encounter.wake(CaveDescent.WARDENS)
		for frame: int in WAKE_FRAMES:
			await process_frame
	for arg: String in args:
		if arg.begins_with("fell="):
			# The first `n` wardens felled, and the frames taken once they have fallen.
			for k: int in int(arg.trim_prefix("fell=")):
				encounter.enemy_named(CaveDescent.WARDENS[k]).take_hit(99999, null, true)
			for frame: int in 90:
				await process_frame
	_still()
	for arg: String in args:
		if arg.begins_with("pose="):
			var unit: Unit = encounter.enemy_named(StringName(arg.trim_prefix("pose=").get_slice(":", 0)))
			if unit != null:
				(unit.get_node(^"Visual") as UnitVisual).posed = StringName(arg.get_slice(":", 1))
	for arg: String in args.slice(1):
		if arg.begins_with("turned=") or arg.begins_with("pose=") or arg.begins_with("fell=") or arg.begins_with("hover=") or arg in ["open", "wet", "wake", "lineup"]:
			continue
		var mark: String = arg.get_slice("@", 0)
		var turns: Array = [0, 1, 2, 3]
		if "@" in arg:
			turns = Array(arg.get_slice("@", 1).split(",")).map(func(t: String) -> int: return int(t))
		var node := _main.room.find_child(mark, true, false) as Node3D
		if node == null:
			push_error("cave_frames: no %s in %s" % [mark, room_id])
			continue
		if args.has("lineup"):
			_line_up(node.global_position)
		await _frames(room_id, mark, node.global_position, turns)
	_main.store.clear()
	quit(0)


func _still() -> void:
	for unit: Node in get_nodes_in_group(&"units"):
		var brain: Node = unit.get_node_or_null("Brain")
		if brain != null:
			brain.set(&"enabled", false)
		if unit is Unit:
			(unit as Unit).velocity = Vector3.ZERO


## One of each kind of `LINEUP`, still, in a row two metres north of `at`, facing the camera.
func _line_up(at: Vector3) -> void:
	for i: int in LINEUP.size():
		var unit: Unit = Encounter.kind_scene(LINEUP[i]).instantiate()
		var brain: Node = unit.get_node_or_null("Brain")
		if brain != null:
			brain.set(&"enabled", false)
		_main.room.add_child(unit)
		unit.global_position = at + Vector3((i - (LINEUP.size() - 1) / 2.0) * 1.3, 0.0, -2.0)
		unit.rotation.y = PI


func _frames(room_id: StringName, mark: String, at: Vector3, turns: Array) -> void:
	var places: Array[Vector3] = [Vector3.ZERO, Vector3(-0.8, 0, 0.9), Vector3(0.8, 0, 0.9)]
	for i: int in _main.party.size():
		_main.party[i].global_position = at + places[i]
		_main.party[i].velocity = Vector3.ZERO
	var done: int = 0
	for turn: int in turns:
		while done < turn:
			_main.rig.rotate_by(PI / 2)
			done += 1
		_main.rig.snap_to_target()
		for frame: int in 20:
			await process_frame
		if not _hover.is_empty():
			# The pointer over that node, so the frame shows its label.
			var thing := _main.room.find_child(_hover, true, false) as Node3D
			if thing != null:
				var point: Vector2 = _main.rig.camera().unproject_position(thing.global_position + Vector3(0, 0.4, 0))
				root.warp_mouse(point)
				var motion := InputEventMouseMotion.new()
				motion.position = point
				motion.global_position = point
				Input.parse_input_event(motion)
				for frame: int in 20:
					await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var out: String = OUT + "cave-%s-%s-%d.png" % [room_id, mark.to_lower(), turn]
		image.save_png(ProjectSettings.globalize_path(out))
		print("saved ", out)
	while done % 4 != 0:
		_main.rig.rotate_by(PI / 2)
		done += 1
