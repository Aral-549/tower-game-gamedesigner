# Art Pipeline: Painted 2D Look on Simple 3D (Rue Valley Method)

Owner: Arshad. Builder: Astra. Style: grounded painted cyberpunk city, real scale and
materials, moody night (see `STYLE_BIBLE.md`). Not anime, not cartoon.

## 1. The idea in one line

Build plain 3D shapes, render them from one locked isometric camera, have AI paint
over those renders in the locked style, then project the paint back onto the shapes.
Shaders swap painted light layers. No real-time ray tracing.

```
Blender gray-box -> locked iso camera render (depth, lines, normals, masks)
  -> ComfyUI + ControlNet paint-over (locked style + light words)
  -> light layers (base, shadow, highlight/rim, neon glow)
  -> camera projection back onto the gray-box
  -> engine shader mixes layers per time of day / mood
```

We do not paint every page. We paint:
- a reusable **kit of parts**,
- about **10 hero spots** by paint-over,
- **one far backdrop** (skyline + moon),
- and let a **painted-look shader** cover filler streets.

## 2. World scope

Rue Valley is a few small, dense places. Do the same.

| District | Neon color | Mood | Hero spots |
|---|---|---|---|
| Neon Market | pink / magenta | loud, crowded | 3 |
| Tower Row | cold cyan | rich, empty | 2 |
| Low Docks | teal | wet, rainy | 2 |
| Home Stacks | warm window glow | quiet, lonely | 2 |
| Old Rail Yard | violet | dark, broken | 1 |

Districts are joined by short streets built from the kit. The moon is visible from
every district and works as a landmark.

## 3. Locked camera (never change after approval)

- Projection: orthographic.
- Angle: true isometric style, pitch 30 degrees down, yaw 45 degrees. (Pick once in
  Blender, save as `iso_camera.blend`, reuse for every render and in the engine.)
- Ortho scale: one fixed value per shot size (wide, street, interior). Write the
  numbers into `STYLE_BIBLE.md` once chosen.
- Render size: 1536 x 1536 for hero spots, 1024 x 1024 for kit parts.
- The engine camera must use the same angle and ortho scale, or the projected paint
  will not line up.
- **Game camera rule: pan only. No orbit, no rotate, no zoom.** Paint projected from
  one camera only looks right from that camera. Rotating or zooming stretches the
  paint and shows gaps. Panning along the same angle is safe. Zoom, if ever needed,
  is a fixed second ortho scale with its own paint-over, never a smooth zoom.

## 4. Step by step

### Step 1: Gray-box (Blender, free)
- Model rough boxes: walls, floors, stairs, stalls, signs as flat cards, pipes as
  cylinders. No detail, no textures.
- Keep a **gap between layers**: foreground props stand clear of the back walls so
  the scene can be cut into front, middle and back.
- Name objects with a layer prefix: `FG_`, `MG_`, `BG_`.
- Time: 15 to 40 minutes per hero spot.

### Step 2: Render guide images (Blender)
From the locked camera, render:
- `depth.png` (Z pass, normalized)
- `lines.png` (Freestyle or edge detect)
- `normal.png` (normal pass, used later by the shader)
- `mask_fg.png`, `mask_mg.png`, `mask_bg.png` (object index or holdout per layer)
- `emissive_mask.png` (where neon signs and windows are)
- For live time of day (method C, Step 7): `rough_mask.png` (white = shiny metal,
  glass, wet ground; black = dull concrete, cloth), `wet_mask.png` (where rain
  pools and streaks), `window_mask.png` (one gray value per window group, so
  windows can switch on in batches). Start these from object index, then touch up.

### Step 3: AI paint-over (ComfyUI on Kaggle free T4)
- Model: pick one and keep it. Preferred order:
  1. SDXL base 1.0 (no anime checkpoints) + ControlNet (depth + lineart) + IP-Adapter with the 2 to 3
     approved style refs. Best control and style lock. Fits a T4.
  2. Qwen-Image-Edit, if it gives better style match from refs.
  3. Z-Image-Turbo for fast drafts only.
- Inputs: `depth.png`, `lines.png`, style refs from `style-refs/`.
- Prompt = scene words + style block + light block (see section 6).
- Fixed seed per spot so light variants match.
- Generate 2 to 4, check against the reject list, redo bad ones once, then show.

### Step 4: Make light layers
For each hero spot and each kit part, produce:

