class_name AudioManifest
extends RefCounted
## The list of every sound file the game has (`PATH`, `assets/audio/manifest.json`), with where each came
## from, its licence and how it was made; `tools/audio/make_audio.py` makes the files from it and
## records each one's SHA-256. The tests check the files against it (`problems()`) and write the audio
## section of `CREDITS.md` from it (`credits()`).
##
## The manifest:
##
##     {"version": 1, "files": [{
##       "file": "assets/audio/effects/blow_swing_1.ogg",   the game's file, from the repository's root
##       "bus": "Effects",                                    Music, Ambience or Effects: the recipe's defaults
##       "title": "Sword swing",                               what it is, for the credits (optional)
##       "source": {"kind": "recording", "path": "swing_raw.wav",
##                  "url": "https://...", "author": "..."}   a recording: where and whose
##              or {"kind": "generated", "path": "fight_take2.wav",
##                  "generator": "...", "model": "...", "prompt": "...", "seed": 42}
##       "licence": "CC0-1.0",
##       "private": false,                                    true: kept out of the public repository, under
##                                                            `PRIVATE_DIR` (git-ignored); the game runs without it
##       "recipe": {"start": 0.0, "end": 1.2, "fade_in": 0.0, "fade_out": 0.05, "loop_crossfade": 0.0,
##                  "channels": 1, "rate": 44100, "loudness": -20.0, "peak": -3.0, "quality": 3},
##       "edits": "anything done by hand besides the recipe (optional)",
##       "sha256": "..."                                      written by the tool
##     }]}

const PATH: String = "res://assets/audio/manifest.json"
## Where the game's sound files are.
const AUDIO_DIR: String = "res://assets/audio"
## Where private material is kept: git-ignored, taken by the build when present.
const PRIVATE_DIR: String = "assets/audio/private/"
## Folders of `AUDIO_DIR` that hold no game file: the small public sources, and the private files.
const NOT_GAME_FILES: Array[String] = ["src", "private"]
const EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
const CREDITS_BEGIN: String = "<!-- audio credits: written from assets/audio/manifest.json by tests/audio/test_audio_manifest.gd -->"
const CREDITS_END: String = "<!-- end of audio credits -->"


## The manifest at `path` as data; empty, with an error, when it cannot be read.
static func read(path: String = PATH) -> Dictionary:
	var json := JSON.new()
	if not FileAccess.file_exists(path) or json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_error("The audio manifest %s is missing or not a JSON object" % path)
		return {}
	return json.data


## What is wrong between `manifest` (its data) and the files: an entry without a file or with a file
## that is not what the tool made, an entry without its source or licence, private material outside
## `PRIVATE_DIR`, a sound file under `audio_dir` (not in `NOT_GAME_FILES`) without an entry, and a file
## `table` names without an entry. Empty when all is well.
static func problems(manifest: Dictionary, audio_dir: String = AUDIO_DIR, table: SoundTable = null) -> Array[String]:
	var found: Array[String] = []
	var listed: Dictionary = {}
	for item: Variant in manifest.get("files", []):
		if not item is Dictionary or not (item as Dictionary).get("file") is String:
			found.append("an entry without a file: %s" % [item])
			continue
		var entry: Dictionary = item
		var file: String = entry["file"]
		listed["res://" + file] = true
		var path: String = "res://" + file
		var private: bool = entry.get("private", false) == true
		if private and not file.begins_with(PRIVATE_DIR):
			found.append("%s is private but not under %s" % [file, PRIVATE_DIR])
		if not private and file.begins_with(PRIVATE_DIR):
			found.append("%s is under %s but not marked private" % [file, PRIVATE_DIR])
		if str(entry.get("licence", "")).is_empty():
			found.append("%s has no licence" % file)
		found.append_array(_source_problems(file, entry.get("source")))
		if not FileAccess.file_exists(path):
			if not private:
				found.append("%s is listed but there is no such file" % file)
			continue
		if str(entry.get("sha256", "")) != FileAccess.get_sha256(path):
			found.append("%s is not the file the tool made (its SHA-256 differs)" % file)
	for path: String in _sound_files(audio_dir):
		if not listed.has(path):
			found.append("%s has no entry in the manifest" % path.trim_prefix("res://"))
	if table != null:
		for path: String in table.files():
			if not listed.has(path):
				found.append("the sound table names %s, which the manifest does not list" % path.trim_prefix("res://"))
	return found


