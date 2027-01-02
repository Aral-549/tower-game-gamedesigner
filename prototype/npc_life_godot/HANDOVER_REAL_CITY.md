# Living city on the real 3D city - HANDOVER

Module: `prototype/npc_life_godot/real_city/` (scene `real_city/real_city.tscn`, runs inside the npc_life_godot
project). The city folder `prototype/snowy_anime_godot/city/` was only read, never edited.

## How it uses the city (read-only)
- `real_city/city_src/city_world.gd` is an unchanged copy of the city's world builder
  (`snowy_anime_godot/city/city_world.gd`, includes cb78598: doors into 2D rooms, tower door, character height).
  It is copied (not loaded by path) because that file is a `class_name` script of the other project and uses its
  `res://` paths. Its SHA-256 is in `city_src/SOURCE_SHA256.txt`; the test checks it against the live file.
  **When the city changes: run `real_city/tools/sync_city.sh`**, then the tests.
- `rc_city.gd` calls `CityWorld.build()` and reads everything else from what it built:

| Data | Taken from |
|---|---|
| Street graph (91 nodes, 98 edges, one network over all 6 boroughs) | `CityWorld.roads` arterials (9 m) + `CityWorld.links` (the 11 bridges) |
| Walk navmesh | borough outlines + bridge decks, minus every collision shape (buildings, heat wall, pylons, lamps) |
| Streets closed to walkers | middle 6 m of every arterial, open only at 50 zebra crossings at 14 signalled junctions, and at bridge landings |
| Doors (96) | `CityWorld.doors` (the city's own front doors, each with its 2D room) |
| Districts, names, density | `CityWorld.area_at` + `art/WORLD_MAP_GRAPH.json` names; people per building count |
| Sky lanes | `CityWorld.DOCKS_PX / LANES / LANE_Y`: flyers fly the city's own ring-gate lanes, 1.7 m right of centre |
| Pads (29) | 12 slots on the 6 sky-dock towers, 8 tall/mega roofs, 9 open-snow pads |
| Seats / talk spots / bus stops / work posts | placed on open walkable ground per district, facing the nearest street |

Small streets (5 m) are foot-only; cars use arterials and bridge decks.

## Scale (chosen and why)
- People 1.75 m: the city's own `CHAR_H` (city.gd) and its 2.2-2.4 m doors, 2.7 m floors. The CC0 rigs are
  1.83 m, so they are scaled 0.956 (+-6 % per person); walk clips are time-scaled by the same factor so feet
  do not slide.
- Cars 4.4 x 1.9 m, one 4.5 m lane each way on the 9 m arterials. Flying cars 4.6 m; drones 1.1 m.
- 1 unit = 1 m, same as the city.

## Population (per district, from the city)
| District | Buildings x rate | People |
|---|---|---|
| Rust Brooklyn | 1.0 | 60 |
| Amber Midtown (warm, rich) | 1.6 | 51 |
| Dead Queens & Frozen Bay | 0.5 | 37 |
| The Steam Seam | 1.3 | 29 |
| Upper Terraces | 1.0 | 19 |
| Tower Plaza | fixed | 6 |

Each district has its own wake/sleep hours (`rc_city.gd` SLEEP). Plus 60 cars, 10 flyers between pads and 6
flyers cruising the lanes.

## What works (same movements as the greybox)
- People walk the navmesh, wait at the kerb for the red, cross on zebra crossings, sit on benches and noodle
  stools (real sit-down / stand-up clips), talk in pairs, wait at bus stops, go home through the city's doors,
  look at the player, flinch and run from a gunshot; panic spreads.
- Cars: lights at 14 junctions (no red runs in the test), give-way one at a time at the others, "don't block
  the box", brake for people and cars, park at the kerb and pull out, turn round at dead ends.
- Flyers lift off, climb, fly the city's sky lanes, bank (<= 0.5 rad), slow behind others, step up 7 m to pass
  crossing traffic, land on docks, roofs and snow pads.
- Player: WASD walk (Shift run), E enter/leave the parked car (drive) or the flying car on the nearest snow pad
  (fly: W/S, A/D, Space/C), F gunshot. Starts in Rust Brooklyn. Water and map edges block walking and driving.

## How to run
```
cd prototype/npc_life_godot
godot --path . real_city/real_city.tscn                                     # play
godot --headless --fixed-fps 60 --path . -s real_city/tests/test_real_city.gd -- --quick   # data tests (~1 min)
godot --headless --fixed-fps 60 --path . -s real_city/tests/test_real_city.gd               # + 150 s simulation (~8 min)
godot --path . real_city/real_city.tscn -- --mode=shots                     # screenshots -> real_city/shots/
godot --path . --write-movie out.avi --fixed-fps 30 real_city/real_city.tscn -- --mode=movie --short
real_city/tools/sync_city.sh                                                # after the city changes
```
Run one Godot at a time (the build bakes a 2950-polygon navmesh, ~4 s, plus 202 rigged people).

## Results (last full run, `real_city/tests/last_run.log`)
45 of 48 checks pass. Passing: graph reaches all 6 boroughs, all 11 bridges are streets and walkable, 98.9 %
of walk polygons in one network, crossing a street away from a crossing needs a detour, no door/seat in a wall,
cars never off the street (worst 0.95 m inside the edge), **0 red-light runs**, 172 parkings, walkers never in
walls or on a carriageway outside crossings/bridges, no walker jumps, flyers took off 43 / landed 33, bank
<= 0.50 rad, gunshot makes people run.

## Shots (`real_city/shots/`)
`01_iso_overview_same_as_city_render` (same camera as `city/render/overview_iso.png`), `02..07_iso_<borough>`
(same angle, close), `08..11_sit_*`, `12_crossing_people_wait_cars_stopped_at_red`,
`13_crossing_people_cross_on_green`, `14_two_people_talking`, `15_waiting_at_bus_stop`,
`16_flying_car_on_sky_lane`, `17/18_takeoff_dock_*`, `17/18_takeoff_ground_*`, `20_iso_air_lanes`,
`21..24_crowd_*` (gunshot, flinch, run), `25_player_running`, `26_player_driving`, `27_player_flying`.
Video: `real_city/shots/real_city_tour.mp4` (short tour).

## Known gaps
1. **Red lights: fixed.** Cars ran reds on short approaches (9-13 m edges): they now brake for the next
   junction's line before they reach it. 0 runs in the last test.
2. Gridlock breaker still removes about 8 cars per 150 s (a car stuck > 90 s is taken away, a new one appears
   out of view). Cause: queues on short edges between give-way junctions. Test check fails.
3. Flyers: two cruising flyers came within 0.4 m once, and one speed step of 39 m/s^2 was measured (source not
   found yet). Test checks fail. Likely at lane joins near the docks; a per-dock reservation would fix it.
4. FPS is low in the real window (1-2 FPS in the overview with 202 people and the full city, ~1700 meshes, no
   merging). Shots and the movie are frame-stepped so they are correct; play is not smooth yet. Fix: merge the
   city's static meshes (MultiMesh / one mesh per material) and cull far people harder.
5. No maglev (the city has none yet). Doors are walk-in/out only; the city's 2D room entry is not wired here.
6. Some close-up cameras clip into buildings (scripted camera, no collision).
7. A navmesh warning ("Invalid navigation index") prints about 12-31 times during start-up queries; paths still
   work.

## NEEDS FROM USER
- Play it once and say if 1.75 m people and the density per district look right.
- Say if cars should also use the small 5 m streets (now foot-only).
- Say if you want a maglev line or bus routes on the city plan.