| Layer | File | What it holds |
|---|---|---|
| Base | `base.png` | flat color, soft ambient only, no strong light |
| Shadow | `shadow.png` | painted shadows and contact shadows, multiply |
| Highlight / rim | `light_key.png` | key light, rim, reflections, add / screen |
| Neon glow | `glow.png` | sign and window light, bounce color, add |

Three ways to get them. Start with A. Use B for any spot where A gets messy.
Use C (Step 7) for any spot the player sees at more than one time of day.

**A. Shader-driven light (default, safest)**
- Keep the AI full-lit paint-over as `base.png`. Its painted light and brush
  texture stay as they are.
- The engine shader adds the changing light on top: shadows and rim from
  `normal.png`, neon glow from `emissive_mask.png`, wet reflections from a ground
  mask. Painted brush texture comes from a shared brush-noise texture.
- Mood changes (night, dusk, rain) are shader settings plus a color grade, not new
  paintings. A new paint-over is only needed when a mood looks wrong this way.

**B. Painted layers from image difference (rough start only)**
- Same seed, same ControlNet inputs, change only the light words:
  base "flat even ambient light, no cast shadows", then full lit.
- Subtract base from full lit to get rough shadow and highlight layers.
- Expect problems: even with the same seed, small details, grain and line placement
  shift between the two images, so the difference leaves ghost edges instead of
  clean shadows. **Plan for hand touch-up on every layer made this way.**
- Remove grain before subtracting and add it back in post, to cut down noise.
- Glow: run with "all lights off except neon signs and windows", masked by
  `emissive_mask.png`.

### Step 5: Project paint back on the gray-box
- Blender: UV Project modifier from the locked camera, or bake the projection to
  textures.
- Export the mesh with projected UVs (glTF).
- **Required for every hero spot: a background-only paint.** Hide all `FG_`
  objects, render guides again, and paint-over that view too, saved as
  `bg_clean.png` (and `mg_clean.png` if midground objects hide things). Project
  these onto the back geometry. Without them, panning makes foreground objects
  reveal blank patches. A spot is not done until these exist.

### Step 6: Engine shader (Godot or Unity)
- One material per spot: samples base, shadow, highlight, glow.
- Uniforms: `time_of_day`, `mood`, `glow_strength`, `rain_wet`.
- Blend between mood variants by lerping light layers.
- Global post: one color grade LUT, film grain, bloom on glow, vignette, distance
  haze. Applied to every scene so mixed art matches.

### Step 7: Live time-of-day light (method C)

Instead of fixed painted light, each box carries what its surface is, and the
engine lights it live. Day, dusk, night and rain then come from one set of paint.

**What each box carries:**

| Map | File | Use |
|---|---|---|
| Base color | `flat/base_flat.png` | paint with flat, even light (overcast look) |
| Normal | `guides/normal.png` | which way each surface faces |
| Rough | `guides/rough_mask.png` | shiny vs dull |
| Wet | `guides/wet_mask.png` | where rain makes it shine |
| Glow | `guides/emissive_mask.png` | neon and signs |
| Windows | `guides/window_mask.png` | which windows turn on, in groups |

**Getting a flat base:** run the paint-over with the light words swapped for
"flat even overcast light, no cast shadows, no strong highlights, no neon glow".
Same seed and ControlNet inputs as the night paint. Remove any leftover baked
shadows by hand. This is the hard step: AI tends to paint light in.

**What the engine does:**
- The gray-box meshes are real geometry, so they **cast real shadows**. A moving
  sun gives moving shadows. Mark them shadow casters even where paint covers them.
- Toon light: light comes in 3 to 4 steps through the palette ramp, not smooth.
- A brush-stroke noise texture breaks up each light edge, so it reads painted.
- Bloom on glow and wet highlights. Same global post as Step 6.

**One time-of-day value drives everything** (`time_of_day`, 0 to 24):

| Time | Sun | Sky / fill | Glow | Windows | Wet |
|---|---|---|---|---|---|
| Day | high, warm white | gray-blue | off | off | dry |
| Dusk | low, orange, long shadows | violet | some signs | first groups | dry |
| Night | none, moon rim only | navy | full | most on | dry |
| Rain (any time) | dimmer | darker | +30% | same | `rain_wet` = 1 |

Store each row as a preset curve; the engine blends between them as time moves.
Window groups switch on at set times, one group at a time, with a little flicker.

**Mixing with painted light:** hero spots may keep one painted night layer
(method A or B) on top of method C, faded in only at night, for the best look.
Filler streets use method C alone.

