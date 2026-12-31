# Contract: building_walls_v1 (painted walls for the flying view)

## Purpose
Hand-painted wall sheets that replace the code-drawn walls in `living/air.gdshader`. The sheets hold colour only;
the game does the light (moon, neon, mist), because one sheet is seen from every side.

## Inputs
- `kaggle/build_materials_v1.py`: 5 designs, 3 tries each. A drawn depth guide fixes a grid of 4 x 4 windows per sheet.
- Window shapes are futuristic (user, 2026-12-31): cut-corner glass, ribbons, tall slots. No cross bars, wooden frames, arches or curtains.

## Outputs (per design and try)
- `<name>_<try>_dark.jpg` 4096 px, windows unlit; `<name>_<try>_lit.jpg`, the same wall with lit rooms.
- `<name>_mask.png`: white where the glass is. `<name>_depth.png`: the guide, for edge light.

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | sheet shown 2 x 2 | no visible seam | |
| 2 | dark and lit version compared | identical outside the glass | |
| 3 | mask over the painting | covers the painted glass, not the frame | windows must stay where the guide put them |
| 4 | any design | snow on the ledges, white to pale blue | snow always shows |
| 5 | any design | even light: no moonlight, no cast shadow from one side, no neon glow in the paint | |
| 6 | wall in the game | each window can be lit or dark by itself | step 2, after the user picks sheets |

## Explicitly out of scope
- Putting sheets in the game and the cinematic light (next step, after the user has seen the sheets), the painted street view.

## Status
- [x] Drafted (2026-12-31); painting started because the user asked for the priority work to run now
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
