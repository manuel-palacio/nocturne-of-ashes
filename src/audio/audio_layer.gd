class_name AudioLayer
extends Node
## The game's sound, autoloaded as `Audio`: three buses under the master (Music, Ambience, Effects, laid
## out by `res://default_bus_layout.tres`), one-shot effects from the sound table (`SoundTable`), each
## room's ambience bed crossfaded at a room change and its point sources (`SoundPoint`), one music cue
## at a time, and the player's settings (`SoundSettings`), kept beside the save. It only listens: the
## game's events reach it through one table (`SoundEvents`), the story's calls through the scene runner
## (`SceneRunner.music()`, `music_stop()`, `sound()`). Nothing of the game waits on it or reads it, so
## with sound muted, off, or refused by the browser the game plays exactly as without it.
##
## Starting and stopping: nothing plays before the first key, click or touch (the browser's rule; on
## the web the engine itself resumes its audio context at that input): an effect asked for before then
## is dropped, unrecorded; the room's bed, its points and a cue asked for wait and start with it. A
## hidden page (on the web the document's `visibilitychange`, elsewhere the window losing focus)
## silences the master until it is shown again. A missing or refused audio device is a quiet no-op:
## every call works, nothing is heard.
##
## Effects (`play()`): one of the named sound's files, never the last one played of it, with small
## pitch and level variation, placed in the world when given a place (heard by distance from the
## camera's focus, where the layer keeps its listener), at most `MAX_VOICES` at once: at the limit the
## lowest priority gives way (footsteps first, at 0), then the farthest, then the oldest; a sound that
## would give way to all of them is dropped. A name the table does not have is a warning, once, and
## plays nothing (`strict`, the tests': an error).
##
## Ducking: under an open conversation music and ambience are lowered (`DUCK_TALK`); under the story
## card the ambience (`DUCK_CARD`); under a pause everything (`DUCK_PAUSE`); eased in and out.
##
## Music (`music()`): cues by name, one at a time, each fading in and the last fading out, looping when
## the table says so; a cue with a `layer` plays it in step, its level driven 0 to 1 (`drive()`, or the
## room's fight clock: the fight tightening as the ninth seal fills). A cue the story started stops at
## a reload (a fall, a conversation gone wrong, Continue), and comes back only if its moment is played
## again; a cue `during` the title or a room's fight plays whenever that holds, and so comes back with
## the fight after a fall.
##
## Every ask is recorded (`recorder`, a `SoundRecorder`), so tests assert sound without hearing it; the
## browser tests' probe reports the last sounds and the buses' levels (`probe_state()`).

## Effects playing at once, at most.
const MAX_VOICES: int = 16
## The share of their level music and ambience keep under an open conversation.
const DUCK_TALK: float = 0.5
## The share of its level the ambience keeps under the story card.
const DUCK_CARD: float = 0.5
## The share of its level everything keeps under a pause.
const DUCK_PAUSE: float = 0.35
## How fast a duck comes and goes, in level a second.
const DUCK_RATE: float = 3.0
## The quietest a bus is set, in decibels: as silent as it gets.
const SILENT_DB: float = -80.0
## An enemy's Rite plays the party's sounds this much lower, when it has none of its own.
const ENEMY_PITCH: float = 0.85
## Seconds a bed takes to cross into the next room's.
const BED_FADE: float = 1.5
## Seconds a cue the story started takes to fade at a reload.
const RELOAD_FADE: float = 0.6
## The input action that mutes and unmutes the sound (M, `project.godot`).
const MUTE_ACTION: StringName = &"mute"

## Set to "muted" in the environment (never on the web), the layer starts at once, muted, and stays
## so: the unit suite run so shows the game unchanged with the sound playing (`ops/test.sh`).
const TEST_SOUND_ENV: String = "NOCTURNE_SOUND"

## Emitted when the settings change (a level, the mute), after they are applied and kept.
signal settings_changed

