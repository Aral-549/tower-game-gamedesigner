# Real city round 2 report

## 1. Foot sliding (test_foot_slide.gd, LOD 0, 30 s, about 8800 windows)
| State | round 1 end | round 2 |
|---|---|---|
| walk cruise | 24.1 % | 20.3 % |
| walk turning | 74.5 % | 61.1 % |
| walk near-stop | 79.8 % | 79.6 % |
| pause (Move clip) | 47.4 % | 69.2 % |
| legs stepping, body still | 258 | 101 |
| TOTAL over 15 % | 31.6 % | 29.7 % |

The goal (under 10 %) is NOT met.
Changes in rc_npc.gd:
- Turn rate follows speed (1.0 to 2.6 rad/s; panic keeps 6). Speed eases down smoothly with the turn angle.
- Look-around turns while standing: 0.5 rad/s (were 1.6 to 2.0).
- A body under 0.12 m/s shows the idle pose (no stepping on the spot).
Why it is still high:
- The test counts a planted foot that swings while a standing body turns as slip. Pauses and turns are mostly this.
- Jog: only 3 to 5 windows per run, so it was not calibrated.
- LOD 1 was not measured again.
- The "2x real vs commanded speed" windows: the guard (nav snap, furniture push) moves people beyond `speed`.
  rc_manager.gd placement was read; it places people once at start and is not the cause.

## 2. Speed (real window, `--perf --prof`)
| Measure | before (PERF_CARS_REPORT) | round 2 |
|---|---|---|
| FPS, vsync on | 18.6 | 60.0 first run, 44.7 second run (host busy) |
| FPS, vsync off | n/a | 110.8 first run, 78.2 second run |
| people ms per tick | 10.55 | 8.3 to 10.8 (noisy) |
| guard ms per tick | 6.34 | 3.2 to 3.8 |
| physics ms per frame | 38.0 | 18.9 to 28.4 |
Change: the navmesh snap in the guard runs on every 8th step per person (a step is under 0.1 m).
The 45+ FPS goal was met in the first runs. The last vsync-on run was 44.7 while another Godot was running on the host.

## 3. Flyers (rc_air.gd)
- Fixed: two flyers head-on both braked to 0 and froze in the air. Now only the higher id holds back.
- New: a flyer brakes for any closing flyer at its height, in time (braking distance from its speed).
- Dodge now stacks 7 m above the other flyer's own dodge (up to 21 m).
- Still FAILS: closest 1.1 m (was 0.2 m in my first run, 1.9 m in the perf report).
  The near-miss keeps happening at about (34, 56, -56), where a patrol path crosses a lane near a dock.
  Dodging is turned off near pads there. Next step: keep patrol routes out of the dock approach.

## 4. Shots
`shots/41_foot_slide_clear_view_0..2.png`: walker in clear view (the camera checks line of sight), mid-stride.

## 5. Test runs
- test_foot_slide.gd --secs=30: results above.
- test_real_city.gd: 48 checks, 2 FAIL. One is the flyer gap.
  The other is "no walker jumped": 0 to 2 teleports per run, once 246 (not repeated). The cause was not found.

## Commits
ffb01e5, bc49b08 (rc_npc.gd), the flyer commit (rc_air.gd), and this report.
