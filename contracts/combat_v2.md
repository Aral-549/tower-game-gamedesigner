# Contract: combat_v2 (bosses that defend, deathblows by hand, arm abilities, a new Arise)

## Purpose
Changes to `combat_v1`, which stays in force for everything not listed here. Asked for by the user on 2026-12-31.
Endings are decided later; this file only counts how often Arise is used.

## What is wrong today (read from the code)
- Matron blocks only while standing ready. Hit her during a wind-up and she takes it and swings anyway: a trade, not a duel.
- The deathblow is one press, then a film.
- The wake-up is a white flash, a giant glowing figure and a roar with a shock wave: the usual cartoon power-up.

## Inputs (new)
- `ability`: press (L); `ability_next`: press (Q). `attack` with a direction held.
- `foe_rank`: `small`, `mini`, `boss`

## Behavior cases (input -> expected output)
### A. Who defends
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | boy attacks a `boss` that is ready, resting (after its first 20 frames) or early in a normal wind-up | she drops the attack and defends | block, turn aside, or slide back; never the same three times running |
| 2 | he keeps attacking a defending boss | she stays in defence and starts no attack of her own; her posture climbs | attacking is now pressure |
| 2b | any balance damage to a boss | 0.55 of the listed value; 0.45 of that again for a blow she blocks on purpose | first numbers to tune |
| 2c | her chain landed a hit on him | no opening in her recovery or rest | openings are earned; otherwise mashing attack wins every fight |
| 2d | she parries after the glint | his posture +30, hers -12 | |
| 3 | 3 to 5 blocked hits in a row (varies) | a glint, 14 frames, then she parries and answers with one attack | he can stop and deflect it |
| 4 | he stops attacking for 40 frames | she takes the initiative | the fight changes hands |
| 5 | he hits in the last third of a wind-up, or during a red attack | she is committed: he takes the risk | |
| 6 | first 20 frames after her long chains | open: full health damage | the reward for patience |
| 7 | boy attacks a `mini` | it trades blows, rarely blocks | brawlers |
| 8 | boy attacks a `small` | staggers | as in combat_v1 |

### B. Deathblow by hand
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 9 | boss breaks | red mark on her chest; the world dims | waits up to 120 frames |
| 10 | attack within 380, also in the middle of his combo | he closes and seizes her; time slows; second mark | the picture depends on where he is: front, air, behind, or just after a thrust counter |
| 11 | attack again within 60 slowed frames | the blow lands on the frame of the press | the hit belongs to the player |
| 12 | no second press | she tears free; posture 60; no life lost | |
| 13 | last life | three presses, each a different action: seize, tear the core loose, shut it off | |

### C. Arm abilities. One heat bar (0 to 100)
| # | Ability | Heat | What it does | Animation |
|---|---------|------|--------------|-----------|
| 14 | Rail Hook | 30 | claw fires on a cable; pulls him to her, or pulls a small enemy to him; opens a guard | forearm splits, cable whips straight, he is dragged low over the snow |
| 15 | Pulse Palm | 40 | short burst: small drones shut down, a boss loses her next defence | palm plates open like a shutter; every light near goes out, then flickers back |
| 16 | Moth Double | 35 | Moth projects a flat copy of him for 90 frames; the next attack goes for it | the copy is made of scan lines and lags half a beat; it shatters into slices |
| 17 | Hard-light Plate (later) | 25 | catches one hit and gives it back with the next punch | forearm unfolds into a plate that glows where it was hit |
| 18 | Overclock (later) | 50 | 90 frames of fast punches | the arm moves ahead of him and pulls his body after it |
| 19 | heat reaches 100 | arm hangs dead for 180 frames: no abilities, no heavy, one-handed blows and deflects still work | smoke, glowing seams, snow hissing on metal |
| 20 | a deflect | heat -12 | good defence pays for abilities |

### D. More ordinary moves
| # | Input | Expected output |
|---|-------|------------------|
| 21 | forward + attack | sliding elbow, closes distance |
| 22 | back + attack | short hop back with a claw rake |
| 23 | attack in the air | claw drop |
| 24 | attack right after a deflect | fast answer that turns with the force of the block |

