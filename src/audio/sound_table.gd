class_name SoundTable
extends RefCounted
## The game's sounds by name, as `assets/audio/sounds.json` lists them (`PATH`), in three kinds: one-shot
## `effects`, looping `beds` (a room's ambience, and the loops a room's `SoundPoint`s play) and `music`
## cues. Each entry is a dictionary; what an entry leaves out takes the kind's default (`EFFECT`, `BED`,
## `CUE`). The file:
##
##     {
##       "effects": {"blow_swing": {"files": ["res://assets/audio/effects/blow_swing_1.ogg", ...],
##                                  "priority": 5, "volume_db": -3.0}, ...},
##       "beds":    {"quarter_fire": {"files": ["res://assets/audio/ambience/quarter_fire.ogg"]}, ...},
##       "music":   {"fight": {"files": ["res://assets/audio/music/fight.ogg"],
##                             "layer": "res://assets/audio/music/fight_tight.ogg", "loop": true,
##                             "driven_by": "fight_clock", "during": "fight:first_lock"}, ...}
##     }
##
## An effect's `files` are its variations (`AudioLayer.play()` never picks the one it played last);
## a bed's and a cue's first file is what plays (a cue's `layer` a second file played in step with it,
## its level driven 0 to 1). A name with no files yet is still a sound of the game: asked for, it is
## recorded and plays nothing. Streams are loaded when first needed or when `load_for()` is asked for
## their kind of moment (`load`: "start", before the first room: the title's piece and the interface's
## sounds; "room", with the first room or the room that names them), never from the files' own frame.

const PATH: String = "res://assets/audio/sounds.json"
const KINDS: Array[StringName] = [&"effects", &"beds", &"music"]

## An effect's defaults. `priority` 0 to 10: at the voice limit the lower gives way first (footsteps
## are 0); `max_distance` in metres from the listener (the camera's focus), beyond which it is not heard.
const EFFECT: Dictionary = {
	"files": [], "volume_db": 0.0, "volume_spread_db": 1.5, "pitch": 1.0, "pitch_spread": 0.05,
	"priority": 5, "positional": true, "max_distance": 40.0, "unit_size": 8.0, "load": "room",
}
## A bed's defaults.
const BED: Dictionary = {"files": [], "volume_db": 0.0, "load": "room", "max_distance": 30.0, "unit_size": 6.0}
## A music cue's defaults. `during`: "" for a cue only the story starts (`AudioLayer.music()`); "title"
## for one that plays while the title is open; "fight:<room id>" for one that plays while that room's
## fight is on (and comes back with it after a fall). `driven_by`: "" or "fight_clock", the room's fight
## clock 0 to 1 driving `layer`'s level.
const CUE: Dictionary = {
	"files": [], "layer": "", "loop": false, "fade_in": 1.5, "fade_out": 2.5, "volume_db": 0.0,
	"driven_by": "", "during": "", "load": "room",
}

var _entries: Dictionary = {&"effects": {}, &"beds": {}, &"music": {}}
## Loaded streams, by file path.
var _streams: Dictionary = {}  # String -> AudioStream
## Streams given in code (`define()`), by kind and name: the tests' generated tones.
var _given: Dictionary = {}  # String "kind/name" -> Array[AudioStream]
## Cues' layers given in code, by cue name, in place of their `layer` file.
var layers: Dictionary = {}  # StringName -> AudioStream


## The table in `path`, or an empty one, with an error, when it cannot be read.
static func from_file(path: String = PATH) -> SoundTable:
	var table := SoundTable.new()
	# Loaded as the engine's JSON resource, which the export packs as it is.
	var json := load(path) as JSON if ResourceLoader.exists(path) else null
	if json == null or not json.data is Dictionary:
		push_error("The sound table %s is missing or not a JSON object" % path)
		return table
	for kind: StringName in KINDS:
		var section: Variant = (json.data as Dictionary).get(String(kind), {})
		if section is Dictionary:
			for sound_name: Variant in section:
				if section[sound_name] is Dictionary:
					table._entries[kind][StringName(sound_name)] = section[sound_name]
	return table


## Adds or replaces the entry `sound_name` of `kind`; `streams`, when given, play in place of files.
func define(kind: StringName, sound_name: StringName, entry: Dictionary, streams: Array[AudioStream] = []) -> void:
	_entries[kind][sound_name] = entry
	if streams.is_empty():
		_given.erase("%s/%s" % [kind, sound_name])
	else:
		_given["%s/%s" % [kind, sound_name]] = streams


func has(kind: StringName, sound_name: StringName) -> bool:
	return (_entries[kind] as Dictionary).has(sound_name)


## The names of `kind`, sorted.
func names(kind: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	for sound_name: StringName in _entries[kind]:
		found.append(sound_name)
	found.sort()
	return found


## The entry `sound_name` of `kind` with its defaults filled in; empty when there is none.
func entry(kind: StringName, sound_name: StringName) -> Dictionary:
	if not has(kind, sound_name):
		return {}
	var defaults: Dictionary = EFFECT if kind == &"effects" else BED if kind == &"beds" else CUE
	var filled: Dictionary = defaults.duplicate()
	filled.merge(_entries[kind][sound_name], true)
	return filled


## The streams of `sound_name` of `kind`, one per file in order, loaded if they are not yet; a file
## that cannot be loaded is left out, with a warning.
func streams(kind: StringName, sound_name: StringName) -> Array[AudioStream]:
	var key: String = "%s/%s" % [kind, sound_name]
	if _given.has(key):
		return _given[key]
	var found: Array[AudioStream] = []
	for path: Variant in entry(kind, sound_name).get("files", []):
		var stream: AudioStream = _stream(str(path))
		if stream != null:
			found.append(stream)
	return found


## The stream of the cue `cue_name`'s layer, loaded if it is not yet; null for none.
func layer_stream(cue_name: StringName) -> AudioStream:
	if layers.has(cue_name):
		return layers[cue_name]
	var path: String = str(entry(&"music", cue_name).get("layer", ""))
	return _stream(path) if not path.is_empty() else null


## Loads every stream of the entries whose `load` is `moment` ("start" or "room"), and, when `also` names
## beds, those beds' streams; answers those newly loaded, which the web registers as samples ahead of
## their first play (`AudioLayer`).
func load_for(moment: String, also: Array[StringName] = []) -> Array[AudioStream]:
	var loaded: Array[AudioStream] = []
	for kind: StringName in KINDS:
		for sound_name: StringName in _entries[kind]:
			var wanted: bool = entry(kind, sound_name)["load"] == moment or (kind == &"beds" and also.has(sound_name))
			if not wanted:
				continue
			var files: Array = entry(kind, sound_name).get("files", []).duplicate()
			if kind == &"music" and not str(entry(kind, sound_name)["layer"]).is_empty():
				files.append(entry(kind, sound_name)["layer"])
			for path: Variant in files:
				if not _streams.has(str(path)):
					var stream: AudioStream = _stream(str(path))
					if stream != null:
						loaded.append(stream)
	return loaded


## Every file the table names, of every kind.
func files() -> Array[String]:
	var found: Array[String] = []
	for kind: StringName in KINDS:
		for sound_name: StringName in _entries[kind]:
			var filled: Dictionary = entry(kind, sound_name)
			for path: Variant in filled.get("files", []):
				found.append(str(path))
			if kind == &"music" and not str(filled["layer"]).is_empty():
				found.append(str(filled["layer"]))
	return found


func _stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	if stream == null:
		push_warning("The sound file %s cannot be loaded" % path)
	_streams[path] = stream
	return stream
