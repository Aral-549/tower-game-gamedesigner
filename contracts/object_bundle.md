# Contract: object bundle (one folder per object, all views + all properties)

## Purpose
Every object in the world (a building, a street prop, a room, a room prop) is
one **bundle**: its properties, its rules for light and physics, and every
painted view of it, kept together. One bundle = one place to look when an
object looks wrong.

It hands off: painting to Kaggle (`kaggle/build_facades_v4.py` and later
builders), building the 3D shape to `city_gen.gd`, shading to the shaders.

## Status
- [x] Drafted (2026-12-26, owner idea)
- [ ] Reviewed by a human
- [ ] Implementation matches this contract (cases 1-3, 5, 7-10 built 2026-12-26; case 6 is a brightness scale, not per-window; iso.png/roof.png guides and rooms not yet)
- [ ] Golden tests exist for every behavior case below

## Layout

```
prototype/city_walk_godot/world/objects/   (inside the Godot project, so res:// can read it)
  index.csv                       one row per object, the editable sheet
  b_004/                          one folder per object (id from index.csv)
    object.json                   full properties (written from index.csv)
    guides/                       Godot renders of the real 3D shape
      front_z.png  front_x.png  iso.png  roof.png
    views/                        the painted art the game uses
      front_z.png  front_x.png  roof.png
    review.png                    all views side by side + the iso and side game shots
```

Interiors use the same layout: `r_noodle/` for the room, `p_noodle_stool/`
for a prop in it. A prop lists its room in `parent`.

## Inputs
- `index.csv` row: shape (kind, floors, w, d, h), look (material, shop,
  upper parts, neon, notes), the 5 kit tags, light rules, physics rules.
- Godot renders of the object's own 3D shape (`tools/render_fronts.gd`,
  later also iso and roof).
- The ONE locked style ref and locked generation settings (same for all).

## Properties (columns of `index.csv`)

| Group | Field | Values |
|---|---|---|
| id | `id`, `type`, `parent` | `b_004`; building / prop / room / room_prop; parent id or empty |
| shape | `kind`, `floors`, `width_m`, `depth_m`, `height_m` | stage / tall; numbers |
| look | `material`, `shop`, `upper_1`, `upper_2`, `neon`, `notes` | text |
| tags | `district`, `light_response`, `interactive`, `layer` | kit skill values |
| light | `lit_windows_night`, `lit_windows_dusk`, `neon_broken`, `neon_saved`, `rain_sheen` | 0..1 |
| physics | `collider`, `walkable_roof`, `blocks_view`, `cutaway` | box / none; yes / no |
| paint | `paint_z`, `paint_x`, `paint_roof` | yes / no (no = keep old art) |

## Behavior cases

| # | Given | Then |
|---|---|---|
| 1 | Same object, side view and iso view | Both show the SAME painted faces (3D boxes carry `views/front_*.png`); iso also shows `roof.png` |
| 2 | A painted window in `front_z.png` | Sits on a 3D window of the guide render (painted over the render) |
| 3 | Two objects with identical look fields | Not allowed: the sheet check fails and names both ids |
| 4 | Owner edits one row and reruns | Only that object's views are repainted; others are kept as they are |
| 5 | `interactive` not `false` | `light_response` must be `emissive` (Lit = Interactive), else check fails |
| 6 | Night / dusk / broken / saved / rain | Shaders read the light fields of the object, not one global value |
| 7 | `collider = none` | No collision shape is built for it |
| 8 | `cutaway = no` | See-through never cuts it, even in a tall zone |
| 9 | A view file is missing | Game uses the flat 3D colors and prints one warning naming the object |
| 10 | Object looks off in game | `review.png` of that object shows guide, painting and game shots together |

## Edge cases that must be covered
- An object with only one street face (`paint_x = no`).
- A stage building (one floor, cut top): no roof painting, cut top stays dark.
- A setback building (two boxes): the upper box uses the same painting, cropped to its height.
- A room prop with no outside face (only iso view).
- Malformed row: unknown material or tag value → check fails, names the row.

## Explicitly out of scope
- How a painting is generated (Kaggle builders own that).
- Character art and animation.
- Floors 2 to 10.

## Plan (after review)
1. Move `prototype/city_walk_godot/data/buildings_sheet.csv` into `world/objects/index.csv` and add the light + physics columns.
2. Sheet check script (cases 3, 5, edge cases) + golden tests.
3. Godot reads `index.csv` (cases 1, 6, 7, 8, 9).
4. Kaggle run writes into each object's `views/`; a review sheet per object (case 10).
5. Same for rooms and room props.
