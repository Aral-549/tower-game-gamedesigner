# NPC foot slide (moonwalk) report

## Measure
`tests/test_foot_slide.gd` (run: `godot --headless --fixed-fps 60 --path . -s real_city/tests/test_foot_slide.gd -- --secs=30 [--lod=1]`).
Every 0.5 s window, every person: the planted foot (lower ankle) is followed in world space. Mismatch = foot slip / ground speed. Over 15 % counts as bad.

## Cause found
The walk blend space had "Walk" twice (walk at 1.0, walk_fast at 1.8) with two separate clip clocks. Between 1 and 1.8 m/s two out-of-phase copies were mixed. The stride shrank to about half. Legs moved, the body went on: the moonwalk.
Also:
- The clip speed used the wanted speed, not the real one.
- Under 1 m/s the cadence stayed at full speed while the stride faded (legs stepping on the spot).
- LOD 1 advanced the clip every 3rd frame at 3x speed.

## Fix (rc_npc.gd only)
- Blend space `sync = true` (one shared clock).
- `_anim_speed()`: clip speed and blend come from the real moved distance per frame, smoothed. Calibration `FOOT_K = 1.35`, measured.
- Under walk speed: stride and cadence both fall with sqrt(v), so feet ease to a stop.
- LOD 1: every 2nd frame, with the exact time missed.

## Numbers (lod 0, 30 s, about 8800 windows)
| State | before >15 % | after >15 % |
|---|---|---|
| walk cruise | 95.1 % | 24.1 % |
| walk avoidance | 93.8 % | 19.4 % |
| walk group | 91.2 % | 37.6 % |
| walk accel | 83.2 % | 51.2 % |
| walk turning | 92.7 % | 74.5 % |
| walk near-stop | 78.5 % | 79.8 % |
| jog/flee | 96.6 % | 95.3 % |
| pause (Move clip) | 41 % (all pauses) | 47.4 % |
| wait / idle / sit | 6 to 10 % | 6 to 10 % |
| TOTAL | 77.2 % | 31.6 % |

Mean planted-foot drift at cruise: 0.49 of body travel before, 0.00 after (signed). LOD 1 total: about 60 % after the sync fix, 56 % after the LOD change. Gliding with a walking pose: 0 windows (before and after). Legs striding with a still body: 282 before, 258 after.

## Not met
The goal (under 5 %) is not reached. Left over:
- Turning, near-stop, pause-after-walk and accel/decel windows. Part of the number is the test (a foot circling a turning body counts as slip).
- Jog was not calibrated (`FOOT_K` was tuned on walk).
- Pauses: legs still move in some windows (167 of 698 on the Move clip). Cause not found.
- LOD 1 stays noisy.
- Some windows show measured speed up to 2x the commanded speed; the cause may be in the manager placement code (not my files).
Next: jog calibration, a turn-in-place clip or slower turns.

## Shots
`shots/40_foot_slide_closeup_0..2.png`: one walker, 0.3 s apart. Walkers show stride poses with legs apart; one is partly hidden behind a wall.
No change needed in rc_manager.gd and the other files for the fix above.