## The table every sound is played from.
var table: SoundTable
## What was asked to play.
var recorder: SoundRecorder = SoundRecorder.new()
var settings: SoundSettings = SoundSettings.new()
## Where the settings are kept; set from the game's save (`watch()`).
var settings_path: String = "user://save_sound.json"
## When true a name the table does not have is an error (the tests'), not a warning once.
var strict: bool = false
## Picks the variations, pitches and levels.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _started: bool = false
var _hidden: bool = false
## The layer's clock, in seconds.
var _now: float = 0.0
var _main: Main
var _events: SoundEvents
var _listener: AudioListener3D
## The effects playing: each {player, name, priority, ends_at, distance, started}.
var _voices: Array[Dictionary] = []
var _idle_3d: Array[AudioStreamPlayer3D] = []
var _idle_2d: Array[AudioStreamPlayer] = []
## The file last played of each effect, by name.
var _last_variation: Dictionary = {}  # StringName -> int
var _warned: Dictionary = {}  # StringName -> true
## The duck each bus is at now, by bus name.
var _duck: Dictionary = {&"Master": 1.0, &"Music": 1.0, &"Ambience": 1.0, &"Effects": 1.0}
## The beds: the one playing and the one fading out.
var _bed: Slot
var _bed_out: Array[Slot] = []
var _bed_name: StringName = &""
## The cue playing, its name, whether the story started it, and those fading out.
var _cue: Slot
var _cue_name: StringName = &""
var _cue_called: bool = false
var _cue_out: Array[Slot] = []
## The cue asked for before the first input, to start with it.
var _pending_cue: StringName = &""
## The level a cue's layer is driven to by `drive()`; -1 when nothing drives it by hand.
var _cue_drive: float = -1.0
## The room's points, each with its slot once started.
var _points: Dictionary = {}  # SoundPoint -> Slot (or null before the start)
## Levels driven by name (`drive()`).
var _drives: Dictionary = {}  # StringName -> float
## Held so the page's `visibilitychange` callback stays alive; on the web only.
var _visibility_callback: JavaScriptObject
## Effects asked for before the first input, dropped: for the probe.
var _dropped_before_start: int = 0
## Muted by `TEST_SOUND_ENV`, whatever the settings.
var _env_muted: bool = false


## A playing loop or cue: its players (a cue's layer second), the gain it fades by and toward, and the
## level in decibels each player is set at, under its gain.
class Slot extends RefCounted:
	var players: Array[Node] = []
	var gain: float = 0.0
	var target: float = 1.0
	var rate: float = 1.0
	var base_db: float = 0.0
	var name: StringName = &""

	func fade_to(to: float, seconds: float) -> void:
		target = to
		rate = INF if seconds <= 0.0 else 1.0 / seconds

	func step(delta: float) -> void:
		gain = move_toward(gain, target, rate * delta) if rate != INF else target

	func done() -> bool:
		return target <= 0.0 and gain <= 0.0

	func stop() -> void:
		for player: Node in players:
			if is_instance_valid(player):
				player.queue_free()
		players.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	table = SoundTable.from_file()
	rng.randomize()
	_listener = AudioListener3D.new()
	_listener.name = &"Listener"
	add_child(_listener)
	_watch_page_visibility()
	get_tree().root.window_input.connect(_on_window_input)
	use_settings(settings_path)
	apply_test_env()


## With `TEST_SOUND_ENV` set to "muted" (the suite's check that sound changes nothing): started at once,
## and muted, not kept. Otherwise nothing. The audio tests call it after `forget()`.
func apply_test_env() -> void:
	if OS.get_environment(TEST_SOUND_ENV) != "muted":
		return
	_env_muted = true
	start()
	_apply_buses()


func _exit_tree() -> void:
	if _visibility_callback != null:
		JavaScriptBridge.get_interface("document").removeEventListener("visibilitychange", _visibility_callback)
		_visibility_callback = null


## Starts listening to `main`'s game (`SoundEvents`), keeping the settings beside its save. Called by
## `Main` as it is ready; a second call for the same game does nothing.
func watch(main: Main) -> void:
	if main == _main and is_instance_valid(_events):
		return
	if is_instance_valid(_events):
		_events.queue_free()
	_main = main
	if main.store != null:
		use_settings(main.store.sound_path())
	_events = SoundEvents.new()
	_events.name = &"SoundEvents"
	add_child(_events)
	_events.watch(main, self)
	_listener.make_current()


