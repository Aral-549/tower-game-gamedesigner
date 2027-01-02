# Contract: rooms_ink_v1 (rooms in the ink style, with the true view through every window)

## Purpose
Repaints the 20 rooms in the style of the opening shots and puts behind their glass what really lies outside that door.
Replaces the Kaggle run of `rooms_night_v1.md`; painted locally after `city_ink_v1`, because the views show the new city paint.

## Inputs
- `art/` room pictures, `city/rooms.json` (floors, exits), `CityWorld.doors` (place and room of every door)

## Outputs
- `living/rooms/<room>.jpg` (5120x2880) and `<room>_glass.png` (white = glass)
- `living/rooms/views/<door number>.jpg`: seen by a camera at that door in the game, then painted over in ink

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | enter a room through any door | ink style, sharp at 4K, furniture where it was, floor and exit still fit |
| 2 | look at its window | the view belongs to this door: sea where there is sea, the right neighbours |
| 3 | same room, other door | other view |
| 4 | snow | falls behind the glass |
| 5 | workshop in the opening | still goes dark and blue; radiator can go out and come back |
| 6 | a picture is missing | the old room picture is used |

## Edge cases that must be covered
- rooms without windows stay without; a camera that would stand inside a wall is moved out to the free side
- no people or cars frozen into the painted views; no readable words

## Explicitly out of scope
- new rooms, moving things inside rooms

## Status
- [x] Drafted (2027-01-01, asked for by the user the same day)
- [ ] Reviewed by a human
- [x] Implementation matches this contract (2027-01-02): all 19 rooms that have a door seen in the game, all 98 views looked at
- [x] Golden tests: `tests/golden/rooms_ink_v1.gd` (cases 1, 2, 4 and 5 by eye)
