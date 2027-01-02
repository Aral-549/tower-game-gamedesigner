# NPC Life (living city) - HANDOVER

Module: `prototype/npc_life_godot/` (own Godot 4.8 project). Plan: `PLAN.md`. Nothing outside this folder was edited.

## What works
**3D greybox proof** (`scenes/main.tscn`, 3x3 blocks, 5 districts, night):
- **Pedestrians** (~118 at start): walk a baked navmesh of sidewalks + crosswalks (they cannot cross anywhere else),
  wait at the kerb for the light, avoid each other (NavigationAgent3D avoidance), idle with phone/fold-arms variants,
  sit on benches/noodle stools with real sit-down / stand-up clips, talk in pairs (also seated pairs), wait at bus
  and maglev stops, board the maglev and get off at another station, look at the player (head turn), flinch and
  run from danger, crowd panic spreads to neighbours. Day schedule: home / work / hang-out, wake and sleep per
  district. Density: Tower Row 8 (asleep by 21:30, empty and clean), Neon Market 56 (night market), Home Stacks 20,
  Old Rail Yard 12, Low Docks 22. Animation: one AnimationTree per person (idle/walk/jog blend, sit, talk, hit,
  phone); walk/jog clip speed is time-scaled to real ground speed so feet match the ground.
- **Cars** (34): lane graph, right-hand traffic, lights with yellow rule, left/right/straight turns (left yields to
  oncoming), brake for cars/pedestrians/the player, park at the kerb and pull out, spawn/despawn at portals off-map.
- **Air**: 4 flying cars + 3 drones fly between 11 rooftop pads (take-off, climb, Manhattan sky lanes at separate
  altitude layers, bank, landing), plus up to 8 through-traffic flyers. **Maglev** loop on a ring at y=12, 4 cars,
  5 stations, dwell 9 s.
- **Player**: WASD walk, Shift run, E enter/exit the parked car (drive) or the flying car on the Tower Row plaza
  pad (fly: W/S, A/D, Space/C), F = gunshot (people flee). Driving fast near people makes them flinch and flee.
- **LOD**: <38 m full rig + avoidance, 38-75 m rig at 1/3 animation rate, 75-150 m capsule proxy, beyond hidden.
  Measured in the real window (RTX 2050, 1280x720): avg 56.7 fps, min 16 (during warm-up/spawn), 118 people, 34 cars.

**Engine-neutral brain** (`brain/`, no Node types, runs in 2D or 3D): `schedule.gd` (day schedule, density),
`signals.gd` (lights), `motion.gd` (car target speed, flight speed profile, bank, turn limit, foot scale),
`ped_brain.gd` (full pedestrian state machine: walk, wait to cross, sit/stand, talk, stop, flinch, flee).
The 3D module uses schedule/signals/motion directly. `ped_brain.gd` drives the 2D adapter; the 3D `npc.gd` is the
same rules written against Node3D (not yet re-pointed at `ped_brain.gd`, see gaps).

**2D drop-in for snowy_cyberpunk** (`addons_2d/npc_life/`) - verified against a COPY of their real
`AmberMidtown.tscn` (their project was not touched).

## How to run
```
cd prototype/npc_life_godot
godot --path .                                   # play the 3D city
godot --headless --fixed-fps 60 --path . -s tests/test_runner.gd   # 3D movement tests (~4 min)
godot --headless --path . -s tests/test_brain.gd                   # engine-neutral brain tests (seconds)
godot --path . --resolution 1280x720 -- --mode=shots               # regenerate screenshots into shots/
godot --path . --write-movie shots/city_life.avi --fixed-fps 30 -- --mode=movie
godot --path . -- --mode=perf                                      # FPS report
addons_2d/tools/verify_in_copy.sh                                  # 2D adapter test in a copy of snowy_cyberpunk
addons_2d/tools/shots_in_copy.sh                                   # 2D screenshots
```

## Install the 2D adapter into snowy_cyberpunk (you do this; I did not edit that project)
1. Copy the folder `prototype/npc_life_godot/addons_2d/npc_life/` to `snowy_cyberpunk/addons/npc_life/`
   (keep the name: `NPC.tscn` loads `res://addons/npc_life/npc2d.gd`). It includes its own `brain/` copy.
2. In a borough scene (e.g. `AmberMidtown.tscn`) add as children of the root `Level` node:
   - `NpcLife2D` (script `npc_life_2d.gd`). It fills `World` (already Y-sorted) with `NPC2D` people on the level's
     `NavigationRegion2D` and uses `World/Portals` as home doors. Density per borough: its `people` export.
   - `AeroSkiffTraffic` (script `aero_skiff_traffic.gd`) for Amber Midtown / Upper Terraces / Dead Queens. It uses
     `World/Portals/SkyDock` and `Spawns/Plaza` as docks (or Marker2D in group `sky_dock`), flies Curve2D lanes at
     separate altitudes, lifts off/exits, banks, keeps spacing. Uses `res://sprites/vehicles/skiff_0x.png`.
3. Optional markers you place in the level: `Seat2D` (bench/stool/stoop, set `facing`), `TalkSpot2D`, `Stop2D`
   (bus/maglev/sky-dock wait), `CrosswalkZone2D` (road rect + `axis`; people wait for the light).
