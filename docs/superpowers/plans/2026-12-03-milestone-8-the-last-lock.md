# Milestone 8: The Last Lock Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The last door opens: Elena in person, every earlier choice answered, Álvar's turn against his maker, a fight against Malakor's lieutenant while the ninth seal closes, the collapse, and the card "The Long Sleep" that ends the slice.

**Architecture:** One new room of the Fragua's chapter built by the Cave's generator; the chapter script `CaveDescent` extended (or a sibling script owning the new room) with lines by place and staged conversations through the scene runner; a boss built from the existing unit, brain and Rite classes; a fight whose end is a clock shown in the world; companions that can stand out or leave; an ending made of a staged sequence, a card and a closing screen, with a save state "after the end". Measured by scripted players kept as tests.

**Tech Stack:** Godot 4.7.2, GDScript, GUT, Playwright, Blender 5.3 (kit, heads, garments, gear), Dialogue Manager 4.2.0, gettext catalogues.

**Spec:** `docs/superpowers/specs/2026-12-03-the-last-lock-design.md` (approved by the owner 2026-12-03); the game's design is `docs/superpowers/specs/2026-11-15-vertical-slice-design.md`.

**Builds on:** "Amendments made while building" and "Carried forward" of `docs/superpowers/plans/2026-12-02-milestone-7-the-cave-of-hercules.md` (what the last chapter must honour is listed there).

## Global Constraints

