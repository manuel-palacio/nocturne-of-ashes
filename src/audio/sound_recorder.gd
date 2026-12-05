class_name SoundRecorder
extends RefCounted
## What the audio layer was asked to play, when and where, so tests (and the browser tests' probe) can
## see the game's sound without hearing it: the suite runs headless on the dummy audio driver. Always
## on, cheap, and bounded: the last `KEEP` asks are kept whole, every ask is counted by name.
##
## Each ask is a dictionary: `name`, `kind` ("effect", "bed", "point" or "music"), `time` (seconds of the
## layer's clock), `frame` (`Engine.get_process_frames()`), `at` (a `Vector3`, or null for a sound with no
## place), `variation` (the index of the file picked; -1 when the name has no file yet), `pitch`,
## `volume_db`, `bus`; and, for one the voice limit refused or that was too far to be heard,
## `dropped` ("voices" or "far"); for one that took the voice of another, `stole` (that one's name).

## How many asks are kept whole.
const KEEP: int = 512

var asks: Array[Dictionary] = []
## Every ask counted by name, kept or not.
var counts: Dictionary = {}  # StringName -> int
## Names asked for that the table does not have, in the order first asked.
var missing: Array[StringName] = []


func add(ask: Dictionary) -> void:
	asks.append(ask)
	if asks.size() > KEEP:
		asks.remove_at(0)
	counts[ask["name"]] = int(counts.get(ask["name"], 0)) + 1


func note_missing(sound_name: StringName) -> void:
	if not missing.has(sound_name):
		missing.append(sound_name)


func clear() -> void:
	asks.clear()
	counts.clear()
	missing.clear()


## How many times `sound_name` was asked for (dropped asks included).
func count(sound_name: StringName) -> int:
	return int(counts.get(sound_name, 0))


## The names of the asks kept, in order; of one `kind` only when it is given.
func names(kind: String = "") -> Array[StringName]:
	var found: Array[StringName] = []
	for ask: Dictionary in asks:
		if kind.is_empty() or ask["kind"] == kind:
			found.append(ask["name"])
	return found


## The asks kept for `sound_name`, in order.
func asks_for(sound_name: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for ask: Dictionary in asks:
		if ask["name"] == sound_name:
			found.append(ask)
	return found


## The last `how_many` asks, oldest first.
func last(how_many: int) -> Array[Dictionary]:
	return asks.slice(maxi(asks.size() - how_many, 0))
