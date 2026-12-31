# Contract: enemy_brain_matron_v1

## Purpose
Chooses when Matron walks, which attack chain she starts and how long she rests.
It hands every hit, block, health and posture decision to `combat_v1`.

## Inputs
- `distance`: gap between the fighters, in pixels, 0 or more
- `phase`: 1 (coat whole) or 2 (coat torn)
- `state`: Matron's state from `combat_v1`
- `seed`: whole number; the same seed gives the same choices

## Outputs
- a chain: list of 1 to 4 attack names known to `combat_v1`

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | `state` is anything but ready | no new chain | |
| 2 | ready, distance above 620 | a leap or a two-taps thrust | closes the gap |
| 3 | ready, distance 620 or less, phase 1 | a crook chain or a red attack | |
| 4 | ready, phase 2 | kicks appear, waits are about a third shorter | |
| 5 | Any red attack | two taps are shown first, 44 frames | always the same warning |
| 6 | Two choices in a row | never the same chain twice | |
| 7 | Two hits inside one chain | at least 31 frames apart | keeps the full 12-frame deflect window fair |
| 8 | Chain finished | rest of 34 to 46 frames in which she can be hurt | the punish window |

## Edge cases that must be covered
- She is broken in the middle of a chain: the rest of the chain is dropped.
- The boy is behind her: she turns only when a new attack starts.
- The same seed and the same inputs: the same fight.

## Explicitly out of scope
- Damage, posture, deflects, revivals: `combat_v1`
- Poses and camera: presentation layer

## Open points in combat_v1 found while building
- Hitting a boss while she winds up is not defined. Prototype: full damage, but she is not interrupted.
- Press or hold for `attack`: the light hit comes at once on press; holding on for 24 frames adds the heavy punch.

## Status
- [x] Drafted
- [ ] Reviewed by a human (prototype built first, because the user asked to play it)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
