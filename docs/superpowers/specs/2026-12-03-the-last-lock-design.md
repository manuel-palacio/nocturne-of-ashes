# The last lock — design

Design for beat 5 of the slice (`2026-11-15-vertical-slice-design.md`, "The slice, beat by beat"):
the last door opens; Elena; the choice; Malakor's lieutenant; the collapse; the Long Sleep. It ends
the slice. Items marked **(call)** were decided by the designer's assistant; the owner approved the
design on 2026-12-03, including: what the locks hold stays unnamed; Gonzalo may stand out of the
last fight; this is the end of the slice, with sound as the milestone after.

## Intent

Everything the player chose comes due in one room. Elena, whom the player walked to a gate and lost,
is met again as what Álvar has become. He chooses her over the one who made him, and pays for it
with the only thing he has left to give. The slice ends on a card, not a cliff: the story of this
century is over, and it is plain that another begins.

## Goals

- The last door opens from within. One new room; eight to ten minutes for a first play.
- Elena in person: a conversation in which the prologue's and the Fragua's choices are answered
  (run or stay; the boy; the letter; the captive and the sergeant through Zahra).
- The turn: Álvar sides with Elena against Malakor. Fixed; who stands with him is not.
- One fight unlike the others: a named enemy with Rites of her own, and a clock that is on the
  party's side (Elena closing the last seal).
- An ending: the collapse, Álvar buried, a last moment that differs by Alma, the card "The Long
  Sleep", and a closing screen that says the slice is complete.
- Everything in English and Spanish; old saves continue; nothing here can strand a player.

## Non-goals

- Malakor in the fight (he must survive for the full game). What the locks hold, shown or named.
- New rooms beyond the one; new Rites for the party; loot.
- The present-day half of the story. Sound.

## Anti-goals

- An escort that frustrates: Elena cannot be attacked, targeted or lost.
- A boss that is a bag of health: she must be read (what she is about to do) and answered.
- A choice of sides for the player at the end: the slice's turn is Álvar's, and it is one way.
- An ending that scolds: no line tells the player which earlier answers were right.

## The beat, as played **(call throughout)**

**The door.** A save at the last door (where the game rests today) continues with the last bar
drawing from inside. Elena opens it. She thought him dead at the gate; she sees what he is.

**1. The well of the first lock.** A round vault older than the hall: a well shaft at its middle,
ringed by nine seal-stones, eight of them closed and one open; the mouth of an old conduit in the
far wall (the way she came, from the School's cellar: why the door was barred from the party's
side); the lead casket open on the well's kerb. In it, the ninth seal.
- **Elena.** What she was counting: seals. What the Hebrew line on the wall said: she scratched it
  an hour ago, for whoever of the School came after her ("Nine. I have closed eight."). What is
  under the well: she will not name it, and nothing in this slice does. "Something the kings were
  right to lock."
- **What he did, answered.** Told to run, or to stay behind him, at the gate: her first words
  differ. The boy sent to the gate shut it behind her: she speaks of him. The boy cut down: Zahra
  says it, not Álvar. The sergeant left living by his lamp, or drained: one line from Zahra, and
  Elena hears it.
- **The letter.** Kept: he gives it to her at last; she reads it; it is his prior's, and it asks
  her to trust the man who carries it. Handed to Malakor: she asks for it, and he has to say where
  it went; and Malakor, who read it, knew where she would go.
- **The turn.** Malakor's lieutenant comes down the stair for the casket: Doña Sancha, the first
  he forged. (If the letter was handed over she is already at the door as the talk ends, with two
  more of the Blood-Forged; if it was kept she comes later and with fewer.) She gives Álvar his
  maker's order. He refuses it.
- **Gonzalo keeps his word.** Told "Then you will have to choose too": he chooses, and turns his
  hammer on Sancha. Told "Do as you were told": he lowers the hammer, stands out of the fight, and
  after it walks back up the stair to Malakor. One line either way.
- **Zahra** stays. Her reason is hers, and differs by what she has watched Álvar do.

