# Contract: heaters_v1 (street heaters, warm districts, Moth as guide)

## Purpose
Step 2 of `city_play_v1`: the dead heaters of the city, how they are lit, and what stays warm afterwards.
Hands Heat points, the HUD and the save file to `play.gd`.

## Inputs
- `living/heaters.json`: 24 fixed places, 4 in each of the 6 districts: `{id, area, x, z, yaw}`; written once by `place_heaters.gd`
- hero position, E key, `heaters` list of the save file

## Outputs
- lit heaters (kept in the save), light for the street shaders, a target for Moth, warm standing places for people

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|-----------------|-------|
| 1 | stand within 1.9 m of a dead heater | "E  Light the heater" | a lit one shows nothing |
| 2 | E there | hero turns to it and kneels, it catches after about 1 s, done after 1.6 s, +50 once | keys do nothing meanwhile |
| 3 | E pressed many times | one lighting, one +50 | |
| 4 | the 4th heater of a district | +300 once, "<District> is warm", its street lamps warm up outward from there | |
| 5 | restart | the same heaters and lamps are warm, no points again | |
| 6 | save names an unknown heater, or something that is not text | ignored | |
| 7 | dead heaters left, hero on foot | Moth floats on the side of the nearest one and pulses faster when close | soft, never above 1.5 Hz |
| 8 | all 24 lit | Moth goes back to circling | |
| 9 | people | some go to stand at a lit heater, facing it | |
| 10 | the 4th heater of Rust Brooklyn | 2.6 s later a painting: the view of the opening again, lamps come on outward from his heater while the camera draws back, "RUST BROOKLYN" and "1 of 6 districts warm" are brushed on, 9 s, any key shortens it | added 2027-01-02; waits while he flies, fights, is in a room or on a mission; once; not after loading a save that is already warm |

## Edge cases that must be covered
- Each heater: reachable on foot, room to stand in front, seen by the street camera, not at a door, dock, bench, bus stop or the Coat-cutter's corner.
- Nobody walks through one (hero and people).
- No lighting during a fight, in a room, in the car or in the middle of a vault.

## Explicitly out of scope
- The opening scene, missions, shards (later steps of `city_play_v1`).

## Status
- [x] Drafted (2027-01-01), details of the step the user approved in `city_play_v1`
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
