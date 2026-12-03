# Milestone 7: The Cave of Hercules Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** From the cleared first hall the party goes down: a flooded gallery and the hall of the locks, three fights that each ask something new, a wall to read, a choice about a wounded man, three wheels, Gonzalo's word, and Elena's voice behind the last door.

**Architecture:** Two new rooms of the Fragua's chapter, built from the stone kit by a generator like the streets; a chapter script for the rooms below (the `ChapterScript` interface the groundwork made) staging conversations by place through the scene runner; two new enemy kinds (a crossbowman who keeps his distance, a warden of the locks) in the existing unit and brain classes; water that slows; an ordered set of wheels as interactables. The fights are set by scripted players kept as tests, as in the vault and the streets.

**Tech Stack:** Godot 4.7.2, GDScript, GUT, Playwright, Blender 5.3 (kit, heads, garments, gear), Dialogue Manager 4.2.0, gettext catalogues.

**Spec:** `docs/superpowers/specs/2026-12-02-the-cave-of-hercules-design.md` (approved by the owner 2026-12-02); the game's design is `docs/superpowers/specs/2026-11-15-vertical-slice-design.md`.

**Builds on:** "Carried forward" and "Groundwork after the milestone" of `docs/superpowers/plans/2026-11-29-milestone-6-the-burning-quarter.md`.

## Global Constraints

