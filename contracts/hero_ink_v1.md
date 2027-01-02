# Contract: hero_ink_v1 (the hero painted in ink and gouache)

## Purpose
Gives the hero the same hand-painted look as the rooms and the city. Changes only how he looks: body shape, clothes, paint, light.
Movement stays in `hero.gd` and `gait.gd`; fights stay in `fight2d/`.

## Inputs
- three painted sheets (body, arms, head), made by `samples/hero_ink_v1/` and laid on his resting body
- light, snow, neon and room tint as today

## Outputs
- one hero mesh and one material, used in every room and on the street

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | new game, workshop, 4K | coat with folds and buttons, belt, boots, built arm, face with eyes; ink hatching in the shadows |
| 2 | he turns all the way round | painted from every side; no jump or hard seam between the views |
| 3 | walk, run, vault, hop, kneel | no leg through the coat, no gap at the waist, paint stays on the cloth |
| 4 | street, neon, snow, Moth's light | still tinted and snowed on as before |
| 5 | workshop cold and warm | he goes blue and warm with the room |
| 6 | lit parts | soles, chest strips, headphones and arm band glow; nothing flickers |
| 7 | a sheet is missing | the old look, no crash, one log line |
| 8 | 60 s in the street at 1600x900 | no more than 2 FPS below today |

## Edge cases that must be covered
- purple scarf or cyan strips must not run onto the coat or shoulders
- he keeps what makes him recognisable: teal hair tips, purple scarf, pink headphones, orange and cream right arm

## Explicitly out of scope
- townspeople (next, same method: a few shared sheets), cars, the fight's cut-out figures, new animations

## Status
- [x] Drafted (2027-01-02), sample in `samples/hero_ink_v1/before_after.jpg`
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
