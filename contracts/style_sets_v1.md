# Contract: style_sets_v1 (Kaggle run `snowy-style-sets-v1`)

## Purpose
Remake all 37 pictures of `snowy_cyberpunk_godot_assets` in 3 art styles
(ink painting, anime, arcade pixel art). Same folders, same file names.
Every picture is a full-bleed 2K (2560x1440) scene for the game map.
It does not place pictures in Godot; that is a later step.

## Inputs
- Kaggle dataset `<user>/snowy-src-v1`: the 37 source `.jpg` files in their
  folders, plus `MANIFEST.md` and `WORLD_MAP_GRAPH.json`.
- `JOBS` list in the notebook: one row per source file (path, kind, subject).

## Behavior cases
| Input | Expected output |
|---|---|
| any source `X/Y/name.jpg` | `out/<style>/X/Y/name.jpg` (try 1) and `out/<style>/_try2/X/Y/name.jpg` (try 2) |
| every output | exactly 2560x1440, RGB, no blank paper border |
| kind `room` / `scene` | layout follows the source (canny ControlNet) |
| kind `sheet` (houses, people, props, vehicles) | becomes a full scene: the objects stand in their own snowy street |
| style `arcade` | true pixel grid: 512x288 cells, one shared palette per style |
| one style | first picture (`master_style_boys_workshop`) is the anchor; all others use it as IP-Adapter style ref |
| run end | `out/<style>/contact.jpg`, `out/summary.json`, copies of MANIFEST.md and WORLD_MAP_GRAPH.json in each style |
| time over 10.5 h | stop cleanly; all try-1 pictures come before any try-2 |

## Edge cases that must be covered
- White pictures (`tower_floor1_white_infinite_space`) stay mostly white.
- Night ref (`animation_ref_neon_market_corner`) stays dark.
- A crash on one picture is logged and the run goes on.

## Explicitly out of scope
- Godot import files, collision, map graph edits.

## Status
- [x] Drafted
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
