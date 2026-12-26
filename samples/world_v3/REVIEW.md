# World samples v3: review (v2 painted look + futuristic cyberpunk)

Run: Kaggle `sreebhatia/world-samples-v3` version 1, Tesla T4, SDXL base 1.0 +
`madebyollin/sdxl-vae-fp16-fix`, 1024x1024, 30 steps, CFG 6, DPM++ 2M Karras, fp16, CPU offload.
Builder: `kaggle/build_samples_v3.py`. Sheets: `kaggle/make_sheet_v3.py`.

Two passes, same prompts and seeds:
- **Pass A** (`passA/`): text only. Prompt = ISO + scene + ISO again + STYLE + FUTURE + LIGHT.
  Negative adds street level, eye level, one-point perspective, vanishing point, border, frame,
  paper edge, orange floor.
- **Pass B** (`passB/`): img2img, strength 0.7, start image = a v2 tile per district
  (01 for Neon Market, 10 for Tower Row, 03 for Low Docks, 12 for Home Stacks, 15 for Old Rail Yard).

Speed: A 141 s/image, B 104 s/image (v2 was 33 s). The slowdown is most likely
`from_pipe` sharing the offloaded pipeline. The fix (a fresh img2img pipeline after pass A) is in the
builder now. A second kernel `sreebhatia/world-samples-v3b` with that fix was pushed by mistake
just as v1 finished. Its output is not used.

## Which camera fix works

| Pass | Iso camera | Style match v2 | Futuristic | Dark (lum) |
|---|---|---|---|---|
| A text, iso first | 15/15 elevated, parallel lines | weak: sketchy, flatter, brighter | strong in 01-06 | 46-89, avg 60 |
| B img2img 0.7 | ~9/15 (rail yard and 07 still low) | strong | weak, reads as old city | 30-43, avg 37 |

- Putting the iso words first and repeating them **does lock the camera**. That fixes the main v2 failure.
- The cost: SDXL's "isometric" pulls in a game-art look. Some tiles float on a flat background
  (03, 11 in A), which reads like a diorama. Colors become flatter and neon spreads into fills.
- img2img keeps the v2 brushwork and darkness, but it also keeps v2's old buildings. The future
  items (mega-towers, drones, maglev) mostly do not show up. The rail-yard start (v2 15) is eye level,
  so B 13-15 kept eye level. That start image was a bad pick.

Neither pass hits all four goals. The final 15 below take the better image of each pair.

## Final picks (root folder, label shows A or B)

| # | File | Pass | Iso | Future | Style v2 | Palette | Text | Verdict | Why |
|---|---|---|---|---|---|---|---|---|---|
| 01 | noodle_corner | A | ok | ok | weak | ok | ok | **PASS** | Iso shop corner, LED edges, screens. Sketchier than v2. |
| 02 | stall_alley | A | ok | ok | fail | fail | ok | FAIL | Cyan and magenta wash the whole frame. Busy, no stalls. |
| 03 | rooftop_signs | A | ok | ok | weak | fail | ok | FAIL | Floats on flat lilac ground, diorama look. |
| 04 | empty_plaza | B | ok | weak | ok | weak | ok | **PASS** | Dark iso block, LED lines. Magenta panels a bit big. No plaza. |
| 05 | sky_bridge | B | ok | ok | ok | ok | ok | **PASS** | Dark towers, elevated rail with light trail. No glass bridge. |
| 06 | lobby | B | ok | weak | ok | weak | ok | FAIL | Tower outside, not a lobby. Magenta fill inside. |
| 07 | wet_pier | B | fail | weak | ok | ok | ok | FAIL | Near eye-level pier. Mega-city only faint behind. |
| 08 | cargo_yard | B | ok | fail | ok | ok | ok | FAIL | Dark and on-style, but an old building. No future read. |
| 09 | harbor_shack | A | ok | fail | weak | ok | ok | FAIL | Good iso shack on stilts. Nothing futuristic. |
| 10 | stacked_apartments | B | ok | ok | ok | ok | ok | **PASS** | Stacked dark blocks, amber and pink rooms, walkways. |
| 11 | lonely_bedroom | B | ok | weak | ok | ok | ok | **PASS** | Cut-away rooms, bed visible, amber lamp. Future is mild. |
| 12 | stack_courtyard | B | ok | weak | ok | ok | ok | **PASS** | Iso courtyard door, pipes, amber windows. Future is mild. |
| 13 | broken_cars | A | ok | ok | fail | ok | ok | FAIL | Iso maglev cars, but flat and poster-like, too bright (62). |
| 14 | overgrown_tracks | A | ok | fail | fail | fail | ok | FAIL | Bright green grass fills the frame. Off palette. |
| 15 | signal_tower | A | ok | fail | weak | fail | ok | FAIL | Old brick hall, green windows. No sensors or future. |

**Passed: 6. Failed: 9.** The count is the same as v2, but the failures changed:

| Reason | Images |
|---|---|
| Wrong camera (eye level) | 1 (07) |
| No future read | 4 (08, 09, 14, 15) |
| Style drift from v2 (flat, sketchy, diorama) | 5 (02, 03, 13, 14, plus weak 01) |
| Neon or color as area fill | 4 (02, 03, 14, 15) |
| Subject drift | 06 (also 04, 05 pass without their named subject) |
| Readable text, paper border, orange daylight floor | 0 |

## One future city?

**No.** The A tiles and the B tiles look like two different games. A is bright, sketchy, game-iso.
B is dark and painterly like v2. Within B, Tower Row and Home Stacks start to read as one dark
future city. Docks and Rail Yard still read as an old present-day town.

## Next try (suggested)

- Use img2img from the **pass A** iso tiles (they have iso and future shapes) at strength about
  0.5, with the v2 STYLE first. That should paint the v2 look over a locked iso, future layout.
- Or SDXL depth/canny ControlNet from pass A tiles, with the v2 prompt.
- Drop "isometric game art" from ISO. It brings the diorama look. Keep "elevated 3/4, 30 degrees down".
- Rail Yard: green grass and pink moons. Add "green, pink moon" to its negative.
