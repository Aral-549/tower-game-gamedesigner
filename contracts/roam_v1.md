# Contract: roam_v1 (memory shards, street moments, car paints)

## Purpose
Step 4 of `city_play_v1`: reasons to look around. Shards make flying better, moments make the street feel lived in, paints are
what Heat is for. Points and the save belong to `play.gd`.

## What was learned first (research 2027-01-02)
- Things to collect work when they improve the fun of moving itself (Crackdown's orbs, A Short Hike's feathers), not as a checklist.
- Something worth stopping for should never be more than about a minute away. Too much feedback is as bad as none.

## Inputs
- hero and car position, Heat, keys E, P, A, D; `living/shards.json` (chosen once by `place_shards.gd`)

## Outputs
- `data["shards"]`, `data["moments"]`, `data["paints"]`, `data["paint"]`, Heat through `play.award`, one log line for each

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | 18 shards, 3 in each district | one in a corner of the street, one low between houses, one over a high roof |
| 2 | walk or fly through a shard | it bursts softly, +75, one line of memory, gone for good, also after a restart |
| 3 | every 3rd shard | boosters 1.5 m/s faster (6 steps, 34 to 43 m/s), said on the screen |
| 4 | roam on foot without a mission | a street moment every 60 to 120 s, 14 to 30 m away, out of sight when it appears |
| 5 | dropped battery | walk over it: +30 |
| 6 | cold person | E: Moth warms them, they get up and wave, +30 |
| 7 | lost parcel | pick it up, its owner waves about 30 m away, hand it over: +30 |
| 8 | moment ignored | it goes when the player is more than 60 m away; nothing is lost |
| 9 | fight, flight, room, mission, opening | no moment starts |
| 10 | P next to the own car | paint card: 6 colours, A and D choose, E buys (150 to 600) or puts on, P closes |
| 11 | not enough Heat | says so, nothing is taken |
| 12 | paint after a restart | the car has it |

## Edge cases that must be covered
- every shard can be reached: on foot, or with the car without touching a wall; none in a ring or on a lane
- buying twice, buying with exactly enough, damaged save, new game takes everything back

## Explicitly out of scope
- what the memories of his mentor say in the end (the 18 lines are a first draft for the user), paints for other cars

## Status
- [x] Drafted (2027-01-02)
- [ ] Reviewed by a human (the plan above it, city_play_v1, is; the user asked to go on building overnight)
- [x] Implementation matches this contract (2027-01-02)
- [x] Golden tests: `tests/golden/roam_v1.gd` (case 8 and the look by hand)
