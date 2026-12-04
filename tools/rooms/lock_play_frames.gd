extends SceneTree
## Plays the last lock from the last door to the closing screen in one of the fight's four states and
## captures frames as the game's camera shows them, into `build/shots/`, for judging the beat's staging:
##
##     godot --path . -s tools/rooms/lock_play_frames.gd -- <l1|l2|l3|l4> [end=clock|centre]
##         [fight=<seconds>] [every=<seconds>] [cues=<cue>,<cue>] [lang=es] [name=<prefix>]
##
## The state's answers are those of `tests/story/test_last_lock.gd`'s `STATES`, set by `LockWay.apply()`. Every line shown in the
## cues `cues` (all when not given) is saved as `beat-<name>-<nn>-<cue>-line.png` once its staging has
## settled; while a scene stages with no line up (walks, swings, fades, falling stones) a frame is saved
## every `every` seconds (default 0.6) as `beat-<name>-<nn>-<cue>-stage.png`; in the fight a frame at its
## start, then every 10 s, and the moment it is won and 1 s and 2.5 s after. The fight is played by no
## one (the party's own brains) for `fight` seconds (default 8), then ended by the clock (`end=clock`,
## the default: Sancha withdraws) or by felling her (`end=centre`). It draws, so it needs a window (not
## `--headless`).

const OUT: String = "res://build/shots/"
const LOCK: Resource = preload("res://dialogue/last_lock.dialogue")
const STATES: Dictionary = {
	"l1": {"gonzalo": "choose", "letter": "kept", "gate": "run", "boy": "gate", "sergeant": "left", "captive": "spared"},
	"l2": {"gonzalo": "choose", "letter": "handed", "gate": "stay", "boy": "cut", "sergeant": "drained", "captive": "dead"},
	"l3": {"gonzalo": "obey", "letter": "kept", "gate": "stay", "boy": "run", "sergeant": "fed", "captive": "drunk"},
	"l4": {"gonzalo": "obey", "letter": "handed", "gate": "run", "boy": "none", "sergeant": "drained", "captive": "drunk"},
}
const ALMAS: Dictionary = {"l1": 9, "l2": 6, "l3": 3, "l4": 5}

var _main: Main
var _prefix: String
var _count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty() or not STATES.has(args[0]):
		push_error("Usage: godot --path . -s tools/rooms/lock_play_frames.gd -- <l1|l2|l3|l4> [end=clock|centre] ...")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1280, 720)
	var which: String = args[0]
	var options: Dictionary = {}
	for arg: String in args.slice(1):
		options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	if options.get("lang", "en") == "es":
		Language.apply("es")
	_prefix = options.get("name", which)
	var cues: Array = String(options.get("cues", "")).split(",", false)
	var every: float = float(options.get("every", "0.6"))
	var fight_for: float = float(options.get("fight", "8"))
	var by_centre: bool = options.get("end", "clock") == "centre"
	var state: GameState = PageBoot.at_the_last_door()
	LockWay.apply(state, STATES[which], ALMAS[which])
	_main = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	_main.show_title = false
	_main.opening_enabled = false
	_main.store = SaveStore.new()
	_main.store.path = "user://lock_play_frames.json"
	_main.store.clear()
	_main.state = state
	root.add_child(_main)
	var encounter: Encounter
	var last_line: String = ""
	var staged_at: float = -INF
	var fight_began: float = -1.0
	var won_at: float = -1.0
	var shots_after_win: Array[float] = [1.0, 2.5]
	var next_fight_shot: float = 0.0
	var begun: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < 600000:
		await process_frame
		var now: float = (Time.get_ticks_msec() - begun) / 1000.0
		if _main.is_end_open():
			await _shot("end", "screen")
			break
		encounter = _main.find_child("Encounter", true, false) as Encounter
		var card := _main.hud.find_child("StoryCard", true, false) as StoryCard
		if card != null and card.is_open():
			if card.accepts_answer():
				await _shot("card", "line")
				card.close()
			continue
		var cue: String = _cue()
		var wanted: bool = cues.is_empty() or cues.has(cue)
		if _main.is_talking():
			var line: String = _main.dialogue.line_text()
			if not line.is_empty() and line != last_line:
				last_line = line
				for frame: int in 45:
					await process_frame
				if wanted:
					await _shot(cue, "line")
					print("  %s" % line)
				_main.dialogue.advance()
				staged_at = (Time.get_ticks_msec() - begun) / 1000.0
			elif line.is_empty() and wanted and now - staged_at >= every:
				staged_at = now
				await _shot(cue, "stage")
			continue
		if encounter == null or _main.room.room_id != LastLock.FIRST_LOCK:
			continue
		if encounter.enemies_awake() > 0 and encounter.has_clock() and not encounter.is_won():
			wanted = cues.is_empty() or cues.has("fight")
			if fight_began < 0.0:
				fight_began = now
				next_fight_shot = now + 1.0
			if now >= next_fight_shot and wanted:
				next_fight_shot = now + 10.0
				await _shot("fight", "%d" % roundi(encounter.clock_progress() * 100.0))
			if now - fight_began >= fight_for:
				if by_centre:
					var sancha: Unit = encounter.centre()
					if sancha != null and sancha.is_alive():
						sancha.take_hit(Arena.LETHAL)
				else:
					encounter._clock_run = encounter.room_clock()
		elif encounter.is_won() and (cues.is_empty() or cues.has("won")):
			if won_at < 0.0:
				won_at = now
				await _shot("won", "0")
			elif not shots_after_win.is_empty() and now - won_at >= shots_after_win[0]:
				await _shot("won", "%.1f" % shots_after_win.pop_front())
	print("lock_play_frames: %d frames; ended %s" % [_count, _main.is_end_open()])
	_main.store.clear()
	quit(0)


func _shot(cue: String, what: String) -> void:
	await RenderingServer.frame_post_draw
	_count += 1
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var out: String = OUT + "beat-%s-%02d-%s-%s.png" % [_prefix, _count, cue, what]
	image.save_png(ProjectSettings.globalize_path(out))
	print("saved %s" % out)


func _cue() -> String:
	var hooks: StoryHooks = _main.dialogue.get("_hooks")
	return hooks.cue if hooks != null else ""

