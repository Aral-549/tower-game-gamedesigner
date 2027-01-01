# Contract: missions_v1 (Cold Delivery, Ring Runner, Stolen Heat)

## Purpose
The three missions of `city_play_v1` step 3 in detail: who gives them, what ends them, what the player sees.
Points and the save belong to `play.gd`, flying to `fly.gd`, the fight to `duel.gd`.

## Inputs
- hero and car position, `ring_passed`, `bumped`, `duel.beaten`, keys E, Enter, Backspace
- `living/missions.json`: where the people stand (chosen once by `place_missions.gd`)

## Outputs
- Heat through `play.award`, `data["missions"]` {id: times done}, `data["times"]` {id: best}, one log line for each step

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | walk up to one of the three | prompt "E Talk"; not before the opening is over |
| 2 | E | camera eases in, card with who, what, reward; E takes it, walking away closes it |
| 3 | take Cold Delivery | battery 100 %, clock 120 s, own car comes if it is further than 25 m, beam over the goal, marker with metres |
| 4 | bump with the battery | charge -15 %; at 0 the mission fails |
| 5 | walk up to the person in Dead Queens | handed over: 150 + up to 100 (time left and charge), warm light at their house, they wave |
| 6 | 120 s are over | fails, "Enter Try again" puts hero and car back at the start |
| 7 | take Ring Runner | the next ring glows; the clock starts at the first ring |
| 8 | miss a ring and take the next or the one after | goes on, 2 s added for each missed ring |
| 9 | last ring | bronze 150, silver 225, gold 300; best time kept |
| 10 | take Stolen Heat with the Coat-cutter beaten before | they are back in their place |
| 11 | win the fight, walk to the child | 200, the child's coat glows, also after a restart |
| 12 | lose the fight | wake at home as always, mission still on |
| 13 | do a mission again | a third of the Heat, all of it for a better medal |
| 14 | room or fight while a clock runs | the clock waits |
| 15 | Backspace | mission left, nothing lost, can be taken again |
| 16 | title screen, new game, quit during a mission | no mission afterwards, nothing stuck, game speed normal |

## Edge cases that must be covered
- each person can be reached on foot, is not hidden behind a house and not inside a wall; a car can land near the goal
- two missions never at once; the heater goal line comes back after a mission
- E next to a person, a door and a car: heater first, then person, then car or door

## Explicitly out of scope
- street moments, shards, paints (step 4), spoken voices, more missions

## Status
- [x] Drafted (2027-01-02)
- [ ] Reviewed by a human (the plan above it, city_play_v1, is; the user asked to go on building overnight)
- [x] Implementation matches this contract (all cases run 2027-01-02; medal times still to be tried by a person)
- [x] Golden tests: `tests/golden/missions_v1.gd` (pictures and sounds are checked by eye and ear)
