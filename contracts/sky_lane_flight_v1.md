# Contract: sky_lane_flight_v1 (fly a car along one ring lane, seen from behind)

## Purpose
A test of one question: does the city look and feel good from behind a flying car?
The hero gets into a parked flying car in Rust Brooklyn, lifts off, flies the ring lane to Steam Seam and back
(or freely around it), lands and gets out. It extends `living_city_slice_v1`; walking stays as specified there.
If the user does not like the view, the train and the other lanes are redesigned before more is built.

## Measured facts (2026-12-31)
- Lane: dock (-26.4, 128.0) to dock (57.6, 30.0), 129 m, 4 rings on the straight line. Hole in a ring: 7.2 m wide.
- Rings hang at 46 m, rising to 56 m mid-lane. Dock pads are at 44 m.
- 205 solid shapes within 60 m of the lane, tallest 45.9 m; one roof under the lane is 40.7 m. The lane itself is clear.
- 129 m is about 7 s at cruise speed, so the lane is flown both ways and the air around it is open.

## Inputs
- `living/` (city, traffic, hero, material textures) and `city/city_world.gd` (`DOCKS_PX`, `LANES`, `LANE_Y`): city files read only.
- Keys while flying: W / S faster / slower, A / D turn, Space up, Ctrl down, Shift boost, E get out (landed only), R back to the last dock.
- Walking keys do not change.

## Outputs
- The same scene, `living/living_city.tscn`, with a flying mode. Start option `--fly` begins in the car at the Rust Brooklyn dock.
- One structured log line at each stage: entered car, lift off, ring passed (number, speed), hit, landed, left car, FPS every 10 s.

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | E beside a landed car | hero gets in; within 1.5 s the view swings from the painted street to behind the car | the painting is hidden before it can smear |
| 2 | game starts | one free car always waits at the foot of the Rust Brooklyn dock | no car lands there today |
| 3 | Space | car lifts off, engines glow brighter, snow blows away under it | |
| 4 | hold W | speeds up to 18 m/s; the view widens a little with speed | |
| 5 | A / D | car banks into the turn; the camera follows late and smoothly, horizon tilts at most 10 degrees | |
| 6 | no keys | car slows to a hover and holds its height, bobbing slightly | |
| 7 | fly through a ring | ring flashes, speed jumps to 30 m/s and fades over 2 s; the next ring is lit | |
| 7b | hold Shift in the air (user, 2027-01-01) | boosters light: orange flames, a roar, camera falls back, 34 m/s within about 1.3 s, 38 m/s through a ring; also works without W; ends when Shift is let go | not while landed |
| 8 | fly past a ring outside its hole | nothing is lost except the boost; no fail screen | |
| 9 | touch a wall, roof or ring | sparks, car slides off and loses speed; never goes through, never explodes | |
| 10 | hover low over clear street or a dock pad and hold Ctrl | car settles and lands | |
| 11 | E when landed | hero steps out on a clear spot; the view returns to the painted street | on a dock pad: lift down to the street |
| 12 | any flying view | falling snow streaks past, snow on roofs and ledges, fog, night sky, neon glow | snow always shows |
| 13 | look at any building within 60 m of the lane | windows (some lit), panels or pipes, snowy edges; no plain single-colour wall | about 4 wall designs drawn in code for this test |
| 14 | other cars on the way | they are seen flying; they steer round the player's car and are never hit by it from behind at a hover | flying only, no wheels |
| 15 | 60 s flight along the lane at 1600x900 | average 55 FPS or more, never under 40 | cut far detail before cutting snow |
| 16 | the same house seen from the street and from the car (user 2026-12-31: "texture is not same") | same painting on it: same wall colour, windows, signs and snow. Replaces the earlier code-drawn colours and patterns | sides the painter never saw borrow from the same house's painted side, then from a fully painted wall elsewhere |
| 17 | look down while flying | streets, ground and roofs show the painting; parts hidden behind houses take the next clear piece or its tone; ground snow reads as snow | |
| 18 | any flying car | two colours: hull and pods; the player's car is white and copper | |
| 19 | look at the moon | a painted moon that fits the city: four flat cool tones, soft brush edges, one violet shadow side, two flat rings of light, a drifting cloud bank hides its lower half, the top always stays visible; dimmer than the neon and lit windows | user: "still too bright", "cover it with clouds and leave it partly visible"; also rejected the photo-real one ("way too realistic", 2026-12-31) |
| 20 | look closely at any wall while hovering | no dotted or flickering patches between painted and borrowed parts | |
| 21 | look at the ground, walking or flying (user 2026-12-31: "ground doesnt have any good looking texture") | the same drawn ground in both views: road plates with joints, drains, cracks, light strips and snow banks; cobbles between layered snow drifts; neon-coloured puddles. Replaces the painted ground of case 17 | walls and roofs keep the painting |
| 22 | fly past the last houses, any side | an anime-style winter sea to a clear horizon: flat blue tones, swell, foam lines, a snowy ice shelf at the shore, rounded drifting ice in dark blue-violet with teal water round it and neon rims (user: the first pale cracked plates looked ugly), neon streaks near the city, icebergs, light buoys; the car may fly about 70 m out before it turns back | landing on water stays refused |

## Edge cases that must be covered
- E while in the air: nothing happens except a short "land first" hint.
- Landing on water, on a person, on another car or on a sloped roof: refused, car keeps hovering.
- Pushed into a corner between two buildings: the car can always back out; R always works.
- Camera would be inside a building: it moves closer to the car; walls never fill the screen.
- Flying to the map edge: the car turns back gently; the end of the world is never visible.
- Changing between street and car view 20 times in a row: no missing paint, no leftover car sound, light or person.
- Wide, tall or resized window: no gaps at the edges.
- Boost, turn and landing pressed together: one clear result, no stuck state.

## Explicitly out of scope
- The train and its big city loop, the other 8 lanes, missions, races, damage, fuel, fights in the air, sound.
- Kaggle-painted walls (added only if the user likes this test).
- The closer walking camera and clearer people (the next step, with its own contract).

## Status
- [x] Drafted (2026-12-31)
- [x] Reviewed by a human (user: "go, build the flying test", 2026-12-31)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