**2. The ninth seal.** Elena kneels at the open seal and begins. The party holds the vault.
- Sancha: fast, with Rites of her own (she stills one of the party with her eye; she strengthens
  her own blows, shown as Álvar's Iron Sinew is shown), and a heavy blow that is seen coming. The
  Blood-Forged with her are the ambush's two, mortal now to a vampire's blade.
- The clock: the seal closes in about ninety seconds, shown as the ninth stone's glow filling. The
  fight is won when the seal closes or when Sancha falls, whichever comes first; it is lost only if
  Álvar falls (a fall restarts the fight, with a guard that tires). Elena is inside the ring of
  stones, where nothing reaches.
- Without Gonzalo the fight is harder and still winnable; the scripted players prove both.

**3. The collapse.** The ninth seal closes. The well's kerb cracks; the vault begins to come down.
Elena, the casket shut, goes by the conduit; Zahra, and Gonzalo if he fought beside them, after
her. The arch over the conduit's mouth is failing: Álvar holds it. One exchange with Elena through
the falling dust. Then the dark.
- **His last moment, by Alma.** High (8 and over): he prays, and the words are still his. Middling:
  he says her name. Low (4 and under): Sancha's blood is on the stone beside him, and he drinks.
  One line each; no judgement.

**The card.** "The Long Sleep." Under it, a line for what the player carried out of this century
(Alma, and who went out by the conduit). Then the closing screen: the slice is complete; a new
game can be begun; the save remains, resting after the end.

## What the player decided earlier, and where it lands

| earlier choice | here |
|---|---|
| "Run" / "Stay behind me" at the gate | Elena's first words |
| the boy | who shut the gate; or Zahra's line |
| the letter | given and read; or Sancha early and in strength |
| the captive; the sergeant | Zahra's reason for staying; one line Elena hears |
| Gonzalo told to choose, or to obey | he fights beside Álvar; or stands out and leaves |
| Alma | Álvar's last moment; the card's line |

## Constraints

- The browser budget holds (under 80 MB; at least 30 frames a second in both browsers; no more than
  250,000 drawn primitives in a frame; no new shader kinds; the Firefox start no slower).
- Saves from every published build keep loading; a save at the last door continues into this beat;
  a save from after the end rests there and can begin again.
- Every text in English and Spanish, with the coverage tests passing.
- The fight is measured by scripted players kept as tests, with and without Gonzalo, with the letter
  kept and handed over: the player who answers Sancha (who moves out of her heavy blow, breaks her
  eye's hold by striking her, spends Blood when her blows are strengthened) wins most of the time;
  the plain clicker gets through within three falls.
- Nobody gets stuck: every conversation can be reached and finished from any save; the collapse
  cannot be failed.

## Approaches

1. **One room, one talk, one fight against a clock, a staged ending (chosen).** It spends its work
   on the meeting and the ending, which are what the slice has promised since the first card.
2. **A flight up through collapsing rooms.** More spectacle, but it needs the old rooms rebuilt as
   ruins and an escape sequence the game has no systems for; and Álvar must not get out.
3. **A fight with Malakor himself.** The obvious climax, and wrong: he must live, so the fight
   could not be won, and the prologue already used the fight that cannot be won.

## What it needs

- One room from the kit with new pieces (the well, nine seal-stones that glow as they close, the
  conduit's mouth, a failing arch, falling stone), and the last door opening.
- Doña Sancha: a head, a dress, a portrait; a brain that uses two Rites and a heavy blow.
- A fight with a clock, a progress shown in the world, and an inviolable place for Elena.
- A companion who can stand out of a fight and leave; a companion who leaves at the end.
- The collapse: a staged sequence (shake, dust, stone, dark) from existing means.
- The ending: the card, its line by state, the closing screen, the save "after the end".
- About seventy lines and no new choices but the ones already made, English and Spanish.

## Left to the builder

- The room's shape; every number of the fight, set by the scripted players.
- The lines, within what each character is; the assistant reads them all, the owner the Spanish.
- How the collapse is shown, within "seen from the game's camera, with what exists".

## Done when

A player can go from the last door to the card "The Long Sleep" in either language without outside
help, having met Elena, heard their own choices answered, held the vault with whoever stood with
them, and understood that Álvar chose and what it cost; an old save continues; and the closing
screen says plainly that the slice is whole.
