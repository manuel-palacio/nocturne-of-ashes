#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["soundfile==0.14.0", "numpy==2.3.4"]
# ///
"""Turns the game's sound sources into its sound files, as the manifest says, repeatably.

    uv run tools/audio/make_audio.py assets/audio/manifest.json [--sources DIR] [--only FILE ...]
    uv run tools/audio/make_audio.py assets/audio/manifest.json --check

Each entry of the manifest's "files" names the game's file ("file", relative to the repository), its
source ("source": "path" relative to the sources folder, and where it came from) and a recipe
("recipe"); the tool runs the recipe through ffmpeg (the editing is ffmpeg's: trim, fades, the loop's
crossfade, channels, rate, loudness, the Vorbis encoder) and writes the file, then records its SHA-256
in the entry ("sha256"), which the game's test checks the file against. The sources are kept outside the
repository (--sources, or the NOCTURNE_AUDIO_SOURCES environment variable) or, when small and public, in
assets/audio/src/ (the default). A second run with the same sources writes the same bytes: ffmpeg runs
bit-exact, and the Ogg stream's serial number, which libsndfile draws at random, is set from the file's
name (`fix_serial()`, hand-written: no library sets it; each page's checksum is computed again).

A recipe ("recipe"), every value optional, defaults by the entry's "bus" (BUS_DEFAULTS):
    "start", "end"      seconds of the source kept (the whole of it by default)
    "fade_in", "fade_out"  seconds
    "loop_crossfade"    seconds: the head is laid over the tail, so a loop's ends meet (beds, a looping cue)
    "channels"          1 (mono) or 2 (stereo)
    "rate"              samples a second
    "loudness"          integrated loudness in LUFS (ffmpeg's loudnorm, two passes); for a sound
                        shorter than SHORT seconds, "peak" (dBFS) is used in its place
    "peak"              peak level in dBFS for short sounds
    "quality"           the Vorbis encoder's quality, -1 to 10 (3 is about 112 kbit/s stereo)

--check measures each file (its length, peak, and for a loop how well its ends meet: the RMS of the
step from the last sample to the first, against the file's own RMS) and reports files missing or not
matching their recorded hash. Material marked "private" is written under assets/audio/private/, which
git ignores; its source may be absent, and is then skipped with a note.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
DEFAULT_SOURCES = REPO / "assets" / "audio" / "src"
PRIVATE_DIR = "assets/audio/private/"
# Below this many seconds a sound is levelled by its peak: loudness needs at least 0.4 s to measure.
SHORT = 1.0
BUS_DEFAULTS = {
    "Music": {"channels": 2, "rate": 44100, "loudness": -18.0, "quality": 3},
    "Ambience": {"channels": 2, "rate": 44100, "loudness": -26.0, "quality": 2},
    "Effects": {"channels": 1, "rate": 44100, "loudness": -20.0, "peak": -3.0, "quality": 3},
}
BITEXACT = ["-fflags", "+bitexact", "-flags:a", "+bitexact", "-map_metadata", "-1"]


def run(args: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(args, check=True, capture_output=True, text=True)


def duration(path: Path) -> float:
    out = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "json", str(path)]).stdout
    return float(json.loads(out)["format"]["duration"])


def recipe_for(entry: dict) -> dict:
    recipe = dict(BUS_DEFAULTS.get(entry.get("bus", "Effects"), BUS_DEFAULTS["Effects"]))
    recipe.setdefault("peak", -3.0)
    recipe.update(entry.get("recipe", {}))
    return recipe


def chain(recipe: dict, length: float) -> tuple[str, float]:
    """The filter graph for the recipe on a source of `length` seconds, ending in [shaped], and the
    result's length in seconds."""
    start = float(recipe.get("start", 0.0))
    end = min(float(recipe.get("end", length)), length)
    span = max(end - start, 0.0)
    trim = f"[0:a]atrim=start={start}:end={end},asetpts=PTS-STARTPTS"
    cross = float(recipe.get("loop_crossfade", 0.0))
    if cross > 0.0 and span > 2 * cross:
        # The body after the head, then the head laid over its end: the last sample runs into the first.
        graph = [trim + ",asplit=2[h][b]",
                 f"[h]atrim=end={cross},asetpts=PTS-STARTPTS[head]",
                 f"[b]atrim=start={cross},asetpts=PTS-STARTPTS[body]",
                 f"[body][head]acrossfade=d={cross}:c1=qsin:c2=qsin[x]"]
        span -= cross
    else:
        graph = [trim + "[x]"]
    tail = []
    if float(recipe.get("fade_in", 0.0)) > 0.0:
        tail.append(f"afade=t=in:d={recipe['fade_in']}")
    if float(recipe.get("fade_out", 0.0)) > 0.0:
        d = float(recipe["fade_out"])
        tail.append(f"afade=t=out:st={max(span - d, 0.0)}:d={d}")
    tail.append(f"aformat=channel_layouts={'mono' if int(recipe['channels']) == 1 else 'stereo'}")
    graph.append("[x]" + ",".join(tail) + "[shaped]")
    return ";".join(graph), span


