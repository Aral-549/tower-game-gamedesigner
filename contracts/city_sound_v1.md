# Contract: city_sound_v1 (the living city and its street fight can be heard)

## Purpose
Every sound of the living city: street, rooms, flying car and the street fight. This file says what is heard and when.
What happens in a fight is decided by `city_villains_v1`; this part only listens to its events. Music is chosen from `audio/floors/floor_01`.

## Inputs
- events: hero footstep, door, car, and every event of `duel_rules.gd`
- state: on the street, in a room, flying (with speed), in a fight

## Outputs
- sound on three buses: Music, Street (wind and town), Effects; a limiter on the whole so nothing is ever painfully loud
- one structured log line when the sounds are loaded; one line for each sound that is missing

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | stand in the street | quiet wind and a low town hum; music far away, as through a wall | |
| 2 | walk on snow / on road or ice | soft crunch / hard dull step, each a little different | follows the real footsteps |
| 3 | enter a room | door; wind and music become dull and quiet | |
| 4 | fly | engine hum that rises with speed, more wind | |
| 5 | a fight starts | the same music opens up, in time, over about 1 s | one song, never two at once |
| 6 | a fight ends | music closes again over about 2 s | |
| 7 | deflect | bright metal ring: the clearest sound in the game | it must be known with closed eyes |
| 8 | block | short dull metal knock, no ring | must not be mistaken for 7 |
| 9 | hit on a body | cloth and a low thud; no cartoon smack | |
| 10 | normal attack wind-up | a boot scrape and cloth about 0.4 s before the blow | can be learned by ear |
| 11 | red attack | a rising metal scrape from its first warning frame, used for nothing else | |
| 12 | battery falls | small heavy clunk, then a fading hum | |
| 13 | M key | all sound off / on | |

## Edge cases that must be covered
- A sound file is missing: the game runs, one log line, no crash.
- Ten sounds in the same moment: no clipping; the deflect is still heard.
- The same sound twice in a row never sounds exactly the same (pitch and level vary a little).
- Comfort: no sound starts at full level from silence except the blows.

## Explicitly out of scope
- Voices, menu, other floors, sound for the Matron fight, a volume menu.

## Status
- [x] Drafted (2027-01-01); built at once because the user asked for it ("do 1 and 2")
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
