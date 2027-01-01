# Contract: feel_v1 (small moves that give weight and life)

## Purpose
Landings, breath, a soft nudge, Moth's remarks. Only looks and sounds: nothing here changes where anything is, what is earned
or how fast anything moves. Little on purpose: research says too much feedback spoils a game as much as none.

## Inputs
- `fly.landed`, `fly.bumped`, `fly.ring_passed`, `player.act`, `heaters.caught`, `play.chain`, settings

## Outputs
- scale of the drawn car and hero for a moment, snow puffs, breath, camera offset, lines through `ui.say`

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | car lands | pressed flat by up to 9 %, springs back in 0.45 s, snow flies out round it |
| 2 | hop or vault ends | hero dips by up to 8 %, back in 0.22 s, small snow puff; on road ice less snow |
| 3 | jump pressed up to 0.15 s before the last one ends | the next jump follows at once |
| 4 | car bumps into something | camera gives way up to 0.25 m and settles in 0.35 s, one move, no shaking |
| 5 | heater catches fire | camera eases 2 m closer and back out |
| 6 | hero stands in the cold | a breath cloud about every 3 s; none in a room or next to a lit heater |
| 7 | 5 in a row, 3 bumps in 10 s, second heater, long standing about | Moth says something short; never twice within 40 s, never over somebody else's words |

## Edge cases that must be covered
- leaving the car, a room, a fight or the title screen in the middle of a move: sizes are normal again
- no quick flashing and no shaking (comfort rule of the owner)

## Explicitly out of scope
- freezing the picture at hits (fights have their own), new sounds

## Status
- [x] Drafted (2027-01-02)
- [ ] Reviewed by a human (asked for in the night of 2027-01-02)
- [x] Implementation matches this contract (2027-01-02)
- [x] Golden tests: `tests/golden/feel_v1.gd` (cases 5 and 6 by eye)