## Reads the settings kept at `path` (the defaults when there are none) and applies them.
func use_settings(path: String) -> void:
	settings_path = path
	settings = SoundSettings.load_from(path)
	_apply_buses()


## Sets `bus`'s level (0 to 1) and keeps it.
func set_level(bus: StringName, value: float) -> void:
	settings.set_level(bus, value)
	_settings_changed()


func set_muted(on: bool) -> void:
	settings.muted = on
	_settings_changed()


func toggle_mute() -> void:
	set_muted(not settings.muted)


func is_started() -> bool:
	return _started


func is_hidden() -> bool:
	return _hidden


## The first input came: from now on sounds play. What waited (the room's bed and points, a cue) starts.
func start() -> void:
	if _started:
		return
	_started = true
	_register(table.load_for("start"))
	if not _pending_cue.is_empty():
		var cue: StringName = _pending_cue
		_pending_cue = &""
		music(cue)
	if not _bed_name.is_empty():
		var bed: StringName = _bed_name
		_bed_name = &""
		set_bed(bed)
	for point: Variant in _points.keys():
		if is_instance_valid(point):
			_start_point(point as SoundPoint)


## The page was hidden (`on`) or shown again: the master is silenced while hidden.
func set_hidden(on: bool) -> void:
	_hidden = on
	_apply_buses()


## Back to before the first input, everything stopped and nothing recorded: for the tests, which share
## the one layer.
func forget() -> void:
	_started = false
	_hidden = false
	_env_muted = false
	for voice: Dictionary in _voices:
		_release_voice(voice)
	_voices.clear()
	for slot: Slot in [_bed, _cue] + _bed_out + _cue_out:
		if slot != null:
			slot.stop()
	_bed = null
	_cue = null
	_bed_out.clear()
	_cue_out.clear()
	_bed_name = &""
	_cue_name = &""
	_cue_called = false
	_pending_cue = &""
	_cue_drive = -1.0
	for point: Variant in _points.keys():
		var slot: Slot = _points[point]
		if slot != null:
			slot.stop()
	_points.clear()
	_drives.clear()
	_last_variation.clear()
	_warned.clear()
	_dropped_before_start = 0
	for bus: StringName in _duck:
		_duck[bus] = 1.0
	strict = false
	_listener.transform = Transform3D.IDENTITY
	recorder.clear()
	settings = SoundSettings.new()
	_apply_buses()


# --- Effects ---

## Plays the effect `sound_name`: at the world point `at` when it is a `Vector3` (positional, by the
## table), else where the listener is. `opts`: `pitch` (a factor), `volume_db` (added), `priority`
## (in place of the table's). Picks a variation other than the last; see `AudioLayer`. Before the first
## input it is dropped, unrecorded.
func play(sound_name: StringName, at: Variant = null, opts: Dictionary = {}) -> void:
	if not _started:
		_dropped_before_start += 1
		return
	if not table.has(&"effects", sound_name):
		_missing(sound_name)
		return
	var entry: Dictionary = table.entry(&"effects", sound_name)
	var streams: Array[AudioStream] = table.streams(&"effects", sound_name)
	var variation: int = _pick_variation(sound_name, streams.size())
	var pitch: float = float(entry["pitch"]) * float(opts.get("pitch", 1.0)) * (1.0 + rng.randf_range(-1.0, 1.0) * float(entry["pitch_spread"]))
	var volume: float = (float(entry["volume_db"]) + float(opts.get("volume_db", 0.0))
			+ rng.randf_range(-1.0, 1.0) * float(entry["volume_spread_db"]))
	var positional: bool = at is Vector3 and bool(entry["positional"])
	var distance: float = (at as Vector3).distance_to(_listener.global_position) if positional else 0.0
	var priority: int = int(opts.get("priority", entry["priority"]))
	var ask: Dictionary = {"name": sound_name, "kind": "effect", "time": _now, "frame": Engine.get_process_frames(),
			"at": at if at is Vector3 else null, "variation": variation, "pitch": pitch, "volume_db": volume,
			"bus": "Effects"}
	if positional and distance > float(entry["max_distance"]):
		ask["dropped"] = "far"
		recorder.add(ask)
		return
	if variation < 0:
		recorder.add(ask)
		return
	var stream: AudioStream = streams[variation]
	_expire_voices()
	if _voices.size() >= MAX_VOICES:
		var weakest: int = _weakest_voice()
		if not _beats(priority, distance, _voices[weakest]):
			ask["dropped"] = "voices"
			recorder.add(ask)
			return
		ask["stole"] = _voices[weakest]["name"]
		_release_voice(_voices[weakest])
		_voices.remove_at(weakest)
	recorder.add(ask)
	var player: Node = _take_player(positional)
	if positional:
		var spatial := player as AudioStreamPlayer3D
		spatial.global_position = at
		spatial.max_distance = float(entry["max_distance"])
		spatial.unit_size = float(entry["unit_size"])
	player.set(&"stream", stream)
	player.set(&"pitch_scale", maxf(pitch, 0.05))
	player.set(&"volume_db", volume)
	player.call(&"play")
	var length: float = stream.get_length() / maxf(pitch, 0.05)
	_voices.append({"player": player, "name": sound_name, "priority": priority, "ends_at": _now + maxf(length, 0.05),
			"distance": distance, "started": _now})


