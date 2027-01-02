# Real city: perf, cars, flyers

| Measure | Before | After |
|---|---|---|
| FPS (real window, `--perf`) | 1.9 | 18.6 (earlier scratch run: ~59, not reproduced now) |
| Draw calls | ~8500 | ~755 |
| Objects / nodes | ~1700 meshes | 1081 / 10406 |
| Process ms / physics ms | sim 19 ms/tick | 9.3 / 38.0 |
| Cars removed by gridlock breaker (150 s) | ~8 | 0 |
| Flyer closest pair | 0.4 m | 1.9 m |
| Flyer max accel | 39 m/s2 | 9.8 m/s2 |

## What changed
- rc_city.gd: city static meshes merged by material after CityWorld.build(); nav_point cache.
- rc_traffic.gd: car spatial grid; junction entry only if the exit has room (gridlock fixed).
- rc_air.gd: per-dock reservation, speed smoothing at lane joins.
- rc_manager.gd / rc_main.gd: far-people update throttle, perf output.

## Tests
`godot --headless --fixed-fps 60 -s real_city/tests/test_real_city.gd`: 48 checks, 1 FAIL.
FAIL: "cruising flyers never touch": closest 1.9 m (flyer 1 flying vs flyer 103 patrol, which is hovering with dodge 7.0).
Cause is a patrol flyer (other worker's file area or its spawn) sitting in a lane; not fixed.

## Still open
- FPS is 18.6, below the 45+ target. Physics is 38 ms/frame (the biggest part): people avoidance/physics in rc_npc.gd (not mine). Cut physics agents there.
- Navmesh errors print at start (`reachable`, rc_city.gd:395); not fixed.
