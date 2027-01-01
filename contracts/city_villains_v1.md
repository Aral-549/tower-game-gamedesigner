# Contract: city_villains_v1

## Purpose
Easy villains in the city itself, before and between the tower floors. They teach attack, deflect and step, and they show
what the city did to people. This file decides who they are, how they fight and where they wait. Blow rules stay in
combat_v1/v2 (arm's length: v2 part F); the city streets stay in living_city_slice_v1.

## Who they are (all four come from the story notebook)
| Villain | Rank | Story reason | Weapon | Beaten by |
|---|---|---|---|---|
| Coat-cutters | small | people of the lawless zone who cut heater batteries out of coats; he did the same as a child, it is how he met her | short hooked cutter, one forearm long | 2 to 3 light hits |
| Repo Unit | small | warm-city robot that takes heaters from homes that cannot pay; he was made to repair these, his own weld is on its back | two heavy fists (the Porter body, new shell) | 4 light hits, or 1 hit on the weld from behind |
| Meter | small, flies | drone that checks who is using heat; it lights him up and calls a Repo Unit | a dive | 1 hit, 1 deflect, or Pulse Palm for every Meter near |
| The Eldest | mini boss | the oldest of the children who raised him and used him to steal; leads the Coat-cutters now (name open) | a long coat hook, as tall as they are | health 80, one life |

## Inputs
- `place`: one of the set fight places in Rust Brooklyn; `group`: list of villains, 1 to 3
- player input as in combat_v2

## Outputs
- events of combat_v2, each with the villain's number; `group_beaten`, `walked_away`
- `spared`: count of people beaten in the city (people are never killed)

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|------------------|
| 1 | he comes near a fight place | they step out and speak one line; he can still leave |
| 2 | he walks on or presses attack | the picture is cut along a slant and opens on the side view of that same street, with snow and neon |
| 3 | he leaves before that | no fight; they stay there; nothing is lost |
| 4 | he hits a small villain | full damage, it staggers, its attack stops |
| 5 | two or three villains | only one attacks at a time; the others wait at arm's length, visibly ready |
| 6 | a Coat-cutter reaches 0 health | drops the stolen battery, holds up a hand and runs; never dies |
| 7 | a Repo Unit or Meter reaches 0 health | shuts down: lights go out, it folds; no explosion |
| 8 | hit on a Repo Unit's back | one-hit shutdown |
| 9 | a Meter keeps him in its light for 180 frames | one more Repo Unit comes, at most once in a fight |
| 10 | Pulse Palm near Meters | all of them drop |
| 11 | he attacks the Eldest | trades blows; blocks about 1 hit in 4 with the hook |
| 12 | the Eldest reaches 0 health | kneels; the player can press the attack or walk away; neither kills. The Eldest remembers which |
| 13 | he is beaten in the city | no Arise and no memory lost (the tower takes those, the city cannot): he wakes at home, a little later |
| 14 | group beaten | the street stays free until he comes back from the next floor |
| 15 | Floor 1 | the tower's unfinished copies of the same villains, with parts missing, before Matron |
| 16 | any new villain is added | `tools/reach_check.gd` reports 0 faults |

## First slice: one Coat-cutter, one street (2027-01-01)
The user approved this on 2027-01-01 ("do 1 and 2"), with one look rule: **the animation matches the city, not anime.**
Built in `prototype/snowy_anime_godot/living/`: `duel_rules.gd` (rules, no drawing), `duel.gd` (street, flow, sound), `fight2d/` (the 2D picture), `puppet.gd` (the Coat-cutter in the street).
Distances are in metres between body centres, times in frames at 60 per second.

### Look rules (version 2, 2027-01-01: the user saw the first version and asked for 2D like the Matron fight)
Version 1 used the city's 3D bodies from the side. The user: "i want 2d like fighrs this looks 3d". It is kept as `living/old/duel_3d_v1.gd.txt`.
- The fight is flat 2D: jointed painted cut-outs seen from the side, the same boy as in the Matron fight, over a painted picture of that same rust street.
- The Coat-cutter is drawn with the same tools as the Matron: thick ink line, brush grain, hatching. Hood, patched coat made of other people's coats, satchel, short hooked cutter one forearm long.
- The backdrop is the city's own rust-house painting at dusk with neon signs; snow always falls.
- Plain human movement: weight, a clear wind-up, a short contact, a slow recovery. Movement is smooth, not held "on twos".
- Never: speed lines, hanging cuts, flat black figures, coloured flashes, glowing trails, shouting faces, stretched bodies, big star shapes.
- A hit shows as: 2 to 7 frames of hold, a few small metal sparks only where metal meets metal, snow off the ground, a small camera nudge.
- The warning for a red attack is the blade edge glowing red, with its own sound. Nothing is drawn in the air.
- In the iso street, before the cut, the Coat-cutter is a city person like everybody else.

### Cases
| # | Input | Expected output |
|---|-------|------------------|
| S1 | he comes within 7 m of the place on foot | the Coat-cutter steps out, faces him, says one line |
| S2 | he comes within 2.6 m, or presses attack within 7 m | cut to the side view of that street; both stand 3.2 m apart |
| S3 | he goes further than 10 m away first | no fight; the Coat-cutter goes back to waiting |
| S4 | a skiff is landing or parked within 9 m | the fight waits until it has gone |
| S5 | light, light, light | 10, 10, 15 health; the Coat-cutter has 30; each hit stops what they were doing |
| S6 | two hits in a row land | they scramble back out of reach, so one lucky combo is not the whole fight |
| S7 | attack held 24 frames | heavy blow, 25 health, pushes them back |
| S8 | guard pressed 12 frames or less before a normal blow lands (6 if he mashes guard) | deflect: no damage, they are open for 48 frames |
| S9 | guard held longer than that | blocked: no health lost, posture rises; at 100 he is open for 90 frames |
| S10 | red attack (snatch at the coat) while guarding | guard does not help: 20 health |
| S11 | step away during the red attack | it misses and they are open |
| S12 | attack within 22 frames after a deflect | fast answer, 15 health |
| S13 | their health reaches 0 | battery falls in the snow, one hand goes up, they run; they never die; `spared` +1 |
| S14 | his health reaches 0 | no Arise; he wakes at home one hour later; the Coat-cutter is still there |
| S15 | their drawn blade and his drawn fist at contact | within 0.20 m of the distance the rules use |

Keys in the fight: A D move, J or left mouse attack (hold for heavy), K or right mouse guard, Shift step.
Not in this slice: jump, arm abilities, groups, the other three villains, picking up the battery.

## Edge cases that must be covered
- He jumps behind the group: they turn; nobody stands inside him.
- Two villains die in the same frame; the last one dies while a deathblow is open.
- Rail Hook on a small villain pulls it to him; on the Eldest it pulls him in.
- The fight place is next to a door, or a flying car is landing there: the fight waits.

## Explicitly out of scope
- Warm-city people as fighters, sound, selling batteries, what sparing people changes later (endings are decided later).

## Status
- [x] Drafted (2026-12-31, from the user's request for easy city villains)
- [x] Reviewed by a human (user, 2027-01-01: "do 1 and 2", animation like the city, not anime). The slice's own numbers are first guesses
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
