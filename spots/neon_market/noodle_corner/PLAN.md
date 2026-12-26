# Test Spot Plan: Neon Market / Noodle Corner

Purpose: prove the whole pipeline on one spot before building the kit or other spots.
Follows `PIPELINE.md` and `STYLE_BIBLE.md`. Budget: about half a day.

## 1. The scene

A small noodle stall tucked into a street corner under a stair, late at night.
Steam rises into pink neon. The street is wet. Above, the moon sits between two
towers. One stool is empty. It should feel warm in a cold, lonely city.

Why this spot: it tests every hard part at once. It has a strong main light (the
neon sign), a warm practical (the stall lamp), wet reflections, steam haze, clear
front / middle / back layers, and objects that hide the wall behind them.

## 2. Layout (top-down, camera looks from bottom-left)

```
            BG_tower_L      BG_tower_R      (moon between, backdrop)
   +----------------------------------------------+
   | MG_wall_back  [MG_shutter] [MG_window_glow]  |
   |   MG_stairs (rise to the right, up to a door)|
   |        MG_sign_neon (vertical, on the wall)  |
   |                                              |
   |      FG_stall  (counter, roof, lamp)         |
   |   FG_stool x3      FG_cables (overhead)      |
   |                FG_puddle (decal)             |
   +----------------------------------------------+
            street edge (fades to haze)
```

## 3. Gray-box object list

| Name | Layer | Shape | Note |
|---|---|---|---|
| BG_tower_L | BG | tall box | silhouette, haze |
| BG_tower_R | BG | tall box | silhouette, haze |
| BG_backdrop | BG | flat card | uses `backdrop/skyline_night.png` + moon |
| MG_wall_back | MG | L-shaped wall | corner of two buildings |
| MG_shutter | MG | flat box | closed shop next door |
| MG_window_glow | MG | box + emissive | amber window, upper floor |
| MG_stairs | MG | stepped boxes | metal stair to a door |
| MG_door | MG | flat box | top of stairs |
| MG_sign_neon | MG | flat card + emissive | main key light, magenta |
| MG_ac_fans | MG | 2 small boxes | on the wall |
| FG_stall | FG | box counter + slanted roof | main subject |
| FG_stall_lamp | FG | small sphere + emissive | warm amber practical |
| FG_stools | FG | 3 cylinders | one pulled out |
| FG_pot | FG | cylinder on counter | steam source |
| FG_cables | FG | curved tubes | hang across the top of frame |
| FG_puddle | FG | flat plane | wet floor reflection mask |
| GROUND | MG | plane | wet street |

Gap rule: keep the stall at least about 1.5 m clear of `MG_wall_back`, and the
stools clear of the stall, so each layer can be cut out cleanly.

## 4. Light plan

| | Night (default) | Dusk |
|---|---|---|
| Key light | magenta neon sign, upper left of stall | low violet sky from back right |
| Second | warm amber stall lamp | stall lamp, softer |
| Rim | cool moon white from back right | lilac sky rim |
| Bounce | pink on wall and stall roof, amber on counter | lilac on walls |
| Reflections | neon + lamp in puddle and wet ground | faint sky in puddle |
| Haze | steam from pot, light violet in BG | thin warm haze |
| Neon on | sign, window | window only, sign flickering low |

Light method: start with **A (shader-driven)**. Try **B (painted layers)** once on
this spot only to compare, and time the cleanup.

## 5. Scene words for prompts

Night:
> Small noodle stall in a street corner under a metal stair, late night, steam
> rising from a pot, three stools, one empty, wet street, magenta neon sign on the
> wall, warm amber lamp over the counter, closed shop shutter next door, amber
> window above, cables overhead, two towers and a full moon behind.

Dusk: same words, swap "late night" for "early dusk, violet sky", and "magenta neon
sign" for "neon sign mostly off".

Each prompt = scene words + style block + light block + negative prompt from
`STYLE_BIBLE.md`.

## 6. Outputs (folder: `spots/neon_market/noodle_corner/`)

| File | Required |
|---|---|
| `graybox.blend` | yes |
| `guides/depth.png`, `lines.png`, `normal.png` | yes |
| `guides/mask_fg.png`, `mask_mg.png`, `mask_bg.png` | yes |
| `guides/emissive_mask.png`, `wet_mask.png` | yes |
| `night/base.png` | yes |
| `dusk/base.png` (or shader settings, if method A holds) | yes |
| `clean/bg_clean.png`, `clean/mg_clean.png` | yes |
| `night/shadow.png`, `light_key.png`, `glow.png` | only for the method B test |
| `spot.glb` | yes |
| `NOTE.md` for Astra | yes |
| `TIMES.md` (minutes per step, problems) | yes |

## 7. Steps and time

| # | Step | Time |
|---|---|---|
| 1 | Lock camera, pick and record ortho scale for "street" | 20 min |
| 2 | Gray-box all objects with prefixes and gaps | 40-60 min |
| 3 | Render guides and masks | 15 min |
| 4 | Night paint-over, 4 tries, check reject list, pick best | 30-60 min |
| 5 | FG-hidden render + paint `bg_clean`, MG-hidden + paint `mg_clean` | 30 min |
| 6 | Dusk: shader settings first, paint-over only if it looks wrong | 20-40 min |
| 7 | Method B test on night (optional) | 30-60 min |
| 8 | Project onto gray-box, export `spot.glb` | 30-60 min |
| 9 | Engine test: layer shader, pan camera, swap night/dusk | 30-60 min |
| 10 | Write `NOTE.md` and `TIMES.md` | 15 min |

## 8. Done when

- [ ] Camera angle and ortho scale are written into `STYLE_BIBLE.md`.
- [ ] Night image passes every item on the reject list.
- [ ] Panning left and right shows no blank patches behind the stall or stools.
- [ ] No stretching on any surface at the locked angle.
- [ ] Night and dusk swap in the engine with no visible seam.
- [ ] Neon glows, the puddle reflects, steam reads as haze.
- [ ] It looks like the same world as the mood image (palette, grain, line).
- [ ] `TIMES.md` says how long each step took and which steps were painful.

## 9. What we learn from it

- Does method A (shader light) look painted enough, or do we need method B?
- How long cleanup really takes, so the 10-spot estimate can be fixed.
- Whether the gap size is enough for the camera's pan range.
- Which kit parts this spot needs (feeds the Neon Market kit list).

## 10. Risks

| Risk | What to do |
|---|---|
| AI ignores the iso angle | raise ControlNet depth + lineart strength |
| Style drifts between night and dusk | same seed, same refs, only change light words |
| Steam looks muddy | paint steam as a separate glow card in the shader |
| Neon sign shows real text | use made-up glyphs; mask and repaint if needed |
| T4 runs out of memory | 1024 px first, upscale after |
