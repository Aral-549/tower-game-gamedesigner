# City Walk (Godot 4.8): v3 changes

v3 adds full-screen rooms, see-through only in tall-building streets, a V side view, the Kaggle-painted texture sheets and a darker, plan-doc lighting grade. The v3b pass then softened the brush effect and added a door entry animation. The street layout is the same as v2, so the before and after shots show the same place.

## Rooms

- Entering a place (E) shows the room full screen. The front walls are cut down to 0.45 m and the roof and upper floors are hidden. The camera fits the room's 8 corners (`IsoCamera.fit_points`, margin 1.04).
- There is a per-room flag, `kind`, set in `city_gen.gd` through `_make_room(..., kind)`:
  - `ROOM_SMALL` (Kiosk 24 shop, Stack Apt 1B): the outside is pure black (`focus_black` = 1, `black_out` in post).
  - `ROOM_IMPORTANT` (Noodle Corner): a Rue Valley scene, with the outside faintly visible (dim and slightly see-through).
- Plan-doc darkness, used in town and in rooms: about 70% of the screen is near-black. Post crushes dark mid-tones (x0.62 between luma 0.04 and 0.32) and boosts chroma. Ambient light is 0.26 to 0.6 and the moon is 0.16 to 0.6. Light comes from windows, signs and neon. A small key light on the player keeps the player readable.

## Entry animation (v3b)

- Enter takes about 2.15 s:
  1. The camera zooms until the building front fills the screen (0.8 s).
  2. The hinged door swings open (0.45 s).
  3. Fade to black (0.25 s).
  4. The full-screen room fades in (0.3 s).
  5. The door closes behind (0.35 s). Once closed, the street door panel is hidden so it does not stand in front of the room.
- Leave plays the same steps in reverse: fade, front view with the door open, the door closes, the camera returns to the street.
- Space or E skips to the end (`Tween.custom_step`). Walking onto the room's door spot also starts the leave animation.
- The doors are built by `CityGen._anim_door()` and stored in `city.doors[id]`.

## See-through only in tall-building zones

- A block is a tall zone when buildings of at least 12 m (`TALL_H`) cover at least 16% of its area (`TALL_FRAC`). The zone is the block grown by half a street plus 1 m. Two back-ring edge strips are also tall zones. The result is 9 of 25 blocks.
- Each zone is an `Area3D` (`TallZone_i`). The `see_amt` shader global blends 0 to 1 at 1.4 per second, so the cutout circle, the silhouette and the color change fade in and out smoothly.
- The spawn point (4, 23) is outside a tall zone. Point (40, 23) is inside one.

## Side view (V)

- V works only inside a tall zone. A hint at the bottom center shows "V  Side view" or "V  Back to iso view".
- **Which one was used:** an in-project orthographic `SideCamera` (pitch -14°, size 13, 4.8 m behind the street). It follows the player along the street axis.
- `sideview_godot` was not used and not edited. It is a separate 2D project in progress with its own `res://` paths. Instead there is a hook: if `res://sideview/main.tscn` exists in this project, V loads it in a CanvasLayer and freezes the player.
- The side view always turns the see-through effect and its color change off (`see_v` is forced to 0). They come back only in iso view inside a tall zone.

## Style

- Texture sheets were made on Kaggle (user sreebhatia, kernels `city-textures-v3` and `city-textures-v3-p2`). They use SDXL base 1.0 img2img with the fp16-fix VAE and circular padding for seamless tiles, from the approved refs v3 01/02/03/09/15 and v2 01/12/15, with non-anime prompts. Pass 2 redid 5 sheets that drifted.
- `tools/make_atlas_v3.py` builds `textures/v3/facade_atlas.png` (3x3), `ground_asphalt.png` and `ground_paving.png`.
- Facades get atlas cells through the `i_sheet` instance uniform: market, stacks, shack, brick, alley, roof, interior wall and paving.
- Extra detail from a separate RNG (`_rng_sheet`), so the v2 layout is unchanged: sagging cable bundles, conduits, junction boxes and sign boxes.
- v3b subtler paint, about a third of the earlier strength:
  - Post paint mix 0.7 to 0.23, radius 3 to 2.
  - Toon `stroke_amt` 0.33, brush 0.45 to 0.15, dry-brush 0.75 to 0.25.
  - Ground stroke range 0.97 to 1.03, ground sheet amount 0.22.
- v3b crisp neon: bright pixels skip the paint pass (`smoothstep(0.32, 0.6, max rgb)`). Glow is tight (levels 0.8 / 0.55 / 0.18, intensity 0.35 to 0.55). The cutout is a clean circle with no dither. Window glass variation is 0.92 to 1.05.
- v2 eye comfort is kept: soft rain and `--flicker=0` / F to reduce flicker.

## Controls and launch args

- Controls: WASD to walk, Shift to run, E to enter or leave, **V for side view**, **Space to skip the door animation**, Z zoom, Tab/M map, R rain, F flicker, T time, N mood, F12 screenshot, H hide HUD.
- Args: `--shot= --frames= --tod=dusk --mood=broken --rain= --pos=x,z --zoom= --enter=noodle|shop|apt --map --flicker=0`.
- New in v3: `--side`, `--v2look` (v2 look for the before shots), `--enteranim=<id>`.

## Shots (`shots_v3/`)

| File | What |
|---|---|
| `before_street_v2.png` / `after_street.png` | Same street, v2 and v3 |
| `before_after_street.png` | Both side by side |
| `before_room_noodle_v2.png`, `before_room_shop_v2.png` | v2 rooms |
| `room_noodle.png` | Important room, outside faintly visible |
| `room_shop.png`, `room_apt.png` | Small rooms, outside black |
| `tall_zone_seethrough.png` | See-through on in a tall zone (40, 23) |
| `side_view.png` | V side view, see-through off |
| `enter_anim_zoom.png`, `enter_anim_door.png` | Entry animation frames |
| `spot_west.png`, `spot_north.png`, `spot_close.png` | Extra checks around town |
| `texture_sheets_v3.png` | The Kaggle sheets |

## Run without errors

`shots_v3/run_log_v3.txt` has every run: the headless checks (spawn, side view at (40, 23), each room, `--enteranim=noodle` for 400 frames) and every windowed shot. All runs show 0 `ERROR` or `WARNING` lines. The last re-shoot (after the door-hide and ground fixes) is at the end of the log.

## Placeholders and limits

- Atlas cell 4 ("tower") came out abstract in both Kaggle passes and is not used.
- `tools/check.ps1` and `tools/shot.ps1` cannot run on this machine because the PowerShell execution policy blocks scripts. Run the Godot commands inline instead.
- The large grey and black ground patches are the v2 puddle mask. They were kept so the before and after streets match.
