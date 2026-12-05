class_name Tones
extends RefCounted
## Test helper: tiny test tones made in code (`AudioStreamWAV`, 8 kHz, mono, 16-bit), and sound table
## entries that play them, so the audio layer's tests play real streams without any file.

const RATE: int = 8000


## A sine tone of `seconds` at `hertz`.
static func tone(seconds: float, hertz: float = 440.0) -> AudioStreamWAV:
	var count: int = maxi(roundi(seconds * RATE), 1)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		data.encode_s16(i * 2, roundi(sin(TAU * hertz * i / RATE) * 8000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## Puts an effect `sound_name` in `audio`'s table with `count` tones of `seconds` each, and `entry`'s
## values over the defaults.
static func effect(audio: AudioLayer, sound_name: StringName, count: int = 3, seconds: float = 0.2,
		entry: Dictionary = {}) -> void:
	var streams: Array[AudioStream] = []
	for i: int in count:
		streams.append(tone(seconds, 300.0 + 100.0 * i))
	var filled: Dictionary = {"files": []}
	filled.merge(entry, true)
	audio.table.define(&"effects", sound_name, filled, streams)


## Puts a bed `sound_name` in `audio`'s table playing a tone of `seconds`.
static func bed(audio: AudioLayer, sound_name: StringName, seconds: float = 0.5, entry: Dictionary = {}) -> void:
	var filled: Dictionary = {"files": []}
	filled.merge(entry, true)
	var streams: Array[AudioStream] = [tone(seconds, 220.0)]
	audio.table.define(&"beds", sound_name, filled, streams)


## Puts a music cue `cue` in `audio`'s table playing a tone of `seconds` (and, with `layered`, a second
## one in step as its layer).
static func cue(audio: AudioLayer, cue_name: StringName, seconds: float = 1.0, entry: Dictionary = {},
		layered: bool = false) -> void:
	var filled: Dictionary = {"files": []}
	filled.merge(entry, true)
	var streams: Array[AudioStream] = [tone(seconds, 330.0)]
	audio.table.define(&"music", cue_name, filled, streams)
	if layered:
		audio.table.layers[cue_name] = tone(seconds, 495.0)
