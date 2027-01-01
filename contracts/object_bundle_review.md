# Adversarial review: object bundle (2026-12-26)

Reviewer did not write the change. All tests ran on a copy of the project at
`$KIROCREW_SCRATCH/cw_test` (= /home/h3r0-k1ll3r/.kiro/crew/scratch/f6942aea/cw_test).
No implementation file in the repo was changed. Screenshots are in
`/home/h3r0-k1ll3r/.kiro/crew/scratch/f6942aea/cw_test/shots/` (called `shots/` below).
Stand-in painting: `/tmp/marker.png` (magenta left third, yellow top strip, cyan bottom strip on the right two thirds, green block at right edge).
Helper scripts in the copy: `t.gd`, `t1b.gd`, `t2.gd`, `t4.gd`, `setcsv.py`.

Side view only works in a tall zone (`--side` is ignored elsewhere, "side view: false").
Tall-zone spots used: 40,23 / 53,23 / 23,40.

## Summary

| # | Test | Result | Severity |
|---|---|---|---|
| 1 | collider=none | works | none |
| 2 | cutaway=no | works for the painted box; side view then blocked (by design) | low |
| 3 | bad view files | no crash, falls back; extra engine ERROR lines; 1x1 / non-square accepted silently | low |
| 4a | index.csv missing | works (one warning) | none |
| 4b | missing `cutaway` column | script errors on every building, city does not build | medium |
| 4c | malformed rows | silently skipped / silently overwritten / case-sensitive | medium |
| 5 | mapping | street faces correct; back faces (-X, -Z) are painted too, MIRRORED | high |
| 6 | light fields | per-object, but the effect is small | low |

## Findings

### F1. collider=none removes the collision (OK)
- Input: `collider=none` on b_005 (build_index 5, tall, 13.7x15.7).
- Expected: no collision shape for it (case 7).
- Actual: CollisionShape3D count 459 -> 458. The one removed was the 13.7 x 17.2 x 15.7 box at (-81, 8.6, -81.8). `t1b.gd` found no other shape inside the building footprint (+1 m) afterwards. The ground floor adds no colliders of its own. Setback upper box uses the same flag (code).
- Severity: none.
- Evidence: `/tmp/t1.txt` (counts); no screenshot (counted by script, not walked).

### F2. cutaway=no is honoured by the painted box; side view then fully blocked
- Input: `cutaway=no` on b_113, b_114, b_109, b_108 (stage), player at 53,26.5 iso and 53,23 side.
- Expected: see-through never cuts it (case 8).
- Actual: iso at 53,26.5: with default, the 4.5 m circle cuts the roof slab and the player is visible. With `cutaway=no`, the slab is intact and the player is hidden behind it (only a ghost outline). Side view at 53,23: the south-side building now stays and fills the screen (side clip no longer hides it). That matches the contract wording, but the owner can lock the camera out of a street by one sheet cell.
- At 40,23 iso, setting cutaway=no on ALL rows changed nothing (33 differing pixels): nothing occluded the player there, so that spot cannot show the flag.
- Not verified: only the painted body (and wall stubs) get `i_flags` through `_paint`. Small parts batched with `_part` (awnings, signs, cables, railings) use the shader default (cut allowed) and are still cut. A `cutaway=no` building may therefore lose its details but keep its walls.
- Severity: low.
- Screenshots: `shots/t2e_53_26_5_base.png` (cut, player visible), `shots/t2e_53_26_5_nocut.png` (not cut, player hidden), `shots/t2c_base_side.png` vs `shots/t2c_nocut_side.png` (side view blocked), `shots/t2_all_nocut_iso.png` vs `shots/t2_base_iso.png` (no difference at 40,23).

### F3. Bad view files
Input: b_078 with front_z.png valid and front_x.png replaced by each case below (headless, `/tmp/r_*.txt`).

| Case | Expected | Actual |
|---|---|---|
| missing file | flat colors + one warning naming the object | OK: `objects: b_078 has no painted face x, flat 3D colors used` |
| 0-byte PNG | same | falls back and warns, but Godot also prints 3 `ERROR: ... Error loading image ... ERR_FILE_CORRUPT` lines |
| truncated PNG (3000 bytes) | same | same as 0-byte |
| random bytes / 3 text bytes named .png | same | same as 0-byte |
| 1x1 PNG (red) | accept or warn | accepted silently, stretched to a flat red face. No warning |
| 64x32 RGBA, alpha 0 | accept or warn | accepted silently, stretched to 512x512, alpha dropped (red) |
| both faces bad | flat colors, one warning | OK, warning names `z` (z failed; x was valid so only z reported) |