## The first of `names` the table has as an effect; the last when it has none of them (asked for, it is
## reported missing). For the events' chains (`SoundEvents`): the most particular sound first.
func first_known(names: Array[StringName]) -> StringName:
	for sound_name: StringName in names:
		if table.has(&"effects", sound_name):
			return sound_name
	return names[-1] if not names.is_empty() else &""


## How many effects are playing.
func voices() -> int:
	_expire_voices()
	return _voices.size()


## The names of the effects playing, oldest first.
func voice_names() -> Array[StringName]:
	_expire_voices()
	var found: Array[StringName] = []
	for voice: Dictionary in _voices:
		found.append(voice["name"])
	return found


# --- Ambience ---

## Sets the room's bed to `bed_name` of the table (none when empty), crossfading from the one before over
## `seconds`; the same bed goes on as it is. Before the first input it waits.
func set_bed(bed_name: StringName, seconds: float = BED_FADE) -> void:
	if not _started:
		_bed_name = bed_name
		return
	if bed_name == _bed_name and _bed != null:
		return
	_bed_name = bed_name
	if _bed != null:
		_bed.fade_to(0.0, seconds)
		_bed_out.append(_bed)
		_bed = null
	if bed_name.is_empty():
		return
	if not table.has(&"beds", bed_name):
		_missing(bed_name)
		return
	var entry: Dictionary = table.entry(&"beds", bed_name)
	var streams: Array[AudioStream] = table.streams(&"beds", bed_name)
	recorder.add({"name": bed_name, "kind": "bed", "time": _now, "frame": Engine.get_process_frames(), "at": null,
			"variation": 0 if not streams.is_empty() else -1, "pitch": 1.0, "volume_db": float(entry["volume_db"]),
			"bus": "Ambience"})
	_bed = Slot.new()
	_bed.name = bed_name
	_bed.base_db = float(entry["volume_db"])
	_bed.fade_to(1.0, seconds)
	if not streams.is_empty():
		_bed.players.append(_loop_player(streams[0], &"Ambience"))
	_set_slot_volume(_bed, 1.0)


## The bed playing (or waiting for the first input); empty for none.
func bed() -> StringName:
	return _bed_name


## Drives the level of every point whose `layer` is `layer_name`, and of the cue's layer for `&"music"`,
## to `value`, 0 to 1.
func drive(layer_name: StringName, value: float) -> void:
	if layer_name == &"music":
		_cue_drive = clampf(value, 0.0, 1.0)
		return
	_drives[layer_name] = clampf(value, 0.0, 1.0)


## A point (`SoundPoint`) of the room the party is in joins: it plays from the first input on, until it
## leaves the tree. Any other is ignored.
func add_point(point: SoundPoint) -> void:
	# Only the game's own room: a room the warm-up draws off screen is silent.
	if _points.has(point) or not is_instance_valid(_main) or _main.room == null or not _main.room.is_ancestor_of(point):
		return
	_points[point] = null
	point.tree_exiting.connect(_remove_point.bind(point), CONNECT_ONE_SHOT)
	if _started:
		_start_point(point)


