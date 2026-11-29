# Milestone 6: The Burning Quarter Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A new game begins on the night of the story: a mortal Álvar fights through a burning street, meets Elena, walks her to the Tagus gate, and falls to Malakor; then the Fragua's waking, as today.

**Architecture:** Two new rooms built from the stone kit like the two that exist; a small scene runner made of a few more calls a conversation can make into the game (walk someone, wait, fade, show a card, end a fight); a mortal mode of the same Álvar; Elena as a dressed figure that follows the leader and is never fought. Old saves continue where they were and never see the prologue.

**Tech Stack:** Godot 4.7.2, GDScript, GUT, Playwright, Blender 5.3 (kit, heads, garments), Dialogue Manager 4.2.0, gettext catalogues.

**Spec:** `docs/superpowers/specs/2026-11-29-the-burning-quarter-design.md` (approved by the owner 2026-11-29); the game's design is `docs/superpowers/specs/2026-11-15-vertical-slice-design.md`.

**Builds on:** the "Carried forward" sections of `docs/superpowers/plans/2026-11-28-milestone-5c-a-fight-you-can-read.md` and `2026-11-24-milestone-5b-a-fight-that-matters.md`.

## Global Constraints

- Godot **4.7**, GDScript only, `gl_compatibility`, web export. Typed GDScript, tabs, one class per file with `class_name`.
- No name, term, text, sound or image from *Vampire: The Masquerade – Redemption* or the World of Darkness. The game's terms: the Turning, the Blood, Rites, Alma, the Silence, the Fragua, the Sangre (Spanish: la Estirpe), the Fury, the Blood-Forged.
- **The night is not spectacle.** No dead townsfolk as set dressing, no violence against civilians on screen. The quarter is shown by fire, shut doors, what Álvar does and what Elena carries.
- Nothing downloaded is added; no paid assets; no image-generator art. Tools are deterministic and pinned.
- **Nobody gets stuck.** Every checkpoint can be won from; a fall restarts the room; the ambush cannot be failed. A plain clicker wins each real fight of the prologue at least nine times in ten.
- Saves from the published build keep loading and continue where they were; the save `VERSION` stays 1 with new optional fields.
- Every player-readable text is in English and Spanish; the translation coverage test and the font coverage test pass. Conversations get stable ids by the dialogue add-on's tooling; Spanish goes in `assets/i18n/es-dialogue.po`.
- The browser budget: build under 80 MB; the browser tests' frame-rate assertions pass (aim 60); no new shader kind; a room under 150,000 drawn triangles with at most six real-time lights of which two cast shadows; a character under 15,000 triangles; the Firefox start no slower than now (about 13 s of a 15 s bar).
- Visuals read, never write. Holding the world never uses `SceneTree.paused`. Nothing takes keyboard focus.
- Commits: Conventional Commits with the types feat, fix, test, docs, refactor, chore, ci only; subject 72 characters or fewer; one logical change each; authored as `Manuel <emanuel.palacio@gmail.com>`; ending with `Co-Authored-By: Claude <noreply@anthropic.com>`. No absolute paths, hostnames or machine details in any file or message. Never `--no-verify`.
- Every task that changes what is on screen ends with frames under `build/shots/` that the implementer opens and describes plainly; every task ends with `ops/test.sh` passing in full.

## Review Focus

