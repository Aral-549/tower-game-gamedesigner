# SPEC.md — Rules for anyone (human or AI) working in this folder

Read this whole file before you change anything. If a rule here conflicts with
what you think is best, follow this file and ask the owner. The owner is Arshad.

---

## 1. What this project is

- A 2D-looking **painted cyberpunk** game built in **Godot 4.8**.
- The game is a **tower of 10 floors**, each a different world. **Floor 1 is the
  neon city** (Earth). We build the whole city now. The "dark void with one
  streetlight" is only the story start, not what we build.
- Story and build plan: the owner's PDF "Tower game: story and build plan".
  Its art section says pixel art. **That part is overruled: the art is painted.**

## 2. Source-of-truth files (do not contradict them)

| File | What it holds | Who may change it |
|---|---|---|
| `STYLE_BIBLE.md` | the locked look: palette, line, light, banned words | owner only |
| `PIPELINE.md` | how art is made (boxes → paint → project → Godot) | owner approval |
| `CITY_PLAN.md` | city layout, districts, views, music, floor notes | owner approval |
| `SPEC.md` | this file | owner approval |
| `spots/**/PLAN.md` | plan for each hero spot | owner approval |

If your task needs one of these changed, **say so and stop**. Do not edit them
quietly to make your work "fit".

## 3. Folder layout (do not move or rename)

| Path | What | Rule |
|---|---|---|
| `kaggle/` | scripts that make images on Kaggle | add new `*_vN.py` files; do not overwrite older versions |
| `samples/<set>_vN/` | generated images + `REVIEW.md` | never delete or overwrite an old set; make a new `_vN+1` |
| `prototype/city_walk_godot/` | iso city walk prototype | one owner task at a time; log changes in `CHANGES_vN.md` |
| `prototype/sideview_godot/` | side-view street prototype | separate project; do not edit it from city-walk work |
| `spots/` | hero spot plans and assets | follow `PIPELINE.md` folder names |

Rules:
- **Never delete** images, scripts, screenshots or old versions. Make a new version instead.
- **Never edit both Godot projects in one task.** Each has its own owner.
- Every change to a Godot project gets a `CHANGES_vN.md` entry: what changed, why,
  which files, and proof it runs (log or screenshot paths).

## 4. Locked art rules (from the owner)

**Do:**
- Grounded, believable painted city. Real scale and real materials: concrete,
  rust, brick, wet asphalt, worn signs.
- Very dark night. About **70% of the screen near-black**. Light comes only from
  windows, signs, lamps, fire or magic.
- **Anything the player can use or fight is lit.** Scenery stays dark.
- Neon signs and lit windows are **crisp and clean**: sharp shapes, distinct
  colors, a tight soft glow. Colors never bleed into each other.
- Brush strokes are **visible but subtle**. Shapes and edges stay readable.
- **Every frame must look like a finished painting**, in every view, inside or
  outside a building. Match the approved refs.
- Each block/building varies: material, shade, wear, roof detail, shape.
  Light varies by place (pink neon pools, cyan shops, amber stalls, cold alleys).

**Never:**
- Anime, cartoon, cute, toy, miniature, pastel, flat vector, top-down map.
- Anime base models (e.g. Animagine) for world art.
- Pixel art or 64×32 pixel tiles.
- Heavy smudge or strong brush filters. Never run blur/smudge over neon or windows.
- Readable real brand names (e.g. "Kiroshi"). Use made-up brands.
- Paper borders, frames, text or watermarks in generated images.

**Approved refs** (copy these, not your own idea of "cyberpunk"):
- `samples/world_v3/`: 01, 02, 03, 09, 15
- `samples/world_v2/`: 01, 12, 15
- Rejected looks: `samples/world_v1/` 06, 08, 10, 12, 13.

## 5. Locked camera and view rules

- **Iso view:** orthographic, about 30° down, 45° turned. Same angle everywhere.
  The camera may **pan and follow only. Never orbit, rotate or free-zoom.**
  Projected paint breaks if the camera turns.
- **Two views in the game:**
  - Travel between places: **side view**, scrolls left/right, like Rue Valley's car scene.
  - Places you enter: **fixed iso room**, everything visible, like Rue Valley rooms.