def level_filter(source: Path, graph: str, recipe: dict, span: float) -> str:
    """The levelling step: two-pass loudnorm to the recipe's loudness, or a gain to its peak when short."""
    measure = graph + ";[shaped]"
    if span < SHORT:
        probe = run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(source), "-filter_complex",
                     measure + "volumedetect[o]", "-map", "[o]", "-f", "null", "-"]).stderr
        peak = next(float(line.split(":")[1].split()[0]) for line in probe.splitlines() if "max_volume" in line)
        return f"volume={float(recipe['peak']) - peak:.2f}dB"
    target = float(recipe["loudness"])
    probe = run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(source), "-filter_complex",
                 measure + f"loudnorm=I={target}:TP=-1.5:LRA=11:print_format=json[o]", "-map", "[o]",
                 "-f", "null", "-"]).stderr
    measured = json.loads(probe[probe.rindex("{"):probe.rindex("}") + 1])
    return (f"loudnorm=I={target}:TP=-1.5:LRA=11:linear=true:measured_I={measured['input_i']}"
            f":measured_TP={measured['input_tp']}:measured_LRA={measured['input_lra']}"
            f":measured_thresh={measured['input_thresh']}:offset={measured['target_offset']}")


def make(entry: dict, sources: Path, root: Path = REPO) -> Path | None:
    source = sources / entry["source"]["path"]
    if not source.is_file():
        if entry.get("private"):
            print(f"skipped (private source absent): {entry['file']}")
            return None
        sys.exit(f"missing source for {entry['file']}: {entry['source']['path']} in the sources folder")
    out = root / entry["file"]
    if entry.get("private") and not entry["file"].startswith(PRIVATE_DIR):
        sys.exit(f"{entry['file']} is private: it belongs under {PRIVATE_DIR}")
    recipe = recipe_for(entry)
    graph, span = chain(recipe, duration(source))
    level = level_filter(source, graph, recipe, span)
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as work:
        edited = Path(work) / "edited.wav"
        run(["ffmpeg", "-hide_banner", "-nostats", "-y", "-i", str(source), "-filter_complex",
             graph + f";[shaped]{level},aresample={int(recipe['rate'])}[o]", "-map", "[o]",
             "-ar", str(int(recipe["rate"])), "-c:a", "pcm_s16le", *BITEXACT, str(edited)])
        if out.suffix == ".ogg":
            encode_vorbis(edited, out, float(recipe["quality"]))
        else:
            shutil.copyfile(edited, out)
    entry["sha256"] = hashlib.sha256(out.read_bytes()).hexdigest()
    return out


