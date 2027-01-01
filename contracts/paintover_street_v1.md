# Contract: paintover_street_v1 (Disco Elysium style test, one street)

## Purpose
One Rust Brooklyn street. A hidden grey 3D street in Godot is rendered from one
fixed camera angle. Kaggle paints that render in the anime style. In the game
the painting is projected back onto the hidden 3D, and the player walks in 3D.
It does not cover other streets, interiors or exits (later steps).

## Inputs
- `street/street_world.gd`: builds the 3D street (houses, lamps, snow, collision).
- Kaggle dataset `<user>/snowy-street-v1`: `color.png`, `depth.png` (2880x768), `style_ref.jpg`.

## Behavior cases
| Input | Expected output |
|---|---|
| `godot -s tools/render_street.gd` | `street/render/color.png` + `depth.png`, 2880x768, near = white |
| Kaggle run | `street_paint_t1.png`, `street_paint_t2.png`, 5400x1440, no seams between paint windows |
| game, painting present | painted street on screen; walls, lamps line up with the hidden 3D |
| game, no painting yet | falls back to `color.png` |
| player walks behind a house part | player is hidden by it |
| player at street end | stops at the edge; camera never shows past the painting |

## Edge cases that must be covered
- Paint and game cameras share angle and size; only x moves.
- Parts the paint camera cannot see are never seen in game.

## Explicitly out of scope
- Real character art, doors that open, other boroughs.

## Status
- [x] Drafted
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
