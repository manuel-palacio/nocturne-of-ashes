# The Cave of Hercules — design

Design for beat 4 of the slice (`2026-11-15-vertical-slice-design.md`, "The slice, beat by beat"):
the descent from the first hall to the door of the last lock. Beat 5 (Elena, the lieutenant, the
collapse, the Long Sleep) is the milestone after. Items marked **(call)** were decided by the
designer's assistant; the owner approved the design on 2026-12-02, including the split from beat 5
and the wardens as the first enemy that is not a man.

## Intent

Today the game ends when the first hall (the vault) is cleared: a card, and nothing below. This
milestone gives the party somewhere to go. It should be the part of the slice where the three of
them feel like a party: Zahra and Gonzalo speak on the way, the fights ask for more than one
answer, and the Blood finally runs short, so that feeding and the Fury mean something. It ends at a
shut door with Elena's voice behind it.

## Goals

- From the cleared first hall a stair leads down. Two new rooms and the threshold of a third; ten
  to twelve minutes for a first play.
- Three fights, each asking something new: archers who must be reached, a narrow place where the
  party's order matters, and a fight with the Blood already low.
- The Blood becomes scarce below: fewer to feed on, and a choice about one of them.
- One lock puzzle that cannot strand anyone.
- Zahra and Gonzalo each have a moment: who they are, and what they think of what Álvar did in
  the Fragua and at the gate.
- Elena is felt before she is seen: what she left on her way down.
- Everything in English and Spanish; old saves continue; nothing here can strand a player.

## Non-goals

- Elena in person, the lieutenant, the collapse (the next milestone).
- New Rites for Álvar; inventory or loot.
- Sound.

## Anti-goals

- A puzzle that stops play: no pixel hunt, no answer that must be looked up.
- Fights that are the vault again with different numbers.
- Companions who talk over a fight, or lines that repeat.

## The beat, as played **(call throughout)**

**The stair.** The first hall cleared, the west door that today ends the game opens on a stair.
Gonzalo: he has been this far once, and no further. A checkpoint.

**1. The flooded gallery.** A Roman cistern gallery, knee-deep in black water along one side, a
dry walk along the other, broken by two collapsed arches. Crusaders came this way hunting the
treasure the legend promises.
- **The archers.** Two crossbowmen on the far side of a flooded stretch, three men-at-arms on the
  walk. A new enemy kind: the crossbowman stands off, shoots slowly and hard, and breaks when
  reached. Wading is slow. The Baleful Eye on an archer, or a companion sent round, is the answer;
  charging down the walk is the costly one.
- **Elena's candle.** Past the fight, a niche with a candle burned to a stub, wax still soft, and a
  line scratched in the wall in three scripts. Zahra reads the Arabic, Álvar the Latin; the Hebrew
  none of them can. What it says: the order of the kings. (This is the puzzle's key, found by
  walking past it; it cannot be missed, because the conversation starts on its own.)
- **The wounded sergeant.** A crusader sergeant with a crushed leg, alone, his men gone on. The
  party's Blood is low by now. Three answers: feed and leave him living (Alma holds, a little
  Blood), drain him (full Blood, Alma down), or leave him and go thirsty (Alma up; the next fight
  is harder for it). Zahra has a line for each.

**2. The hall of the locks.** A round Roman chamber: the door of the last lock at the far side,
hung with the locks of every king who held Toledo; three of them are wheels a hand can turn.
- **The narrow fight.** The sergeant's men are here, at the mouth of the hall, with a captain: five
  in a doorway. Whoever stands in front holds it; Gonzalo is built for that.
- **The three wheels.** The Goth's, the Moor's, the Castilian's. Turned in the order of the kings
  (the wall's line), the bars draw back. A wrong order costs the one who turned it some Blood (the
  lock bites) and resets; after two wrong turns Zahra works it out aloud. It can always be done.
- **The third fight.** Opening the wheels wakes what was set to guard them: not men. Four of the
  locks' own wardens, slow and hard to hurt, that fall quickly to a fed Álvar's Iron Sinew: the
  fight the scarce Blood was for. **(call, approved: one more new kind.)**
- **Gonzalo's moment.** Before the door he says what he is here for: Malakor told him, alone, to
  see that nobody but Malakor's own reaches what the locks hold. He says it to Álvar's face. One
  answer now, remembered at the last lock: "Then you will have to choose too." / "Do as you were
  told."

**The door.** The last bar draws. From behind the door, a voice counting in Latin, and stopping.
Elena: "Álvar?" Dark. The closing card moves here: "The last lock is not yet built."

## What the player decides, and what it changes

| choice | now | later |
|---|---|---|
| the wounded sergeant | Blood and Alma for the fights below | Zahra's regard; a line at the last lock |
| the answer to Gonzalo | nothing | whose side Gonzalo takes when Álvar chooses Elena |

Choices already made pay a first instalment here: Zahra speaks of the boy (spared, sent, or cut
down) and of the captive; Gonzalo of the letter (handed over, or "burned").

## Constraints

- The browser budget holds (under 80 MB, 30 frames a second at least, no new shader kinds, the
  Firefox start no slower); the rooms are built from the stone kit with a few new pieces (water,
  a cistern arch, the lock wheels, the door).
- Saves from every published build keep loading; a save at the old closing card continues to the
  stair.
- Every text in English and Spanish, with the coverage test passing.
- A careful player wins each fight most of the time; a plain clicker can lose and then meets a
  guard that tires, as in the vault. Measured by scripted players kept as tests.
- A fall restarts the room; the puzzle and the choices are not asked twice.

## Approaches

1. **Two rooms and a threshold, three fights, one puzzle (chosen).** The size of the prologue, in
   the machinery the prologue built.
2. **One long gallery with five fights.** Simpler to build, but it is the vault again, longer.
3. **The whole of beats 4 and 5 at once.** The slice would be complete sooner, but the last lock
   is the story's turn and deserves its own review; and a milestone twice this size is where the
   last one's reviews found most of their defects.

## What it needs

- Two rooms and the stair; new kit pieces; baked light, with water that reflects cheaply.
- The crossbowman (an enemy that keeps its distance, a bolt that can be seen coming) and the
  warden; both from the existing figure tools.
- Wading (slow movement in marked water), for the party and for enemies.
- The three wheels: an interactable with an order, and a penalty.
- About sixty lines and seven answers, English and Spanish; companion lines triggered by place.
- Two or three hints (archers; holding a doorway; the Blood running low).
- The closing card moved; the first hall's end rewritten to lead on.

## Left to the builder

- The rooms' exact shape; the numbers of every fight, set by the scripted players.
- The inscription's wording and the wheels' look.
- The lines, within what each character is; the assistant reads them all, the owner the Spanish.

## Done when

A player who has cleared the first hall can go down, win three different fights, read the wall,
make the choice about the sergeant, open the wheels, hear Gonzalo, and reach the door and Elena's
voice, without outside help, in either language; and an old save continues.
