extends SceneTree
## Captures a frame of every line of one of the Cave's conversations, as the game's camera shows it at
## the default turn, into `build/shots/`, for judging how a conversation is staged:
##
##     godot --path . -s tools/rooms/talk_frames.gd -- <room> <mark> <cue> [choice=<n>] [flags=<a>,<b>]
##         [fell=all|<marker>,<marker>] [lang=es] [name=<prefix>] [down=<marker>,<marker>]
##
## Boots the story in `<room>` (`flooded_gallery` or `hall_of_locks`) with `flags` set and the enemies
## of `fell` felled (`all`: every enemy awake), stands the party at `<mark>` (Álvar on it, his
## companions a step behind), starts the conversation `<cue>` of `dialogue/cave.dialogue` and goes on
## through it, taking answer `choice` (0 first) at its choices, and saves
## `build/shots/talk-<name or cue>-<nn>.png` for each line shown. `down` lays those enemies down as
## fallen before it starts (`Encounter.fallen_flag()`), as a reload finds them. It draws, so it needs a
## window (not `--headless`).

const OUT: String = "res://build/shots/"
const DIALOGUE: Resource = preload("res://dialogue/cave.dialogue")

var _main: Main


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("Usage: godot --path . -s tools/rooms/talk_frames.gd -- <room> <mark> <cue> [choice=<n>] ...")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1280, 720)
	var room_id := StringName(args[0])
	var mark: String = args[1]
	var cue: String = args[2]
	var options: Dictionary = {}
	for arg: String in args.slice(3):
		options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	if options.get("lang", "en") == "es":
		Language.apply("es")
	var state: GameState = PageBoot.below(room_id)
	for flag: String in String(options.get("flags", "")).split(",", false):
		state.set_flag(StringName(flag))
	for marker: String in String(options.get("down", "")).split(",", false):
		state.set_flag(Encounter.fallen_flag(room_id, StringName(marker)))
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_main.show_title = false
	_main.opening_enabled = false
	_main.store = SaveStore.new()
	_main.store.path = "user://talk_frames.json"
	_main.store.clear()
	_main.state = state
	root.add_child(_main)
	for frame: int in 40:
		await process_frame
	_main.hud.hide_closing()
	var encounter := _main.find_child("Encounter", true, false) as Encounter
	var fell: String = options.get("fell", "")
	for enemy: Unit in _main.enemies:
		if not enemy.is_alive() or encounter.is_staged(enemy):
			continue
		if fell == "all" or StringName(enemy.name) in Array(fell.split(",", false)).map(func(n: String) -> StringName: return StringName(n)):
			enemy.health_floor = 0
			enemy.take_hit(99999)
	for frame: int in 30:
		await process_frame
	var at := _main.room.find_child(mark, true, false) as Node3D
	var places: Array[Vector3] = [Vector3.ZERO, Vector3(-0.8, 0, 0.9), Vector3(0.8, 0, 0.9)]
	for i: int in _main.party.size():
		_main.party[i].global_position = at.global_position + places[i]
		_main.party[i].velocity = Vector3.ZERO
	_main.rig.snap_to_target()
	for frame: int in 10:
		await process_frame
	_main.talk(DIALOGUE, cue)
	var prefix: String = options.get("name", cue)
	var choice: int = int(options.get("choice", "0"))
	var shown: int = 0
	var last: String = ""
	var begun: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < 240000:
		await process_frame
		if not _main.is_talking():
			break
		var line: String = _main.dialogue.line_text()
		if line.is_empty() or line == last:
			continue
		last = line
		# Let the line's staging settle (a walk's last steps, the camera's glide) before the frame.
		for frame: int in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		shown += 1
		var image: Image = root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var out: String = OUT + "talk-%s-%02d.png" % [prefix, shown]
		image.save_png(ProjectSettings.globalize_path(out))
		print("saved %s: %s" % [out, line])
		if not _main.dialogue.choice_texts().is_empty():
			_main.dialogue.choose(choice)
		else:
			_main.dialogue.advance()
	print("talk_frames: %d lines; talking %s" % [shown, _main.is_talking()])
	_main.store.clear()
	quit(0)