4. Danger: call `NpcLife2D.danger(screen_pos, radius_px)` (e.g. from a key or event).
5. Check: `addons_2d/tools/verify_in_copy.sh ~/Projects/snowy_cyberpunk` (runs the test on a copy).
Notes: NPC2D uses the same Visual/Sprite bottom-centre pivot and `depth_factor` 0.62 as `Player.gd`; no walk
frames: walking = bob and sway, sitting = eased squash and lean (a placeholder, see NEEDS).

## Results (real runs)
- `tests/test_runner.gd` (3D): RESULT: OK, 0 failures (final run after the brain refactor). `tests/test_brain.gd`: 17 checks. 2D verify: 8 checks, 0 failures.
- Tests cover: lights never both green; people only start crossing on red; sit/stand clip order and no pop (max
  pelvis step 0.017 m/frame); navmesh connectivity and crossings only on crosswalks; NPCs never jump (max step
  0.042 m/frame); cars never run a red (1 s grace for the yellow dilemma zone); car stops for a pedestrian; flyer
  separation (min 15.8 m), bank <= 0.5 rad, smooth accel (<= 9.8 m/s^2); take-off/landing; maglev stands still
  at stations; scripted sit lands on the seat (0.07 m); flinch then flee.

## Screenshots (`shots/`)
3D: `01_overview_city`, `02_neon_market_crowd`, `03_tower_row_empty_plaza`, `04..08_sit_*` (walk to stool, sit-down
a/b, seated, stand-up), `09_crosswalk_people_wait_cars_stopped_at_red`, `10/11_crosswalk_people_crossing_cars_yield`,
`12_two_people_talking`, `13_waiting_at_transit_stop`, `14_flying_car_cruise`, `15..17_takeoff_*`,
`18_air_lanes_wide`, `19_maglev_at_station`, `20_maglev_moving`, `21..24_crowd_*` (before gunshot, flinch, running,
fled), `25_player_running`, `26_player_driving`, `27_player_flying`. 2D (their real Amber Midtown): `2d_01..04`.
Video: `shots/city_life.mp4` (3 min scene tour, h264).

## Characters and animations: source and licence
All CC0 (public domain), by Quaternius, downloaded from quaternius.itch.io (free Standard packs), files in
`assets/characters/`, licence text `LICENSE_Quaternius_CC0.txt`:
- `UAL1_Standard.glb` Universal Animation Library (Standard): mannequin mesh + clips used: Idle, Walk, Jog_Fwd,
  Sitting_Enter, Sitting_Idle, Sitting_Exit, Sitting_Talking, Idle_Talking, Hit_Chest, Driving.
- `UAL2_Standard.glb` Universal Animation Library 2 (Standard): Idle_FoldArms, Idle_TalkingPhone.
- `Mannequin_F.glb` female mannequin (same rig, uses the same clips).
Same rig => no retargeting needed. No Epic/Unreal Marketplace or Epic Mannequin assets were used (the rig only
uses Unreal-style bone names). Mixamo was not used (needs a login); not needed for the clips above.

## NEEDS FROM USER
- **Real character art** to replace the grey mannequin: 3D: a rigged human on the Quaternius/UE5 skeleton (or any
  humanoid, I retarget). 2D: per NPC type (commuter, vendor, tower exec, dock worker) sprites for: walk cycle (8
  frames x front/back/side), idle, sit-down / seated / stand-up (side + front), talk, flinch, run. The 2D art has
  one standing sprite per NPC today, so sitting is an eased squash.
- Props to make the life real: benches, noodle stools, bus stop, lamp posts as sprites (2D) / meshes (3D), with
  seat positions. Tell me where `Seat2D` / `Stop2D` / `CrosswalkZone2D` markers go on each painted street.
- Decision: which boroughs should have skiffs (default: any level that contains the node).

## Files read (read-only)
`CITY_PLAN.md`, `SPEC.md`, `STYLE_BIBLE.md`, `PIPELINE.md`, `contracts/*.md` (listed; read paintover_street_v1.md),
`prototype/` folder listing (city_walk_godot, snowy_anime_godot not opened or edited: the 3D module builds its own
greybox street, no city model was ready). Also `~/Projects/snowy_cyberpunk/`: `README.md`, `project.godot`,
`scenes/Player.tscn`, `ExteriorBorough.tscn`, `Moth.tscn`, `AmberMidtown.tscn`, `scripts/level.gd`,
`exterior_borough.gd`, `player.gd`, `moth.gd`, `sprites/index.json`, and chat `dashboard_chat-18-1798372580`.

## Known gaps
- 3D `npc.gd` still has its own copy of the state machine; only `ped_brain.gd` (2D) uses the neutral one. Next step: point `npc.gd` at `brain/ped_brain.gd`. The cars' lane logic is not yet in `brain/` (3D only).
- Feet are matched by clip speed scaling, no foot IK; fast turns can skate a little.
- Seated people are not hidden when far away; their pose is frozen until they are near again.
- Cars: no pedestrians-in-car, no buses; stop-line "yellow dilemma" can run 0.5 s late; no collisions between
  player car and AI cars beyond slowing.
- Flyers do not avoid buildings other than by flying above them (layers 100 m+); player flyer ignores walls.
- Mannequin has one material colour per person (tint only); no clothes, no faces.
- The city greybox is not the painted city; the 3D module should be re-pointed at the real city models when ready
  (the data it needs: sidewalks, crosswalks, seats, doors, stops, pads, lane graph).
- Wall-clock: the first seconds after start drop to ~16 fps while 100+ rigs build.
