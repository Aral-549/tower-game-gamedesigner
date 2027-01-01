# Contract: paintover_city_v1 (whole snowy city, Disco Elysium style)

## Purpose
All 6 areas of WORLD_MAP_GRAPH.json as one connected hidden 3D city in Godot,
with building shapes taken from each area's anime exterior sheet. One fixed iso
camera angle. Kaggle paints the whole city in the anime style; the game projects
the painting back onto the hidden 3D and the player walks everywhere on foot.
Interiors, gates that lock and real characters are later steps.

## Inputs
- `city/city_world.gd`: layout (areas, roads, bridges, banks, buildings).
- Kaggle dataset `<user>/snowy-city-tiles-v1`: colour tiles, packed depth tiles, tiles.json, refs/<area>.jpg.

## Behavior cases
| Input | Expected output |
|---|---|
| every exit in WORLD_MAP_GRAPH.json | a walkable bridge, road or crossing joins the two areas |
| walking onto water / trench / map edge | blocked by a wall, or respawn at Rust Brooklyn if fallen |
| `render_city.gd -- tiles` | c_/d_ tiles 1344x768, one depth range for all tiles |
| Kaggle run | `cells/cell_CC_RR.jpg` (2048 px) + `cells.json`; no hard seams between paint windows |
| game, painting present | painted city lines up with the hidden 3D everywhere |
| game, no painting yet | uses `city/guide/` cells made from the plain renders |
| tile style | each window uses the anime exterior sheet of the area under it as style ref |

## Edge cases that must be covered
- Window across two areas: one style ref, soft join to neighbours.
- Empty windows (only sky) are skipped, not painted.

## Explicitly out of scope
- Entering buildings, locked gates (Gate 4 is open for now), NPCs.

## Status
- [x] Drafted
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
