# The burning quarter and the escort — design

Design for the first two beats of the slice (`2026-11-15-vertical-slice-design.md`, "The slice, beat
by beat", 1 and 2), which come before everything that exists today. Items marked **(call)** were
decided by the designer's assistant and are open to correction.

## Intent

Let the player live the night the story is about. Today the game opens with Malakor telling Álvar
what happened to him, and the person the whole story turns on, Elena, is never seen. After this, a
new game starts in a burning street with a sword in a mortal hand; the player meets Elena, walks her
to the gate, and loses. The Fragua's waking then lands as a consequence, not as a briefing, and the
letter Malakor later asks for is something the player carried.

It also teaches the game from nothing: one enemy, then two, with no Blood and no Rites, before the
vault asks for everything at once.

## Goals

- A new game begins in the burning quarter. From the first click to the Fragua's waking takes four
  to six minutes.
- The player meets Elena in a conversation and walks her through the streets to the Tagus gate.
- Moving, attacking and pausing are taught by doing, against one looter and then two, as a mortal:
  no Blood, no Rites, no feeding, no Fury.
- One choice with a cost before the Turning, so the Alma the player wakes with is theirs.
- The ambush at the gate cannot be won, and the game makes that plain: it is a scene, not a failure.
- Everything is in English and Spanish, and nothing here can strand a player.

## Non-goals

- Elena as a party member, or anything that can kill her: nobody attacks her in these beats.
- A crowd, fleeing townsfolk with their own behaviour, horses, or a city to wander.
- New Rites, new enemy kinds, loot.
- Changing the Fragua or the vault, beyond the first lines of the waking where they would repeat
  what the player has just seen.
- Sound.

## Anti-goals

- An escort that frustrates: waiting for a slow follower, losing because she wandered into a fight.
- A first fight a newcomer can lose by clicking plainly.
- A long unskippable opening on a second New game.
- Depicting the attack on the Jewish quarter as spectacle. The night is shown by what Álvar does
  and what Elena carries; the dead are not set dressing.

## The two beats, as played **(call throughout)**

**A card.** "Toledo. June 1212." / "Crusaders from beyond the mountains, come to ride south
with the king, have turned on the city's Jewish quarter. A knight-friar of Calatrava goes in against
them, carrying a letter for a translator of the School." Enter or click. (Corrected for history from
an earlier text that blamed the whole army: in 1212 the attackers were the crusaders from beyond the
Pyrenees, and Toledo's knights defended the quarter. "June", not "the summer": the attack belongs
to the weeks before the army left Toledo on 20 June.)

**1. The street.** A narrow street of the quarter at night: house fronts, a well, a cart on fire,
embers. Álvar alone. His panel shows health only; there is no Rite bar.
- A looter is forcing a door. *Click to move; click an enemy to strike.* He falls in a few blows.
- Round the corner, two more. *Space pauses.* A fight a newcomer wins with half his health left.
- **The choice.** The last of them, a boy with a crossed surcoat too big for him, throws down his
  sword: "Mercy, brother." Three answers: let him run (Alma up), take his sword and send him to the
  gate to carry water (Alma up, and he is seen again later, alive), or cut him down (Alma down).
- A man-at-arms of the city, wounded, sits against the well. Talking to him is optional; he says
  where the School's side door is and that the translators would not leave their books.
- The School's side door. A checkpoint.

**The meeting.** Inside the door, a conversation. Elena is packing manuscripts into a satchel and
holds a small lead casket she will not put down. Álvar has a letter for her from his prior. She
will not read it now: "At the gate. If we reach the gate." So he keeps it. She tells him what the
casket is only in part: something the School was keeping shut. They leave together.

**2. The way to the gate.** A second street, sloping to the river wall, the Tagus gate at its end.
Elena walks with Álvar: she keeps two or three paces behind him, stops when he fights, and stands
out of reach; the looters want the knight and ignore her. Two fights on the way (two looters, then
three), still winnable by plain clicking, the second closer.
- Between the fights she speaks twice, unprompted, a line or two each: about the letter she has
  not read, and about what he will do when the army rides south. No choice here; this is who she is.

