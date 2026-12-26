# World samples v2: review

Run: Kaggle `sreebhatia/world-samples-v2` version 1 (first push worked), Tesla T4,
`stabilityai/stable-diffusion-xl-base-1.0` + `madebyollin/sdxl-vae-fp16-fix`, text only,
1024x1024, 30 steps, CFG 6, DPM++ 2M Karras, fp16, model CPU offload.
Prompt = STYLE + ISO + scene + LIGHT, with the STYLE and NEGATIVE blocks verbatim from
STYLE_BIBLE section 10. Long prompts are encoded in 75-token chunks (SDXL would cut at 77).
Builder: `kaggle/build_samples_v2.py`. Sheet: `kaggle/make_sheet_v2.py`.

- Images: 15 (3 per district, 2 dusk, 2 rain)
- Avg seconds per image: **33.4**
- Passed: **6**. Failed: **9**.

Files: `contact_sheet.png` (labeled, 5 rows by district x 3 columns, 384 px tiles),
`contact_sheet_kaggle.png` (unlabeled), `summary.json`, `stats.json`, `world-samples-v2.log`.

Numbers: lum = mean luminance 0-255 (over 110 = not low-key). pal = share of pixels near
Night Navy / Indigo / Violet / Dusk Lilac (target about 0.8). v1 averaged lum 149; v2 averages 42.

| # | File | Light | Grounded | Iso | Low-key | Palette | No text | Not 3D | Lum | Pal | Verdict | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 01 | noodle_corner | night | ok | ok | ok | ok | ok (glyphs) | ok | 38 | 0.85 | **PASS** | Brick corner, stair, stall, magenta ring sign. Wall is a bit too magenta. |
| 02 | stall_alley | rain | ok | fail | ok | ok | ok | ok | 41 | 0.91 | FAIL | Near street-level perspective. Street, not a stall alley. |
| 03 | rooftop_signs | night | ok | ok | ok | ok | ok | ok | 39 | 0.95 | **PASS** | Good iso building. Drift: street corner, not a rooftop. |
| 04 | empty_plaza | night | ok | fail | ok | ok | ok | ok | 39 | 0.95 | FAIL | One-point street perspective. Old brick, not glass towers. |
| 05 | sky_bridge | dusk | ok | fail | ok | ok | ok | ok | 44 | 0.97 | FAIL | Strong perspective lines. Rail tracks, no sky bridge. |
| 06 | lobby | night | weak | ok | ok | fail | ok | ok | 37 | 0.90 | FAIL | Unreadable shapes, magenta streaks as area fill. Not a lobby. |
| 07 | wet_pier | rain | ok | fail | ok | ok | ok | ok | 44 | 0.82 | FAIL | Canal in one-point perspective. Mood and teal are good. |
| 08 | cargo_yard | night | ok | ok | fail | fail | ok | ok | 68 | 0.64 | FAIL | Salmon-orange ground, off palette. Painted paper border. |
| 09 | harbor_shack | dusk | ok | fail | ok | ok | fail | ok | 51 | 0.94 | FAIL | Letter-like text on the sign. Camera near eye level. |
| 10 | stacked_apartments | night | ok | ok | ok | ok | ok | ok | 30 | 0.96 | **PASS** | Dark, grounded, good 3/4 angle. No laundry or walkways. |
| 11 | lonely_bedroom | night | ok | ok | ok | ok | ok | ok | 35 | 0.96 | **PASS** | Style fine. Drift: back alley with a lamp, not a bedroom. |
| 12 | stack_courtyard | night | ok | ok | ok | ok | ok (glyphs) | ok | 37 | 0.84 | **PASS** | Best of the set. Amber windows, bike, door at human scale. |
| 13 | broken_cars | night | ok | fail | ok | ok | ok | ok | 39 | 0.96 | FAIL | Low ground-level camera. Carriage itself looks right. |
| 14 | overgrown_tracks | night | ok | ok | ok | fail | ok | ok | 47 | 0.86 | FAIL | Magenta glow band fills the frame; should be faint violet. |
| 15 | signal_tower | night | ok | ok | ok | ok | ok | ok | 40 | 0.94 | **PASS** | Grounded tower, iron stair. Moon is orange, not Moon White. |

## Failure counts (9 failed)

| Reason | Images |
|---|---|
| Wrong camera (street-level or one-point perspective) | 6 (02, 04, 05, 07, 09, 13) |
| Neon or color as area fill / off palette | 3 (06, 08, 14) |
| Readable-looking text | 1 (09) |
| Not low-key | 1 (08) |
| Anime / cartoon / toy / pastel | 0 |
| Top-down map view | 0 |
| Glossy 3D | 0 |

## One world?

Yes, much more than v1. All 15 share one hand: dark ink-and-wash painting, brush texture,
thin dark lines, worn brick and concrete, wet ground, navy and violet with small magenta and
teal lights. None look anime, cute or toy-like. The camera is the weak point: it swings
between iso 3/4 and street-level perspective, so as game tiles they do not yet line up.

## Seen on all 15

- Grounded materials and real scale came through (doors, stairs, cars, people at size).
- Subject drift in 03, 04, 05, 06, 11: the scene part is weaker than the style part.
- Grain is light; heavy uniform grain should still come from post (bible section 7).

## Next try (suggested)

- Put ISO + scene first, then STYLE, so the subject leads and the pooled embedding carries it.
- Add "street level, eye level, one-point perspective, vanishing point, border, frame,
  paper edge" to the negative.
- For a locked iso angle, use a depth or line ControlNet from the Blender iso camera
  (PIPELINE step), since SDXL base does not hold iso from text alone.
