# Contract: window_views_v1

## Purpose
The view through each room's windows looks like the borough the room is in
(same kind of buildings and light, not an exact match). Only the window glass
changes; the room stays the same. Placing rooms in Godot is room_view.gd's job.

## Inputs
- Dataset `<user>/snowy-rooms-v1`: art/<room>.jpg (20 rooms), refs/<area>.jpg, jobs.json.

## Behavior cases
| Input | Expected output |
|---|---|
| room with windows | windows/<same path>.jpg, same size; outside matches its borough |
| room without windows found (<1% glass) | skipped, logged, original kept |
| pixels outside the window mask | unchanged (soft 3 px edge) |
| game, windows/<room> exists | room_view loads it instead of the original |

## Edge cases that must be covered
- A mask that grabs furniture: only bright glass areas over 0.4% of the picture are kept.
- Upper Terraces rooms keep their cliff view (prompt is cliff terraces).

## Explicitly out of scope
- Lining up the exact building seen; changing rooms' insides.

## Status
- [x] Drafted
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
