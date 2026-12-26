# Side-view travel street, floor 1: layer review (sideview_v1)

Kernel `sreebhatia/sideview-v1` (Kaggle, 6 versions), dataset `sreebhatia/sideview-style-ref`.
Model: SDXL base 1.0 + fp16-fix VAE, IP-Adapter `ip-adapter_sdxl_vit-h` (style ref), canny ControlNet
`diffusers/controlnet-canny-sdxl-1.0` from run 4 on. Seamless left/right tiling via circular x-padding on
every UNet/ControlNet conv plus a wrap-padded VAE decode; guides are drawn with wrap-around.

## Method per run

| Run | Mode (`build_sideview.py`) | Change | Result |
|---|---|---|---|
| 1 | default | img2img from flat elevation guides, IP ref R2 | L0–L4 a/b. L0/L1 fine, L3 street flat and empty |
| 2 | `l3fix` | L3 repainted harder (denoise up) | L3_c/d: more detail, still flat elevation |
| 3 | `v25` | img2img from 2.5D guides (street_25d, near_25d) | L3p_a/b, L2p_a/b: perspective lost, painting drifted to flat |
| 4 | `cn` | + canny ControlNet on 2.5D guides | L3p_c/d, L2p_c: geometry kept, poster-flat, heavy smudge |
| 5 | `clean` | canny CN, clean-illustration style, anti-smudge negative, no "impasto/smudged" words, lower denoise, IP ref world_v3/01 at 0.25–0.4 | L0_c, L1_c, L2_c, L2p_d, L3p_e/f: crisp edges, distinct neon. **Used for sky to near** |
| 6 | `obl` | new oblique street guides L3qa/b/c (skew 0.9, blocks stepping 0/-90/-180, wide side walls; awnings, blade signs, AC units, balconies sticking out; window interiors with shelves, lamps, counter, stools, mullions, reflection streak), canny CN 0.85–0.95, strength 0.72–0.80, IP 0.3 | L3q_a, L3q_a2, L3q_b, L3q_c: side walls and interiors survive. **Used for the street** |

## Picks (baked by `kaggle/depth_sideview.py` to `depth/` and `prototype/sideview_godot/art/`)

| Godot layer | Z (m) | Source | Verdict |
|---|---|---|---|
| sky | -600 | L0_c | Clean night sky, cloud bands, no seam (0.08) |
| far | -260 | L1_c | Hazy blue towers, few lit windows; fog baked into base |
| mid | -120 | L2_c | Dark towers, crisp signs; fog baked into base |
| near | -45 | L2p_d | Shop row with blade signs and awnings; picked over L2p_a–c (smudged / flat) |
| street | 0 | L3q_a2 + L3q_b + L3q_c (9216 px) | Three-quarter shop row in 3 variants; A2 has the two doors. L3q_a lost to A2 (letter-like marks on a sign, smeared sky). Joins crossfaded from each tile's own wrap (opaque), wrap seam 1.67 |
| fg | 8 | L4_b | Poles and wires, near-black |
| fg_near | 14 | L4_a (mirrored) | Low street junk passing close to the camera |

Rejected: L0_a/b, L1_a/b, L2_a/b, L3_a–d, L3p_a–f, L3q_a, L2p_a–c (flat elevation, front-on, flat glass, smudge,
or lost perspective).
Sheets: `raw_sheet.png`, `raw_sheet_L3.png`, `raw_sheet_25d.png`, `raw_sheet_cn.png`, `raw_sheet_clean.png`,
`raw_sheet_obl.png` (run 6: a, a2, b, c).

## Owner steering, how it was met

- **Opaque depth, nothing see-through:** every layer alpha is binary (opaque or cut), solid share of shape
  = 1.0 for all 7 layers. Fog is baked opaque into the lower part of far/mid/near; no fog cards, no additive glow.
- **Atmospheric depth:** far layers get higher gamma, blue haze and fog; near layers full contrast.
- **3D-feeling side view:** run 6 street repainted from oblique guides; blocks step forward and back,
  their side walls show, and awnings, signs and AC units stick out toward the camera.
- **About 70% near-black:** offline frames at 8 camera positions (7.5–93.5 m, all three variants and every
  join) measure 79–82% of pixels with luminance < 0.12 (mean 80%).
- **Crisp neon:** haze and fog skip emissive pixels; no blur anywhere in the bake; Godot glow only levels 0–1,
  threshold 0.85.
- **Many scroll positions:** `kaggle/preview_sideview.py` renders the same card stack offline →
  `frames/frame_00..07.png`, `frames_sheet.png`. No seams found; seam scores ≤ 0.61 except fg (2.36, inside dark poles).

## Known limits

- The side walls all face one way (fixed skew), so the view does not turn as you walk.
- The blade signs are clean flat neon panels with no lettering (on purpose: no text). L3q_c has faint
  letter-like marks on two signs.
- The shop row repeats every 9216 px (about 98 m); the noodle and shop doors come back once per repeat.
- The near layer (L2p_d, tall blocks behind the street) is still run 5 and fairly front-on; it sits in haze.
