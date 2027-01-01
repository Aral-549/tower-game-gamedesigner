# Contract: city_ink_v1 (the city in the look and sharpness of the opening shots)

## Purpose
Repaints the building paint of Rust Brooklyn in the ink-and-gouache style of `living/shots`, at double resolution, so it stays
clean close up. Ground, snow and water stay drawn by the game's shaders; shapes and collisions stay as they are.

## Inputs
- `living/paint_rust/cells/*.jpg`: the painting now, 2048 px cells, 69.8 px for a metre (only read)

## Outputs
- `living/paint_ink/cells/*.jpg`: the same cells, 4096 px, and the same `cells.json`; `paint.gd` takes this folder first

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | walk in Rust Brooklyn | buildings have clear ink lines, no haze, at 4K too |
| 2 | doors, walls, corners | painted edges stay within 0.3 m of the 3D edges |
| 3 | border between two painted windows | no visible seam |
| 4 | border to the next district | soft change, no hard line |
| 5 | flying view | same new paint as on foot |
| 6 | 60 s walk, 60 s flight | average 55 FPS or more, no new long stall when cells load |
| 7 | the folder is missing | the game runs with the old paint |

## Edge cases that must be covered
- painting is stopped half way: goes on where it was; windows already done are kept
- signs never show readable words; no people or cars painted into walls

## Explicitly out of scope
- the other five districts, people, cars, rooms (later, when the user has seen this one)

## Status
- [x] Drafted (2027-01-01)
- [x] Reviewed by a human (plan only: "medium", Rust Brooklyn first; user said yes, 2027-01-01)
- [x] Implementation matches this contract (2027-01-02), as far as checked: 40 of 40 cells; buildings keep their place (median shift 3 cm; larger
  ones only in blurred ground the game hides); 8 border pictures without a hard line; 60 s walk 112 FPS, 60 s flight 158 FPS,
  worst frame 27 ms, all at 1600x900. Not measured: FPS at 4K
- [ ] Golden tests exist for every behavior case above (paint was judged by eye and by `samples/city_ink_v1/compare_ink.py`)