## The level a point plays at now, 0 to 1 (its drive); -1 for a point the layer does not know.
func point_level(point: SoundPoint) -> float:
	if not _points.has(point):
		return -1.0
	return _point_drive(point)


# --- Music ---

## Plays the cue `cue` of the table, fading in over `fade_in` seconds (the table's when negative) and
## fading out the cue before; the cue already playing goes on. Before the first input it waits for it.
## `called`: the story started it (it stops at a reload); false for a cue the layer starts by itself.
func music(cue: StringName, fade_in: float = -1.0, called: bool = true) -> void:
	if not _started:
		_pending_cue = cue
		return
	if cue == _cue_name and _cue != null:
		_cue_called = _cue_called or called
		return
	if not table.has(&"music", cue):
		_missing(cue)
		return
	var entry: Dictionary = table.entry(&"music", cue)
	_fade_cue_out(-1.0)
	var streams: Array[AudioStream] = table.streams(&"music", cue)
	var seconds: float = float(entry["fade_in"]) if fade_in < 0.0 else fade_in
	recorder.add({"name": cue, "kind": "music", "time": _now, "frame": Engine.get_process_frames(), "at": null,
			"variation": 0 if not streams.is_empty() else -1, "pitch": 1.0, "volume_db": float(entry["volume_db"]),
			"bus": "Music"})
	_cue = Slot.new()
	_cue.name = cue
	_cue.base_db = float(entry["volume_db"])
	_cue.fade_to(1.0, seconds)
	_cue_name = cue
	_cue_called = called
	_cue_drive = -1.0
	if not streams.is_empty():
		var looping: bool = bool(entry["loop"])
		_cue.players.append(_loop_player(streams[0], &"Music", looping))
		var layer: AudioStream = table.layer_stream(cue)
		if layer != null:
			_cue.players.append(_loop_player(layer, &"Music", looping))
	_set_slot_volume(_cue, 1.0)


## Fades the cue playing out over `fade_out` seconds (the table's when negative); a cue waiting for the
## first input is forgotten.
func music_stop(fade_out: float = -1.0) -> void:
	_pending_cue = &""
	_fade_cue_out(fade_out)


## The cue playing (or waiting for the first input); empty for none.
func cue() -> StringName:
	return _cue_name if not _cue_name.is_empty() else _pending_cue


## The level the playing cue's layer is driven to, 0 to 1; -1 with no cue or no driver.
func cue_drive() -> float:
	if _cue_name.is_empty():
		return -1.0
	if _cue_drive >= 0.0:
		return _cue_drive
	var entry: Dictionary = table.entry(&"music", _cue_name)
	return _clock_progress() if entry.get("driven_by", "") == "fight_clock" else -1.0


## A reload (a fall, a conversation gone wrong, Continue) or a new game: the cue the story started
## fades, to come back only if its moment is played again.
func reloaded() -> void:
	_pending_cue = &""
	if _cue_called:
		_fade_cue_out(RELOAD_FADE)


# --- What the probe reports ---

## The layer's state for the browser tests' probe: whether it has started, is hidden or muted, the last
## sounds asked for (name, kind, seconds), how many in all and of each name, the voices playing, the buses' levels in
## decibels as set now, the settings, the bed and the cue.
func probe_state() -> Dictionary:
	var last: Array = []
	for ask: Dictionary in recorder.last(12):
		last.append({"name": String(ask["name"]), "kind": ask["kind"], "time": snappedf(float(ask["time"]), 0.01),
				"dropped": ask.get("dropped", "")})
	var counts: Dictionary = {}
	for sound_name: StringName in recorder.counts:
		counts[String(sound_name)] = recorder.counts[sound_name]
	var buses: Dictionary = {}
	for index: int in AudioServer.bus_count:
		buses[AudioServer.get_bus_name(index)] = snappedf(AudioServer.get_bus_volume_db(index), 0.1)
	return {
		"started": _started,
		"hidden": _hidden,
		"muted": settings.muted,
		"asked": recorder.asks.size(),
		"dropped_before_start": _dropped_before_start,
		"last": last,
		"counts": counts,
		"voices": voices(),
		"buses": buses,
		"master_muted": AudioServer.is_bus_mute(0),
		"levels": settings.to_dict(),
		"bed": String(_bed_name),
		"cue": String(cue()),
	}


