# City Walk: v4 changes (side view depth, first pass)

Goal (owner): both views should match the reference art; the side view should look 3D.

## Changed
- `scripts/main.gd`: side view camera is perspective (FOV 36, turned 17 deg, pitch -7), was flat orthographic. Five street lamps follow the player. Ambient light x2.2 in side view.
- `shaders/cutaway.gdshaderinc`, `project.godot`: `side_clip` hides buildings on the camera's side of the street.
- `shaders/post.gdshader`: ink lines on edges (`ink` = 0.7), both views.

Note: the owner asked for 2.5D side view (SPEC.md section 5). STYLE_BIBLE.md section 2 locks the iso camera only.

## Proof
`shots_v4/` (iso, two side spots, before/after, run_log.txt). 0 ERROR/WARNING lines.

## Still rough
- Wall textures look streaky and do not match the painted refs.
- Street-level shops are dark in places; few props.
- Player is still a capsule.
- Iso view is unchanged except ink lines.
- Key presses (V on/off, walking) not tested; screenshots only.

## v4b: object bundles (contracts/object_bundle.md)
- `world/objects/index.csv`: one row per object (127 buildings + 3 rooms), the one sheet to edit. Look, 5 kit tags, light rules, physics rules, which faces to paint.
- `world/objects/<id>/`: `object.json` (written from the sheet), `guides/front_z.png` + `front_x.png` (Godot renders of the real 3D faces), `views/` (paintings, empty until the Kaggle run lands), `review.png`.
- `tools/objects.py`: `init`, `check`, `sync`, `guides`, `views`, `review`.
- `tools/render_fronts.gd`: renders every building's +Z and +X face flat (254 images).
- `scripts/city_gen.gd`: reads the sheet. Per building: own painted faces (Texture2DArray, 512 px layers), `collider = none` builds no collision, `cutaway = no` is never cut, light fields scale painted window/neon glow by time and mood, `rain_sheen` lowers roughness in rain. Missing paintings: flat 3D colors and one warning per object.
- `shaders/toon.gdshader`: `i_face`, `i_frect`, `i_light`, `i_flags`, `face_tex`.
- Proof: stand-in test with the guide renders as paintings, `shots_v4/bundle_standin_side.png`; 0 errors. Paintings on Kaggle: run `city-facades-v4`.
- Not done: iso/roof guides, rooms and room props have rows only, per-window lit share.
- v4c: `render_fronts.gd` also writes `roof_<id>.png` (top down) and `iso_<id>.png` (locked 30/45 iso angle) per building; `objects.py guides` copies them to `guides/roof.png`, `guides/iso.png` (350 guides). Room folders `r_noodle`, `r_shop`, `r_apt` got `guides/iso.png` from `--enter=<room>` shots and a `review.png`. Known: iso guides show neighbouring buildings in front; room shots include the minimap.
- v4d (after adversarial review, contracts/object_bundle_review.md): paintings only on street faces (+X/+Z), back walls no longer mirrored; index.csv loader fills missing columns with defaults, warns on short rows and duplicate build_index, reads yes/no/none in any case. Proof: `shots_v4/bundle_standin_iso.png`, golden 56/56.
