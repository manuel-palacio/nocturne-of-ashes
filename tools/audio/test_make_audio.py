#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["soundfile==0.14.0", "numpy==2.3.4"]
# ///
"""Checks tools/audio/make_audio.py on generated test tones: a second run writes the same bytes, the
recipe's trim, channels, loop crossfade and level are as asked, and a private entry whose source is
absent is skipped. Run: uv run tools/audio/test_make_audio.py"""
import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).with_name("make_audio.py")
sys.path.insert(0, str(TOOL.parent))
import make_audio  # noqa: E402


def tone(path: Path, seconds: float, hertz: int = 440, stereo: bool = False) -> None:
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", f"sine=frequency={hertz}:duration={seconds}",
                    "-ac", "2" if stereo else "1", "-ar", "44100", str(path)], check=True)


class MakeAudioTest(unittest.TestCase):
    def setUp(self) -> None:
        self.work = Path(tempfile.mkdtemp())
        self.sources = self.work / "sources"
        self.sources.mkdir()
        tone(self.sources / "hit.wav", 0.4, 660)
        tone(self.sources / "bed.wav", 6.0, 220, stereo=True)
        self.manifest = self.work / "manifest.json"
        self.manifest.write_text(json.dumps({"version": 1, "files": [
            {"file": "out/hit.ogg", "bus": "Effects", "licence": "CC0-1.0",
             "source": {"kind": "recording", "path": "hit.wav", "url": "https://example.org/hit", "author": "Test"},
             "recipe": {"start": 0.05, "end": 0.35, "fade_out": 0.05}},
            {"file": "out/bed.ogg", "bus": "Ambience", "licence": "CC0-1.0",
             "source": {"kind": "recording", "path": "bed.wav", "url": "https://example.org/bed", "author": "Test"},
             "recipe": {"loop_crossfade": 1.0}},
            {"file": "assets/audio/private/secret.ogg", "bus": "Effects", "private": True, "licence": "proprietary",
             "source": {"kind": "generated", "path": "absent.wav", "generator": "Test", "prompt": "", "seed": 1}},
        ]}))

    def make(self) -> dict:
        subprocess.run(["uv", "run", "--quiet", str(TOOL), str(self.manifest), "--sources", str(self.sources),
                        "--root", str(self.work)], check=True, capture_output=True)
        return json.loads(self.manifest.read_text())

    def test_a_second_run_writes_the_same_bytes(self) -> None:
        first = self.make()
        digests = [hashlib.sha256((self.work / e["file"]).read_bytes()).hexdigest() for e in first["files"][:2]]
        self.assertEqual(digests, [e["sha256"] for e in first["files"][:2]], "the hashes recorded")
        second = self.make()
        self.assertEqual([e.get("sha256") for e in first["files"]], [e.get("sha256") for e in second["files"]])

    def test_the_recipe_is_followed(self) -> None:
        self.make()
        hit = self.work / "out/hit.ogg"
        bed = self.work / "out/bed.ogg"
        self.assertAlmostEqual(make_audio.duration(hit), 0.30, delta=0.02, msg="trimmed")
        self.assertAlmostEqual(make_audio.duration(bed), 5.0, delta=0.05, msg="the head laid over the tail")
        probe = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "json", str(hit)],
                               capture_output=True, text=True, check=True).stdout
        self.assertEqual(json.loads(probe)["streams"][0]["channels"], 1, "an effect is mono")
        hit_measure = make_audio.measure(hit)
        self.assertAlmostEqual(20 * __import__("math").log10(hit_measure["peak"]), -3.0, delta=1.0, msg="peak-levelled")
        joined = make_audio.measure(bed)
        self.assertLess(joined["join_step"], 4 * joined["typical_step"] + 0.01, "the loop's ends meet")

    def test_a_private_entry_without_its_source_is_skipped(self) -> None:
        made = self.make()
        self.assertFalse((self.work / "assets/audio/private/secret.ogg").exists())
        self.assertNotIn("sha256", made["files"][2])


if __name__ == "__main__":
    unittest.main()