Added while building (2026-12-31):
| # | Case | Expected output |
|---|------|------------------|
| 24b | Moth Double | the copy stays where he stood; he slips about 270 px back out of it. If she cuts it, her chain ends and she can be hit |
| 24c | Pulse Palm on a boss | she is pushed into her rest; the first defence she would have made after it fails. A hit she could not have stopped anyway does not use it up |
| 24d | Rail Hook on her leap, or closer than 230 px | no hold; he recovers in the open |
| 24e | Keys | L or E uses the arm, I or Q changes the ability |

### Look rules from the reference video (user, 2026-12-31)
- A strong cut stays in the air about 40 frames and thins out; small hits do not get one.
- Deathblow: 7 frames of black figures on one flat colour, once, never repeated as a flicker.
- Her first life ends with the picture cut along a slant; behind it is her ward, where the second half is fought. Snow falls there too.
- Used from the video: hanging cuts, flat figures, slice into another place, light on the floor. Left out: damage numbers, big columns of light, explosions.

### F. Arm's length (user, 2026-12-31)
Applies to every foe that carries a weapon. Distances are between the two body centres.
| # | Input | Expected output |
|---|-------|------------------|
| 25 | he walks at her while she is not broken | he stops at 360: her staff is between them |
| 26 | he attacks and she defends | his lunge stops where his fist meets the staff, not her body; she is drawn with the staff on the fist: high, middle or low |
| 27 | he attacks into a real opening (she missed, was deflected or dodged) | his blow reaches her body, then she gives ground back to 360 |
| 28 | he steps through her or drops on her | allowed; as soon as she is free she glides back to 360. At the edge of the arena he is moved instead |
| 29 | her posture is full, or her health is 0 | she is broken: he may walk right up to her, and the deathblow is open within 460 |
| 30 | her staff | exactly as long as she is tall without the crown; every blow lands at the distance the drawing shows |

### E. Arise
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 25 | health 0, Arise left in this fight (2 as before) | the new wake-up; `arise_total` +1, saved for the whole game | |
| 26 | `arise_total` grows | the wake-up looks worse in 3 stages: 1 to 3, 4 to 8, 9 or more | first numbers to tune |
| 27 | `arise_total` changes | sent out as an event for the city (second life or ending) | what the city does with it: later, separate contract |
| 28 | any Arise | under 4 seconds, no full-screen white flash; can be skipped after it was seen once in a fight | comfort rule in SPEC |

## The new wake-up: three ideas
1. **The arm gets up first (recommended).** Silence. He lies still; snow settles on his face. The metal fingers twitch, dig into
   the ground and drag him up by the shoulder, his head hanging. His eyes open last. One small thing of hers loses its colour.
   He looks at the arm as if it were not his. Stages: at first it helps him; later it hauls him; at last it stands before he is awake.
2. **The cut recording.** The killing blow freezes. The picture breaks into slices and plays back, like damaged footage. One slice
   stays empty: it was her. When it runs again he stands one step to the side and the blow meets only snow.
3. **Still here.** Black. Only her hand, reaching in from the edge. The player taps twice. The hand is gone, and he is on one knee
   with the enemy's weapon caught in the claw.

## Look rules for every new move
- Cold machine light, plates that open, cables, scan-line slices, sparks. No fire, no explosions, no aura, no roar.
- Weight: slow start, 2 to 4 fast frames, a held contact frame, then recovery with overlap in coat, hair and cable.
- Every ability can be recognised by its outline alone.

## Edge cases that must be covered
- Ability pressed at 99 heat: it works, then the arm goes dead.
- Rail Hook at an arena edge, or as she leaps: the cable misses and he is briefly open.
- Deathblow pressed while in the air, or as the mark runs out on the same frame: the press wins.
- She is broken while defending; he dies on the frame she breaks: death first, mark stays after Arise.
- Moth Double alive when a scene starts: removed.
- Holding or mashing attack must not give the second deathblow press by accident: a new press is needed.

## Explicitly out of scope
- Which memory goes, good and bad endings, the city's fate, sound, small and mini enemies' designs.

## Build order (user plays after each)
1. Matron defends (A) and the deathblow by hand (B).
2. The new wake-up (E).
3. Rail Hook, Pulse Palm, Moth Double (C) and the new ordinary moves (D).

## Status
- [x] Drafted (2026-12-31)
- [x] Reviewed by a human (user, 2026-12-31: wake-up idea 1, build order as listed)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
