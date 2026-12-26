# sideview_godot: floor 1 side-view travel street (Godot 4.8)

## What was made

- New project `prototype/sideview_godot/` (main scene `scenes/main.tscn`, 1920x1080, window 1600x900).
  `prototype/city_walk_godot/` was not touched.
- **2.5D card scene** (`scripts/main.gd`, Node3D): seven opaque, unshaded painted cards at real Z depths,
  shown through a perspective camera (FOV 30) slightly above the street. The camera only slides along x and
  never orbits, so parallax comes from true depth:
  sky -600 m, far towers -260, mid towers -120, near blocks -45, street 0 (play lane), foreground poles 8,
  near-camera junk 14. Each card repeats its texture and jumps by whole tiles under the camera, so the street
  never ends. Cards use an alpha-scissor cut-out: pixels are fully solid or not drawn, never blended.
- **Street (shop row) is a three-quarter view**: painted from oblique guides (Kaggle run 6). Blocks step forward
  and back with visible side walls; awnings, blade signs, balconies and AC units stick out; shop windows show
  lit interiors (shelves, lamps, counters, stools, reflections). `art/street.png` chains three shopfront
  variants A|B|C (9216 px, about 98 m) so the row does not repeat soon; the doors are in variant A.
- Other layers come from Kaggle run 5. Every layer was graded by `kaggle/depth_sideview.py`: far layers darker,
  hazier and bluer, fog painted solid into layer bases, no blur on lit windows or signs. Picks and run history
  are in `samples/sideview_v1/REVIEW.md`.
- Player silhouette (`scripts/player.gd`, Sprite3D with alpha-cut) walks the painted sidewalk; the camera follows.
- Calm rain (`scripts/rain.gd`, 160 opaque drops), tight neon glow (WorldEnvironment glow levels 0–1,
  threshold 0.85), soft colour grade (`shaders/grade.gdshader`).
- Two doors: Noodle Corner (street px 880) and Shop (px 2140). Within 1.1 m a prompt shows
  "E  Enter Noodle Corner" / "E  Enter Shop".

## Controls

| Key | Action |
|---|---|
| A / D or Left / Right | walk |
| Shift (held) | run |
| E | enter door (when the prompt shows) |
| R | toggle rain |

Debug args after `--`: `--autowalk`, `--screenshot=<path>` (auto-walk, save after about 4 s, quit).

## Verification

- `godot --headless --path . --import`, then `godot --headless --path . --quit-after 300 -- --autowalk`:
  0 errors, 0 warnings (`headless_run.log`).
- `screenshot.png`: one short windowed run, `godot --path . -- "--screenshot=screenshot.png"` (approved;
  Godot closed after).
- Scroll check offline: `kaggle/preview_sideview.py` renders the same card stack at 8 camera positions across
  all three variants and their joins → `samples/sideview_v1/frames/` (79–82% near-black, no visible seams).

## Placeholders

- Player is a flat dark silhouette with no walk animation.
- Entering a door only prints the name and fades the screen; no interiors yet (iso interiors come later).
- Blade signs are blank neon panels (no lettering on purpose).
- Side walls always face the same way; the view does not turn as you walk.
