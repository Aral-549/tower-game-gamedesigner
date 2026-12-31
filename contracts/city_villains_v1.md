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

## Edge cases that must be covered
- He jumps behind the group: they turn; nobody stands inside him.
- Two villains die in the same frame; the last one dies while a deathblow is open.
- Rail Hook on a small villain pulls it to him; on the Eldest it pulls him in.
- The fight place is next to a door, or a flying car is landing there: the fight waits.

## Explicitly out of scope
- Warm-city people as fighters, sound, selling batteries, what sparing people changes later (endings are decided later).

## Status
- [x] Drafted (2026-12-31, from the user's request for easy city villains)
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