1. **A newcomer gets through with no outside help:** from the title to the Fragua's waking, clicking as a person who has never played, in four to six minutes, never unsure what to do next for more than a few seconds.
2. **The ambush reads as a scene, not a failure:** no fall prompt, no restart, no way to "lose it wrong" (dying early to a looter beside the gate, running away from the gate, leaving by the street's far end, reloading mid-scene, the page hidden mid-scene), and no way to win it.
3. **Elena never spoils a fight or a walk:** she keeps up, never blocks a doorway or the leader, never stands in the melee, is never targeted, hit, fed on or selected, and is always there when the conversation at the gate starts.
4. **Mortal means mortal:** nothing of the Blood shows or works before the Turning (bars, Rite keys, feed marks, hints about Rites or feeding, the Fury), and everything works after it.
5. **Old and new saves:** a save from before this milestone continues where it was; a reload at any moment of the prologue returns to a state that can be finished; a second New game can begin in the Fragua once the prologue has been finished.

---

### Task 1: A night that can be staged

The parts of the game the prologue needs, built and tested with small test rooms, before any street exists.

**Files (expected):** `src/story/scene_runner.gd` (new) or more calls on the existing story hooks, `src/ui/story_card.gd` + scene (new; the closing card's pattern), `src/main.gd`, `src/core/game_state.gd`, `src/core/page_boot.gd`, `src/party/party.gd`, `src/units/unit.gd` / `fury.gd` / `feeder.gd` only for the mortal gate, `src/ui/hud.gd`, `src/ui/party_member_panel.gd`, `src/ui/title_screen.gd`, `src/rooms/encounter.gd`, `src/units/follower.gd` (new) or the companions' brain reused, `assets/i18n/es.po`, tests under `tests/story/` and `tests/ui/`.

**Interfaces (produced; later tasks rely on these names being recorded in the report):**
- **Calls a conversation can make** (as `join`, `learn` and `set_flag` are made today): walk a named figure to a named marker and wait for arrival; wait a time; fade the screen out and in; show a card (title, body) and wait for it to be dismissed; start a fight with named enemies; end the scene (hand control back). Each is safe if the conversation is interrupted (reload, error recovery): the world is never left faded, held or half-moved.
- **A card:** full-screen text on dark, Enter/Space/click to go on, a short delay before it answers (as the closing card), translated, holds the world.
- **Mortal mode:** a state of the game (`GameState`, saved) in which the leader has no Blood: the Blood bar and the Rite bar are hidden, Rite keys do nothing, no feed marks or feeding, no Fury, no hints about any of them; `turn()` ends it (Blood set to the waking value, Rites as the story grants them).
- **A scripted fight:** an encounter flagged as unwinnable ends by rule (the leader's health under a tenth, or a time limit) by calling into the scene, with no fall prompt and no checkpoint reload; enemies in it cannot be killed (their health does not drop below a floor).
- **A follower:** a figure that follows the leader like a companion (same spacing rules), holds back from a fight (stays at least 5 m from the nearest enemy, behind the leader), is never a target, cannot be selected, hit, fed on or pushed into a fight, catches up or is brought to the leader when a conversation needs her, and passes through doors with the party.
- **Where a new game starts:** the story has an ordered list of chapters (the burning quarter, the Fragua); a new game starts at the first; `GameState` records the chapter; once the prologue has been finished on this browser (a small record beside the save), the title's New game offers both beginnings. Until Task 4 fills the prologue, the first chapter is a stub that hands straight over to the Fragua, so the game plays as it does today.
- **Alma on waking** comes from the state, not a constant.

- [ ] **Step 1: Write the failing tests** for each interface above in test rooms (fixtures under `tests/fixtures/`): each call does what it says and is safe when interrupted at any point (reload mid-walk, mid-fade, mid-card: the next start is clean); the card holds the world, waits out its delay, is translated; in mortal mode nothing of the Blood shows or acts, and after `turn()` everything does; the scripted fight cannot be won or lost, ends by health and by time, shows no fall prompt, leaves no dead; the follower keeps within 2–4 m when walking, at least 5 m from enemies in a fight, is never targeted (a brain test: with only her in reach, enemies go for the leader), is not selectable by click, Tab or panel, shows no health bar or label except her name on hover, and is at the leader's side within 3 s when called; a published-build save (fixtures of three: mid-Fragua, vault uncleared, vault cleared) loads to where it was; New game starts at the first chapter; the two-beginnings choice appears only after the record exists.
- [ ] **Step 2: Run them; they fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Full suite; browser tests (the game must play exactly as before: the stub chapter is invisible).**
- [ ] **Step 5: Commit** — one `feat:` per interface, `test:` for fixtures.

---

### Task 2: Two streets

**Files (expected):** `tools/blender/kit.py`, `assets/kit/*`, `resources/materials/*` if a street floor needs its own, `scenes/rooms/quarter_street.tscn`, `scenes/rooms/gate_way.tscn`, baked light for both (`ops/bake-light.sh`), `tests/visual/test_quarter_look.gd`, `tests/visual/test_kit.gd`.

**The rooms.** Both are streets at night, open above, lit by fire: walls of house fronts on both long sides, built from kit pieces as the cellar rooms are, with the camera cut hiding the near side.
- **The quarter street** (about 30 m × 10 m, one turn): a start at one end; a house door being forced (the first looter's place); a corner; a small square with a well and a burning cart (the two looters, the boy, the wounded man-at-arms by the well); the School's side door at the far end (a `Door`).
- **The gate way** (about 34 m × 10 m, sloping is not needed: flat): the School's door behind; two widenings for the two fights; the river wall across the far end with the Tagus gate in it, open, dark beyond (a marker for where Elena leaves; a `Door` only for the scene).
- New kit pieces in the tool's style, each under 2,000 triangles: a house front with a door and a shuttered window (two variants), a street floor tile, a well, a cart (whole) with an ember material for the burning, the School's door frame, a wall-top/eave piece so walls end cleanly against the night, the river wall, the gate arch with open leaves.
- Markers as the other rooms have them (entries, companion and follower places, enemy spawns, scene marks named for Task 4: `Mark_Looter1`, `Mark_Pair`, `Mark_Boy`, `Mark_Well`, `Mark_SchoolDoor`, `Mark_Fight1`, `Mark_Fight2`, `Mark_Gate`, `Mark_Ambush1..3`, `Mark_ElenaLeaves`), a baked navmesh (agent radius 0.4, 0.2 m cells), a `floor_rect` for the camera, at most six lights (the cart and one or two house fires cast the shadows).

- [ ] **Step 1: Write the failing tests** (as `tests/visual/test_vault_look.gd` does for the vault): kit pieces only; every marker on the navmesh; a unit-sized capsule walks from the start to the far door of each room and cannot leave the street; light and triangle limits; a click on open cobbles orders a move there; the camera's focus stays inside each room at all four turns; nothing in either room shows a body or a person (the rooms are empty of figures; Task 4 places the cast).
- [ ] **Step 2: Fail; build the pieces and the rooms; bake; pass.**
- [ ] **Step 3: Look at it.** Frames of each room from its start, middle and end and at a 90° turn (`build/shots/street-*.png`, `gateway-*.png`), with Álvar standing in each for scale. Say whether it reads as a narrow burning street of a medieval quarter at night from the game's camera, what the fire lights and what it leaves dark, and what looks wrong.
- [ ] **Step 4: Measure** the build size and, in the browser, the frame rate standing in each room (a scratch page parameter or the probe's `at=` aid may place the party; say how).
- [ ] **Step 5: Commit** — `feat: add the street pieces to the stone kit`, `feat: build the quarter's street`, `feat: build the way to the Tagus gate`, `feat: bake the streets' light`

---

### Task 3: The cast of the night

**Files (expected):** `tools/blender/heads.py`, `tools/blender/garments.py`, `tools/blender/gear.py`, `tools/make_character.py` (palettes), `assets/gear/*`, `resources/gear/*`, `resources/dress/elena.tres`, `blood_forged.tres`, `boy.tres`, `man_at_arms.tres`, `tools/render_portraits.gd`, `assets/portraits/*`, `src/ui/portraits.gd`, `tests/visual/test_faces_and_clothes.gd`, `tests/ui/test_portraits_and_theme.gd`.

- **Elena:** a head of her own (a woman of about thirty, strong brows, a long straight nose, a mouth set; hair covered) and a dress: a dark wool gown, a white toca round head and neck, a satchel on a strap, and the lead casket held in both hands (a held piece; she never puts it down). A portrait. She must be told at a glance from Zahra (veil, teal) at the game's camera and at 64 px.
- **The Blood-Forged (two):** existing head and garment pieces under a new dark palette (blackened mail, dark red surcoat without a cross), bare-headed or in a plain cap so they do not read as crusaders; no portraits.
- **The boy:** a crusader's dress at a smaller height (1.55 m), surcoat too long, no helmet, a young head (the smith's or captive's proportions made younger, clean-shaven); a portrait.
- **The man-at-arms of the city:** a tunic and a kettle hat or bare head, the city's colours (not a cross); seated pose uses the existing `sit` clip; a portrait.
- **Mortal Álvar** wears what he wears; nothing new.
- Every new piece under its triangle cap; every dressed figure under 15,000; no new material kind; tools deterministic (second run byte-identical).

- [ ] **Step 1: Write the failing tests:** each new dress has a head and covers the body (the existing rules apply to it); triangle caps; the seam and material tests include the new dresses; a portrait exists for Elena, the boy and the man-at-arms at 256 px with a face in frame (the existing face test), and each differs from every other portrait; the speaker table maps "Elena", "The boy", "The man-at-arms" (untranslated keys) to theirs.
- [ ] **Step 2: Fail; build; pass.**
- [ ] **Step 3: Look at it.** A line-up of the four new figures beside Álvar and Zahra, front and back (`build/shots/cast-lineup.png`), each in the bent clips (`cast-<name>-clips.png`), the portraits sheet at 256 and 64 px, and Elena beside Zahra at the game's camera in the dark (`cast-game.png`). Say who could be confused with whom.
- [ ] **Step 4: Commit** — `feat: give Elena a face, a gown and the casket`, `feat: dress the Blood-Forged, the boy and the man-at-arms`, `feat: render the night's portraits`

---

### Task 4: The night itself

**Files (expected):** `dialogue/quarter.dialogue` (new), `assets/i18n/es-dialogue.po`, `assets/i18n/es.po`, `scenes/rooms/quarter_street.tscn` and `gate_way.tscn` (the cast placed), `src/story/` (the chapter's script), `src/ui/hints.gd` (three hints), `dialogue/haven.dialogue` (the waking trimmed), `tests/story/test_quarter.gd` (new), `tests/story/test_fight_balance.gd` (mortal rows), `tests/dialogue/test_conversations_es.gd`, `e2e/journey.spec.js`, `e2e/quarter.spec.js` (new).

**The night, as the spec's "The two beats, as played" gives it,** with these fixed points:
- The opening card and the Turning's card: the spec's texts (the builder may adjust a word for rhythm; Spanish as a Spaniard would write it).
- Fights: one looter; then two; (the meeting); two; three; the ambush. Looters are crusaders with numbers of their own for a mortal Álvar (he has no Iron Sinew and no feeding): set them with the scripted spam clicker so that it clears each real fight at least 9 times in 10 over two ten-run passes and ends the hardest (three looters) between a third and two thirds of his health; record the rows in the balance file by its own rules.
- Hints, once each, in the hints' band: on the first enemy, "Click the ground to walk. Click a foe to strike."; before the pair, "Space pauses: look, give an order, let it run."; if his health falls under a half, "Step back from a fight to catch your breath." only if stepping back does something (a mortal recovers slowly out of a fight: 2 health a second after 4 s unhurt; build that small rule, mortal only) — otherwise leave the third hint out. The vault's pause hint does not repeat for a player who saw the street's.
- The boy's three answers set Alma on waking to 8 (let him run), 8 and the flag `boy_at_gate` (send him to the gate), or 6 (cut him down). Cutting him down is an order the player gives by the answer; the blow is not shown as a kill animation on a kneeling child: he flees a step, falls out of the light, and the line is Álvar's.
- The man-at-arms is optional; talking to him sets nothing.
- The meeting: Elena, the manuscripts, the casket, the letter she will not read; about twelve lines.
- On the way: her two unprompted lines each come when the party passes a mark with no enemy near, as a short conversation that does not stop the walk for more than its lines.
- The gate: Malakor, the one answer ("Run. I will hold them." / "Stay behind me." → the flag `told_elena_to_run` set or not), the scripted fight, the scene (Álvar to his knees: the `stagger` or `death` clip held; Elena to `Mark_ElenaLeaves` and gone; if `boy_at_gate`, the boy pulls a gate leaf shut after her; Malakor's two lines), the fade, the card, the Fragua.
- The Fragua's waking: remove the lines that retell the gate; keep the Turning, the Blood-Forged, the first Rite. Its tests follow.
- Checkpoints: at the start of each room and after the meeting. A fall in a real fight restarts the room (the fall prompt as it is). Nothing can be reloaded into the middle of the ambush: a reload during it returns to the gate conversation's start.
- The chapter's end records that the prologue was finished (for the title's two beginnings).

- [ ] **Step 1: Write the failing tests:** the chapter plays headless from New game to the Fragua for each of the boy's three answers and both gate answers (Alma and flags as the table says; the save at the Fragua is otherwise what a new game's was before, so every later test still holds); each fight's row in the balance file; mortal mode holds through the whole chapter and ends at the Turning; Elena's rules hold through both rooms (never within 4 m of a living enemy while a fight is on, never targeted, at the gate when its conversation starts) across ten scripted walks with varied clicks; the ambush cannot be won in 60 s of trying, cannot be lost early, shows no fall prompt, ends by health and by time, and a reload at five points inside it returns to the gate conversation; a fall in each real fight restarts its room; the hints show once and in order; every line and choice has Spanish and reads the same story (flags equal) in both languages; a published-build save still loads to where it was.
- [ ] **Step 2: Fail; write, place, script, tune; pass.**
- [ ] **Step 3: Full suite; both builds; browser tests, with `e2e/quarter.spec.js` playing the chapter in both browsers at a person's pace (real fights, no test aids that make them easier) and `e2e/journey.spec.js` starting from the prologue.**
- [ ] **Step 4: Play and look.** Frames of every moment the spec lists (`build/shots/night-*.png`), in English, and the conversations' frames in Spanish. A table of every line, English beside Spanish. Time a first play at a reading pace and at a clicking pace. Say what a newcomer might not understand.
- [ ] **Step 5: Commit** — `feat: write the burning quarter's conversations`, `feat: stage the street, the meeting and the way to the gate`, `feat: stage the ambush and the Turning`, `feat: wake in the Fragua with the Alma the night left`, `test:` for the balance rows and the browser specs.

---

### Task 5: The budget, the browser, the record

- [ ] **Step 1: Measure** build size, frame rate in each new room and in the ambush, the Firefox start (title drawn, title answers, New game at once → first card, and → control of Álvar in the street) against the figures before this milestone. The shader warm-up behind the title now has four rooms: only the street must be ready first; warm the others after it, and confirm nothing compiles on first sight in either street.
- [ ] **Step 2: Fix what broke the budget.**
- [ ] **Step 3: The owner's frames:** add the night's moments to `e2e/look.spec.js` (the card, the first looter, the boy, the meeting, on the way, the gate, the ambush, the Turning's card).
- [ ] **Step 4: Append "Amendments made while building" and "Carried forward" to this plan; update `README.md` (how the game opens, the chapters, the two beginnings) and `CREDITS.md` only if something credited changed.**
- [ ] **Step 5: Commit** — `test:`, `fix:` as needed, `docs: record milestone 6`

---

### After the last task: put it online

Once the final review's fixes are in and the suites are green, the controller runs `ops/deploy-fly.sh`, checks the live site (a new game opens on the card and the street; an old save continues), and reports with the frames and the English/Spanish table.