**The gate.** The gate stands open and nobody guards it. Elena: "The gate is open. Where are the
guards?" / "No matter. We are here. Give me the letter, brother." Álvar: "Here." Only then do three
figures come out of its shadow, Malakor and two of the Blood-Forged: "Keep it, friar. She has no time
to read." / "Brother Álvar of Calatrava. You have brought her exactly where I wanted her." A
conversation: Malakor wants the casket, and knows Álvar's name. The player answers once: "Run. I will hold them." or "Stay behind me." (remembered; Elena
speaks of it when she is met again at the last lock).
- **The fight that cannot be won.** Álvar against the two; Malakor watches. They do not fall. The
  health bars the game now draws show it at once: his blows barely mark them. There is no fall
  prompt. When his health is nearly gone, or after twenty seconds, the scene takes over: he is on
  his knees, Elena is through the gate with the casket, Malakor stands over him. Two lines. Dark.

**A card.** "He died there, in the smoke. That was not the end of it." Then the Fragua, and
Malakor's "You wake." as it is today, minus the two lines that retell what was just played.

## What the player decides, and what it changes

| choice | now | later |
|---|---|---|
| the boy who yields | Alma 8, 8 or 6 on waking (7 today) | spared and sent to the gate: he is the one who shuts it behind Elena |
| "Run" or "Stay behind me" | nothing | a flag for Elena's first words at the last lock |

## Constraints

- The browser budget holds: under 80 MB, 30 frames a second at least, no new shader kinds, the
  Firefox start no slower (rooms warm up behind the title as the two existing rooms do; only the
  first street has to be ready when New game is pressed).
- Built from what exists: the stone kit, the dressed figures, the dialogue add-on, the hints, the
  reading aids, saves. New kit pieces and one new character in the same tools.
- Saves from the published build keep loading and continue where they were (the Fragua or the
  vault); they never see the prologue. A new game does.
- A second New game offers "Begin in the Fragua" beside "Begin in the burning quarter" once the
  prologue has been finished once on that browser.
- Every text in English and Spanish, with the coverage test passing.
- The plain clicker wins both real fights at least nine times in ten, measured by the scripted
  players already in the suite; a fall restarts the street from its checkpoint.

## Approaches

1. **Two rooms and a small scene runner (chosen).** The street and the way to the gate are rooms
   like the two that exist, built from the kit. A conversation can already call into the game
   (`join`, `learn`, flags); a few more calls (walk someone to a marker, wait, fade, show a card,
   end a fight) are enough for the meeting, the ambush and the Turning. Elena is a figure that
   follows the leader as companions do, with no fight in her. Most of the work is content.
2. **Cards and one fight.** Tell the night in three text cards and play only the ambush. A day's
   work, but the player still never walks beside Elena, and nothing is taught.
3. **One continuous street level.** A single large outdoor map from the School to the gate. It
   would look grander, but a room that size breaks the light bake and triangle budgets that the
   browser build is tuned to, for no gain in play.

The first, by the assistant's call: the owner handed over the choice of beat and of how.

## What it needs

- **Two rooms** from the kit, with new pieces: a house front with a door and a shuttered window, a
  street floor, a well, a burning cart, the School's side door, the river wall and the Tagus gate.
  Open to the night above; fire is the light. The camera cut and the baked light work as indoors.
- **Elena:** a head and a dress made the way the eight were (a Mozarab translator: dark wool gown,
  a white toca over her hair, the satchel, the casket in her hands), a portrait, a follower's
  behaviour.
- **Two Blood-Forged:** existing figures in a new dark palette **(call: no new models)**.
- **A mortal Álvar:** a mode of the same character with the Blood bar and the Rite bar hidden and
  feeding and the Fury off, ended by the Turning.
- **The scene runner:** the handful of calls above, and two cards.
- **The words:** about forty lines and five answers, English and Spanish.
- **Hints** for moving, striking and pausing, in the existing band; the vault's pause hint then
  does not repeat.
- **The Fragua's waking** trimmed by two lines; the Alma a player wakes with comes from the choice.

## Left to the builder

- The streets' exact shape, within "narrow, burning, two turns, readable from the game's camera".
- The looters' numbers for the mortal fights, set by the scripted players to the bar above.
- How Elena keeps out of the way in a fight, judged by playing it.
- The wording of the lines, within what each character is; the assistant reads them all, and the
  owner reads the Spanish.

## Done when

A new player can go from the title to the Fragua's waking without a word of outside help, having
won two fights, made one choice, met Elena, and lost at the gate knowing they were meant to; an
old save still continues where it was; and the whole of it reads naturally in Spanish.