static func _source_problems(file: String, source: Variant) -> Array[String]:
	if not source is Dictionary:
		return ["%s has no source" % file]
	var needs: Array = []
	match str((source as Dictionary).get("kind", "")):
		"recording":
			needs = ["path", "url", "author"]
		"generated":
			needs = ["path", "generator", "prompt", "seed"]
		_:
			return ["%s's source is neither a recording nor generated" % file]
	var found: Array[String] = []
	for key: String in needs:
		if not (source as Dictionary).has(key) or str(source[key]).is_empty() and key != "prompt":
			found.append("%s's source has no %s" % [file, key])
	return found


## Every sound file under `dir`, by `res://` path, but in `NOT_GAME_FILES` at its top.
static func _sound_files(dir: String, top: bool = true) -> Array[String]:
	var found: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return found
	for file: String in DirAccess.get_files_at(dir):
		if EXTENSIONS.has(file.get_extension().to_lower()):
			found.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		if top and NOT_GAME_FILES.has(sub):
			continue
		found.append_array(_sound_files(dir.path_join(sub), false))
	return found


## The audio section of `CREDITS.md` for `manifest`, between `CREDITS_BEGIN` and `CREDITS_END`.
static func credits(manifest: Dictionary) -> String:
	var lines: PackedStringArray = [CREDITS_BEGIN]
	var entries: Array = manifest.get("files", [])
	if entries.is_empty():
		lines.append("No sound files yet.")
	else:
		lines.append("| File | Source | Author or generator | Licence | Made by `tools/audio/make_audio.py` |")
		lines.append("|---|---|---|---|---|")
		for entry: Dictionary in entries:
			var source: Dictionary = entry.get("source", {})
			var file: String = "`%s`" % entry["file"]
			if entry.get("private", false) == true:
				file += " (kept out of the public repository)"
			if not str(entry.get("title", "")).is_empty():
				file = "%s, %s" % [entry["title"], file]
			var where: String
			var who: String
			if source.get("kind") == "generated":
				where = "generated (seed %s; prompt: \"%s\")" % [str(source.get("seed", "")), str(source.get("prompt", ""))]
				who = str(source.get("generator", ""))
				if not str(source.get("model", "")).is_empty():
					who += ", model %s" % source["model"]
			else:
				where = str(source.get("url", ""))
				who = str(source.get("author", ""))
			lines.append("| %s | %s | %s | %s | %s |" % [file, where, who, str(entry.get("licence", "")), edits(entry)])
	lines.append(CREDITS_END)
	return "\n".join(lines)


## How a file was made from its source, in words: the recipe, and any edits by hand.
static func edits(entry: Dictionary) -> String:
	var recipe: Dictionary = entry.get("recipe", {})
	var parts: PackedStringArray = []
	if recipe.has("start") or recipe.has("end"):
		parts.append("cut %s to %s s" % [str(recipe.get("start", 0)), str(recipe.get("end", "the end"))])
	if float(recipe.get("fade_in", 0.0)) > 0.0:
		parts.append("faded in %s s" % str(recipe["fade_in"]))
	if float(recipe.get("fade_out", 0.0)) > 0.0:
		parts.append("faded out %s s" % str(recipe["fade_out"]))
	if float(recipe.get("loop_crossfade", 0.0)) > 0.0:
		parts.append("looped with a %s s crossfade" % str(recipe["loop_crossfade"]))
	if recipe.has("channels"):
		parts.append("mono" if int(recipe["channels"]) == 1 else "stereo")
	if recipe.has("loudness"):
		parts.append("levelled to %s LUFS" % str(recipe["loudness"]))
	if recipe.has("peak"):
		parts.append("peak %s dBFS" % str(recipe["peak"]))
	parts.append("levelled and encoded by the bus's defaults" if recipe.is_empty() else "encoded")
	if not str(entry.get("edits", "")).is_empty():
		parts.append(str(entry["edits"]))
	return ", ".join(parts)


## `text` (the whole of `CREDITS.md`) with its audio section replaced by `section`, or the section added
## at its end under a heading when it has none.
static func with_section(text: String, section: String) -> String:
	var begin: int = text.find(CREDITS_BEGIN)
	var end: int = text.find(CREDITS_END)
	if begin < 0 or end < begin:
		return text.strip_edges(false, true) + "\n\n## Sound\n\n" + section + "\n"
	return text.substr(0, begin) + section + text.substr(end + CREDITS_END.length())
