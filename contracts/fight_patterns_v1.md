# Contract: more patterns for both, and clean blocks

## Purpose
More ways to attack for the boy and the Coat-cutter, and blocks where metal really meets metal. Builds on `fight_flow_v1.md`.

## Inputs
- the same seven fight actions; no new key
- what the last blow was, how far apart they stand, his balance and health

## Outputs
- new hero moves `dash`, `kick`, `cross`, `upper`; new Coat-cutter moves `thrust`, `low`, `flick`, `late`
- stage: the point where both weapons meet

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|-----------------|-------|
| 1 | attack from far (more than 1.9 m) | `dash`: one long punch across the gap | never a punch into the air |
| 2 | attack during or right after a step | `kick` | costs his balance more than a punch |
| 3 | attack again after the answer to a deflect | `cross`, then the hammer | |
| 4 | second blow of a string held | `upper` | holding the first blow still gives the heavy one |
| 5 | numb arm | no `dash` and no `upper`: the plain punch | |
| 6 | `thrust` | arm far back, then straight; longest reach | |
| 7 | `low` | crouched, cut at the legs | |
| 8 | `flick` | two small quick cuts, always with something after them | |
| 9 | `late` | raises, dips as if to cut, raises again, then cuts | punishes early guards |
| 10 | his fifth and sixth attack of a fight | thrust alone, then low and slash | each new one is met once before it mixes |
| 11 | balance under 55 or health under 60 | longer and rougher strings | |
| 12 | the string he just used | never twice in a row | |
| 13 | guard pressed during the wind-up of an own blow | the blow is dropped, the guard is up | |
| 14 | guard tapped | stays up 18 frames; deflects in the first 15 (was 12) | |
| 15 | a blow is blocked or deflected | the blade stops at the forearm, the forearm turns to meet it, sparks fly from that point; the blade never passes through the body | |
| 16 | a blow lands on his guard | the fist stops at his blade, his blade turns to meet it | |
| 17 | after a stopped blow | the weapon bounces back; it does not finish its path | |
| 18 | 200 fights each, one button only | fewer than 60 wins | |
| 19 | 200 fights, half deflected | more than 120 wins | |

## Edge cases that must be covered
- contact point out of the arm's reach: the nearest later point of the blow is taken
- the same blow guarded with a numb arm (other arm guards, no arm is bent to the blade)
- both facing either way

## Explicitly out of scope
- new painted parts; other villains

## Status
- [x] Drafted
- [ ] Reviewed by a human (built on the user's "go on", 2027-01-02)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
