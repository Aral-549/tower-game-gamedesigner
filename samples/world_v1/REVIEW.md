# World samples v1: review

Run: Kaggle `sreebhatia/world-samples-v1` version 3, Tesla T4, Animagine XL 3.1 + fp16-fix VAE,
diffusers 0.43.0 / transformers 5.27.1, text only (mood_test), 1024x1024, 28 steps, CFG 6.

- Images: 15 (3 per district)
- Avg seconds per image: **32.8** (first image 39.1 s with warm-up, the rest 31.8 to 33.7 s)
- Passed: **2**. Failed: **13**.

Sheet: `contact_sheet.png` (labeled, 5 rows by district x 3 columns, 384 px tiles).
`contact_sheet_kaggle.png` is the unlabeled sheet made in the notebook.

Checks are from the STYLE_BIBLE reject list: iso angle, low-key, palette, no text, not glossy 3D.
Numbers: mean luminance (lum, 0-255; the notebook check flags over 110 as not low-key) and
palette share (share of pixels near Night Navy / Indigo / Violet / Dusk Lilac; target about 0.8).

| # | File | Light | Iso | Low-key | Palette | No text | Not 3D | Lum | Pal | Verdict | Why |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 01 | 01_neon_market_noodle_corner | night | ok | ok | ok | ok (made-up glyphs) | ok | 93 | 0.83 | **PASS** | Closest to the bible. Stair is missing. |
| 02 | 02_neon_market_stall_alley | rain | ok | fail | ok | ok | ok | 124 | 0.72 | FAIL | Too bright. Pink roofs fill the frame. No clear key light. |
| 03 | 03_neon_market_rooftop_signs | night | ok | fail | fail | ok | ok | 134 | 0.59 | FAIL | Magenta used as area fill, not small light. |
| 04 | 04_tower_row_empty_plaza | night | fail | fail | fail | ok | ok | 197 | 0.00 | FAIL | Top-down. Bright pastel cyan and pink. Reads as day. |
| 05 | 05_tower_row_sky_bridge | dusk | ok | fail | fail | ok | ok | 178 | 0.01 | FAIL | Pale pastel. No violet dusk sky. |
| 06 | 06_tower_row_lobby | night | ok | fail | fail | ok | ok | 175 | 0.13 | FAIL | White exterior, not a lobby. Bright blue. |
| 07 | 07_low_docks_wet_pier | rain | ok | fail | fail | ok | ok | 126 | 0.07 | FAIL | Flat teal water fill. Rain ok. No night. |
| 08 | 08_low_docks_cargo_yard | night | fail | fail | fail | ok | ok | 174 | 0.16 | FAIL | Top-down map look. Grey. Off palette. |
| 09 | 09_low_docks_harbor_shack | dusk | ok | fail | fail | ok | ok | 168 | 0.13 | FAIL | Flat lilac. No key light. No teal sign. |
| 10 | 10_home_stacks_stacked_apartments | night | ok | fail | fail | ok | ok | 155 | 0.37 | FAIL | Peach daylight. Amber as area fill. |
| 11 | 11_home_stacks_lonely_bedroom | night | ok | fail | fail | ok | ok | 160 | 0.25 | FAIL | Good layout and mood idea. Too bright, moon is flat. |
| 12 | 12_home_stacks_stack_courtyard | night | ok | fail | fail | ok | ok | 153 | 0.50 | FAIL | Pink daylight. No amber windows at night. |
| 13 | 13_old_rail_yard_broken_cars | night | fail | fail | ok | ok | ok | 142 | 0.26 | FAIL | Near top-down. Flat grey ground. |
| 14 | 14_old_rail_yard_overgrown_tracks | night | ok | fail | ok | ok | ok | 139 | 0.62 | FAIL | Close. Mid-bright, a bit flat. Violet glow good. |
| 15 | 15_old_rail_yard_signal_tower | night | ok | ok | ok | ok | ok | 105 | 0.98 | **PASS** | On palette, violet lamps, iso. Somewhat busy. |

## Failure counts (13 failed)

| Reason | Images |
|---|---|
| Not low-key (too bright, pastel, day look) | 13 |
| Off palette (neon or amber as area fill) | 10 |
| Wrong camera (top-down) | 3 (04, 08, 13) |
| Readable text / logos | 0 |
| Glossy 3D | 0 |

## Seen on all 15 (outside the 5 checks)

- No film grain and no brush texture. The look is flat vector, not painted.
- Lines are fine and dark, close to the bible.
- No pure black. Neon is often too large.

## Next try (suggested)

- Put "very dark night, low-key, deep navy shadows" first in the prompt, before STYLE.
- Add to NEGATIVE: "bright, pastel, daylight, flat vector, top-down view, map view".
- Grain and brush texture come from post (STYLE_BIBLE section 7), so they can be added later.
