# Style Bible

Locked look for every image, kit part, hero spot and shader. Change only with
Arshad's approval. Pipeline steps live in `PIPELINE.md`.

## 1. The look in one line

A grounded, believable city painted in 2D, seen from a fixed isometric camera.
Real-world scale and proportions, real materials (concrete, rusted metal, wet
asphalt, glass, worn signage), lived-in wear. Moody, grainy, low-key night, lit by
the moon and neon. Painted light with brush texture. **Not anime, not cartoon, not
cute, never glossy 3D.** The world is real in its own terms.

Approved direction (Arshad, 2026-12-25), from samples/world_v1:
- Keep closer to: 01 noodle corner, 14 overgrown tracks, 15 signal tower.
- Rejected: 06 (clean white toy-like block), 08 and 13 (flat top-down map),
  10 and 12 (pastel toy-town stacks, cartoon scale).

## 2. Camera (locked)

| Setting | Value |
|---|---|
| Projection | orthographic |
| Pitch | 30 degrees down |
| Yaw | 45 degrees |
| Ortho scale, wide | TBD at lock (write here) |
| Ortho scale, street | TBD at lock |
| Ortho scale, interior | TBD at lock |
| Game camera | pan only, no orbit, no rotate, no smooth zoom |
| File | `iso_camera.blend` |

## 3. Palette

Use only these. Anything else gets pulled toward the nearest one by the color grade.

| Role | Name | Hex |
|---|---|---|
| Deepest shadow | Night Navy | `#0B0E24` |
| Shadow | Indigo | `#1C1F4A` |
| Mid shadow | Violet | `#3A2C6B` |
| Lit wall | Dusk Lilac | `#6E5A9E` |
| Moon / key white | Moon White | `#E8ECF5` |
| Neon 1 | Magenta | `#FF2E9A` |
| Neon 2 | Pink | `#FF7AC8` |
| Neon 3 | Cyan | `#2EE6F0` |
| Neon 4 (Docks only) | Teal | `#19B5A5` |
| Warm practical | Window Amber | `#FFB45C` |

Rules:
- About 80 percent of any image is navy, indigo and violet.
- Neon is small and bright. It is light, not area fill.
- Warm amber only for home windows, lamps and food stalls.
- No pure black, no pure white except the moon core and neon cores.

District neon:

| District | Main neon | Second |
|---|---|---|
| Neon Market | Magenta | Pink |
| Tower Row | Cyan | Moon White |
| Low Docks | Teal | Cyan |
| Home Stacks | Window Amber | Pink |
| Old Rail Yard | Violet glow | Magenta, rare |

## 4. Line

- Clean, thin, dark line art. Color: Night Navy, not black.
- Thicker on outer shapes, thinner inside.
- Lines fade with distance. Background buildings have almost no lines.

## 5. Shading

- Soft cel shading: 2 to 3 tone steps with gentle gradients between.
- Visible brush texture on light edges and shadows.
- Shadows are cool (indigo / violet), never grey.
- No glossy specular, no plastic look, no photoreal skin.

## 6. Light rules

- **One main light per area**: moon, a neon sign, a window or a lamp.
- **Bounce color**: lit surfaces tint nearby ones (pink neon makes the wall pink).
- **Rim light**: cool moon-white rim on characters and key props.
- **Contact shadows**: soft dark under every object touching the ground.
- **Reflections**: painted, on wet ground, glass and metal only.
- **Haze**: light, mostly in the background layer, for depth.
- **Bloom**: on neon and the moon only.
- **Far is darker, simpler, hazier.** Unimportant areas lose detail and contrast.

Light methods (see `PIPELINE.md` step 4):
- A, default: AI paint is the base, shader adds shadows, rim and glow from normal
  and emissive masks.
- B, rough start: painted layers from image difference, always with hand touch-up.

## 7. Texture and post

Applied to every scene, in this order:
1. Color grade LUT pulling toward the palette above.
2. Bloom on neon and moon.
3. Distance haze, violet tinted.
4. Even film grain over everything, same strength everywhere.
5. Soft vignette.

## 8. Detail level

- Lived-in, but not cluttered.
- Drop or simplify: small props, readable text, busy background detail.
- The eye goes to the subject and the main light.
- Signs use made-up glyphs or one or two short made-up words, never real brands.

## 9. Mood variants

| Variant | Main light | Grade |
|---|---|---|
| Night (default) | moon + neon | full palette |
| Dusk | low violet sky, few neon on | warmer lilac, less contrast |
| Rain | neon, strong reflections | darker, more cyan, more haze |

## 10. Prompt blocks

Style block (every prompt):
> Very dark low-key night. Grounded hand-painted 2D illustration of a believable
> city, isometric orthographic view, real-world scale and proportions, realistic
> materials: weathered concrete, rusted metal, wet asphalt, grimy glass, cables,
> worn signage. Lived-in, aged, used. Painterly brush texture in light and shadow,
> subtle thin dark outlines, heavy uniform film grain, deep navy, indigo and violet
> shadows, small neon magenta, pink and cyan lights, pale moon light, quiet
> melancholic mood, detailed but uncluttered. No watermark, no logo, no text.

Light block:
> Hand-painted cinematic lighting: one clear key light (moon, neon sign, window or
> lamp) with soft falloff, painted contact shadows, colored bounce light from nearby
> surfaces, cool rim light, painted reflections on wet ground, glass and metal,
> light haze for depth. Simplify unimportant props and background detail.

Negative prompt:
> anime, manga, cartoon, chibi, cute, toy, miniature, diorama, low poly, flat
> vector, pastel, bright, daylight, top-down view, map view, clean white,
> glossy 3D render, plastic, specular highlights, text, letters, watermark, logo,
> signature, cluttered, busy background, flat lighting, muddy colors,
> oversaturated, perspective camera, fisheye, low angle

## 11. Reject list

Reject and redo once if any apply:
- Anime or cartoon look, toy or miniature scale, pastel colors
- Top-down map view instead of the iso angle
- Glossy 3D render look
- Photoreal skin
- Readable text, watermarks, logos, real brands
- Cluttered background
- Flat lighting, no clear main light
- Muddy or off-palette colors
- Wrong camera angle or perspective lines
- Grain missing or uneven
- Character design that drifts from the sheet

## 12. Reference images

Folder: `style-refs/`

| Slot | Status |
|---|---|
| ref_01 | waiting for Arshad's approval |
| ref_02 | waiting for Arshad's approval |
| ref_03 | waiting for Arshad's approval |

The mood source is the @pixelskyline_ai Edgerunners-style image Arshad shared. It
is for mood and palette only. Do not copy its characters (David, Lucy) or brands
(Kiroshi). Characters are original and come later.

## 13. Change log

| Date | Change | Approved by |
|---|---|---|
| 2026-12-22 | First version | pending |
| 2026-12-25 | Drop anime look: grounded, real-scale, real materials, painted. New style and negative blocks. Base model must change from the anime model (Animagine) to a painterly general model. | Arshad |