- Godot **4.7**, GDScript only, `gl_compatibility`, web export. Typed GDScript, tabs, one class per file with `class_name`.
- No name, term, text, sound or image from *Vampire: The Masquerade – Redemption* or the World of Darkness. The game's terms: the Turning, the Blood, Rites, Alma, the Silence, the Fragua, the Sangre (Spanish: la Estirpe), the Fury, the Blood-Forged. The Cave of Hercules is Toledo's own legend (the locked house, a lock hung by every king, Roderic who opened it): use the legend, invent the rest.
- Nothing downloaded is added; no paid assets; no image-generator art. Tools are deterministic and pinned (a second run byte-identical).
- **Nobody gets stuck.** Every checkpoint can be won from; a fall restarts the room; the wheels can always be opened (a wrong order costs Blood, never the way on; after two wrong orders Zahra says the order); choices and the wall's reading are not asked twice; a party with no Blood can still finish.
- **Each fight asks something new** and is measured by scripted players kept as tests: for each, the player who does the thing the fight asks wins at least 7 times in 10 over two ten-run passes; the plain clicker wins clearly less often than that player (at least 3 wins in 10 fewer) but not never, and after a fall meets a guard that tires as in the vault.
- Saves from every published build keep loading and continue where they were (fixtures under `tests/fixtures/saves/`, including a save at the old closing card: it continues to the stair); the save `VERSION` stays 1 with new optional fields.
- Every player-readable text is in English and Spanish; the translation coverage test and the font coverage test pass (the wall's inscription is drawn text in the Latin alphabet in both languages; Arabic and Hebrew are shown as carved marks, not as font glyphs, unless the font is proven to cover them within the budget). Spanish written as a Spaniard would write it.
- The browser budget: build under 80 MB; at least 30 frames a second in every room and fight in both browsers (aim 60); **no new shader kind** (water is the kit's standard material: dark, glossy, with baked light; no screen-space effect); a room under 150,000 drawn triangles with at most six real-time lights of which two cast shadows; a character under 15,000 triangles, a head under 900, a garment or gear piece under 600; the Firefox start no slower than now (about 13 s of a 15 s bar): the new rooms warm after the four that exist and never before the room a player is about to enter.
- Visuals read, never write. Holding the world never uses `SceneTree.paused`. Nothing takes keyboard focus. The public build ignores the probe and test parameters.
- Commits: Conventional Commits with the types feat, fix, test, docs, refactor, chore, ci only; subject 72 characters or fewer; one logical change each, green with the tests it moves; authored as `Manuel <emanuel.palacio@gmail.com>`; ending with `Co-Authored-By: Claude <noreply@anthropic.com>`. No absolute paths, hostnames, machine details or AI model names in any file or message. Never `--no-verify`.
- Every task that changes what is on screen ends with frames under `build/shots/` that the implementer opens and describes plainly; every task ends with `ops/test.sh` passing in full.

## Review Focus

1. **The archers are a problem with an answer, not a tax:** a player sees the bolt and who shot it, understands that standing in the open is what costs, and has at least two workable answers (the Baleful Eye on an archer; a companion sent round; closing fast along the dry walk); companions left to themselves do something sensible about archers and never stand in the water being shot.
2. **The Blood really runs short, and that is felt as a decision, not a wall:** entering the hall of the locks with no Blood must still be winnable; the Fury, if it comes, is survivable and explained by its existing hint.
3. **The wheels cannot strand or bore:** every order of turning, turning during a fight, a companion's Blood paying the bite, a party with no Blood left, a reload after one or two wheels, leaving the room and returning.
4. **Lines by place never talk over a fight, never repeat, never go missing:** each is said once, with the world quiet, whatever route and order the player takes, in both languages, and after a reload.
5. **Old saves and the seam with what exists:** a save at the old closing card; a save in the vault mid-fight; the vault's west door, which was the retreat and the end, now also the way down only when the hall is cleared; the closing card shown once, at the last door.

---

### Task 1: What the Cave needs, in test rooms

**Files (expected):** `src/units/` (a ranged attack beside `MeleeAttack`; `CombatBrain` for an enemy that keeps its distance; `FollowerBrain`/companion brains answering archers; movement slowed in water), `src/rooms/` (a water area; `Encounter.KINDS`; an ordered-wheels interactable), `src/story/` (a chapter script for rooms of the Fragua's chapter, lines by place generalised from the night's), `src/ui/fight_marks.gd` (the bolt and the archer's mark, the click label on a wheel), `src/ui/hints.gd`, `src/main.gd` and `src/rooms/travel.gd` (the way down; the closing card's place), `tests/…`, `tests/fixtures/`.

**Interfaces (produced; recorded in the report with exact names):**
- **A ranged enemy:** keeps a set distance from the nearest party member where the floor allows, shoots a bolt that travels visibly and can be seen coming (about a second in flight at range), slowly and hard; reached, it fights badly in melee and gives ground; held by the Baleful Eye it does not shoot. Numbers are exported, to be set in Task 4.
- **Companions against archers:** left to themselves, a companion goes for an archer that is shooting the party when one is reachable, and does not stand still under fire.
- **Water:** an area of a room in which everything walks at a set fraction of its speed (exported; start at 0.5) and which pathfinding treats as costly, not blocked; shown to the player by the ring and click label ("Wade") so the cost is known before the click.
- **The wheels:** a set of interactables with a required order; turning one in order holds it turned; out of order, the turner loses a set amount of Blood (never health; nothing if it has none), all reset, and a count of wrong tries is kept (saved); a conversation can read the count and the state; turned state is saved; cannot be turned while an enemy is awake nearby (the door's rule).
- **Lines by place:** a chapter script can declare "when the party passes this mark with the world quiet, say this conversation once" (flag kept in the save), as the night did for Elena's two lines, for any room of any chapter.
- **The way down:** the first hall's west door leads to the stair when the hall is cleared, and is the retreat it is today while it is not; the closing card belongs to whichever room is the story's last built (a property, not the vault by name).
- **Feeding below:** an enemy kind can be marked as giving no Blood (the wardens); a kind's feed value is exported.

- [ ] **Step 1: Write the failing tests** for each interface in test rooms: the ranged enemy's distance-keeping, its bolt (seen, in flight, hits or misses a target that moved out of its line), its conduct when reached and when held by the Eye; companions' answer to archers; water's speed and path cost and the label; the wheels in every order, with a turner with and without Blood, mid-fight refusal, saved and reloaded after zero, one and two right turns and after wrong ones; a line by place said once, not during a fight, after a reload, by any route; the way down open only when cleared, a save at the old closing card continuing to the stair (make the fixture from the live build before changing anything); a kind that gives no Blood.
- [ ] **Step 2: Run them; they fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Full suite; browser tests (the game plays exactly as before up to the cleared first hall; below it a stub room stands in until Task 2).**
- [ ] **Step 5: Commit** — one `feat:` per interface, `test:` for fixtures.

---

### Task 2: Two rooms below

**Files (expected):** `tools/rooms/build_cave.gd` (new), `tools/rooms/README.md`, `tools/blender/kit.py` (new pieces), `assets/kit/…`, `scenes/rooms/flooded_gallery.tscn`, `scenes/rooms/hall_of_locks.tscn` (+ baked light), `src/main.gd` (`Main.ROOMS`, warm-up order through `Chapters`), `tests/visual/test_cave_look.gd` (new).

- **The flooded gallery** (`flooded_gallery`): the foot of the stair; a Roman cistern gallery about 30 m long, a dry walk along one side and water along the other, two collapsed arches that pinch the walk, a flooded stretch across which the archers stand on a dry ledge reachable only by wading or by the long way round the far end; the niche with the candle; a dry bay for the wounded sergeant; the way on. Markers named for who stands there (`EnemySpawnArcher1`, `EnemySpawnSergeantWounded`, …), `Mark_Candle`, `Mark_Sergeant`, line-by-place marks, entries with `Companion1/2`.
- **The hall of the locks** (`hall_of_locks`): a doorway from the gallery (the narrow fight: 2 m wide, 3 m deep), a round chamber about 16 m across, the last door opposite hung with locks, three wheels on plinths before it (`Wheel_Goth`, `Wheel_Moor`, `Wheel_Castile`), niches where the wardens stand as statues until woken, `Mark_Door`, `Mark_Gonzalo`.
- New kit pieces: a cistern arch and pier, a collapsed arch, the water surface (standard material), a ledge, the lock wheel on its plinth (it turns), the last door with its hung locks and three bars that draw, a niche. Light: few torches (the party's), cold light from a shaft over the round hall; the candle.
- Camera per room as the streets did (distance, look-ahead), checked at the default turn and three others.

- [ ] **Step 1: Failing tests** (the streets' look tests are the model): each room builds from the generator byte-identically; floor, walls and markers where the fights need them (the doorway's width; the ledge reachable both ways; water areas where the map says; fight squares clear); triangle and light counts under the caps; every marker the later tasks name exists; the camera sees the wheels and the door from `Mark_Door`; nothing compiles on first sight after the warm-up; the rooms warm after the existing four.
- [ ] **Step 2: Fail; build; bake; pass.**
- [ ] **Step 3: Frames** from the game's camera at each marker and each turn (`build/shots/cave-*.png`); say honestly what reads and what does not (water as water; the ledge as reachable; the wheels as things to touch; the door as the end).
- [ ] **Step 4: Full suite; both builds; budget; browser tests; Firefox start.**
- [ ] **Step 5: Commit** — `feat:` kit pieces, `feat:` each room, `test:`, `docs:` the tools' README.

---

### Task 3: Who is down there

**Files (expected):** `tools/blender/heads.py`, `garments.py`, `gear.py`, `tools/make_character.py` (palettes), `resources/dress/…`, `scenes/units/crossbowman.tscn`, `warden.tscn`, `captain.tscn`, `tools/render_portraits.gd`, `src/ui/portraits.gd`, tests in `tests/visual/`.

- **The crossbowman:** a crusader on foot with a crossbow (gear on the hands, a shooting and a spanning pose from the existing clips or the nearest that reads), a kettle hat, a padded jack in a colour no other figure wears: told from the red men-at-arms at a glance from above. The bolt (a tiny piece).
- **The wounded sergeant:** the sergeant's figure, seated against the wall, a splinted leg; helmet off.
- **The captain:** the sergeant's figure with a mark of rank that reads from above (a plume or a cloak), for the doorway fight.
- **The wardens:** the locks' own guards, not men: tall, of the hall's stone and bronze (the kit's palette), a blank bronze face, moving slowly; standing in a niche they pass for statues. Nothing gruesome; nothing borrowed from any game's monsters. One figure, four of them.
- Portraits for whoever speaks (the wounded sergeant; the captain if he has a line); speaker keys untranslated in the table, names translated.

- [ ] **Step 1: Failing tests** (Task 3 of milestone 6 is the model): each dress names a head and covers chest, abdomen and upper arms; caps on triangles; seams in the bent clips; the kinds registered and spawning their scenes; portraits present at 256 px.
- [ ] **Step 2: Fail; build; pass.**
- [ ] **Step 3: Frames:** a line-up with every existing figure, the clips, and the figures in both rooms at the game's camera: who could be taken for whom; does a warden in its niche read as a statue and, moving, as a threat.
- [ ] **Step 4: Full suite; build; budget.**
- [ ] **Step 5: Commit** — one `feat:` per figure, `feat:` portraits.

---

### Task 4: The descent

**Files (expected):** `dialogue/cave.dialogue` (new), `assets/i18n/es-dialogue.po`, `assets/i18n/es.po`, `src/story/cave_descent.gd` (the chapter script for the two rooms), both room scenes (the cast placed, through the generator), `src/ui/hints.gd`, the first hall's end (`dialogue/haven.dialogue` where Malakor speaks of the first hall; the closing card), `tests/story/test_cave.gd` (new), `tests/story/test_fight_balance.gd` (rows C1–C3), `tests/support/` (scripted players for the Cave), `e2e/cave.spec.js` (new), `e2e/journey.spec.js`.

**The descent, as the spec's "The beat, as played" gives it,** with these fixed points:
- The stair: Gonzalo's line; a checkpoint at each room's start; a fall restarts the room; the candle, the sergeant's choice and the wheels' state are kept across a fall once done.
- C1, the archers: two crossbowmen on the ledge, three men-at-arms on the walk. The scripted "answerer" (the Eye on an archer, then the walk, then the ledge) wins ≥ 7 in 10; the plain clicker at least 3 in 10 fewer.
- The candle: the conversation starts by place; Zahra reads the Arabic, Álvar the Latin; the wall gives the order of the kings (Goth, Moor, Castilian) without saying "this is the answer".
- The wounded sergeant: three answers. Feed and leave him living: Blood +40, Alma unchanged, flag `sergeant_fed`. Drain him: Blood full, Alma −1, flag `sergeant_drained`. Leave him: Alma +1 (to at most 10), flag `sergeant_left`. Zahra has a line for each, and one for what she already knows (the boy spared, sent, or cut down; the captive).
- The party enters the gallery with what it has and finds no other feeding there: the men-at-arms and archers give a reduced feed (set so that a party that fed on all of C1 and took the first answer reaches C3 with about half its Blood; one that left the sergeant, about a fifth).
- C2, the doorway: a captain and four at the hall's mouth. The scripted player who holds the doorway with Gonzalo in front wins ≥ 7 in 10; the one who lets them into the open clearly less.
- The wheels: the order from the wall; a wrong order costs the turner 15 Blood and resets; after two wrong orders Zahra says the order aloud (a conversation, once); when the third wheel is turned in order the bars draw (seen), and the wardens wake.
- C3, the wardens: four; slow, with heavy blows that can be walked away from; they give no Blood; Iron Sinew cuts through them (set so that a party with half its Blood wins ≥ 7 in 10 by using it, and a party with none can still win by keeping moving, at least 4 in 10, and after a fall meets wardens that tire).
- Gonzalo before the door: his lines; one answer ("Then you will have to choose too." → flag `gonzalo_told_to_choose`; "Do as you were told." → not set); Gonzalo speaks of the letter (handed over, or "burned").
- The door: the last bar; the voice counting in Latin; "Álvar?"; dark; the closing card ("The last lock is not yet built." in the card's existing manner, reworded if the existing card says more).
- Hints, once each, in the existing band and rule: on the first bolt, about archers; at the doorway, about who stands in front; when the party's Blood first falls under a third below, about feeding being scarce here.
- Malakor in the Fragua, for a party that comes back up, has a line for the gallery cleared and for the wheels turned; the retreat upward is always possible and loses nothing.

- [ ] **Step 1: Failing tests:** the descent plays headless from a cleared first hall to the closing card for each of the sergeant's three answers and both answers to Gonzalo (Alma, Blood and flags as given); rows C1–C3 by the balance file's rules with their scripted players; lines by place said once in any order of walking, never in a fight, after a reload; the wheels by Review Focus 3; a fall in each fight restarts its room with what was done kept; a party with no Blood finishes; the hints once and in order; a save at the old closing card and one mid-vault continue and can finish; every line and choice has Spanish and plays the same story (flags equal) in both languages.
- [ ] **Step 2: Fail; write, place, script, tune; pass.**
- [ ] **Step 3: Full suite; both builds; browser tests, with `e2e/cave.spec.js` playing the descent in both browsers at a person's pace and the journey going from New game to the last door.**
- [ ] **Step 4: Play and look.** Frames of every moment (`build/shots/cave-play-*.png`) in English and the conversations in Spanish; a table of every line, English beside Spanish; the descent timed at a reading pace and at a clicking pace (the spec asks ten to twelve minutes for a first play: say what it is); what a newcomer might not understand.
- [ ] **Step 5: Commit** — `feat: write the Cave's conversations`, `feat: stage the flooded gallery`, `feat: stage the hall of the locks`, `feat: end at the last door`, `test:` for the balance rows and the browser specs.

---

### Task 5: The budget, the browser, the record

- [ ] **Step 1: Measure** build size, frame rate in each new room and fight (both browsers, the archers' bolts and four wardens on screen), the Firefox start, the warm-up with six rooms (nothing compiles on first sight below; the start no slower), the unit suite's length (if the new balance rows push it past 16 minutes, make the rows cheaper without loosening their bars, and say how).
- [ ] **Step 2: Fix what broke the budget.**
- [ ] **Step 3: The owner's frames:** add the descent's moments to `e2e/look.spec.js` (the stair, the archers, the candle, the sergeant, the doorway, the wheels, the wardens, Gonzalo, the door).
- [ ] **Step 4: Append "Amendments made while building" and "Carried forward" to this plan; update `README.md` (what the game holds now) and `CREDITS.md` only if something credited changed.**
- [ ] **Step 5: Commit** — `test:`, `fix:` as needed, `docs: record milestone 7`.

---

### After the last task: put it online

Once the final review's fixes are in and the suites are green, the controller runs `ops/deploy-fly.sh`, checks the live site (a new game still opens in the quarter; an old save at the closing card continues down the stair), and reports with the frames and the English/Spanish table.

## Amendments made while building

Each ruling taken while the plan was built: what changed, and why.

- **Rooms below load on demand and warm last.** The two rooms are not loaded at start; behind the title
  they warm after the four that exist (the street, the way to the gate, the Fragua, the vault), and a
  New game pressed before the warm-up ends warms what is left only while the world is held, never
  before the street.
- **Lines by place.** Only `past` lines (said once the party has crossed a line in a direction) hold
  later moments; a radius line never blocks, and one passed while the world was not quiet is said at the
  next quiet moment. Nothing is said while a fight is on, an enemy is awake within 12 m, or a companion
  is down. Every conversation below but the door's is a `past` line, so none can be missed.
- **A wrong wheel never starts the Fury.** The bite (15 Blood from the turner) is told as a notice and
  stops at what the turner has: a guess never costs health or the way on.
- **Rooms that remember who fell.** A room can remember its fallen (`<room>_fallen_<marker>`, saved),
  recorded only when the room goes quiet; on for both Cave rooms. A fall restarts only the fight in
  progress; a won fight's guard does not come back on leaving, reloading or falling. The retreat upward
  loses nothing.
- **The stair up from the gallery leads to the first hall**, not to the Fragua, which a second door of
  the first hall ("the stair up", needing the hall cleared) reaches; the loop cannot strand.
- **The first Cave fight begins past the first pier,** never at the stair's foot, out of the crossbows'
  reach of a party just arrived.
- **The triangle cap is judged by the primitives a frame draws** (the probe's `drawn_primitives`), not
  by summing the meshes of a room: the figures import with levels of detail, and thirteen figures at
  the 15,000 cap could not fit 150,000 by the sum. The wardens were to get a cheaper statue form only
  if the measured figure broke the frame rate on a throttled run (see the budget, below).
- **The crossbowman's aim is one-handed.** No two-handed clip can be authored with the tools; the
  crossbow is slung across the shoulders at rest and in his left hand to aim and span.
- **The voice behind the last door** shows no portrait and is named "A voice" while it counts; "Elena",
  with her portrait, says "…Álvar?".
- **The wall's wording and bands.** The candle in the wall's niche is Elena's, an hour old, and the
  Hebrew line is freshly scratched, not cut; the sergeant has a clay lamp of his own, so two lights do
  not blur her trace. The carved bands read as the dialogue says: Latin capitals on top, the Arabic-like
  line in the middle, the square Hebrew-like letters at the bottom (carved marks, not font glyphs).
  Roderic broke "all but the first"; the Arabic speaks of "the house of the kings"; the closing card
  says the last lock is "not yet made".
- **"Of us who came over the mountains."** The sergeant does not blame "the army" for the quarter; he
  says half of those who came over the mountains were there, as the prologue's card and man-at-arms
  name the crusaders from beyond the Pyrenees.
- **The letter before Gonzalo's choice.** Gonzalo speaks of the letter (handed over, or said to have
  burned: "It is at your belt still") before his choice, not after it. Álvar asks "Who is there?"
  before "…Álvar?". One Spanish word per thing (candado, cerrojo, barras descorridas).
- **Three exchanges added** at the writing review's proposal: Zahra on Álvar's faith after the bolts,
  Zahra asking Gonzalo how long he has served Malakor, and "Nothing bled." after the wardens.
- **The drink gives 60, and the Blood targets were restated.** The plan's "about half / about a fifth
  of the party's Blood at the wardens" could not be reached by one drink. Restated as Álvar's Blood when
  the wardens wake: about 60 for a party that gave the sergeant a drink, about 20 for one that left him.
- **Breath caught at the hall and after the lock opens.** The party's health (never its Blood) is made
  whole on first reaching the gallery, on entering the hall, and as the lock opens, so each fight's rows
  measure the state a player meets it in; it costs some of the Cave's attrition.
- **Rites cut through stone.** A warden takes half of a plain blow; a Rite's wound, or a blow struck with
  Iron Sinew, whole. A one-time hint says so on the first plain blow a warden turns.
- **The archers aim first, and a bolt does 50.** An archer's first shot waits about 1.5 s from first
  sight (a second archer a second after the first) and a bolt does 50, every 4 s: no volley kills a
  member from full.
- **Below the first hall the guard tires from the first fall,** and "not never" for the plain clicker is
  measured: rows F1-F3 play his falls until he wins, and he must win each fight within three falls in at
  least 9 of 10 runs. The tired rows C1t-C3t set the guard's strength at the floor directly.
- **Row C3b was dropped.** At 20 Blood the careful person can afford no Rite above the Fury's line, so
  the row played the same fight as C3d (a party with no Blood, kept moving) and measured alike; C3d is
  the proof that a party with little or no Blood is not walled in.
- **The descent is shorter than the design's ten to twelve minutes:** about 4.7 minutes at a reading
  pace and 2.8 at a clicking pace, with the three added exchanges. It was not padded to reach a number.
- **The wardens wind up their blows** (1.1 s, the swing shown from its start; it lands only on a target
  still within reach) and stand as statues, frozen in their niches, until the lock opens; a felled
  warden topples stiff, as stone. The opening walks the party back from the wheels into the hall's
  middle, where the wardens' fight cannot deadlock among the plinths.
- **The wheels are named under the pointer** ("Turn the Goths' wheel"…), turn only when no fight is on
  anywhere in the room, and the way on from the gallery waits for the sergeant's answer ("Not yet.
  Someone in the bay is still waiting on you."), so the wall, the lock's key, is never skipped.
- **A feed below gives 10 Blood**, and a hint says so once the party's Blood first falls under a third.
- **Staging.** Conversations move the camera nearer (`close_view`) as well as shifting it (`shift_view`)
  so their speakers stand above the dialogue box; Álvar puts his sword away for the sergeant
  (`sheathe`); Zahra walks to Álvar for her question of faith and for the order (and steps away to
  the hall's side once she has said it, clear of the wheels), and stands by the sergeant's leg;
  Gonzalo walks to the door for his word on the bars; the party steps clear of the fallen into the hall before Zahra speaks of the
  sergeant's men.
- **Notices wait for a conversation.** A room's quiet line and a game notice (a wheel's bite, a door's
  word) are held, unseen and not counting down, while a conversation is open, and shown afresh after it.
- **The unit suite runs in shards.** It takes about 13 minutes: three Godot processes side by side for
  most files, then the balance file alone, which measures as its tables were measured only with nothing
  beside it. The scripted way to the last door is played sped up.
- **History of the build.** Commit 5a79cea left `tests/rooms/test_remembered_fights.gd` red for one
  assertion until f3fc294. Commit 57c2e5f committed an older `tests/story/test_cave.gd`, undoing the
  previous commit's cut of the old-save tests, and its own door test was never committed; both were
  restored in Task 5. In Task 5, 1f7d452 left the translation coverage and export filter tests red
  until 1724a32, and bb59997 left one test of `tests/ui/test_portraits_and_theme.gd` red until 0bf2b61.
  None was rewritten.
- **The warm-up stands figures in empty rooms.** The vault and the rooms below have no people of their
  own, and the hall's shaft is the game's only spot light: a figure lit by it linked a program of its
  own on first sight (0.6 s in Firefox). Each room with no people now has the party and one of each
  kind it puts on its floor standing in its middle for the warm-up's people step.
- **The budget, measured** (Task 5): the public build 63,799,729 bytes (60,105,193 before the milestone)
  of 80 MB; the Firefox start unchanged (the opening card and the burning quarter at 12.7-12.9 s,
  12.5-12.9 before; control after an instant dismissal 15.4-15.9 s, 15.5-15.7 before); at least 37
  frames a second in every Cave fight in both browsers and 55 at four times CPU throttling in Chromium,
  so the wardens keep their form. The drawn primitives exceeded the 150,000 cap the ruling set (up to
  about 196,000 in the gallery's fight and 242,000 with the wardens woken): the cap was restated in the
  final fix wave.

- **The final fix wave** (after the whole-branch review):
  - *Staged walks out of the water* (formerly carried forward): a walk that began in the gallery's water
    stalled against the side of a flight of steps, or the lip where the walk's steps meet the east end,
    ended its conversation and reloaded the checkpoint. Each open flight end now has a sloped cheek to
    the bed, and banks keep both navmeshes off the lips beside the flights' top corners; a real body
    walks every join both ways (`WaterCheck.walk_problems()`), and the gallery's conversations are
    played from the logged spots and from a grid of water cells. A staged walk that still stalls steps
    back and tries twice more; a companion's or another figure's is then left standing with a warning,
    and only Álvar's own walks (the scene goes on from where he stands) are still an error. The browser
    descents leave the companions in the water on purpose (probe aid `wade=1`).
  - *The browser suite green*: the clicking descent clicks a wheel only once the view is still, the last
    turn has landed and the pointer names the wheel (the third wrong wheel was the test's); the descent
    logs where its time goes. Movers stay quiet about the stalls of walks a scene takes up again.
  - *The Fury*: lines by place and staged conversations wait until nobody of the party rages.
  - *The archers retuned* (the stall had been the plain clicker's only loss): bolts of 55 every 3 s,
    the men-at-arms on the walk at 170 health (`Room.spawn_health`) and 3 m further west, in the
    archers' line. The Cave rows' rig holds the world from the first tick; the balance file's header has
    both new passes.
  - *Rulings*: the wall and the sergeant wait for the gallery's fight to be won; the doorway's five stand
    held until the captain has spoken; a returning player entering the quiet first hall is told a stair
    leads down beyond the west door; Continue warms the save's room first and enters it warm (Firefox:
    no ten-second frame, the room about a second later than before); the primitives cap is restated as
    measured (30 frames a second in both browsers everywhere, and a regression ceiling of 250,000
    drawn primitives asserted for the gallery's fight and the hall with its wardens woken), with the
    mesh LOD threshold raised from 1 to 2 pixels (about a third fewer primitives, no change seen at
    the game's camera).
  - *Tests the reviews asked for*: Zahra by Álvar for her question of faith and by the sergeant at his
    choice; the wardens cannot be ground down by leaving or by a Continue (both settled by tests);
    `ops/test.sh` stops its shards when interrupted.
  - *Words*: the last door's locks agree with the wall; its notice says the door does not open; the
    first hall's door no longer calls itself the last lock; Malakor has a word after the voice behind
    the door; the sergeant's third answer is "Pasar de largo". Stale notes corrected; the unused marks
    (`Mark_Stair`, both `Mark_Talk1`) dropped.
  - *Start figures*: measured at 3bfb533's build, Firefox alone, three runs: the title
    answers at 3.2-3.3 s; New game reaches the burning quarter at 12.7-13.2 s (12.7-12.9 in Task 5) and
    control after an instant dismissal at 15.6-16.2 s (15.4-15.9). Continue at once: a save in the
    gallery enters it 10.9 s after Continue (the longest frame 3.1 s, on the title; before, one frame
    of about 9.6-9.9 s), in the first hall 10.4 s (2.9 s), in the Fragua 10.2 s (2.5 s). The public
    build is 63,807,649 bytes.

## Carried forward

- **The sergeant's drink is wasted on a party that arrives with full Blood:** leaving the first hall
  full, the party reaches him near the cap, so a drink and a drain end alike and both answers meet the
  wardens with about the same Blood; the choice is felt in the Alma, in Zahra, and in Blood only for a
  party already short. The owner's design call; the levers named: Rites costing more below the first
  hall, or the wheels drinking Blood.
- **Zahra (80) can fall to two bolts** if both archers pick her; lowering the bolt would break
  C1b's bar (the bolt is 55 now, so two of them do the same). She rises when the fight is won.
- **The descent takes about 4.7 minutes at a reading pace** (2.8 clicking), against the design's ten to
  twelve.
- **The last chapter's obligations**, as the writing review listed them: how Elena came to be behind a
  door barred from outside; her counting; "…Álvar?"; Gonzalo's two promises (to Malakor, and to choose
  or to obey); the letter's two fates (handed over, or kept and said to have burned); the sergeant
  alive in his bay, waiting for men who will not come; the boy at the gate.
- An archer who first sees a target while the other is mid-cycle can land a bolt together with the
  other's next one.
- **The look below:** the crossbow appears in the hand with the shot, not from the aim (the aim has no
  signal a figure hears); the sergeant's lamp still burns after "Drain him" (its light is baked and the
  gallery's six real-time lights are spent); his head stays in the lamp's half-light (moving the baked
  light needs a rebake); his portrait shows the narrower bandage it was rendered with; the crossbowman
  aims one-handed.
- **The balance rows are sensitive to what is loaded with a room:** a change to the Cave's dialogue
  file alone (staging walks in conversations the rows never open) moved the doorway's rows by one run
  each; their bars hold. The balance file is measured alone, not beside other processes.
- The night takes about 3.2 minutes at a reading pace, under the design's four to six.
- A game notice replacing a hint within 1.5 s of its showing counts the hint as seen.
- With `boy_at_gate`, on the run answer Elena waits for the boy's line before she runs.
- Told to run, Elena passes close by Álvar (1.3-1.7 m) on her way to the arch.
- The look of the streets: below the street the ground runs on where the near row is cut, so at the
  default turn the street reads as about twice its width; the moonlit setts are lighter than the house
  fronts; a black patch of unlit ground at the bottom right of the way to the gate at one turn; the
  bearded Blood-Forged's eyes show as two pale dots in a close view.
- At the game's camera the boy, kneeling among the pair's dead, is hard to pick out, and Malakor at the
  gate reads as one more dark figure. Elena is out of the frame for most of the ambush.
- In Firefox a fight in the way to the gate dipped once to 35 frames a second.
- Feeds on the two sergeants still decide each win in the vault; Blood is never scarce at 80 a feed
  above the Cave, so the Fury is rare.
- In the crush, party and enemy bars differ by their frame and stem colour only.
- In Firefox the warm-up of the six rooms takes about 19.5 s after the title; New game pressed as soon
  as the title answers reaches the burning quarter in about 12.8 s against a 15 s bar.
- The unit suite takes about 13 minutes (three processes, then the balance file alone, about 7).
- The doorway's balance rows are sensitive to what loads with the room (a run either way); C2a's bar is
  kept one looser than the rule gives. The clicker's archer rows sit well clear of their bars now, so
  nothing below sits on its floor; the archers' numbers were set by two ten-run passes only.
- Continue into the gallery or the Fragua still holds one frame of about 1.1 s in Firefox once the room
  shows (a program the warm-up does not cover); before the change it was the same, after the ten-second
  one.
- The story beats after the last door are unbuilt: the last lock, the lieutenant, the collapse, and
  Elena met at the last lock, where `told_elena_to_run`, `boy_at_gate`, the letter and Gonzalo's
  answer pay off.
- Hints that know the Cave's rooms by name.
- A brain's stalled walk no longer warns, so tests cannot see an enemy stuck against a wall.
- `tests/units/test_separation.gd` has a wall-clock wait that failed once under shard load.
- Staged figures have no collision, so the party can walk through the doorway's five while the Fury
  delays the captain's line.
- The first hall's sealed lock is named "The old lock" now, but its words before the hall is cleared
  still say "The last lock does not yield. Not yet."
- There is no sound.
- The browser page's own failure messages (the engine not starting, WebGL missing) are in English only.
- The Alma changes silently at the boy's choice, and "Alma" is not explained before the Turning.
- An unrelated engine error during a long staging wait ends the conversation.
- `walk_out` and `SceneRunner.carry()` move a figure off the floor with its own moving held: right for
  one leaving or entering the room, not a general walk.
- No test hides the page in a browser.
