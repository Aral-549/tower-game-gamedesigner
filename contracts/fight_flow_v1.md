# Contract: fight flow (the Coat-cutter exchange)

## Purpose
Every press does something you can see and hear, and a fight is a back and forth that builds to a finish. Changes `duel_rules.gd`,
`duel.gd`, `fight2d/`. Replaces rules A1 to A4 of `catch_return_v1.md`; Cold Cut, catch and Return stay.

## Why (the user's own fight, 2027-01-02)
14 swings, 2 hits, 10 stopped for nothing, all after second 9 of 25. Every stopped blow was punished by a back cut 24 frames later.
One attack after a deflect came 3 frames after the opening had closed. One Cold Cut was guarded 21 frames early (12 allowed).
He lost without ever seeing the catch or the return.

## Inputs
- the player's actions per tick (`controls.gd`)
- state of both fighters

## Outputs
- events for stage and sound; new: `guarded`, `turned`, `foe_broken`, `finish`

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|-----------------|-------|
| 1 | plain blow on his guard | `guarded`: his balance drops by 4.5 (1.2 while he is the one striking), he is pushed back, the player's string goes on | never useless |
| 2 | third blow in a row on his guard | `turned`: bright clang, the player rocks back, he raises the blade and cuts after 36 frames | time to deflect it |
| 3 | deflect | his balance drops by 15; he is open for 70 frames (was 48) | |
| 4 | attack pressed up to 12 frames before he opens | comes out at once when he opens | |
| 5 | two or three cuts in a row, each deflected | every deflect is louder and higher than the last, the last one opens him | the rhythm |
| 6 | heavy blow on his guard | balance drops by 10, 4 harm | |
| 7 | Return | goes through his guard, balance drops by 35 | |
| 8 | his balance is empty | `foe_broken`: on one knee, blade down, 120 frames | |
| 9 | attack near him while he is broken | `finish`: one big blow by the player's press; the fight is won | |
| 10 | nobody presses him for 90 frames | his balance comes back slowly | |
| 11 | guard against a Cold Cut | catches from 18 frames before contact (was 12) | |
| 12 | pause between his strings | 18 to 45 frames (was 34 to 78) | |
| 13 | 200 fights, only mashing | fewer than 60 wins | he is pushed, but turns every third blow |
| 14 | 200 fights, half the blows deflected | more than 140 wins | |

## What a hit feels like
- contact stops: plain 4 frames, deflect 7, turned 7, heavy 9, foe_broken 14, finish 18
- the picture leans in with the blow and comes back; stronger for stronger blows; never a full-screen flash or flicker
- body, metal and snow each answer: recoil pose, sparks along the blade, snow thrown from the back foot
- a wind-up goes up fast, is held, and the blow itself takes 2 to 3 frames; the body comes in during the last 5
- the picture freezes on the contact pose, then the recoil starts; blade and fist leave one solid arc
- wind-ups and recoils lean about a fifth further than a real body; contact poses stay true (S15)
- his balance is seen on his body (lower guard, heavier breath, a shaking blade) and on one thin line, never in words

## Edge cases that must be covered
- balance and health empty on the same blow: finish, not a plain win
- finish pressed while numb, or while holding a caught power
- he is broken during his own swing: the swing ends
- a broken Coat-cutter nobody finishes stands up with half his balance

## Explicitly out of scope
- Repo Unit and Eldest; painted art; story scenes

## Status
- [x] Drafted
- [x] Reviewed by a human (2027-01-02: add faster, slightly exaggerated moves; big exaggeration waits for elves and dragons)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
