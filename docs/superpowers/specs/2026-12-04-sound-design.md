# Sound — design

Design for the slice's sound. The slice is complete in play and silent. Items marked **(call)** were
decided by the designer's assistant; the owner chose the source (recorded material from CC0
libraries, credited) and the character (sparse and tense) and approved this design on 2026-12-04.

## Intent

The game should stop reading as a prototype. A player should hear where they are before they read
it: fire in the quarter, the forge, water under the city, stone. Fights should have weight. Music is
kept for the few moments the story turns on, so that when it comes it means something.

## Goals

- Every room has an ambience; every action a player takes or suffers has a sound.
- Five short pieces of music, at the title, the gate and the Turning, the last door, Sancha's fight,
  and the collapse into "The Long Sleep".
- The player controls it: music, ambience and effects levels and a mute, remembered.
- It works in the browser as the game does: starts at the first click, costs no more than 12 MB,
  slows neither the start nor a fight.
- Every sound's source and licence is recorded, and a test fails for a file with no credit.

## Non-goals

- Voice acting; sung or spoken words in any language.
- A music bed in every room; a fight theme for ordinary fights.
- New play: nothing a player must hear to proceed (every cue also has its visual).

## Anti-goals

- Sound as spectacle in the burning quarter: no screams, no crowd; fire, wind and a far bell.
- Loops that are heard as loops; a blow sound that tires in the tenth fight.
- Music weaker than the silence it replaces: a piece that does not earn its place is left out.
- Sound that startles on page load or plays in a hidden tab.

## What is heard **(call throughout)**

**Ambience, one bed a room,** looping, quiet, crossfaded at a door:
- the burning quarter and the way to the gate: fire near the cart and the torches, wind, a far bell;
- the Fragua: the forge's breath, a hammer off somewhere, the quench;
- the first hall: stone, a slow drip;
- the flooded gallery: water, drips, a long echo; wading under the party;
- the hall of the locks: still air and a low tone; the wheels' glow adds nothing until turned;
- the well of the first lock: deeper air; each lit seal a faint hum, the ninth rising with the clock.

**Effects,** placed in the world where they happen:
- movement: footsteps on stone (several, varied), wading, a door, the stair;
- fighting: a blow swung, a blow landed (on flesh, on mail, on stone for the wardens), a blow
  turned by stone, a fall, a bolt loosed and a bolt striking, the wind-up of a heavy blow;
- the Rites, each its own pair (cast, land): Iron Sinew, Baleful Eye, Blood Lance, Mend Flesh,
  Stone Hide, Hammerfall; an enemy's Rite uses the same sounds, lower;
- the Blood: feeding (short, restrained: a breath, not a meal), the Fury coming and going;
- the world: the wheels turning, the lock's bite, the bars drawing, the wardens waking, a seal
  closing, the kerb cracking, stone falling, dust;
- the interface: a click, a choice, a card opening, a hint, the fall prompt.

**Music,** five pieces, each under ninety seconds, none looping but the fight's:
1. the title;
2. the gate and the Turning (from Malakor's entrance to the card);
3. the last door (from the counting to "…Álvar?");
4. Sancha's fight: a low pulse that tightens as the ninth seal fills;
5. the collapse and "The Long Sleep", carrying over the closing screen.

Period colour is welcome where a CC0 recording is convincing (a bell, a plucked string, a drone);
it is not a requirement, and nothing with words is used.

## How it behaves

- Audio begins at the first click or key (the browser's rule); the title is silent until then.
- Three buses (music, ambience, effects) under a master; levels and a mute in the controls card,
  kept per browser beside the save; the mute also on a key.
- Conversations lower ambience and music a little; a card lowers ambience; the world held by a
  pause lowers everything; a hidden tab silences it.
- Effects are positional and fall off with distance from the camera's focus; at most a set number
  play at once, the nearest winning.
- Nothing is required: a player with sound off loses no information.

## Constraints

- Audio adds at most 12 MB to the build; the build stays under 80 MB.
- The Firefox start no slower: nothing of the audio but the title's piece and the interface clicks
  loads before the first room; a room's sounds load with the room.
- At least 30 frames a second everywhere, as now.
- Sources (amended 2026-12-05, by the owner's later decisions): the music is generated with
  ACE-Step 1.5 run locally (code and model under the MIT licence; its model card allows commercial
  use of the output; the owner listened to three takes for each of the five moments and found
  them all good); effects and ambience are recorded CC0 (public domain dedication) material, and
  generated effects from a paid service (ElevenLabs, on the owner's account) where no recording
  fits. Every file is kept in the repository in its edited form with its source (address and
  author, or the generator, model, prompt and seed) and licence recorded in `CREDITS.md` and in a
  machine-readable list a test checks against the files. Generated material whose terms do not
  clearly allow publishing the files stays out of the public repository until they do. Nothing
  from any game's soundtrack. Editing (trimming, loudness, loops) is done by a repeatable tool.
- Every existing test keeps passing; the game with sound off behaves exactly as today.
- English and Spanish for every new text (the settings' labels).

## Approaches

1. **Recorded CC0 material, edited by script, wired to the events the game already raises
   (chosen).** The game already announces what happens (signals for blows, Rites, doors, hints,
   conversations); sound listens. Most of the work is choosing and editing.
2. **Synthesised sound.** Keeps "nothing downloaded", but music would be thin and impacts weak;
   the owner chose recorded material.
3. **A middleware or tracker with layered music.** More than a slice with five cues needs.

## What it needs

- A search of CC0 libraries and a shortlist the owner can hear before anything is committed
  (the music above all).
- An audio layer: buses, a small player for positional one-shots with variation, room ambience
  with crossfade, music cues the story can call, settings kept per browser.
- A tool that turns chosen source files into the game's files (trim, fade, loop points, loudness)
  repeatably, and a credits list checked by a test.
- The wiring: every event to its sound; the five music cues at their moments.
- A pass by ear in both browsers, and measurements of size, start and frame rate.

## Left to the builder

- Which recordings; how many variations of each effect; the mix levels.
- Whether a piece of music earns its place: the assistant listens with the tools it has (loudness,
  length, spectrum, the owner's ears through a shortlist page) and leaves out what does not.

## Done when

A player hears each room, each blow and each Rite, hears music at the five moments, can turn any
of it down or off, and the game starts and runs as fast as before; every file is credited; and
the owner has listened to the shortlist and the result.
