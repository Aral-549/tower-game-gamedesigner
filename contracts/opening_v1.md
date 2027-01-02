# Contract: opening_v1 (the first two minutes, and the in-game UI they need)

## Purpose
What happens from "New game" until the player roams freely: story, what they are given, what they learn, and the UI that
tells them. Hands lighting to `heaters.gd`, points to `play.gd`, start and pause to `menu.gd`.

## Story of the opening
The boy is at home in his workshop. His mentor went into the tower six years ago and never came back (user, 2027-01-02: mentor, not sister).
Somebody steals heater batteries in the frozen city, and tonight it is his.

| # | Beat | What is seen and heard | Player does | Learns |
|---|---|---|---|---|
| 1 | Home, 4 s | ink clears, warm workshop, radiator glows | walks at once | WASD |
| 2 | The heater goes out | the radiator sinks to black in one slow breath, the room turns blue, breath shows, frost grows in from the screen edges | looks | something is wrong |
| 3 | Moth wakes | a small amber light rises from the bench. Moth: "Cold. Cold. Why cold?" Boy: "Great. I was getting too comfortable." | goes to the radiator, E | Moth is a friend; E |
| 4 | The empty slot | close look: the battery is cut out. Boy: "Cut clean. Somebody was in here." | | there is a thief (the Coat-cutter) |
| 5 | The bench, two things | **the striker** (lights heaters) and **her radio** (only noise) | E takes both | gift cards |
| 6 | Outside | dark street; Moth floats to the dead heater 8 m from the door | lights it with E | the main loop |
| 7 | It works | warm light, steam, two neighbours come over. One: "You got one lit? Nobody has lit one in weeks." | | why it matters |
| 8 | The view | shot D: the dark city, one amber point in it, the tower black behind. "FLOOR 1" and "The Frozen City" are brushed on | any key shortens | scale, and the goal |
| 9 | Her radio | noise, then her voice as text: "...if the lights come back on... don't..." and it cuts off. Boy: "...That was her." | | the question that pulls them on |
| 10 | The car key | Moth: "Up! See more from up!" card: **car key** | C calls the car, or walks on | flying, freedom |

The radio line is a true hint: in the story plan the boy learns on Floor 5 that every light he lit helped the tower.
Nothing explains it now.

## Painted shots (user, 2027-01-01: "good 4k animations that don't look 3d like")
The big moments are full-screen 2D paintings that move, not 3D camera flights.
| Shot | Beat | Painting | What moves |
|---|---|---|---|
| A | 2 | the radiator, close | its glow sinks to dark, blue fills in, frost grows from the edges, dust turns to breath |
| B | 4 | the cut battery slot | Moth's light slides over it, two loose wires sway |
| C | 7 | the boy from behind, kneeling at the lit street heater | fire light breathes, sparks, steam, snow, scarf |
| D | 8 | the dark city and the black tower over it | one amber point appears, clouds and snow pass in layers, the tower's slit brightens, title brushed on |
| E | 9 | her radio on the snow, close | dial light, needle, sound waves as ink strokes |
- Sources 5120x2880, so a 4K screen stays sharp at the closest zoom (at most 1.33); same style as the title painting; drawn flat: near and far are layers that slide or grow by different amounts, never turn.
- Light and smoke change 12 times a second, like drawings on twos; camera moves stay smooth. Nothing flickers.
- Any key ends a shot within 0.4 s. If a painting is missing, the beat plays without it.
- In the room and on the street play goes on in the normal picture; each shot is 3 to 6 s.

## What the player is given
| Thing | When | Opens |
|---|---|---|
| Moth | beat 3 | shows the way to dead heaters |
| Striker | beat 5 | E at a heater |
| Her radio | beat 5 | story lines now, missions later |
| Car key | beat 10 | C and E at cars |
| First goal | beat 10 | "Light Rust Brooklyn 1 of 4" |

## In-game UI (Floor 1 look: ink strokes, warm white, ember amber)
| Piece | What | When seen |
|---|---|---|
| Goal line | top left: one short goal and its count | 6 s after it changes, and while Tab is held |
| Key prompt | a small square key with its letter, then the words, above the hero | only when E would do something |
| Lines | name in amber, words in white, on an ink stroke, lower middle | 2 to 5 s by length; never stops the player |
| Gift card | drawing of the thing, its name, one line what it does | 3 s, any key shortens; one after another |
| Place name | district name brushed on, small | on entering a district, at most once in 60 s |
| Keys | the long key list at the top goes away; H shows all keys as a card, and each key is taught when first needed | |
| Heat coil | as it is | as it is |
The car view uses the same key prompt and goal line; speed stays bottom right in the same type.

## Inputs
- new game or continue from `menu.gd`; hero and room position; heater lit; keys E, C, Tab, H, Esc

## Outputs
- saved `story` step; goal; lines; gifts; one log line for each beat

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | New game | beats 1 to 10 in order, each once |
| 2 | Continue after the opening | free roaming at once, goal as it was |
| 3 | quit in the middle, Continue | starts again at the last thing received, never stuck |
| 4 | a save from before the opening existed | counts as finished; nothing is taken away |
| 5 | player runs out before beat 3 or 5 | the door says "Too dark out there without Moth" or "Not without something to light it" |
| 6 | player walks away from the first heater | nothing is forced; Moth and the goal keep pointing at it |
| 7 | player lights another heater first | counts just the same |
| 8 | Coat-cutter comes near before beat 10 | does not step out yet |
| 9 | C before the car key | "No key yet" once, nothing else |
| 10 | Esc, M, F in any beat | work as always; the beat goes on afterwards |
| 11 | any key during beat 8 | the view ends softly within 0.4 s |
| 12 | H, Tab | key card; goal line |
| 13 | checks and tests (`--shots`, `--tour`, ...) | no opening |
| 14 | 60 s on the street with the new UI | average 55 FPS or more |

## Edge cases that must be covered
- Two lines or cards at once wait for each other; none is lost, none covers the key prompt.
- All text fits at 4:3, 16:9, 21:9 and stays readable over bright snow.
- Comfort: the radiator goes out in one slow fade, no flicker; with "Calm camera" the shots do not pan or zoom.

## Explicitly out of scope
- Voices, the three missions, new rooms or a new painting of the workshop (the light change is done over the present one),
  names for the boy and his mentor (shown as "Boy" nowhere: his lines carry no name until he has one).

## Status
- [x] Drafted (2027-01-01)
- [x] Reviewed by a human (user chose "Yes, build it" and "Yes, like that", 2027-01-01)
- [x] Implementation matches this contract (adversarial run 38 of 38, 2027-01-01; sounds not checked by ear, window shapes of the new UI not checked)
- [x] Golden tests: `tests/golden/opening_v1.gd`
