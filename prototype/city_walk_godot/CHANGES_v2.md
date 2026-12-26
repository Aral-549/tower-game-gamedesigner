# City Walk v2: changes

Godot 4.8. Headless check (`tools/check.ps1`) reports 0 script or shader errors.
The v1 project is backed up in the crew scratch folder (`c49c07cd\v1_backup`).

## 1. Rain and eye comfort
- The v1 particle rain (6000 drops) is gone. Rain is now a screen-space shader (`shaders/rain.gdshader`). It has 3 sparse layers of thin, low-contrast, slightly slanted streaks, weighted toward the screen edges, with a clear circle around the player.
- The ground shader (`wet_ground`) draws ripple rings and a wet sheen that follows rain strength. Puddles reflect neon softly.
- There are no flashes and no strobing. **R** cycles off / light / heavy. The default is light.
- Neon: about 1 sign in 10 breathes slowly between 75% and 100%. Nothing pulses bright.
- The film grain is softer. **Reduce flicker** (key **F**) is ON by default. It makes signs steady and freezes the grain.

## 2. View (locked iso camera, pan only)
The camera never orbits. The view is now kept clear by **level design** (see steering 2). The soft circle cutaway is kept only as a small fallback.
- Tall buildings stand only on the far side of each street. The near side is short, or a ground-floor stage set with a painted cut top, or an open lot.
- Small occluders (signs, poles, AC units) dither-fade near the player.
- A soft circle cutaway with a small radius (2.6 m, off inside rooms) catches whatever is left.
- The player silhouette shows through when the player is hidden.
- **Z** steps between 3 fixed zooms (normal / close / wide).
- Look-ahead shifts the view 2.6 m toward the walking direction and scales with zoom.

Why this mix: a large cutaway or roof hiding makes holes in the painted city and it pops as you walk. Placing the low buildings on the camera side keeps every frame a whole picture. The fallback only removes small things.

## 3. Painted look
- A triplanar brush-stroke texture is built from crops of the reference PNGs (`tools/make_textures.py`, which high-passes and blurs them and adds synthetic dabs). The results are in `textures/`.
- `toon.gdshader` adds color variation, edge wear, grime and rust streaks that run down from ledges, a painted rim light, dry-brush highlights and a dark-base to lighter-top gradient.
- The post shader runs a Kuwahara-style filter (radius 2, mix 0.55) to give a soft painted finish, without becoming cartoon-like.

## 4. Enterable places
| Place | Where | Room light |
|---|---|---|
| Noodle Corner | stall with seats under a stair, door ≈ (10.8, 14.8) | warm amber |
| Kiosk 24 (shop) | door ≈ (18.8, -3.0) | cool white / cyan |
| Stack Apt 1B | door ≈ (15.3, 18.4) | dim warm |

- Walk to a door and a prompt appears. Press **E** to enter.
- The room is built inside the real building. The camera glides in to a closer zoom. The front walls and roof hide.
- The outside stays visible but darker, desaturated and blurred. Each room has its own key, fill and rim lights.
- Press **E** or walk to the door to leave. The camera glides back out and you stand at the same spot.

## 5. Map
- The minimap in the top-right corner shows streets, the player arrow, place icons and the current place name.
- **Tab** or **M** opens the full map with the district name (Neon Market) and the place labels.
- Mood moved to **N**.

## Steering 1: less monotonous
- Each block gets seeded paint: hue, material (concrete, brick, rusted metal, tiles), stroke direction and size, grime amount, window pattern, roof clutter, height and setbacks. Neighbours are forced to differ.
- Strokes are visible and have broken light edges, dry-brush highlights and a gradient from base to top.
- Light pockets come from a zone map (`zone_tex`): pink neon, cyan shop, amber stall, cold moonlit alley and dark gaps. Fog color and density change per zone, with darker gaps between the pools of light. Overall contrast stays calm.
- **Before/after, same street, same spawn:** `shots_v2/before_after_street.png` (v1 on the left, v2 on the right). The sources are `before_street.png` and `after_street.png`.
  - Before: gray uniform boxes, flat color and heavy rain.
  - After: mixed materials and heights, stroked surfaces, separate light pools and calm rain.

## Steering 2: modular buildings, level design, interiors
- **Modules.** Buildings are assembled from parts instead of single cuboids:
  - storefronts, awnings, roller shutters, recessed doors, hanging signs;
  - balconies, AC units, pipes, gutters, fire escapes, window frames and sills;
  - ledges and cornices, setbacks, roof tanks, antennas, sheds, slanted roofs;
  - back towers with chamfers and spires.

  Neon Market is dense with signs. Parts are batched with a MultiMesh per material.
- **Level design.** Each lot's height cap grows with its distance from the street on the camera side: `(dist + 3) / 1.22`. Lots under 6 m become stage-set ground floors with a painted cut top, or open lots. Towers stand only in the back ring. The camera side stays open with railings, low walls, stalls, vehicles and pipes. Only small occluders fade.
- **Interiors.** The camera zooms in smoothly. The building shell is hidden and the room is shown.
  - Outside the room, everything is darkened and desaturated (`focus_dim` and `focus_grade`) and blurred in post.
  - Neon and window emissives are dimmed too, so they do not clip to white.
  - Anything in front of the room along the view direction is cut away (`focus_cut`).
  - Each room has its own lighting: amber, cool cyan or dim warm. Leaving zooms back out.
- **Shots:** `street_near_side_low.png`, `building_closeup.png`, `interior_noodle.png`, `interior_shop.png`, `interior_apt.png`.

## Controls
| Key | Action |
|---|---|
| WASD / arrows | walk |
| Shift | run |
| E | enter / leave |
| Z | zoom (3 steps) |
| Tab / M | full map |
| R | rain off / light / heavy |
| F | reduce flicker |
| T | time of day |
| N | mood |
| H | hide HUD |
| F12 | screenshot |
| Esc | quit |

Command-line args for testing (after `--`):
- `--shot=<png>`, `--frames=N`
- `--tod=dusk`, `--mood=broken`, `--rain=0|1|2`
- `--pos=x,z`, `--zoom=0|1|2`
- `--enter=noodle|shop|apt`
- `--map`, `--flicker=0`

Tools:
- `tools/check.ps1` runs the headless error check.
- `tools/shot.ps1 <png> [args]` takes a windowed screenshot.

## Shots (`shots_v2/`)
| Shot | Shows |
|---|---|
| `street_night_light_rain.png` | street at night, light rain |
| `cutaway_view.png` | fallback cutaway behind the apartment block |
| `interior_noodle.png`, `interior_shop.png`, `interior_apt.png` | the three interiors |
| `full_map.png` | full map |
| `before_street.png`, `after_street.png`, `before_after_street.png` | before/after of the same street |
| `street_near_side_low.png` | near-side low buildings |
| `building_closeup.png` | building close-up with details |

## Still placeholder
- All geometry is boxes and cylinders with painted shaders. There are no modeled or hand-painted art assets yet. The player is a capsule.
- The music nodes have no audio streams. There is no rain or room ambience.
- Holo Fish is a simple shape.
- Only Neon Market is built.
- The v1 fade rect is still in the scene but unused.
- `focus_cut` assumes the fixed camera angle (pitch 30, yaw 45). If the camera angle changes, update `FOCUS_STEP` in `shaders/cutaway.gdshaderinc`.
- Interiors are single rooms with no furniture interaction.