# --- Each frame ---

## Every input the window gets, before the game sees it (`Window.window_input`): the game may mark a
## click as handled before an autoload's `_input` hears it.
func _on_window_input(event: InputEvent) -> void:
	if not _started and _is_gesture(event):
		start()
	if event.is_action_pressed(MUTE_ACTION) and not event.is_echo():
		toggle_mute()


func _process(delta: float) -> void:
	_now += delta
	_follow_the_camera()
	_duck_buses(delta)
	_expire_voices()
	_play_during()
	_step_slots(delta)


func _notification(what: int) -> void:
	if OS.has_feature("web"):
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_hidden(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_hidden(false)


## A key, a mouse button or a touch pressed: what a browser counts as a gesture that may start sound.
static func _is_gesture(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		return event.is_pressed()
	return false


## The listener stands at the camera's focus, turned as the camera is.
func _follow_the_camera() -> void:
	if not is_instance_valid(_main) or _main.rig == null or not _main.rig.is_inside_tree():
		return
	var camera: Camera3D = _main.rig.camera()
	_listener.global_transform = Transform3D(camera.global_basis if camera != null else Basis.IDENTITY,
			_main.rig.global_position)


## Eases each bus's duck toward what the game shows now, and sets the buses.
func _duck_buses(delta: float) -> void:
	var talking: bool = false
	var card: bool = false
	var paused: bool = false
	if is_instance_valid(_main) and _main.is_node_ready():
		talking = _main.is_talking()
		card = _main.hud.is_story_card_open()
		paused = _main.is_paused()
	var wanted: Dictionary = {
		&"Master": DUCK_PAUSE if paused else 1.0,
		&"Music": DUCK_TALK if talking else 1.0,
		&"Ambience": DUCK_TALK if talking or card else 1.0,
		&"Effects": 1.0,
	}
	var changed: bool = false
	for bus: StringName in wanted:
		var now: float = move_toward(_duck[bus], wanted[bus], DUCK_RATE * delta)
		if now != _duck[bus]:
			_duck[bus] = now
			changed = true
	if changed:
		_apply_buses()


## The duck each bus is at now, by bus name (1 for none).
func duck(bus: StringName) -> float:
	return _duck.get(bus, 1.0)


func _apply_buses() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(master, settings.muted or _hidden or _env_muted)
	AudioServer.set_bus_volume_db(master, _db(_duck[&"Master"]))
	for bus: StringName in SoundSettings.BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, _db(settings.level(bus) * _duck[bus]))


static func _db(linear: float) -> float:
	return maxf(linear_to_db(linear), SILENT_DB) if linear > 0.0 else SILENT_DB


func _settings_changed() -> void:
	_apply_buses()
	settings.save_to(settings_path)
	settings_changed.emit()


## Starts or stops the cues that play `during` something: the title while it is open, a room's fight
## while it is on.
func _play_during() -> void:
	if not _started or not is_instance_valid(_main) or not _main.is_node_ready():
		return
	var wanted: StringName = &""
	for cue_name: StringName in table.names(&"music"):
		if _holds(str(table.entry(&"music", cue_name)["during"])):
			wanted = cue_name
			break
	var current_during: bool = (not _cue_name.is_empty() and not _cue_called
			and not str(table.entry(&"music", _cue_name).get("during", "")).is_empty())
	if not wanted.is_empty() and wanted != _cue_name:
		music(wanted, -1.0, false)
	elif wanted.is_empty() and current_during:
		_fade_cue_out(-1.0)


## Whether what a cue plays `during` holds now.
func _holds(during: String) -> bool:
	if during.is_empty():
		return false
	if during == "title":
		return _main.is_title_open()
	if during.begins_with("fight:"):
		var room: Room = _main.room
		if room == null or String(room.room_id) != during.trim_prefix("fight:") or _main.is_title_open():
			return false
		var encounter := _main.get_node_or_null(^"Encounter") as Encounter
		return encounter != null and not encounter.is_won() and encounter.enemies_awake() > 0
	return false


## The room's fight clock, 0 to 1; 0 with no clock.
func _clock_progress() -> float:
	if not is_instance_valid(_main):
		return 0.0
	var encounter := _main.get_node_or_null(^"Encounter") as Encounter
	return encounter.clock_progress() if encounter != null and encounter.has_clock() else 0.0


func _step_slots(delta: float) -> void:
	for slot: Slot in [_bed, _cue]:
		if slot != null:
			slot.step(delta)
	if _cue != null:
		_set_slot_volume(_cue, 1.0, cue_drive())
	if _bed != null:
		_set_slot_volume(_bed, 1.0)
	for list: Array[Slot] in [_bed_out, _cue_out]:
		for index: int in range(list.size() - 1, -1, -1):
			var slot: Slot = list[index]
			slot.step(delta)
			_set_slot_volume(slot, 1.0)
			if slot.done():
				slot.stop()
				list.remove_at(index)
	for point: Variant in _points.keys():
		var slot: Slot = _points[point]
		if slot == null or not is_instance_valid(point):
			continue
		slot.gain = _point_drive(point as SoundPoint)
		_set_slot_volume(slot, 1.0)


## A slot's players set to its level under its gain; a cue's layer (the second) also under `drive`
## when it is driven (0 to 1; negative: not driven, at its level).
func _set_slot_volume(slot: Slot, extra: float, layer_drive: float = -1.0) -> void:
	for index: int in slot.players.size():
		var player: Node = slot.players[index]
		if not is_instance_valid(player):
			continue
		var gain: float = slot.gain * extra
		if index == 1 and layer_drive >= 0.0:
			gain *= layer_drive
		player.set(&"volume_db", slot.base_db + _db(gain))


func _point_drive(point: SoundPoint) -> float:
	var value: float = 1.0
	if point.driven_by == &"fight_clock":
		value = _clock_progress()
	if not point.layer.is_empty() and _drives.has(point.layer):
		value = _drives[point.layer]
	point.drive = value
	return value


func _start_point(point: SoundPoint) -> void:
	if _points.get(point) != null:
		return
	if not table.has(&"beds", point.sound):
		_missing(point.sound)
		return
	var entry: Dictionary = table.entry(&"beds", point.sound)
	var streams: Array[AudioStream] = table.streams(&"beds", point.sound)
	recorder.add({"name": point.sound, "kind": "point", "time": _now, "frame": Engine.get_process_frames(),
			"at": point.global_position, "variation": 0 if not streams.is_empty() else -1, "pitch": 1.0,
			"volume_db": float(entry["volume_db"]) + point.volume_db, "bus": "Ambience"})
	var slot := Slot.new()
	slot.name = point.sound
	slot.base_db = float(entry["volume_db"]) + point.volume_db
	slot.gain = _point_drive(point)
	if not streams.is_empty():
		var player := AudioStreamPlayer3D.new()
		player.stream = _looped(streams[0], true)
		player.bus = &"Ambience"
		player.max_distance = float(entry["max_distance"])
		player.unit_size = float(entry["unit_size"])
		point.add_child(player)
		player.play()
		slot.players.append(player)
	_points[point] = slot
	_set_slot_volume(slot, 1.0)


func _remove_point(point: SoundPoint) -> void:
	_points.erase(point)


func _fade_cue_out(seconds: float) -> void:
	if _cue == null:
		_cue_name = &""
		_cue_called = false
		return
	var entry: Dictionary = table.entry(&"music", _cue_name)
	_cue.fade_to(0.0, float(entry.get("fade_out", 2.0)) if seconds < 0.0 else seconds)
	_cue_out.append(_cue)
	_cue = null
	_cue_name = &""
	_cue_called = false
	_cue_drive = -1.0


## A player of `stream` looping (or not) on `bus`, playing, silent until its slot sets its level.
func _loop_player(stream: AudioStream, bus: StringName, looping: bool = true) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _looped(stream, looping)
	player.bus = bus
	player.volume_db = SILENT_DB
	add_child(player)
	player.play()
	return player


## `stream` set to loop or not, where its kind says so.
static func _looped(stream: AudioStream, looping: bool) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = looping
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
		if looping and wav.loop_end <= 0:
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = looping
	return stream


## Picks a file of `count` for `sound_name`, never the one played last; -1 for none.
func _pick_variation(sound_name: StringName, count: int) -> int:
	if count <= 0:
		return -1
	if count == 1:
		return 0
	var last: int = _last_variation.get(sound_name, -1)
	var picked: int = rng.randi_range(0, count - 2)
	if picked >= last and last >= 0:
		picked += 1
	_last_variation[sound_name] = picked
	return picked


func _missing(sound_name: StringName) -> void:
	recorder.note_missing(sound_name)
	if strict:
		push_error("There is no sound %s in the sound table" % sound_name)
	elif not _warned.has(sound_name):
		_warned[sound_name] = true
		push_warning("There is no sound %s in the sound table; it plays nothing" % sound_name)


func _expire_voices() -> void:
	for index: int in range(_voices.size() - 1, -1, -1):
		if _voices[index]["ends_at"] <= _now:
			_release_voice(_voices[index])
			_voices.remove_at(index)


## The voice that gives way first: the lowest priority, then the farthest, then the oldest.
func _weakest_voice() -> int:
	var weakest: int = 0
	for index: int in range(1, _voices.size()):
		var a: Dictionary = _voices[index]
		var b: Dictionary = _voices[weakest]
		if a["priority"] != b["priority"]:
			if a["priority"] < b["priority"]:
				weakest = index
		elif not is_equal_approx(a["distance"], b["distance"]):
			if a["distance"] > b["distance"]:
				weakest = index
		elif a["started"] < b["started"]:
			weakest = index
	return weakest


## Whether a new sound of `priority` at `distance` takes the voice of `voice`.
static func _beats(priority: int, distance: float, voice: Dictionary) -> bool:
	if priority != voice["priority"]:
		return priority > voice["priority"]
	return distance <= voice["distance"]


func _take_player(positional: bool) -> Node:
	if positional:
		var spatial: AudioStreamPlayer3D = _idle_3d.pop_back() if not _idle_3d.is_empty() else null
		if spatial == null:
			spatial = AudioStreamPlayer3D.new()
			spatial.bus = &"Effects"
			spatial.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			add_child(spatial)
		return spatial
	var flat: AudioStreamPlayer = _idle_2d.pop_back() if not _idle_2d.is_empty() else null
	if flat == null:
		flat = AudioStreamPlayer.new()
		flat.bus = &"Effects"
		add_child(flat)
	return flat


func _release_voice(voice: Dictionary) -> void:
	var player: Node = voice["player"]
	if not is_instance_valid(player):
		return
	player.call(&"stop")
	if player is AudioStreamPlayer3D:
		_idle_3d.append(player)
	else:
		_idle_2d.append(player)


## On the web, streams loaded ahead of their first play are handed to the browser as samples now, so
## nothing is decoded on the frame a sound first plays.
func _register(streams: Array[AudioStream]) -> void:
	if not OS.has_feature("web"):
		return
	for stream: AudioStream in streams:
		if not AudioServer.is_stream_registered_as_sample(stream):
			AudioServer.register_stream_as_sample(stream)


## Loads what a room needs before its sounds are asked for: the effects and cues loaded with the first
## room, and the room's bed and points.
func load_room(room: Room) -> void:
	var beds: Array[StringName] = []
	if room != null:
		if not room.ambience.is_empty():
			beds.append(room.ambience)
		for point: Node in room.find_children("*", "SoundPoint", true, false):
			beds.append((point as SoundPoint).sound)
	_register(table.load_for("room", beds))


## On the web, follows the document's `visibilitychange`: hidden silences, shown gives the sound back.
func _watch_page_visibility() -> void:
	if not OS.has_feature("web"):
		return
	_visibility_callback = JavaScriptBridge.create_callback(_on_visibility_changed)
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _visibility_callback)


func _on_visibility_changed(_args: Array) -> void:
	set_hidden(bool(JavaScriptBridge.eval("document.hidden", true)))
