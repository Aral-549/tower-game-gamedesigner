# Contract: rooms_night_v1 (rooms painted like the streets, windows that show the real city)

## Purpose
User, 2027-01-01: the windows must match what is really outside, and the insides must use the art style of the outside.
Repaints the 20 rooms in the street style (Kaggle) with the glass cut out; the game shows the real city through the glass,
seen from the very door the player came in by. Replaces `window_views_v1`. Old room pictures are kept.

## Why the view is not painted in
98 doors share 20 room pictures. One painted view can fit one door at most; a live view fits every door, today and after
any later repaint of the streets.

## Inputs
- 20 room pictures `art/**`, glass areas found from `art/_windows/**`, street paint `living/paint_rust/cells/*`
- in the game: the door (place, facing, district) and the city as it stands

## Outputs
- `art/_night/<same path>.jpg`, 2560x1440: the room at night, street style, everything outside the room near black
- `art/_night/<same path>.glass.png`: white where the city shows through
- a view picture behind the glass, drawn from the game's own city

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|------------------|
| 1 | any room | walls, furniture, doors and floor stay where they are; floor map and exits still fit |
| 2 | any room | night, ink lines, teal shadows, warm lamp pools, as in the streets; no cream paper, no daylight |
| 3 | enter by a door in Rust Brooklyn | through the glass: the real houses across from that door, with snow falling |
| 4 | enter the same room by another door | a different view, the right one for that door |
| 5 | window frames, plants or screens in front of glass | stay in front of the view |
| 6 | door with a wall right behind the view point | the view point moves up or along until something can be seen |
| 7 | the white tower room | unchanged |
| 8 | going in | view is ready before the picture fades in; no frame longer than 100 ms more than today |

## Edge cases that must be covered
- No repainted picture for a room: the old one is used, nothing breaks.
- Words, people or snow painted indoors: that try is dropped.
- Glass is never wider than the window: no city over furniture or walls.

## Steps
1. Kaggle test: 6 rooms, 3 strengths; the user picks the look.
2. Kaggle run: 20 rooms, 2 tries each, enlarged to 2560x1440.
3. Glass masks checked by eye, live view in the game.

## Explicitly out of scope
- New rooms, moving furniture, people indoors.

## Status
- [x] Drafted (2027-01-01)
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