- **Side view must feel 3D (2.5D):** camera a little above the street and a little
  angled. You see building fronts plus a bit of side wall. Signs and balconies stick
  out. The street recedes. Layers sit at real depths and move at their own speed.
  Depth comes from opaque layers, haze and darkness by distance.
  **No translucent / see-through layers in side view, ever.**
- **See-through effect** (cutout around the player) is ON only in iso view inside
  tall-building zones. It turns OFF everywhere else and always in side view.
- **Rooms:**
  - Small room: fills the screen, everything outside is **pure black**.
  - Important place (e.g. Noodle Corner): full-screen Rue Valley-style scene,
    outside dim and faint.
- **Entering a building:** camera zooms until the building front fills the screen,
  the door opens, cut to the full-screen interior, the door closes. About 1.5–2.5 s,
  skippable. Exit plays it in reverse.

## 6. Comfort rules (the owner's eyes hurt on early builds)

- Rain is soft and sparse, kept away from the player, never blocks the view.
- No fast flicker or flashing. "Reduce flicker" is on by default.
- Light grain only.

## 7. How to work (step by step — no shortcuts)

1. **Read first:** this file, `STYLE_BIBLE.md`, `PIPELINE.md`, `CITY_PLAN.md`, and
   the latest `CHANGES_vN.md` of the project you touch.
2. **Do the steps in order.** Do not skip, merge or "simplify" a step-by-step plan.
   If a step can't be done, say which one and why. Do not jump to a later step.
3. **One task, one project.** Change only the files the task needs.
4. **No silent scope changes.** If you think the plan is wrong, say so. Do not
   build something different.
5. **Do not claim it works until you ran it.** Run Godot headless with 0 errors,
   and take screenshots from many spots (not one good angle). Write the commands
   and results in `CHANGES_vN.md`.
6. **Judge art by eye against the approved refs.** Auto-checks (brightness,
   palette score) are hints, not a pass.
7. **Report honestly:** what passed, what failed, what is still rough.

## 8. Machine limits (this PC)

- Memory is often low (1–3 GB free). The graphics card has 3.5 GB: **too small for
  image AI. All image generation runs on Kaggle** (free T4).
- **Only one Godot process at a time** from your work. Close it after each test.
  Godot windows the owner opened are theirs: never close them.
- No big local image jobs in parallel. Work in small batches.
- Godot path:
  `C:\Users\h3r0\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe`

## 9. Secrets

- Kaggle credentials live only in `C:\Users\h3r0\.kaggle\`. Hugging Face token only
  in Kaggle Secrets as `HF_TOKEN`.
- **Never** open, print, copy or commit token files. Never put keys in code or logs.

## 10. Mistakes already made — do NOT repeat

| Mistake | Rule now |
|---|---|
| Used an anime model (Animagine); images looked cartoon | non-anime painterly model only |
| Text-only prompts; every image a different style | always use approved refs (img2img / style ref) |
| Camera drifted: street level, top-down | lock the iso camera; use depth/line guides from Blender boxes |
| Images too bright, looked like day | "very dark night" first; ban bright, pastel, daylight |
| Paper borders came back | put "border, frame, paper" in the negative prompt and reject them |
| City overview came out upside down (camera faced downhill) | check map direction against `CITY_PLAN.md` before accepting |
| Started an extra Kaggle run by mistake; wasted free GPU hours | check `kaggle kernels list --mine` before every push; one run at a time |
| Old diffusers version clashed with Kaggle's setup; run failed | pin versions that match the current Kaggle image; test install cell first |
| Rain too dense and flashing neon hurt the owner's eyes | follow section 6 |
| Translucent walls everywhere made a bad view | see-through only in tall zones, iso only |
| Buildings were plain cuboids | real building parts: shopfronts, awnings, balconies, pipes, setbacks |
| Brush/smudge filter too strong; neon windows smeared together | subtle brush; keep emissive parts out of the filter |
| Side view had translucent layers and ugly frames | opaque depth layers; check many scroll positions |
| Rooms showed only partly; neighbours clipped in | fit the whole room to the screen; hide or black out the outside |
| Said "it works" without pressing keys / without screenshots | run it and show proof before claiming done |
| Flat front-on (elevation) side-view paintings | reject; side view must be 2.5D |
| Followed the PDF's pixel-art line | art is painted, not pixel |
| Took the "one streetlight" story start as the build target | build the full city; the void is story only |
| Two jobs edited the same Godot files | one project per task |

Add a row here every time a new mistake is found. Never delete rows.