- Godot **4.7**, GDScript only, `gl_compatibility`, web export. Typed GDScript, tabs, one class per file with `class_name`.
- No name, term, text, sound or image from *Vampire: The Masquerade – Redemption* or the World of Darkness. The game's terms: the Turning, the Blood, Rites, Alma, the Silence, the Fragua, the Sangre (Spanish: la Estirpe), the Fury, the Blood-Forged. The Cave of Hercules is Toledo's own legend (the locked house, a lock hung by every king, Roderic who opened it): use the legend, invent the rest.
- Nothing downloaded is added; no paid assets; no image-generator art. Tools are deterministic and pinned (a second run byte-identical).
- **Nobody gets stuck.** Every checkpoint can be won from; a fall restarts the room; the wheels can always be opened (a wrong order costs Blood, never the way on; after two wrong orders Zahra says the order); choices and the wall's reading are not asked twice; a party with no Blood can still finish.
- **The fight asks to be read** and is measured by scripted players kept as tests: for each, the player who does the thing the fight asks wins at least 7 times in 10 over two ten-run passes; the plain clicker wins clearly less often than that player (at least 3 wins in 10 fewer) but not never, and after a fall meets a guard that tires as in the vault.
- Saves from every published build keep loading and continue where they were (fixtures under `tests/fixtures/saves/`, including a save at the old closing card: it continues to the stair); the save `VERSION` stays 1 with new optional fields.
- Every player-readable text is in English and Spanish; the translation coverage test and the font coverage test pass (the wall's inscription is drawn text in the Latin alphabet in both languages; Arabic and Hebrew are shown as carved marks, not as font glyphs, unless the font is proven to cover them within the budget). Spanish written as a Spaniard would write it.
- The browser budget: build under 80 MB; at least 30 frames a second in every room and fight in both browsers (aim 60); **no new shader kind** (water is the kit's standard material: dark, glossy, with baked light; no screen-space effect); no more than 250,000 drawn primitives in a frame (asserted in the look spec) with at most six real-time lights of which two cast shadows in a room; a character under 15,000 triangles, a head under 900, a garment or gear piece under 600; the Firefox start no slower than now (about 13 s of a 15 s bar): the new rooms warm after the four that exist and never before the room a player is about to enter.
- Visuals read, never write. Holding the world never uses `SceneTree.paused`. Nothing takes keyboard focus. The public build ignores the probe and test parameters.
- Commits: Conventional Commits with the types feat, fix, test, docs, refactor, chore, ci only; subject 72 characters or fewer; one logical change each, green with the tests it moves; authored as `Manuel <emanuel.palacio@gmail.com>`; ending with `Co-Authored-By: Claude <noreply@anthropic.com>`. No absolute paths, hostnames, machine details or AI model names in any file or message. Never `--no-verify`.
- Every task that changes what is on screen ends with frames under `build/shots/` that the implementer opens and describes plainly; every task ends with `ops/test.sh` passing in full.

## Review Focus

1. **Every earlier choice is answered rightly, in every combination:** run or stay at the gate; the boy let run, sent to the gate, cut down, or absent (a game begun in the Fragua); the letter kept or handed over; the captive spared, drunk from or dead; the sergeant drunk from, drained or left; Gonzalo told to choose or to obey; Alma from 0 to 10. No line contradicts what the player did; no combination is silent where it should speak, or speaks twice.
2. **The fight cannot be spoiled:** Elena cannot be hit, targeted, pushed or blocked, and the seal cannot be stopped; the clock neither stalls (the world held, a conversation, the Fury, a pause) nor runs while the player cannot act; Sancha's Rites on a fallen, raging or stilled member; Gonzalo standing out is never struck, never blocks, never fights; the fight ends once (seal closed and Sancha falling in the same tick); a fall, a reload or a page close at any point restarts it whole with what was said kept.
3. **The ending cannot be failed, skipped by accident, or repeated:** clicks, keys and pauses during the collapse; a reload during it; a page closed on the card; Continue after the end; New game after the end (both beginnings offered); the save "after the end" loading on a later build.
4. **Old saves and the seam:** a save at the last door (today's resting place), saves from every earlier published build, and a save made mid-fight by this build; the closing card of milestone 7 no longer shows; the first hall's and the Cave's rooms behave as on the live site.
5. **Nothing of the slice's end leaks backward:** flags, hints, the boss's Rites, companions leaving and the end state do nothing in the prologue, the Fragua, the first hall or the Cave.

---

### Task 1: What the last lock needs, in test rooms

**Files (expected):** `src/units/` (a brain for a named enemy that uses Rites and a heavy blow; a companion that stands out of a fight; a companion or follower that leaves by a mark), `src/gifts/` or the Rites' own files (an enemy casting the Baleful Eye and Iron Sinew by the existing Rite classes), `src/rooms/` (`Encounter`: a fight that ends by a clock or by a named enemy's fall; an inviolable area), `src/story/` (scene calls for the collapse: shake, falling pieces, dust, the dark; the ending: a card with a line by state, the closing screen), `src/core/game_state.gd` (the state "after the end"), `src/ui/` (the clock shown in the world; the boss's bar and name; the closing screen), `src/main.gd`, tests and fixtures.

**Interfaces (produced; recorded in the report with exact names):**
- **A named enemy with Rites:** a unit kind whose brain, besides melee with a wind-up blow (the wardens' mechanism), casts the Baleful Eye on a party member (stilled until struck free by an ally's blow on the caster or until it runs out: say which, and show it as the party's own Eye is shown) and Iron Sinew on itself (shown as Álvar's is), each on its own cooldown, announced a moment before it lands; exported numbers; a name and a bar that mark it as the fight's centre.
- **A fight that ends by a clock:** an encounter can be given a duration that runs only while the fight is live and the world is not held; when it runs out, or when a named enemy falls, the fight is won: every remaining enemy withdraws or falls by a rule the scene sets; the clock's progress is readable by the world (a value 0–1 a room's piece can show) and saved nowhere (a reload restarts the fight).
- **An inviolable place:** an area of a room where a follower stands that no enemy enters, targets or shoots into, and no party member is pushed into; a follower kneeling at a task there (a held pose) for the fight's length.
- **Standing out, and leaving:** a party member can be set to stand out of a fight (not controlled, not targeted, not struck, not in the way, shown as such on its panel) and, afterwards, to leave the party by walking to a mark and out (the party of two then behaves as a party: Tab, panels, formation, saves); a companion or follower can leave by a mark at a scene's order.
- **The collapse's means:** scene calls for a camera shake, falling pieces and dust from pieces a room names, a figure holding a pose under load, the dark; none can be skipped into a broken state; the world is held by `WorldHold` throughout.
- **The end:** the game state can be "after the end" (a saved flag and a chapter record beside the save, as the prologue's "finished" record is kept): Continue on such a save shows the closing screen; New game offers the beginnings; the card "The Long Sleep" takes a line chosen by state.

- [ ] **Step 1: Write the failing tests** for each interface in test rooms, including Review Focus 2 and 3 as far as the systems reach: the enemy's Rites cast, shown, and their effects on a fallen, raging, already stilled or mortal target; the clock running, held, ending the fight with the enemy alive, and the enemy's fall ending it first, and both in one tick; the inviolable place against melee, bolts, pushes and the party's own formation; a member standing out through a whole fight and leaving after; a party of two saved and reloaded; each collapse call interrupted (reload, error) leaving a clean start; the end state saved, continued, begun again; old fixtures loading.
- [ ] **Step 2: Run them; they fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Full suite; browser tests (the game plays exactly as on the live site: nothing of this is reachable yet).**
- [ ] **Step 5: Commit** — one `feat:` per interface, `test:` for fixtures.

---

### Task 2: The well of the first lock

**Files (expected):** `tools/rooms/build_cave.gd` (or a sibling generator), `tools/blender/kit.py`, `assets/kit/…`, `scenes/rooms/first_lock.tscn` (+ baked light), the hall's last door (it opens: leaves that swing, the way on), `src/main.gd` and `Chapters` (the room on demand, warmed last), `tests/visual/test_last_lock_look.gd` (new).

- **The room** (`first_lock`): a round vault about 18 m across, older and rougher than the hall; at its middle a well shaft with a kerb, ringed by nine seal-stones set in the floor about 3 m out (eight closed: a steady low glow; the ninth open and dark, with a visible fill as the clock runs: `Seal1..9`); inside the ring is the inviolable place (`Mark_Elena`, `Mark_Casket` on the kerb); the door from the hall (`Entry_start` with `Companion1/2`); in the far wall the mouth of the conduit under a low arch (`Mark_Conduit`, `Mark_Arch` where Álvar holds it, the arch's stones as named pieces that can fall, `Mark_Out` beyond, out of view); the stair's side where Sancha enters (`EnemySpawnSancha`, `EnemySpawnForged1..4`, staged); `Mark_Talk1..3`; `Mark_GonzaloAside` (where he stands out, clear of the fight's ground). Pieces named for the collapse: kerb stones that crack, vault ribs and blocks that fall, a dust source.
- New kit pieces: the well and kerb, a seal-stone (closed, open, with a glow that can be driven 0–1 by the room: the kit's emission, no new shader kind), the conduit's mouth and arch in separable stones, rough vault ribs, rubble.
- The hall's last door opens for real: its leaves swing (the door's existing mechanism or the gate leaf's from the streets), and the way on leads to `first_lock`; today's closing card no longer belongs to the hall (`story_rests` moves to the new room's end state: Task 4 sets when).
- Light: the eight seals' low light and one shaft from above; the party readable; the ring and the arch draw the eye. Camera per room, checked at four turns: the ring, the door and the arch seen from the fight's ground.

- [ ] **Step 1: Failing tests** (the Cave's look tests are the model): the room builds byte-identically; floor, the ring, the inviolable place and markers where the fight and the ending need them (fight squares clear; nothing walkable inside the ring but by the scene's order; every enemy marker reachable; the arch's mark and the way out); a real body walks every join; triangle, light and primitive counts under the caps; every named piece and marker exists; nothing compiles on first sight after the warm-up; the room warms last; the hall's door opens and leads on only when the story allows.
- [ ] **Step 2: Fail; build; bake; pass.**
- [ ] **Step 3: Frames** from the game's camera at each marker and turn (`build/shots/lock-*.png`); say honestly what reads (the well as a well; the seals as nine with one open; the arch as the way out).
- [ ] **Step 4: Full suite; both builds; budget; browser tests; Firefox start.**
- [ ] **Step 5: Commit** — `feat:` kit pieces, `feat:` the room, `feat:` the door that opens, `test:`, `docs:` the tools' README.

---

### Task 3: Doña Sancha, and Elena at the well

**Files (expected):** `tools/blender/heads.py`, `garments.py`, `gear.py`, `tools/make_character.py`, `resources/dress/…`, `scenes/units/sancha.tscn`, `tools/render_portraits.gd`, `src/ui/portraits.gd`, tests in `tests/visual/`.

- **Doña Sancha:** the first Malakor forged: a noblewoman of the last century in war gear: a head of her own (a hard, composed face; hair bound under a mail coif or a circlet), a dress told from every figure at a glance from above (the Blood-Forged's near-black with her own mark: a long mantle lined in a colour none wears: judge from the line-ups), a sword. Her Rites and her heavy blow must show on her (the kit's marks). A portrait; speaker key "Sancha" ("Doña Sancha" as her shown name in both languages).
- **Elena at the well:** her existing figure, kneeling at the seal (the nearest existing clip that reads as kneeling to work; a held pose), the casket open on the kerb (a variant of the casket piece: open, the ninth seal in it), and shut again in her hands for the leaving.
- **The Blood-Forged with Sancha** are the existing two dresses; no new figure.
- Falling stone and dust are Task 2's pieces; nothing here.

- [ ] **Step 1: Failing tests** (the cast tests are the model): the dress names a head and covers chest, abdomen, upper arms; caps (a character under 15,000 triangles, a head under 900, a piece under 600); seams in bent clips; her colour against every figure; the kind registered and spawning its scene with Task 1's brain; the portrait at 256 px showing her mark.
- [ ] **Step 2: Fail; build; pass.**
- [ ] **Step 3: Frames:** the line-up with every figure; her clips (the wind-up, a cast); she and Elena in the room at the game's camera, default turn and one other: is she the fight's centre at a glance; is Elena's kneeling read as work at the seal; the open casket.
- [ ] **Step 4: Full suite; build; budget.**
- [ ] **Step 5: Commit** — `feat:` Sancha, `feat:` Elena at the well and the open casket, `feat:` the portrait.

---

### Task 4: The last lock

**Files (expected):** `dialogue/last_lock.dialogue` (new), `assets/i18n/es-dialogue.po`, `assets/i18n/es.po`, the chapter script for the room, the room scene (the cast placed, through the generator), `src/ui/hints.gd` (through room properties, not room names), the hall's door conversation (`dialogue/cave.dialogue`: the seam), `tests/story/test_last_lock.gd` (new), `tests/story/test_fight_balance.gd` (rows L1–L4), `tests/support/` (scripted players), `e2e/last_lock.spec.js` (new), `e2e/journey.spec.js`.

**The beat, as the spec's "The beat, as played" gives it,** with these fixed points:
- The seam: after "…Álvar?" the last bar draws from inside and the door opens (a save resting at the last door continues here: the closing card of milestone 7 is not shown again; its text and the rest notice go).
- Elena's conversation at the well: her first words by `told_elena_to_run`; what she counted and what she scratched on the wall; what is under the well left unnamed ("Something the kings were right to lock."); the boy by `boy_at_gate` / `boy_cut_down` (Zahra says the second) / let run / absent; the sergeant by his three flags, one line from Zahra that Elena hears; the letter kept (given, read: the prior asks her to trust its bearer; her answer) or handed over (she asks; he says where it went). About twenty-five lines on any one path.
- Sancha: her entrance (with the letter handed over: at the door as the talk ends, with four Blood-Forged; kept: after a short quiet, with two); her order in Malakor's name; Álvar's refusal (his, not a choice); Gonzalo's word by `gonzalo_told_to_choose` (he fights beside them) or not (he stands out at `Mark_GonzaloAside`; one line); Zahra's reason for staying, in three variants by what she has watched (Alma 8 and over; 5 to 7; 4 and under).
- The fight: Elena at the seal (inviolable); the clock 90 s (tune 75–105), shown by the ninth stone; won when it closes or Sancha falls; lost only by Álvar's fall (restart with the guard tiring from the first fall). Rows by the balance file's rules, four states: L1 Gonzalo with them, letter kept; L2 Gonzalo with them, letter handed over; L3 Gonzalo out, letter kept; L4 Gonzalo out, letter handed over. For each: the player who answers Sancha wins at least 7 in 10 (L4 at least 6); the plain clicker is through within three falls in at least 9 of 10; the clicker's first-try rate is recorded, not barred. Blood: the party arrives with what it has; Sancha and the Blood-Forged can be fed on (set the value so a fed party is helped, not carried).
- The collapse: the seal closes (the ninth stone lit; the kerb cracks); Elena shuts the casket and goes by the conduit, Zahra after her, Gonzalo after her if he fought beside them (if he stood out: he goes up the stair at the fight's end with his line); Álvar walks to the arch and holds it (a held pose); one exchange with Elena through the dust (her last line differs by `told_elena_to_run`); stone; the dark. Nothing can be clicked into a broken state.
- His last moment by Alma: 8 and over, a line of prayer in his own words (no quotation longer than a phrase; Latin only if it is the Order's own); 5–7, her name; 4 and under, Sancha's blood on the stone and he drinks (said, not shown). One line each.
- The card: "The Long Sleep." with one line by state under it (Alma; who went out by the conduit), then the closing screen: the slice is complete; Begin again (the title's beginnings); the save rests "after the end".
- Hints: one for Sancha's eye (how a stilled companion is freed), one for the seal ("Hold until the ninth seal closes."), once each, declared by the room, not by name in `Hints`.

- [ ] **Step 1: Failing tests:** the beat plays headless from a save at the last door to the closing screen for every combination Review Focus 1 lists (generate the combinations; assert each conversation's lines by flags; no line contradicts a flag; none is silent or doubled); rows L1–L4; Review Focus 2 and 3 in the real room; a party of two after Gonzalo leaves; old-save fixtures (the last door; the old closing card; mid-vault; mid-prologue) loading and, for the last door, finishing; the Spanish playing the same story (flags equal); hints once.
- [ ] **Step 2: Fail; write, place, script, tune; pass.**
- [ ] **Step 3: Full suite; both builds; browser tests, with `e2e/last_lock.spec.js` playing the beat in both browsers at a person's pace (two of the four states) and the journey going from New game to the closing screen.**
- [ ] **Step 4: Play and look.** Frames of every moment (`build/shots/lock-play-*.png`) in English and the conversations in Spanish; the table of every line, English beside Spanish; the beat timed at a reading pace and a clicking pace (the spec asks eight to ten minutes for a first play: say what it is; do not pad); what a newcomer might not understand.
- [ ] **Step 5: Commit** — `feat: write the last lock's conversations`, `feat: stage Elena at the well`, `feat: stage Sancha's fight and the ninth seal`, `feat: stage the collapse and the Long Sleep`, `test:` for the rows and the browser specs.

---

### Task 5: The budget, the browser, the record

- [ ] **Step 1: Measure** build size; frame rate and drawn primitives in the room, the fight (Sancha, four Blood-Forged, the party, Elena) and the collapse, both browsers and Chromium throttled 4×; the Firefox start (New game, and Continue-at-once into the new room); the warm-up with seven rooms; the unit suite's time (keep it under 18 minutes: the new rows cheap, descents shared).
- [ ] **Step 2: Fix what broke the budget.**
- [ ] **Step 3: The owner's frames** in `e2e/look.spec.js`: the door opening, Elena at the well, the letter (both ways), Sancha's entrance, Gonzalo (both ways), the fight with the seal half lit, the collapse, the arch, the card, the closing screen.
- [ ] **Step 4: Append "Amendments made while building" and "Carried forward" to this plan; update `README.md` (the slice is complete: what it holds, start to end) and `CREDITS.md` only if something credited changed.**
- [ ] **Step 5: Commit** — `test:`, `fix:` as needed, `docs: record milestone 8`.

---

### After the last task: put it online

Once the final review's fixes are in and both suites are green, the controller runs `ops/deploy-fly.sh`, checks the live site (a new game still opens in the quarter; a save resting at the last door continues into the last lock and can be played to the closing screen), and reports with the frames and the English/Spanish table.

---

## Amendments made while building

Each ruling taken while the plan was built, and each deviation from it: what changed, and why.

- **The ninth seal lies at the ring's south**, not to the east or west: the view is about nine and a
  half metres wide, and only at the south does the seal sit mid-frame from the fight's ground. Elena
  kneels beside it to its north-west, so the camera sees the seal fill in front of her and her face.
- **The rooms' and the flags' rules.** A companion standing aside and a figure kept at her task are
  state in the save, put back when the room begins while its fight is woken and not won, so a fall or a
  reload neither sets Gonzalo fighting nor Elena following; those flags name their room and apply only
  there. A won fight records `<room>_won`, and a chapter script gets a hook to play again what follows
  the win, so the collapse survives a reload. Every door is refused while the clock fight is on, and
  the first lock's stair stays barred until the collapse has played: it never opens to the party.
- **A `past` line by place fires when any member of the party has passed its mark** with the leader
  within about six metres: a player who walks a companion ahead does not meet silence. It cost a rule
  change in every chapter script (the prologue, with Álvar alone, plays as before).
- **The camera leans toward a fight's named centre** while that fight is on, by up to three metres,
  never past the midpoint, so Doña Sancha and the party are both above the hint and the Rite bar. No
  other fight has a centre.
- **The seal's progress is shown by Elena too:** a slim bar with her name over her, in the fight marks'
  manner, and the line "The seal is almost shut." past three quarters of the clock, so a newcomer sees
  that the fight is to be held.
- **Doña Sancha's numbers,** set by the scripted players: 2,000 health, a meal only at a twentieth of
  it; a blow of 20 every 3 s wound up for 0.9 s with her feet planted; Iron Sinew ×1.6 for 6 s every 15 s;
  the Baleful Eye for 4 s every 12 s; the seal's clock 75 s; a feed worth 10 Blood (the Cave's). Three
  mechanics were added for her, each tested: a striker who plants her feet through her wind-up
  (`MeleeAttack.plants`: before it, she chased through her wind-up and the blow could not be stepped out
  of); a foe who is a meal only below a share of her health (`Unit.feed_below`: at half, a two-second
  feed felled her outright); and a room's own blow for a marker's enemy (`Room.spawn_blow`).
- **The Blood-Forged here are ordinary men,** mortal to a vampire's blade as the spec says: 40 health
  and a blow of 3, not the prologue's 1,500 and 7, which made them unkillable and no meal.
- **The party catches its breath as Sancha's talk begins:** whole in health, its Blood as it came. A
  straight-through descent met her with Zahra at a fifth of her health while a save resting at the door
  came whole.
- **The guard tires by 0.3 a fall here** (`Room.tiring_step`), from the first fall: a party of two that
  falls to her is through at the second fall, not only at the tiring floor. Nothing changes for a
  player who does not fall.
- **The plain clicker never wins a first try** against Sancha (0 of 10 in every state, both passes).
  Easing her blow changed nothing; the ruling stands: the hints teach and the guard tires, and he is
  through within three falls every time (within two in every run of L3 and L4). Flagged to the owner.
- **The words round:** the captive is answered in Zahra's count before the sergeant; the letter gives
  Malakor something to use ("finish your master's work below"); the Spanish terms and tenses follow the
  earlier chapters (`aljibe`, `candil`, `sótano`; the perfect for tonight); Gonzalo going up does not say
  the seal is shut; Zahra's reasons come after Álvar's "No."; the low last moment is something said
  ("Sancha's. Still warm."), and the high one opens in the Order's Latin ("In manus tuas, Domine.");
  Elena's farewells say she does not know what he is now; Gonzalo's standing aside is obedience ("I stand
  here."); Sancha uses the game's word ("the first he forged"); the card's Spanish title is "El largo
  sueño."; and the well's long talk moves among the stones.
- **Two clips were added from the already-credited CC0 animation library**: `kneel` (Elena at the
  seal) and `brace` (Álvar holding the arch, against its east jamb, Elena turned back in the conduit's
  mouth for their last words, the arch's stones falling behind them).
- **The staging:** the door opens from within on the voice's moment and the hall leads the party
  straight through; the first lock fades in; Sancha and her men wait in the stair's passage undrawn
  until her entrance; the win is seen before any fade; at "Novem. It is shut." the view is centred a
  metre south of the group, so all stand above the dialogue box.
- **Once her fight is won, what follows waits until those of hers withdrawing are gone,** and a walk
  out held up in view takes the figure away in a moment's dark: in the last browser runs Gonzalo,
  standing aside, met her men on the stair after her fall and was left at the way in.
- **Doña Sancha reads as the fight's centre from behind and above:** a broad band of her mantle's pale
  lining down her back and a pale hem as well as the collar, iron-grey hair under a bright circlet, a
  little taller; her portrait was rendered again and its test now finds her hair and her circlet. The
  ninth seal in the open casket is of the seals' own glowing stone. The recess where Gonzalo stands
  aside has its floor cut with its side, so he reads as stepped back into the dark.
- **The closing card is gone:** no room of the story rests now, so the resting card, its room
  properties, texts and tests went; saves from builds that rested at it load and go on.
- **The warm-up draws the first lock's dust and the pieces its scenes show later** (the cracked kerb
  stones, the open casket): played after the title, Firefox held a frame of about half a second at the
  collapse's first dust and second crack. Other hidden things stay hidden: drawing the hall's wheel
  glows held a Continue into the hall a second longer.
- **The unit suite runs five shards** dealt by measured weights, and the last lock's 552 combinations
  are read sixteen at a time; the balance file still runs alone, its rows unchanged (none can drop to
  five runs without its five seeds sitting on its bar).
- **History of the build.** Commits that were not green alone: fba75d7 (until 0acbb02) and bc34259
  (until 586f316) in Task 2; 1b928fe (until ebddf12) in Task 3; ca0377b (until 6fbbf22 and e3242f2) in
  Task 4; and 308dbfb, whose suite left one way-out test red until fdf05f9. None was rewritten. The
  beat's words, door, staging and collapse went in as one `feat:` (ca0377b), green only together.
- **The beat's length:** from the last door to the closing screen about five minutes at a reading pace
  with no fall (4.8–6.3 in the browser runs, with up to one fall), three to four at a clicking pace,
  against the design's eight to ten for a first play. It was not padded.
- **The budget, measured** (Task 5): the public build 66,315,545 bytes (63,807,905 at the live build's
  commit) of 80 MB. In the first lock, its fight and its collapse, at least 57 frames a second in
  Chromium, at four times CPU throttling too, and at least 59 in Firefox after the title's warm-up;
  at most 42,506 drawn primitives (the ceiling is 250,000). The Firefox start no slower: the title
  answers at 3.0–3.3 s; New game reaches the burning quarter at 12.5–12.9 s (12.7–13.0 before);
  Continue at once into the hall at 16.9–17.0 s (16.8–17.0 before), into the first lock at
  18.2–18.7 s, and on a save after the end the closing screen shows at 3.1–3.2 s, as the title answers. The
  seven rooms' warm-up ends at about 19.7 s, and the first lock entered after it holds no frame over
  51 ms.

- **The final fix wave** (after the whole-branch review, F1-F13):
  - A blow Doña Sancha has wound up is dropped when the fight is won, and when a figure is sent away or
    staged (`MeleeAttack.cancel()`): nobody falls after the seal has closed.
  - The party's fallen rise before anything that follows the win is said, so a companion felled at the
    win walks out by the conduit with the others.
  - Whether Sancha fell is kept (`sancha_fell`: dead at the win, or cut down as she withdraws, when she
    also bled), and the save after the end carries it.
  - A collapse that goes wrong is played again from the win's checkpoint at most twice in a session;
    then a plain ending (the dark, Álvar's last line by his Alma, what the collapse sets, the card); were
    that to go wrong too, the story ends without words. No chapter moment starts while a failed
    conversation's reload is due.
  - A stone may fall on a fallen body: only the standing are an error under a landing.
  - With the letter kept the two Blood-Forged who never come are not spawned (a spawn condition in the
    room's generator): unseen in the stair's passage, they held the stair after the win.
  - A third hint, once, while she winds a blow at one of the party, after the seal's: "Her raised blow
    can be stepped out of." A slow answerer (0.8 s to react, stepping out only for Álvar, Iron Sinew and
    feeding, as the browser's player plays) is recorded, unbarred, per state. At her 0.9 s wind-up he won
    L1 on a first try 2 and 0 times in 10; by the ruling her wind-up is now 1.1 s, where he wins it 8 and
    7 times (L2-L4: 0, through at the second or third try). The whole balance file, played alone at ten
    runs on both seed sets, held every bar.
  - How the answerer's fight ends is a bar per state by the file's rule (L1 9, L2 7, L3 9, L4 9 of 10),
    held under the row's replay.
  - Words: "Inmóvil" under any stilled figure; "la puerta del Tajo" where Elena means it; her line on the
    Blood-Forged says blades barely marked them (the party feeds on them); after a fall the first lock
    says "Doña Sancha's people are tiring."; a door refused in its clock fight says the room's words
    ("Not now. Elena is at the well."), not the vault's.
  - The closing screen says whether the ending is kept, and a copy of the state after the end is kept
    beside the save, so Begin again's new game does not destroy the ending's choices.
  - The unused `ChapterScript.room_begins_won()` is gone: the chapter's tick plays what follows a win.
  - The first lock is warmed next while the door's talk holds the world, and a room entered before its
    turn with pieces shown only later stays queued behind the game (warmed in the well's talk).
    Measured: Continue into the hall at once, the door's talk clicked through, the last lock played at a
    clicking pace: the longest frame from the well to the card 40 ms in Firefox, 21 ms in Chromium.
  - Measured after the wave: the unit suite 1,470 tests in 19.3 minutes; the browser tests 107 passed,
    6 skipped, none failed, the last lock's spec clean twice in both browsers; the public build
    66,322,873 bytes; Firefox's title answers at 3.1-3.3 s, New game reaches the street at 12.7 s,
    Continue into the hall at 16.8 s and into the first lock at 18.6 s.

## Carried forward

- **The plain clicker never wins a first try against Sancha:** 0 of 10 in every state, at 1.1 s as at
  0.9. He gets through by the tiring guard, within two falls with Gonzalo or without. The owner's call.
- **A decent newcomer's odds (the slow answerer, recorded in the balance file):** a first try won 8 and
  7 of 10 in L1, 0 in L2-L4, where he is through at the second (L2) or third (L3, L4) try, by her fall
  on the tired guard. The owner's call whether L2-L4 should be kinder still.
- **The beat runs about five minutes** at a reading pace, against the design's eight to ten.
- **Balance drift of about one run between measurements** (L2a's end by her fall 7 / 8 at 0.9 s, 9 / 8 at
  1.1 s; C2a, C3c, C3d each within a run of their records); the bars allow it.
- **"Forged" names both the Blood-Forged and the turned** ("the first he forged", "the friar he forged").
- **`LastLock` and `QuarterNight` each hide staged figures by their own code.**
- **Spanish tenses** of the last lock are for the owner's read.
- **Safari and touch** are untested.
- **What the full game must now honour:** Malakor alive, and told by Gonzalo "all of it" if Gonzalo
  obeyed and went back up the stair; Elena out by the conduit with the casket shut and the ninth seal
  set, Zahra with her, and Gonzalo with her if he chose; Doña Sancha felled (her blood on the stone) or
  withdrawn up the stair with her men when the seal closed; what is under the well unnamed ("Something
  the kings were right to lock."); Álvar under the stone, keeping his prayers (Alma 8 and over), her name
  (5 to 7) or the Blood (4 and under), and the city forgetting the door. The present-day half of the
  story, not yet written, inherits these obligations; what it can read of them is the state after the
  end, kept beside the save (`SaveStore.load_ending()`), with `sancha_fell`, `sancha_bled`,
  `gonzalo_went_up`, the Alma and every earlier answer.
- **The sergeant in his bay** is spoken of by Zahra but never met again: alive or drained, his fate
  after the collapse is unsaid.
- **The sergeant's drink is wasted on a party that arrives with full Blood;** Zahra (80) can fall to
  two bolts; an archer who first sees a target while the other is mid-cycle can land a bolt with the
  other's next one.
- **The look below:** the crossbow appears in the hand with the shot, not from the aim (the aim has no
  signal a figure hears); the sergeant's lamp still burns after "Drain him" (its light is baked); his
  head stays in the lamp's half-light; the crossbowman aims one-handed.
- **The look of the last lock:** the ninth seal in the open casket is about six pixels across at the
  game's camera; Sancha's lining band is broad and reads from far off as a pale cape with dark sides; at
  the default turn Gonzalo aside is drawn in the dark with no floor under him; the hall's wheel glows
  are not warmed (a first turn may hold a frame in Firefox: not measured).
- **Balance:** the rows are sensitive to what is loaded with a room: in this task's first run the
  doorway's C2a read 9 of 10 at seeds 1000–1009 against its recorded 10 (bar 7), with no change of
  mine; the doorway's rows move by a run either way. In the last suite L2a ended by her fall in 8 of 10
  at seeds 1000-1009 (recorded 7), and the same at Sancha's old height played alone: drift, its wins
  unchanged. The answerer wins every run in every state of the last lock (bars of 9 are blunt there).
- **Starts and frames in Firefox:** a page opened straight into the first lock (the tests' `at=`)
  links the fight's and the collapse's programs on first sight (no title warm-up); a fall's reload
  holds a frame of about half a second while the room loads again; Continue into the gallery or the
  Fragua still holds one frame of about 1.1 s; a fight in the way to the gate dipped once to 35 frames a
  second.
- **The prologue:** the night takes about 3.2 minutes at a reading pace; the descent about 4.7; with
  `boy_at_gate`, on the run answer Elena waits for the boy's line before she runs; told to run, she passes
  close by Álvar; the street reads twice its width at the default turn, the setts lighter than the house
  fronts, a black patch of ground at one turn of the way to the gate, the bearded Blood-Forged's eyes two
  pale dots close up; the boy among the dead and Malakor at the gate are hard to pick out.
- **The fights' reading:** feeds on the two sergeants decide each win in the vault, and the Fury is
  rare; in a crush, party and enemy bars differ by their frame and stem colour only; a plain clicker who
  clicks a foe he is feeding on breaks his own feed.
- **Systems:** a brain's stalled walk does not warn, so tests cannot see an enemy stuck against a wall;
  staged figures have no collision; an unrelated engine error during a long staging wait ends the
  conversation (a test's own error did so in this task); a game notice replacing a hint within 1.5 s of
  its showing counts the hint as seen; the probe's `foe_details` lists staged enemies too.
- **Words and texts:** the first hall's sealed lock still says "The last lock does not yield. Not yet."
  before the hall is cleared; the Alma changes silently at the boy's choice, and "Alma" is not explained
  before the Turning; the browser page's own failure messages are in English only.
- **Tests:** no test hides the page in a browser; `tests/units/test_separation.gd` has a wall-clock wait
  that failed once under shard load; with six shards a frame-timed conversation test failed, so the
  suite runs five. The unit suite takes about nineteen minutes (19.3 in the final fix wave), within
  about a minute of the twenty it is held to; the slow answerer's rows are played only when `FIGHT_SLOW`
  is set, to keep it so.
- **Sound** is the next milestone.
