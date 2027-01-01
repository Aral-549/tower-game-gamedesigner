# Contract: street_talk_v1 (people in the street notice what he does)

## Purpose
Now and then somebody he passes says one short thing that fits what has happened: a dead heater, a warm street, a beaten
thief, his car landing. It makes the city answer him. No rewards, no buttons, nothing to miss.
People, their walks and places stay with the simulation; Moth's remarks stay with `feel.gd`.

## Inputs
- hero place, people near him, `heaters`, `play.data` (heaters, shards, moments), `duel.beaten`, `fly.landed`

## Outputs
- one line of text above one person for about 3.5 s; log line `talk`

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | he walks within 4.5 m of somebody who can be seen | sometimes a line above them, it follows them |
| 2 | several things are true | the most special one is said: something that just happened, then his deeds and the district in turns, then the cold |
| 3 | a line was said | it does not come back before all others of its kind have been said |
| 4 | next line | at least 14 s later, and never the same person twice in a row |
| 5 | a heater was lit in the last 20 s | somebody near may speak of it after 4 s already |
| 6 | no heater lit anywhere | people only speak of the cold |
| 7 | Rust Brooklyn warm | there they speak of warmth, elsewhere they have heard of it |

## Edge cases that must be covered
- silent in rooms, in the car, in fights, on missions, in paintings, in the opening, on the title screen and while anybody else's words are shown
- the speaker leaves the picture or goes indoors: the words go too
- the words never lie over a key prompt

## Explicitly out of scope
- voices, conversations, people changing what they do

## Status
- [x] Drafted (2027-01-02)
- [ ] Reviewed by a human (the lines are a first draft)
- [x] Implementation matches this contract (2027-01-02)
- [x] Golden tests: `tests/golden/street_talk_v1.gd`
