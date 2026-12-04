# Nocturne of Ashes

A party-based Gothic action RPG for the web browser, built with Godot 4.7: a devout
medieval warrior turned against his will, a love that spans centuries, a forced sleep and
a waking in the present day. The first deliverable is a vertical slice set in medieval
Toledo that proves the core loop is fun: explore a hub, talk, feed, fight with a small
party, use blood powers and make choices that cost something.

Play the latest milestone in a desktop browser: https://nocturne-of-ashes.fly.dev/

Credits: [`CREDITS.md`](CREDITS.md), served beside the game as https://nocturne-of-ashes.fly.dev/credits.txt,
with the licence texts it names, the engine's included, in https://nocturne-of-ashes.fly.dev/licenses.txt.

Run the tests: `ops/test.sh` (about 19 minutes: five Godot processes side by side, then the balance
file, `tests/story/test_fight_balance.gd`, alone, as its tables were measured)

Build for the browser: `ops/build-web.sh` (the test flavour, into `build/web`) or
`ops/build-web.sh public` (the public flavour, into `build/public`). The two come from the same source
and differ in one thing: the public one is exported with the `public` feature (the "Web public" export
preset), and there the [test parameters](#test-parameters), `probe=1` among them, do nothing. The site
runs the public flavour; the browser tests use the test flavour. Each build holds a `flavour.txt`
naming its flavour, and `tests/core/test_export_presets.gd` keeps the two presets alike.

Browser tests: `npx playwright test` (after `npm install` and the browser builds). Every test runs
against `build/web` but `e2e/public.spec.js`, which runs in Chromium against `build/public` and checks
that a `?probe=1&fresh=1` link leaves a visitor's save and title as they are. Without a public build
(no `build/public/index.html`) that test is left out and its server is not started; the rest run.

The Chromium run opens a browser window, because headless Chromium renders WebGL in software and cannot hold the frame rate.

Check the browser build's budget: `ops/check-budget.sh` (after a browser build), or
`ops/check-budget.sh build/public` for the public flavour. It fails when the build
is over 80 MB or a file other than the engine's `.wasm` is over 30 MB, and lists the ten largest assets
in the pack. `e2e/look.spec.js` holds the frame rate (30 a second with everyone in view) and the first
load (the title answering in under 20 s), New game pressed at once (the burning quarter within 15 s),
Continue pressed at once (into the hall of the locks within 20 s, the first lock within 22 s, and the
closing screen on a save after the end), and saves the frames to show of each browser's run as
`build/e2e/look-*.png`, the night's moments among them (`look-night-*.png`), the descent's below the
first hall (`look-cave-*.png`) and the last lock's, played both ways (`look-lock-*.png`).
What the game never loads (unused kit pieces, the npm files) is left out by the export preset's exclude
filter. While the title is up, the rooms' shaders are compiled behind it a few at a time
(`ShaderWarmup`), with "Preparing Toledo…" showing; the title keeps answering between steps. The
street a new game begins in comes first, then the way to the gate, the Fragua, the vault, and last the
three rooms below it, loaded only when their turn comes; a room with no people of its own is warmed with
the party and its kinds of enemy standing in it, and a room whose scenes raise dust or crack stones with
a puff of its dust and its cracked stones. In Firefox the seven take about twenty seconds; a game
begun once it is done starts at once, and one begun earlier goes on warming what is left only while
its world is held (a card, a conversation, a pause), never before the street.

- Design: [docs/superpowers/specs/2026-11-15-vertical-slice-design.md](docs/superpowers/specs/2026-11-15-vertical-slice-design.md); the characters' faces and clothes: [docs/superpowers/specs/2026-11-21-character-art-design.md](docs/superpowers/specs/2026-11-21-character-art-design.md)
- Plans: [docs/superpowers/plans/2026-11-15-milestone-1-first-room.md](docs/superpowers/plans/2026-11-15-milestone-1-first-room.md), [docs/superpowers/plans/2026-11-16-milestone-2-party-and-blood.md](docs/superpowers/plans/2026-11-16-milestone-2-party-and-blood.md), [docs/superpowers/plans/2026-11-16-milestone-3-talk-and-choose.md](docs/superpowers/plans/2026-11-16-milestone-3-talk-and-choose.md), [docs/superpowers/plans/2026-11-16-milestone-4-toledos-look.md](docs/superpowers/plans/2026-11-16-milestone-4-toledos-look.md), [docs/superpowers/plans/2026-11-21-milestone-5a-faces-and-clothes.md](docs/superpowers/plans/2026-11-21-milestone-5a-faces-and-clothes.md), [docs/superpowers/plans/2026-11-24-milestone-5b-a-fight-that-matters.md](docs/superpowers/plans/2026-11-24-milestone-5b-a-fight-that-matters.md), [docs/superpowers/plans/2026-11-28-milestone-5c-a-fight-you-can-read.md](docs/superpowers/plans/2026-11-28-milestone-5c-a-fight-you-can-read.md), [docs/superpowers/plans/2026-11-29-milestone-6-the-burning-quarter.md](docs/superpowers/plans/2026-11-29-milestone-6-the-burning-quarter.md), [docs/superpowers/plans/2026-12-02-milestone-7-the-cave-of-hercules.md](docs/superpowers/plans/2026-12-02-milestone-7-the-cave-of-hercules.md), [docs/superpowers/plans/2026-12-03-milestone-8-the-last-lock.md](docs/superpowers/plans/2026-12-03-milestone-8-the-last-lock.md)
- The burning quarter: [docs/superpowers/specs/2026-11-29-the-burning-quarter-design.md](docs/superpowers/specs/2026-11-29-the-burning-quarter-design.md)
- The Cave of Hercules: [docs/superpowers/specs/2026-12-02-the-cave-of-hercules-design.md](docs/superpowers/specs/2026-12-02-the-cave-of-hercules-design.md)
- The last lock: [docs/superpowers/specs/2026-12-03-the-last-lock-design.md](docs/superpowers/specs/2026-12-03-the-last-lock-design.md)

## Making the art

Every character is one human model, `assets/characters/human/human.glb`, wearing a head and
garments of its own and coloured by a 16 × 1 pixel palette image (`palette-<name>.png`, squares left
to right: skin, hair, tunic, sleeves, skirt, hose, boots, trim for the body and clothes, then eye
white, iris, brow, lips, beard, socket, shade and stubble for the face). The model has no head and no
body under the clothes (chest, abdomen, upper arms): the head and the garments are its surface there.
`tools/make_character.py` makes the model and the palettes from
Quaternius's Universal Animation Library (CC0), which is not kept in the repository:

1. Download the standard edition from https://quaternius.com/packs/universalanimationlibrary.html
   (or https://opengameart.org/content/universal-animation-library) and unpack it outside the
   project's tracked files.
2. Run, from the repository root, with the path to its Godot file:
   `uv run --python 3.12 --with pygltflib==1.16.5 --with numpy==2.5.5 --with pillow==13.0.0 python3 tools/make_character.py "<unpacked>/Animation Library[Standard]/Godot/AnimationLibrary_Godot_Standard.glb"`
3. A palette change needs no library: edit `PALETTES` in the tool and run the same command with
   `--palettes-only` in place of the path.

The tool writes the same bytes on every run, so an unchanged input leaves `git status` clean. That
holds for the pinned library versions above: other versions of pygltflib, Pillow or zlib can write
the same model and palettes with different bytes, so keep the pins when running it.

The gear and cloth hung on the model (swords, shields, helmets, skirts, mantles, veils...) are made
by `tools/blender/gear.py`, one `assets/gear/<piece>.glb` each, plus `assets/gear/palette-gear.png`
for the colours of steel, wood and leather. Run it from the repository root with Blender 5.3 (it
refuses other versions, whose exporter may write other bytes):
`blender -b --factory-startup -P tools/blender/gear.py`. Its docstring has the table of which bone
each piece hangs from; `resources/gear/<piece>.tres` holds the same for the game, and each
character's `resources/dress/<name>.tres` lists what it wears. It too writes the same bytes on every run.
The heads are made the same way by `tools/blender/heads.py` (`assets/gear/head_<name>.glb`: faceted,
painted flat, hair and beards in geometry) and the garments by `tools/blender/garments.py` (habits,
robes, tunics and surcoats in rigid pieces per bone: chest, abdomen, sleeves, cuffs);
`tools/blender/wearable.py` holds what the three share. Each face of a head or garment points at its
square of the wearer's palette, so every figure is drawn with the body's one material. Their
docstrings have the commands and tables. To look at the figures, `tools/lineup.gd` (it needs a window)
draws the dressed eight in any clip, view and framing, or the game camera in a fight, into
`build/shots/`; its header has the arguments.

The rooms are built from a stone kit made by `tools/blender/kit.py`, one `assets/kit/<piece>.glb`
each: floor slabs, stone and brick walls, a pier, horseshoe and round arch bays, a barrel vault, a
door and its frame, a stair going down, the forge, props, a grille, a sconce and the sealed lock.
Run it the same way: `blender -b --factory-startup -P tools/blender/kit.py`; it writes the same bytes
on every run. Its docstring has the table of pieces: footprint on the 2 m grid, what each blocks and
on which physics layer. The pieces carry no textures: each face names one of five shared materials
(`resources/materials/stone|brick|plaster|wood|iron.tres`), and `tools/kit_import.gd`, the pieces'
import script, swaps those names for the materials and puts the collision bodies on their layers. The
materials' tiling textures, colour maps at 1024 px and normal maps at 512 px, are CC0 sets from Poly
Haven in `assets/textures/` (see `CREDITS.md`), imported with mipmaps.

The portraits (`assets/portraits/`) are rendered from the dressed figures by
`godot --path . -s tools/render_portraits.gd` (it needs a window): each character's head and
shoulders, faced and clothed as in the game, in a three-quarter view under one warm side light, with
what it holds in its hands left out of frame. The title's Álvar is a second render of him, larger and
shifted towards the left of its picture so his face stays clear of the title's words. After rendering,
`godot --headless --path . --import` brings the new images into the import cache, which the game and
the tests read. The interface's typefaces and
panel frames (`assets/ui/`) are made by `tools/make_ui.py`; its docstring has the command. Both write
the same bytes on every run. These small interface images keep Godot's lossless 2D import: they are
drawn at or near their own size in the interface, where block compression would smear the thin
frame edges and the faces, and together they add only a few hundred kilobytes to the build.

## Story so far

The first part of the story is complete, from the opening card to a closing screen that says so. It
is told in chapters (`src/story/chapters.gd`): the burning quarter, the prologue, then the Fragua, whose
script plays the Cave of Hercules and the last lock below it. A first play takes roughly half an hour
at a reading pace (the night about three minutes, the descent below the first hall about five, the last
lock about five, with the Fragua's talks and the fights between them); played through quickly with the
enemies held still it takes about ten. A new game begins in the burning quarter; once the prologue has
been played to its end, New game also offers to begin in the Fragua.

**The burning quarter.** A new game opens on a card: Toledo, June 1212, crusaders from
beyond the mountains loose in the city's Jewish quarter, and a knight-friar of Calatrava going in
against them with a letter for a translator of the School. Álvar is still mortal: his panel shows his
health and his Alma, no Blood and no Rites, and he cannot feed. In a narrow burning street he fights a
looter, then two, taught by hints (walking and striking, Space to pause, and, when hurt, stepping back
from a fight to catch his breath: a mortal mends slowly out of a fight). The last of them, a boy, throws
down his sword and begs; Álvar lets him run, sends him to carry water at the Tagus gate, or cuts him
down, and the Alma he wakes with follows (8, 8 or 6). A wounded man-at-arms by the well will talk if
asked. Through the School's side door he meets Elena, a translator packing manuscripts, who holds a
lead casket she will not put down and will read his prior's letter only at the gate. She walks behind
him down to the river wall, keeping out of the two fights on the way and speaking twice. At the open
gate Malakor and two of the Blood-Forged come out of its shadow; Álvar tells her to run or to stay
behind him, and fights a fight he cannot win. Elena escapes through the gate (the boy, if he was sent
there, bars it behind her), a card says Álvar died there, and the game goes on in the Fragua. A fall
in the street or on the way plays on from the last checkpoint; the ambush cannot be lost or won.

**The Fragua.** Brother Álvar wakes after his Turning in the Fragua, the forge-house of the Blood-Forged under Toledo,
and Malakor, its master, speaks to him first. In the Fragua he can talk with Malakor, with Íñigo the
smith, with a captive crusader in his alcove, and with Zahra and Gonzalo, who join the party. Two
choices move his Alma: what he does with the captive, and what he tells Malakor about the
letter he carried. Once Malakor gives the order, the stair opens onto the vault below, where the
crusaders wait; its last lock does not yield from this side. Once it is cleared, its west door leads
down a stair into the Cave of Hercules.

**The Cave of Hercules.** Below the first hall lie a flooded Roman gallery and the hall of the locks.
In the gallery two crossbowmen shoot from a ledge across the water while three men-at-arms come down
the dry walk; a candle in a niche lights a wall carved in three hands (Latin, Arabic, and a Hebrew line
freshly scratched), which gives the order of the kings who hung their locks there; a wounded crusader
sergeant waits in a bay by his lamp, and Álvar gives him a drink, drains him or leaves him. At the
hall's mouth a captain and four men hold a doorway; inside, three wheels must be turned in the kings'
order (a wrong order costs Blood, and after two Zahra works it out), and the opening wakes four stone
wardens from their niches, whom a plain blow barely marks but a Rite cuts. Before the last door
Gonzalo says what Malakor asked of him, and behind it a voice is counting. A fall below restarts only
the fight in progress; a fight won stays won; the way back up is open until the last door.

**The last lock.** The last bar is drawn from within, and Elena opens the door. Beyond it, in a round
vault older than the hall, a well is ringed by nine seal-stones, eight of them closed; the lead casket
she would not put down holds the ninth. At the well she answers what Álvar did (how they parted at the
gate, the boy, the sergeant, the captive, the letter kept or handed to Malakor), and Zahra keeps count.
Then Doña Sancha, the first Malakor forged, comes down the stair with two of the Blood-Forged, or four
if Malakor read the letter, with her maker's order. Álvar refuses it. Gonzalo, told at the last door to
choose or to obey, fights beside him or stands aside. While Elena kneels at the ninth seal the party
holds the vault against Sancha, who stills a companion with her eye, strengthens her own blows and
winds up a heavy one that can be stepped out of; the fight is won when the seal closes or she falls,
and lost only if Álvar falls (it starts again, with a guard that tires). The seal shut, the vault comes
down: Elena goes out by the conduit with the casket, Zahra with her, and Gonzalo if he fought (if he
stood aside, he has gone back up to Malakor to tell him all of it); Álvar holds the failing arch. His
last moment differs by his Alma, then the card "The Long Sleep." and the closing screen. A save after
the end shows the closing screen again, with Begin again; a save from an earlier build that rested at
the last door goes on through it.

## Controls

- Left click on the floor to move the selected party member, on an enemy to attack it.
- Left click on a weakened enemy to feed on it, when short of Blood or of health; a pale drop over an enemy shows one weak enough to feed on. Each group of crusaders has a tougher sergeant.
- Left click on a companion, or press Tab, to select another party member.
- 1 and 2 use the selected member's Rites; a Rite that needs a target waits for a click on one.
- Escape (or a right click) cancels a Rite's targeting.
- Space pauses and resumes the world; orders given while paused begin on resume. The world also pauses
  itself when the page is hidden (another tab, a minimised window), and waits for Space.
- Q and E turn the camera; the mouse wheel zooms.
- Left click on someone to have Álvar walk up and talk with them, whoever is selected; Enter, Space or a click on the box goes on, and 1–4 (or a click) take a choice.
- Left click on a door to have Álvar take the party through it, whoever is selected; a door stays shut while an enemy is upon Álvar (within 3 m), while he feeds or is in the Fury, or until the story opens it.
- Entering a room with no enemies left, such as the Fragua, restores the party's health; Blood is not restored.
- Enter, after Álvar falls, plays on from the last checkpoint.

The vault's fight is not won by clicking alone. The crusaders are weak and quick; the two sergeants
(darker tabard, a helmet over a mail coif) have far more health and hit hardest. Call Iron Sinew (1) to
strike harder and faster, still a sergeant with Baleful Eye (2, then a click on him) while the party
works on him, and drink from each sergeant once he is weakened: Álvar may feed on an enemy at half
health or less, a companion at a fifth, and a feed restores Blood and mends wounds. Rites spend Blood;
let it run dry and the Fury takes the member and chooses whom they drink from. When the fight turns,
the west door is a way out once no enemy is upon Álvar; the guard is whole again on the party's
return. From Álvar's second fall in the vault the guard comes back tired: each fall takes a fifth of
its strength, its health and the weight of its blows alike, down to two fifths, a floor at which even
a party with no Blood gets through; a tired guard's bars show the strength it has lost in grey beyond
a notch, and its red, what it has left, reads as any other's: Álvar may drink from it at half of the red. Leaving by the
door does not undo the falls (only clearing the room or a new game does), and nothing of it is saved. Back after a fall, a notice says
the guard is tiring; back through the door, that it has closed ranks and tires.
Íñigo, in the Fragua, says what the Blood, the Rites, the Fury and the Silence are; the fight teaches
the rest with hints, shown once each, at the moment they first apply (entering a fight, a sergeant
closing in, a marked enemy or a first feed, the Rites, Álvar running dry once feeding has been taught,
the Fury, Álvar down to half his health), one at a time, for 5 s, in a band above the Rite bar, and
never over a conversation or a card. A save remembers which hints were seen; a new game shows them
again. The fall prompt answers a click or Enter only after 1.5 s, so it is read; until then it says
only that Álvar has fallen.

Progress is saved in the browser: on entering a room, at the end of each conversation and when a room
is cleared. The title offers Continue when there is a save, and New game. New game begins in the
burning quarter; once the prologue has been played to its end on this browser, New game asks where to
begin: "The burning quarter" or "The Fragua" (with a save, it first asks whether to erase it). A save
made before the prologue existed goes on where it was, in the Fragua or the vault. When the browser will not keep
saves (its site data blocked, or a save that does not read back), the title says progress lasts only
until the page is closed; a private window that keeps data until it closes cannot be told apart.

## Languages

The game is in English and Spanish. It picks the language at start: the page's `lang` parameter
(`?lang=es` or `?lang=en`) when it names one of the two, else the browser's language, else English;
any build reads it (`src/core/language.gd`). Saves hold no text, so a game saved in one language goes
on in the other.

English is the source text, in the code, the scenes and `dialogue/*.dialogue`. The Spanish is in two
gettext catalogues, kept by hand and listed in the project settings (`locale/translations`):

- `assets/i18n/es.po`, the interface: the HUD, the hints and notices, the cards, the title, the names
  of the party, the Rites and the doors' texts. Each entry's `msgid` is the English text, byte for byte.
- `assets/i18n/es-dialogue.po`, the conversations: each spoken line and choice is an entry whose
  `msgctxt` is the line's id (`[ID:…]` at the end of the line in the `.dialogue` file) and whose `msgid`
  is its English text; each speaker's name is an entry with the context `dialogue`. The dialogue
  add-on looks lines up that way (`use_static_ids_as_translation_keys` is off in `project.godot`), so a
  line whose Spanish is missing, or whose English has changed since, is shown in English, never as an
  id. Portraits and the room's characters go by the English speaker name; the box shows the translated
  one.

To add or change a conversation line:

1. Write the English line in the `.dialogue` file. A new line needs an id: in the editor, the dialogue
   editor's "Generate line IDs" adds the add-on's ids (`<file uid>_<six hex digits>`) to every line
   without one; by hand, any id not used elsewhere will do. Never reuse or change an existing line's
   id when its meaning stays: the id is what ties it to its Spanish.
2. In `es-dialogue.po`, add (or update) the entry: `msgctxt` the id, `msgid` the English as written,
   `msgstr` the Spanish, one line for one line. A new speaker also needs an entry with
   `msgctxt "dialogue"` and a portrait key in `src/ui/portraits.gd`.
3. Run `ops/test.sh -gtest=res://tests/core/test_translation_coverage.gd`. It fails on any line,
   choice, speaker or interface text without Spanish, on an entry nothing uses, on Spanish left
   identical to the English (but for names and "Alma"), on a `%s`/`%d` lost, and on a line without an
   id or with a duplicate one.

An interface text goes the same way into `es.po`, with no `msgctxt`: text set in code passes through
`tr()` when it is shown and again on `NOTIFICATION_TRANSLATION_CHANGED`, as the HUD does.

## Test parameters

The browser tests start the game with query parameters in the page address (for example
`/?probe=1&fresh=1`). They exist for those tests; players need none of them. They work only in the
test flavour (`build/web`): in the public flavour, the one the site runs, `probe=1` and the
parameters that need it do nothing, and the game starts as for any visitor (`src/core/probe_gate.gd`).
`skirmish=1` and `lang` are not test parameters and work in both.

- `probe=1` — lets the tests read the game, and skips the title: Continue when there is a save, else New game.
- `title=1` — with `probe=1`: shows the title anyway.
- `fresh=1` — with `probe=1`: clears the save first; ignored without it.
- `calm=1` — with `probe=1`: the enemies stand still.
- `frail=1` — with `probe=1`: Álvar's health is set to 1 when a room with enemies starts.
- `at=vault` — with `probe=1` and `fresh=1`: starts in the vault as if the Fragua were finished.
- `at=flooded_gallery`, `at=hall_of_locks` — with them: starts in that room below the first hall, the
  first hall cleared; `at=last_door`: in the hall of the locks as its end leaves it, the voice behind
  its last door heard, the door about to open; `at=wardens`: in the hall with its four wardens awake.
- `wade=1` — with `probe=1`: the companions are left in the flooded gallery's water when its fight is
  won, so each of its conversations walks them out of it.
- `skirmish=1` — plays the vault skirmish with the whole party, with no title and no save.
- `lang=es` — shows the game in Spanish; `lang=en` in English, whatever the browser's language ([Languages](#languages)).

Deploy to Fly.io (needs the fly CLI, logged in): `ops/deploy-fly.sh`. It builds the public flavour
into `build/public`, the only directory the image is made from, and stops before deploying unless
`ops/check-public-build.sh` finds that build to be the public flavour (its `flavour.txt` and the
feature in its pack).
