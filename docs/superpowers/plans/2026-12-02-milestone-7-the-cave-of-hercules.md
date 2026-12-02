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
