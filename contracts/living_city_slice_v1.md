# Contract: living_city_slice_v1 (Rust Brooklyn, walkable and alive)

## Purpose
Vehicles are flying cars, never wheeled (user, 2026-12-31).
One district of the painted Floor 1 city that feels free to roam: our hero moves well, people and
cars live in it, and the air moves. Look: neon light on snow; snow is always visible (user, 2026-12-31).
It hands fights to `combat_v1`, painting to the Kaggle jobs, and rooms to the existing `room_view.gd`.

## Inputs
- `snowy_anime_godot/city/` (city shape, paint cells, doors): read only.
- `npc_life_godot/real_city/` (people, traffic, lights logic): copied, originals not edited.
- Hero look from `fight_godot`; people looks from `art/04_characters_and_drones/`.
- Keys: WASD / arrows move, Shift run, Space vault, E enter door.

## Outputs
- New scene `snowy_anime_godot/living/living_city.tscn`. It is the project's main scene since 2026-12-31 (user: "make this as the main game").
- A structured log line at each stage: city built, paint loaded, people placed, cars placed, FPS every 10 s.

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | hold a move key | hero speeds up to a walk in about 0.15 s, feet match speed | now: instant 7 m/s |
| 2 | Shift + move | run; the camera pulls back slightly and looks ahead | |
| 3 | turn hard while running on ice | short slide with a snow spray | road ice only |
| 4 | Space at a low wall or rail with room behind | vault over it | |
| 5 | Space where there is nothing to vault, or no room behind | small hop, never ends inside a wall | |
| 6 | walk on snow | footprints that fade in about 20 s; none on road or indoors | |
| 7 | hero behind a building | hero stays visible (see-through hole) and is easy to find | |
| 8 | stand in a street | people in coats walk, cross freely under the traffic, sit, talk; nobody is a plain mannequin | |
| 9 | walk at a person | they look, then step aside | |
| 10 | walk under traffic / stand where a flying car wants to land | cars pass overhead at two heights; a landing car waits above until the spot is clear; the hero is never hit | changed 2026-12-31: flying cars |
| 11 | any outdoor view | falling snow, some chimney steam, some neon signs flickering | |
| 12 | flying car passes at night | its lights shine down and slide over the snow and nearby walls | |
| 13 | E at a door, then leave | same room as today, and the hero returns to that door | |
| 14 | 60 s walk through the district at 1600x900 | average 55 FPS or more, never under 40 | cut people before cutting snow |
| 15 | L key (trial light, 2026-12-31, user asked to see it) | switches between flat paint and volume light at once; nothing else changes | look not yet approved |
| 16 | Moth near a person, wall or snow | warm light on the side that faces Moth, shadow points away from Moth; Moth never passes through a wall | Moth trails a walking hero, circles a standing one |
| 17 | stand next to painted neon | its colour falls on people and dark walls near it; white snow and grey walls give no light | |
| 18 | snow on people and cars | on heads and shoulders only; flying cars stay almost clean | |
| 19 | any street or roof in Rust Brooklyn | no level lines across it; real edges, signs and windows stay sharp | user asked 2026-12-31 |
| 20 | any two neighbouring buildings | clearly different wall colours: golden-angle hues (137.5 degrees), calm : clear : bold = 8 : 3 : 2; the same colour from the street and from the air | user asked 2026-12-31 |

## Edge cases that must be covered
- Paint cell missing: plain guide shows, no crash, one log line.
- Hero walks out of the district: city stays walkable; people and cars thin out, no pop-in on screen.
- Hero enters a door while people are near it: nobody gets stuck in the doorway.
- Window resized or very wide or tall: no unpainted band at the screen edge.
- Shift, Space and E pressed together: one action, no stuck state.

## Explicitly out of scope
- Driving, flying the skiff, rooftops, patrol bots, starting fights, hidden scenes (next slices).
- The other five districts, sound, saving.

## Status
- [x] Drafted
- [x] Reviewed by a human (user said "Go on" after the summary, 2026-12-31)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
