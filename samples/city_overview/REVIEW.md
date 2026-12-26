# City overview v1: review

Run: Kaggle `sreebhatia/city-overview-v1` version 1, Tesla T4. SDXL base 1.0 +
`madebyollin/sdxl-vae-fp16-fix`, 1536x1024 (fits the T4 with CPU offload + VAE tiling),
30 steps, CFG 6, DPM++ 2M Karras. 31-60 s per image (the v3 speed fix works).
Builder: `kaggle/build_city_overview.py`. Sheet: `kaggle/make_sheet_city.py`.

Camera plan: looking SOUTH, downhill. Tower Row near (bottom), Neon Market middle,
Home Stacks left (east), Rail Yard right (west), docks + bay + moon far (top).
The plan map is north-up, so this view is the map turned upside down.

| File | How made |
|---|---|
| T1, T2 | text only, iso words first and repeated |
| G1, G2 | img2img 0.8 from a crude PIL layout guide (`layout_guide.png`) |
| R1, R2 | img2img 0.5 from T1, v3 style words first |

## Per image

| # | Districts placed | Bay + moon far | Iso aerial | Style vs v3 | Text / border | Verdict |
|---|---|---|---|---|---|---|
| T1 | no | no | high, but strong vanishing point | sketchy, pink wash | paper border | FAIL |
| T2 | no (one grey-violet city) | moon yes, bay faint | yes, high 3/4, whole city | close: dark, ink-and-wash | none | **BEST, weak pass** |
| G1 | no | moon + water yes | no, flat eye-level skyline | flat poster, not painted | none | FAIL |
| G2 | no | moon yes, no bay | no, low skyline | flat, near black, no detail | none | FAIL |
| R1 | no | no | as T1 | painted, but pink wash | paper border | FAIL |
| R2 | no | no | as T1 | as R1 | paper border | FAIL |

## Honest summary

- **No image shows the 5 districts in their places.** SDXL ignores "left / middle / right"
  in a long prompt. No pink market center, no amber east, no violet west, no hologram fish,
  no cranes, no maglev ring that reads.
- **T2 is the pick.** High aerial over a whole dark city, painterly ink-and-wash like v3,
  moon on the far horizon, no text. It is a good "mood" overview, not a layout overview.
- **Layout guide img2img (G) failed.** At 0.8 the flat colour blocks came through as flat
  silhouettes. The guide's straight-on bands also pushed the camera to eye level.
- **Refine at 0.5 (R) kept T1's faults.** It added paint, but kept the pink wash, the vanishing
  point and the paper border. Style-first words did not fix the border.
- Paper border is back in T1/R1/R2 even with "border, paper edge" in the negative.

## Which worked

| Method | Result |
|---|---|
| Text only, iso first | camera and mood ok (T2), layout no |
| img2img 0.8 from flat guide | layout shapes leak, look goes flat |
| img2img 0.5 from text image | keeps the start's faults |

## Next try (suggested)

1. Use T2 as the base. Do region-wise inpainting: mask the center and inpaint "pink neon
   market + hologram fish", mask left for amber stacks, right for violet rail yard,
   top for teal docks + cranes + bay.
2. Or a depth/canny ControlNet from a 3D-ish block-out (iso boxes, not flat bands), with the
   T2 prompt, at control ~0.5.
3. Make the guide itself painterly and in iso (boxes with tops and sides), then img2img ~0.6.
4. Crop the outer 2% or add "deckled edge, white edge" to the negative to stop borders.
