# Contract: combat_v1

## Purpose
Side-view, real-time combat: the boy's attack, guard, deflect, step, jump and
vault, and how normal enemies and bosses answer them. It decides hits, health,
posture and finishers. It hands drawing, camera and sound to the presentation
layer through events.

Posture is a balance meter. It fills under pressure. When it is full, the
fighter is broken and open to a finisher.

## Inputs
- `attack`: press (light) or hold for 24+ frames (heavy arm punch)
- `guard`: press or hold
- `step`: press (Shift key), with left, right or no direction
- `jump`: press
- `two_taps`: press (heal)
- `enemy_attack`: `{kind, damage, posture, startup, active, recovery}`;
  `kind` is one of `normal`, `thrust`, `sweep`, `grab`
- `enemy_class`: `normal` or `boss`

All times are in frames at 60 per second. All numbers are first guesses to tune.

## Outputs
- `state` of each fighter: idle, attack, guard, step, air, vault, hurt, broken,
  finisher, down
- `health` (0 to max) and `posture` (0 to 100) of each fighter
- `events`: hit, guarded, deflected, countered, vaulted, broken, finisher,
  memory_rise, defeated. Each carries frame, attacker, target and position.

## Starting values
| Item | Value |
|---|---|
| Boy's health | 100 |
| Deflect window | first 12 frames after guard is pressed |
| Deflect window if guard was pressed again within 30 frames | 6 frames |
| Step | 18 frames long, frames 3 to 10 cannot be hit |
| Vault window after a deflect | 20 frames |
| Light attack | 10 health, 8 posture |
| Heavy arm punch | 25 health, 25 posture |
| Deflect | adds 20 posture to the attacker |
| Correct answer to a red attack | adds 35 posture to the attacker |
| Broken time | 120 frames |
| Posture recovery | starts 60 frames after the last pressure; doubled while guarding; halved below 50% health |

## Behavior cases (input -> expected output)

### The boy defending
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | `normal` hit lands 5 frames after guard press | deflected; boy loses no health; attacker posture +20 | orange spark, metal ring |
| 2 | `normal` hit lands 40 frames into held guard | guarded; no health lost; boy's posture rises by the attack's posture | dull thud |
| 3 | `normal` hit lands while idle | boy loses the attack's damage; state hurt | |
| 4 | Guard pressed twice within 30 frames, hit lands 8 frames after the second press | guarded, not deflected | stops button mashing |
| 5 | Hit lands on frame 5 of a step | no hit | |
| 6 | Hit lands on frame 15 of a step | boy takes the hit | |
| 7 | Boy's posture reaches 100 | broken for 120 frames | no instant defeat |

### Red attacks (cannot be guarded or deflected)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 8 | `thrust`, boy steps toward it in time | countered; claw pins the weapon; attacker posture +35 | |
| 9 | `sweep`, boy is in the air | countered; boy kicks off the head; attacker posture +35 | |
| 10 | `grab`, boy steps away in time | no hit | |
| 11 | Any red attack while guarding | full damage | guard does not help |

### Normal enemies: free to attack
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 12 | Boy hits a normal enemy that is not guarding | full damage; enemy staggers; its attack is cancelled | combos flow |
| 13 | Jump pressed within 20 frames of a deflect | vaulted; boy lands behind the enemy, facing its back | |
| 14 | First hit from behind after a vault | instant finisher on a normal enemy | short version |

### Bosses: they block back
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 15 | Boy hits a boss in its ready state | boss guards; no health lost; its posture rises by the attack's posture | |
| 16 | Boy lands a third light hit in a row on a guarding boss | boss deflects; boy's posture +15; boss counterattacks | must switch to defence |
| 17 | Boy hits a boss during its recovery frames | full health and posture damage | the reward for patience |
| 18 | Jump pressed within 20 frames of deflecting a boss | ordinary jump, no vault | sweeps open the head instead |
| 19 | Boss posture reaches 100 | broken for 120 frames; finisher prompt shown | |
| 20 | Attack pressed near a broken boss | finisher; boss loses one life marker; health and posture reset | bosses have 2 markers |
| 21 | Finisher on the last marker | long cinematic finisher; defeated | |
| 22 | Broken time ends with no finisher | boss recovers with posture 50 | |

### Story hooks
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 23 | Boy's health reaches 0, fewer than 2 revivals used in this fight | memory_rise with revival number 1 or 2; health 50, posture 0 | automatic |
| 24 | Boy's health reaches 0 with 2 revivals already used in this fight | defeated | the count resets when a new fight starts |
| 25 | `two_taps` finishes without being hit | health +15; Moth comes close | 60 frames; a hit cancels it |

## Edge cases that must be covered
- Hit lands on exactly frame 12 of guard: deflected. Frame 13: guarded.
- Guard and step pressed on the same frame: step wins.
- Both fighters hit each other on the same frame: both hits count.
- Boss health reaches 0 before posture is full: it becomes broken, not defeated.
- Posture reaches 100 from a deflect during the attacker's combo: combo stops.
- Vault with a wall behind the enemy: the boy lands in front instead.
- Enemy defeated during the vault: the boy lands normally.
- Attack with an unknown `kind`: rejected with a logged error, no damage.

## Explicitly out of scope
- Camera cuts, freezes, flashes and finisher scenes: presentation layer, driven
  by `events`
- Character drawing and poses: rig (`Design/tower-fighter/`)
- Enemy choice of attacks: enemy brain, separate contract
- Floor worlds and backgrounds: made by the other AI
- What each revival makes him forget, and how that changes the ending: the
  memory system, added later by the user. It listens to `memory_rise`

## Status
- [x] Drafted
- [x] Reviewed by a human (2026-12-30, with the limit of 2 revivals per fight)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