**Risks:**
- Flat bases still carry some baked light. Budget hand cleanup on the first spot.
- Live light on a painted surface can look like a 3D render. Keep the toon steps
  and brush mask on; reject any spot that looks glossy.
- Test on Noodle Corner first: day, dusk, night and rain from one paint.

## 5. Filler streets: painted-look shader

For streets that are not hero spots:
- Use kit parts with only a base texture.
- Toon shader: light from `normal.png` / mesh normals, stepped through a palette
  ramp texture (navy -> indigo -> violet -> moon white).
- Multiply a brush-stroke noise texture into the light edge so it looks painted.
- Neon comes from emissive textures + bloom.

This gives the painted look with no new art per street.

## 6. Prompt blocks

Style block: use the current one in `STYLE_BIBLE.md` (grounded painted city, real
scale and materials, no anime). For method C flat bases, swap the light block for
the flat-light words in Step 7.

Light block (full lit):
> Hand-painted cinematic lighting: one clear key light (moon, neon sign, window or
> lamp) with soft falloff, painted contact shadows, colored bounce light from nearby
> surfaces, cool rim light, painted reflections on wet ground, glass and metal,
> light haze for depth. Simplify unimportant props and background detail.

Reject list: glossy 3D render, photoreal skin, extra text, watermarks, cluttered
backgrounds, flat lighting, muddy colors, wrong camera angle, inconsistent design.

## 7. Kit of parts (first pass, Neon Market)

Walls (3 kinds), floor tiles (wet, dry), stairs, door (2), shop shutter, window with
glow, AC fan, pipe set, cable bundle, hanging sign (4 shapes), vertical neon sign,
food stall, crates, vending machine, lamp post, puddle decal, trash bags.
Each part gets base + light layers at the locked angle.

## 8. Folder layout

```
world/
  STYLE_BIBLE.md
  PIPELINE.md
  iso_camera.blend
  style-refs/
  kit/<part_name>/base.png, shadow.png, light_key.png, glow.png
  spots/<district>/<spot>/
    graybox.blend
    guides/ depth.png, lines.png, normal.png, mask_*.png, emissive_mask.png,
            rough_mask.png, wet_mask.png, window_mask.png
    flat/  base_flat.png                (method C)
    night/ base.png, shadow.png, light_key.png, glow.png
    dusk/  shadow.png, light_key.png, glow.png
    clean/ bg_clean.png, mg_clean.png   (required)
    spot.glb
    NOTE.md
  backdrop/ skyline_night.png, skyline_dusk.png, moon.png
```

## 9. Note for Astra (one per spot, `NOTE.md`)

```
Scene: Neon Market / Noodle Corner
Camera: iso_camera.blend, ortho scale <n>
Camera rule: pan only, no orbit, no zoom
Light method: A (shader-driven), B (painted layers) or C (live time of day)
Time of day: fixed night, or live (C) with presets day/dusk/night/rain
Shadow casters: all gray-box meshes (C)
Clean plates: clean/bg_clean.png, clean/mg_clean.png
Layers:
  Foreground: FG_stall, FG_cables
  Midground: MG_shopfronts, MG_stairs
  Background: BG_towers (uses backdrop/skyline_night.png)
Light layers: night (default), dusk
Key light: pink neon sign, upper left
Rim: cool moon light from back right
Reflections: wet ground under stall
Haze: light, back layer only
Palette: navy, indigo, violet, pink neon
Simplified: shop text, small props on shelves
Files: spot.glb, night/*.png, dusk/*.png
```

## 10. Time per hero spot (estimate)

| Step | First spot | Later spots |
|---|---|---|
| Gray-box | 40-60 min | 15-40 min |
| Guide renders | 15 min | 5 min |
| Paint-over + checks | 30-60 min | 10-20 min |
| Background-only paint | 30 min | 15 min |
| Light layers + one mood | 1-2 h (cleanup) | 20-60 min |
| Projection + export | 30-60 min | 10-20 min |
| Total | about half a day | about 1.5 to 3 hours |

The first spot is slow because the steps are new and light-layer cleanup is manual.
10 hero spots: plan about 20 to 30 hours. Filler streets cost kit time only.

## 11. First milestone

1. Lock the camera in Blender.
2. Approve 2 to 3 style refs.
3. Do one hero spot end to end (Neon Market, Noodle Corner) with night and dusk.
4. Test the layer shader in the engine.
5. Only then build the kit and other spots.

## Out of scope
No game code, sound or music. No copyrighted characters or brands (no "Kiroshi").
Do not change the locked style or camera without Arshad's approval.