- No crash, exit 0, layers do not shift (bad images are skipped before they get a layer).
- Issues: (a) extra red ERROR lines in the log, contract says one warning; (b) wrong size or aspect is never reported; (c) with no views at all (today's repo state) the log carries 127 warnings with a backtrace each, and the message prints `zx` for "both missing" (reads like a face called zx); (d) all painted faces are resized to 512x512 and put in one Texture2DArray: 127 buildings x 2 faces is about 250 layers, roughly 90 MB with mipmaps (estimate, not measured).
- Severity: low.

### F4a. index.csv missing: OK
- Input: file removed. Actual: one warning `objects: no res://world/objects/index.csv, flat 3D colors used`, `objects=0`, city builds, 459 shapes (unchanged). Severity: none.

### F4b. A required column is missing: city does not build
- Input: sheet without the `cutaway` column (header and cells removed).
- Expected: warning or default `yes`, like a missing sheet.
- Actual: `SCRIPT ERROR: Invalid access to property or key 'cutaway' on a base object of type 'Dictionary'` (and `flags`), repeated for every building; the run did not finish (timeout, exit 124). `_obj_paint` reads `o["cutaway"]`, `o["rain_sheen"]`, `o["lit_windows_night"]`, `o["neon_broken"]` etc. directly; only `collider` uses `.get` with a default. `build_index`, `id`, `paint_z/x` are also read directly in `_load_objects`.
- Severity: medium (one deleted column breaks the whole game; contract wants a named failure).
- Evidence: `/tmp/r4_nocutcol.txt`, input `/tmp/v_nocutcol.csv`.

### F4c. Other sheet variants
| Input | Expected | Actual |
|---|---|---|
| quoted comma and quotes in `notes` | row read normally | OK, notes read back intact, 127 rows |
| rows in a different order | same | OK (rows keyed by `build_index`) |
| columns in a different order | same | OK |
| extra unknown column (middle and end) | ignored | OK |
| CRLF line endings, BOM at start | same | OK |
| row with too few cells | warning naming the row | row dropped SILENTLY (objects 126), that building gets default look, collision, cut |
| duplicate `build_index` | check fails (contract case 3 spirit) | last one silently wins |
| `collider=None`, `cutaway=No` (capital) | tolerated or rejected | `None` still builds a collider (exact lowercase compare); `No` falls to "no cut" (`== "yes"`). Inconsistent, silent |
| `lit_windows_night=abc` | reject | becomes 0.0 silently |
| row count (127) vs buildings (153) | warn | buildings with no row (open lots, rows above 127) fall back silently. Fine today, but no warning if a row is deleted |
- Severity: medium (silent data loss when the owner edits the sheet by hand; the sheet check script in the plan is not built yet).

### F5. Mapping: street faces correct, back faces mirrored (HIGH)
- Input: marker painting on `front_z.png` and `front_x.png` of b_108, b_109, b_110, b_081, b_083, b_084, b_078. Side view at 40,23 (z faces) and 23,40 (x faces); iso at the same spots.
- Expected: marker on the LEFT of each face as seen from the street, not mirrored, not upside down.
- Actual, street faces (+Z and +X): correct. Magenta left third is on the left, yellow strip at the top, cyan at the bottom, green on the right. Side z: magenta left of each building front. Iso (23,40): small building's +X face has magenta at left end, green at right end.
- Actual, other faces: the shader chooses the layer with `an = abs(normal)` and `an.x > an.z`, with no sign check. So the -X and -Z faces get the same painting, and there it runs mirrored (u increases the other way when seen from outside). Seen in side view at 23,40: the near building's -Z wall (alley-facing, left of screen) shows green, then cyan bottom, then magenta nearest the corner, i.e. left-to-right reversed. Contract says only the street faces are painted (and the code comment says "+X / +Z faces").
- Impact: every alley, gap between buildings and block back wall shows a mirrored copy of the street painting (text and signs read backwards), and `paint_x=no` buildings still show a painted -X face if `paint_z=yes` (the layer lookup uses the face the normal is closest to, not the sign). Also `blocks_view`/-Z faces facing the player in side view are the first thing the owner sees.
- Severity: high.
- Screenshots: `shots/t5_z_side.png` (z, correct), `shots/t5_x_side.png` (x street face correct on the shop front at right; mirrored -Z wall at left), `shots/t5_x_iso.png`, `shots/t5_z_iso.png`.
- Suggested fix (not applied): `fx = an.x > an.z` -> also require `wnrm.x > 0.0` / `wnrm.z > 0.0` for painting, or flip `uu` for negative normals and give back faces `layer = -1`.

### F6. Light fields are read per object, effect is small
- Input: b_078, `--mood=broken`, iso at 23,10, rows (a) default 0.35/0.25, (b) `lit_windows_night=0` and `neon_broken=0`, (c) only lit=0, (d) only neon_broken=0. Also all four light fields 0 in saved mood vs default.
- Expected: painted glow drops (case 6).
- Actual: it drops, but only the emissive part. Region mean luminance (330x260 px around the building): default broken 46.1; (b) 42.9; (c) 42.9; (d) 42.9. Saved mood: default 88.7, all four fields 0 gives 75.2 (magenta marker px 146 -> 136). The painted color itself (`mix(col, fac*1.1, 0.92)`) and `facade_base` stay lit whatever the fields say, so a "lit_windows=0" building still shows bright painted windows. Contract status line already says this is a brightness scale, not per-window.
- `lit_windows_night=0` AND `neon_broken=0` give the same result as either alone (product `lit * neon`), so one zero is enough; no way to light windows but not neon.
- Severity: low (documented limit).
- Screenshots: `shots/t6_base_broken.png`, `shots/t6_zero_broken.png`, `shots/t6_litzero_broken.png`, `shots/t6_neonzero_broken.png`, `shots/t6_base_saved.png`, `shots/t6_all0_saved.png`.

## Not checked
- Setback (two-box) buildings with a painting: not rendered (the upper box reuses `i_frect` of the whole footprint, so a cropped upper box would sample the painting off-center; worth a look).
- Whether the `-Z/-X` mirroring also shows in the player-facing iso at positions other than those above.
- Per-device texture memory (F3d is an estimate).
- Rain, dusk, and `rain_sheen` per object.
