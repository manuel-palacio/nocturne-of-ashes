class_name SoundSettings
extends RefCounted
## The player's sound settings: a level from 0 to 1 for each of the three buses under the master
## (`MUSIC`, `AMBIENCE`, `EFFECTS`) and a mute. Kept per browser in a small JSON file beside the save
## (`SaveStore.sound_path()`), as the record of the chapters finished is: never in the save, so a new
## game keeps them and no save's `VERSION` changes. A missing or unreadable file, or a value missing or
## of the wrong kind in it, reads as the default (`DEFAULT_LEVEL`, not muted); a level out of range is
## clamped. Where storage is refused nothing is kept, and the defaults hold each time.

const MUSIC: StringName = &"Music"
const AMBIENCE: StringName = &"Ambience"
const EFFECTS: StringName = &"Effects"
## The buses a level is kept for, in the order the settings show them.
const BUSES: Array[StringName] = [MUSIC, AMBIENCE, EFFECTS]
const DEFAULT_LEVEL: float = 1.0

## Each bus's level, 0 to 1, by bus name.
var levels: Dictionary = {MUSIC: DEFAULT_LEVEL, AMBIENCE: DEFAULT_LEVEL, EFFECTS: DEFAULT_LEVEL}
var muted: bool = false


## The level of `bus`, 0 to 1; the default for a bus it keeps none for.
func level(bus: StringName) -> float:
	return float(levels.get(bus, DEFAULT_LEVEL))


func set_level(bus: StringName, value: float) -> void:
	if BUSES.has(bus):
		levels[bus] = clampf(value, 0.0, 1.0)


## The settings as JSON data.
func to_dict() -> Dictionary:
	var data: Dictionary = {"muted": muted}
	for bus: StringName in BUSES:
		data[String(bus).to_lower()] = level(bus)
	return data


## The settings `data` holds, each value missing or unusable read as its default.
static func from_dict(data: Variant) -> SoundSettings:
	var settings := SoundSettings.new()
	if not data is Dictionary:
		return settings
	var dict: Dictionary = data
	if dict.get("muted") is bool:
		settings.muted = dict["muted"]
	for bus: StringName in BUSES:
		var value: Variant = dict.get(String(bus).to_lower())
		if value is float or value is int:
			settings.set_level(bus, float(value))
	return settings


## The settings kept at `path`; the defaults when there is no file or it cannot be read.
static func load_from(path: String) -> SoundSettings:
	if path.is_empty() or not FileAccess.file_exists(path):
		return SoundSettings.new()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return SoundSettings.new()
	return from_dict(json.data)


## Writes the settings to `path`; false when they cannot be written.
func save_to(path: String) -> bool:
	if path.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var written: bool = file.store_string(JSON.stringify(to_dict()))
	file.close()
	return written
