# Milestone 9: Sound Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The slice is heard: an ambience in every room, a sound for every action, music at five moments, and levels the player controls; as fast in the browser as it is silent.

**Architecture:** One autoloaded audio layer that listens to what the game already announces (signals for blows, Rites, feeding, doors, wheels, hints, conversations, cards, room entry, the scene runner's calls) and plays from a table of sounds; three buses under a master; room ambience declared by rooms; music cues called by the story through the scene runner; settings kept beside the save. Sound files are made from source material by one repeatable tool and listed in a manifest a test checks.

**Tech Stack:** Godot 4.7.2 audio (buses, `AudioStreamPlayer`/`3D`, OGG Vorbis), GDScript, GUT, Playwright, ffmpeg (through the tool), ACE-Step 1.5 (music, generated outside the repository), CC0 recordings, ElevenLabs (effects, optional).

**Spec:** `docs/superpowers/specs/2026-12-04-sound-design.md` (approved 2026-12-04; sources amended 2026-12-05).

**Builds on:** "Carried forward" of `docs/superpowers/plans/2026-12-03-milestone-8-the-last-lock.md`.

## Global Constraints

- Godot **4.7**, GDScript only, `gl_compatibility`, web export. Typed GDScript, tabs, one class per file with `class_name`.
- The game with sound muted behaves exactly as today: every existing unit and browser test passes unchanged; nothing a player must hear to proceed.
- Audio starts only after the first click or key (the browser's rule) and is silent in a hidden tab; no sound on page load.
- Audio adds at most **12 MB** to the build; the build stays under 80 MB. Music as OGG Vorbis about 112 kbps stereo; effects mono OGG; ambience loops stereo OGG about 96 kbps.
- The Firefox start no slower (about 12.7 s to the street against a 15 s bar): before the first room only the title's piece and the interface sounds load; a room's sounds load with the room; nothing decodes on the frame a sound first plays (preloaded with its room).
- At least 30 frames a second everywhere; at most 16 voices at once (the nearest and most important win).
- Every sound file is listed in `assets/audio/manifest.json` with its source (address and author, or generator, model, prompt and seed), licence and how it was edited; `CREDITS.md` is written from it; a test fails for a file without an entry or an entry without a file. CC0 recordings and ACE-Step output (MIT, commercial use of output allowed) are committed; material from a service whose terms do not clearly allow publishing the files is kept out of the public repository (the manifest marks it `private`, the build takes it from a git-ignored folder, and the game runs without it).
- No voices, no words. No screams or crowds in the burning quarter.
- Saves from every published build keep loading; `VERSION` stays 1; settings are kept beside the save, not in it. The world is held by `WorldHold`, never `SceneTree.paused`. The public build ignores the probe; probe additions behind the gate.
- English and Spanish for every new text (the settings).
- Commits: Conventional Commits with the types feat, fix, test, docs, refactor, chore, ci only; subject 72 characters or fewer; one logical change each, green with the tests it moves; authored as `Manuel <emanuel.palacio@gmail.com>`; ending with `Co-Authored-By: Claude <noreply@anthropic.com>`. No absolute paths, hostnames, machine details or AI model names in any file or message (a generator's name in the manifest and credits is a source, and is fine). Never `--no-verify`.

## Review Focus

1. **Nothing changes but the sound:** with audio muted, off, or failing to start (a browser that refuses it), every fight, conversation, save and timing is identical; no test that counted frames or time now flakes.
2. **The browser's rules:** no sound before a gesture; resumes after a hidden tab; no error in Chromium or Firefox when the audio context is suspended, when a sound is asked for before its room loaded, or when sixty blows land in a second.
3. **Every event has its sound, once:** no double-fires (a blow heard twice when a signal is connected twice after a reload), no sound from a held world, a stopped conversation, a hidden or staged figure, or a room that was left; loops stop.
4. **It is pleasant for half an hour:** variation so no blow or step is heard as a repeat; levels balanced (dialogue ducking; the fight's pulse under the blows); loops whose ends meet; nothing startles.
5. **Size, start and credits:** the 12 MB cap; the start unchanged; every file credited; nothing private in the public repository.

---

### Task 1: The audio layer

**Files (expected):** `src/audio/` (new: the layer, the sound table, room ambience, music cues, the settings), `project.godot` (the autoload, the buses via a bus layout resource), `src/ui/controls_card.gd` or a small settings panel reached from it, `src/core/` (settings store beside the save), `src/story/scene_runner.gd` (calls `music(cue)`, `music_stop(fade)`, `sound(name, at)`), `src/rooms/room.gd` (an ambience property), `tools/audio/make_audio.py` (the repeatable tool) and `assets/audio/manifest.json`, `tests/audio/` (new), `tests/fixtures/audio/` (tiny generated test tones only).

**Interfaces (produced; recorded in the report with exact names):**
- **Buses:** Master → Music, Ambience, Effects; a duck of Ambience and Music under an open conversation and of everything under a pause; levels 0–1 and a mute, kept per browser beside the save (a small JSON as the prologue's record is kept); a key for mute; the settings in the controls card in both languages.
- **Starting and stopping:** nothing plays before the first input; a hidden tab silences and a shown tab resumes; a refused or absent audio device is a quiet no-op everywhere.
- **Effects:** `play(name, at: Vector3 = none, opts)` picks one of the named sound's variations (never the last one played), with small pitch and level variation, positional when given a place (fall-off from the camera's focus), limited to 16 voices with a priority per sound; a sound not in the table is a test failure, not a crash in play.
- **Event wiring by a table,** not by calls scattered through the game: one place maps the game's existing signals to sound names (a blow swung, landed by what on what, turned by stone, a fall, a bolt loosed and striking, a wind-up, each Rite cast and landed by caster side, feeding, the Fury's start and end, a door, a wheel, the lock's bite, a bar drawn, a warden waking, a seal closing, the kerb cracking, a piece falling and landing, dust, footsteps from the walk clip's cadence and the ground (stone or water), interface click, choice, card, hint, the fall prompt). Where the game raises no signal today, add the smallest one.
- **Ambience:** a room declares its bed (and optional point sources: a torch, the forge, the well) and the layer crossfades at a room change; a value 0–1 can drive a layer's level (the ninth seal's hum by the clock).
- **Music:** cues by name with fade in and out, one at a time, a loop flag, and a cue that can be driven 0–1 (the fight's tightening: a second layer or a filter, by the clock); the scene runner's calls; a cue survives a reload sensibly (restarts if its moment is replayed; silent otherwise).
- **The tool and the manifest:** `tools/audio/make_audio.py <manifest>` turns each source file (kept outside the repository or in `assets/audio/src/` when small and public) into the game's file by the manifest's recipe (trim, fades, loop crossfade, mono or stereo, loudness target per bus, OGG quality), repeatably; the manifest's schema; the test that checks files against it and writes `CREDITS.md`'s audio section.
- **Test hooks:** a recorder that lists what was asked to play, when and where, so tests assert sound without audio hardware (the suite runs headless with a dummy driver); the probe reports the last sounds and the bus levels behind the gate.

- [ ] **Step 1: Write the failing tests** for each interface with tiny generated test tones: buses and ducking; nothing before input; the hidden tab; variation never repeating; the voice limit and priority; every wired event producing its sound once (a fight in a bench room: swung, landed, fell; a Rite; a door; a wheel), none from a held world or a staged figure, none doubled after a reload; ambience crossfade and a driven layer; music cues, fades, the driven cue, behaviour across a reload; settings kept across sessions and absent settings defaulting; a missing sound failing a test; the manifest check; and Review Focus 1: the balance file and the story tests unchanged with the layer present and muted.
- [ ] **Step 2: Run them; they fail.**
- [ ] **Step 3: Implement.** First, as their own commits, the three chores parked from milestone 8: the wordless third ending releases Elena's kept place; the collapse's failure count resets on a new game; L2a's win bar follows the file's rule (0.8).
- [ ] **Step 4: Full suite; both builds; browser tests (the game plays as before, silently: no sound files yet beyond test tones, which are not shipped).**
- [ ] **Step 5: Commit** — one `feat:` per interface, `test:` for fixtures, `fix:` for the chores.

---

### Task 2: What is heard

**Files (expected):** `assets/audio/` (music, ambience, effects as OGG), `assets/audio/manifest.json`, `CREDITS.md`, the sound table, every room's ambience (through the generators where rooms are generated), `dialogue/*.dialogue` (music calls at the five moments), `tests/audio/test_coverage.gd` (new), `e2e/sound.spec.js` (new).

- **Music** (from the owner-approved ACE-Step takes in the scratch folder; the controller names which take per cue): `title` (looping softly on the title after the first input, fading at New game or Continue); `gate` (from Malakor's entrance at the Tagus gate through the fall to the card of the Turning); `door` (from the counting behind the last door to "…Álvar?"); `fight` (Sancha's fight: a loop whose ends meet, with a second, tighter layer or a filter opened by the clock 0–1); `sleep` (from "Novem. It is shut." through the collapse, the card and the closing screen, ending in silence). Each trimmed, faded and levelled by the tool; the loop point of `fight` made to meet.
- **Ambience** per room as the spec lists, from the CC0 candidates (`.superpowers/scratch/audio/candidates/` with `shortlist.md`: the picks are provisional and unheard: judge by measurement: no voices or music in a bed, a loop that meets, a steady level), with point sources (torches, the cart's fire, the forge, the well, the seals' hum driven by the clock).
- **Effects** for every event in Task 1's table, with at least three variations for blows, hits and steps; from CC0 recordings where they fit; where nothing fits (the six Rites' cast and land pairs, a sword on mail, a bolt in flesh, the lock's bite, an iron bar drawn, a restrained feeding sound), generated through ElevenLabs if the owner's key is in the Keychain (`keyring get elevenlabs api_key` read by the tool; never printed, never written to a file), otherwise built from CC0 material by layering and pitch in the tool, and marked in the report as stand-ins.
- **Levels:** a mix pass by measurement (loudness per bus target; the fight's pulse 8–10 LU under the blows; dialogue ducking audible but not pumping) and by the owner's ears on a listening build.

- [ ] **Step 1: Failing tests:** every sound name in the table has at least one file and every file a manifest entry with a licence; every room has an ambience; the five music cues are called at their moments in a headless play of each chapter (and only there) and stop where they should; loops' ends meet within a tolerance (the tool measures the join); total audio size under 12 MB; nothing marked private is in the repository; a browser spec that starts a game, clicks once, and sees sounds reported by the probe in the first fight, with no console errors in both browsers.
- [ ] **Step 2: Fail; choose, edit, wire, mix; pass.**
- [ ] **Step 3: Full suite; both builds; browser tests; a listening build served locally and a page listing every sound with a player (git-ignored) for the owner.**
- [ ] **Step 4: Commit** — `feat: add the music at its five moments`, `feat: give each room its ambience`, `feat: add the sounds of fighting and the Rites`, `feat: add the sounds of doors, locks and stone`, `feat: add the interface's sounds`, `docs: credit every sound`.

---

### Task 3: The budget, the browser, the record

- [ ] **Step 1: Measure** build size and the audio's share; the Firefox start (New game; Continue-at-once into the hall and the first lock); frame rate in the Cave's and the last lock's fights with sound on; the longest frame when a room's sounds first play; memory in the browser tab before and after a full play; the unit suite's time.
- [ ] **Step 2: Fix what broke a constraint.**
- [ ] **Step 3: A pass by ear's proxy:** a played run of the whole game recorded to a video with sound in Chromium (the test build), kept git-ignored, for the owner; a list of every moment where two loud things overlap or a loop is audible, from the recorder's log.
- [ ] **Step 4: Append "Amendments made while building" and "Carried forward" to this plan; update `README.md` (the game has sound; how to mute) and `CREDITS.md`.**
- [ ] **Step 5: Commit** — `test:`, `fix:` as needed, `docs: record milestone 9`.

---

### After the last task: put it online

Once the final review's fixes are in and both suites are green, the controller runs `ops/deploy-fly.sh`, checks the live site (silent until the first click; the title's music after it; a fight heard; mute works; an old save continues), and reports with the listening page and the credits.