def encode_vorbis(wav: Path, out: Path, quality: float) -> None:
    """`wav` encoded to Ogg Vorbis at the encoder's `quality` (-1 to 10), repeatably."""
    import soundfile

    data, rate = soundfile.read(str(wav), dtype="float32")
    level = min(max(1.0 - quality / 10.0, 0.0), 1.0)
    soundfile.write(str(out), data, rate, format="OGG", subtype="VORBIS", compression_level=level)
    serial = int.from_bytes(hashlib.sha256(out.name.encode()).digest()[:4], "little")
    out.write_bytes(fix_serial(out.read_bytes(), serial))


def _crc_table() -> list[int]:
    table = []
    for i in range(256):
        r = i << 24
        for _ in range(8):
            r = ((r << 1) ^ 0x04C11DB7) if r & 0x80000000 else (r << 1)
        table.append(r & 0xFFFFFFFF)
    return table


CRC = _crc_table()


def fix_serial(data: bytes, serial: int) -> bytes:
    """The Ogg stream `data` with every page's serial number set to `serial` and its checksum (the Ogg
    CRC-32: polynomial 0x04C11DB7, no reflection) computed again. One logical stream is assumed."""
    out = bytearray(data)
    at = 0
    while at + 27 <= len(out) and out[at:at + 4] == b"OggS":
        segments = out[at + 26]
        size = 27 + segments + sum(out[at + 27:at + 27 + segments])
        out[at + 14:at + 18] = serial.to_bytes(4, "little")
        out[at + 22:at + 26] = b"\0\0\0\0"
        crc = 0
        for byte in out[at:at + size]:
            crc = ((crc << 8) & 0xFFFFFFFF) ^ CRC[((crc >> 24) ^ byte) & 0xFF]
        out[at + 22:at + 26] = crc.to_bytes(4, "little")
        at += size
    return bytes(out)


def samples(path: Path) -> list[float]:
    raw = run_bytes(["ffmpeg", "-hide_banner", "-v", "error", "-i", str(path), "-ac", "1", "-f", "s16le", "-"])
    count = len(raw) // 2
    return [v / 32768.0 for v in struct.unpack(f"<{count}h", raw[:count * 2])]


def run_bytes(args: list[str]) -> bytes:
    return subprocess.run(args, check=True, capture_output=True).stdout


def measure(path: Path) -> dict:
    """Length, peak, RMS, and the join: the step from the last sample to the first against the RMS."""
    values = samples(path)
    if not values:
        return {"seconds": 0.0}
    rms = math.sqrt(sum(v * v for v in values) / len(values)) or 1e-9
    steps = [abs(values[i + 1] - values[i]) for i in range(len(values) - 1)]
    typical = sorted(steps)[len(steps) // 2] if steps else 0.0
    return {"seconds": round(duration(path), 3), "peak": round(max(abs(v) for v in values), 4),
            "rms": round(rms, 4), "join_step": round(abs(values[0] - values[-1]), 4),
            "typical_step": round(typical, 4)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--sources", type=Path, default=Path(os.environ.get("NOCTURNE_AUDIO_SOURCES", DEFAULT_SOURCES)))
    parser.add_argument("--only", nargs="*", default=[])
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--root", type=Path, default=REPO, help="where the files are written (the repository)")
    args = parser.parse_args()
    manifest = json.loads(args.manifest.read_text())
    entries = [e for e in manifest.get("files", []) if not args.only or e["file"] in args.only]
    if args.check:
        bad = 0
        for entry in entries:
            out = args.root / entry["file"]
            if not out.is_file():
                note = " (private, absent)" if entry.get("private") else ""
                print(f"missing{note}: {entry['file']}")
                bad += 0 if entry.get("private") else 1
                continue
            digest = hashlib.sha256(out.read_bytes()).hexdigest()
            if digest != entry.get("sha256"):
                print(f"changed since made: {entry['file']}")
                bad += 1
            print(entry["file"], json.dumps(measure(out)))
        sys.exit(1 if bad else 0)
    for entry in entries:
        made = make(entry, args.sources, args.root)
        if made is not None:
            print(f"made {entry['file']}")
    args.manifest.write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
