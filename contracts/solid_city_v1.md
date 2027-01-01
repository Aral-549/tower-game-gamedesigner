# Contract: solid_city_v1 (nobody goes through what is drawn)

## Purpose
Everything drawn that is big enough to bump into is solid: for the hero, the city people, the traffic and the player's car.
Built when the city loads, from the drawn pieces themselves. City files (`city/`) and the painting stay as they are.

## Measured before the change (2027-01-01)
- Many drawn pieces have no body: outside stairs, porches, doorsteps, bridge rails, tree crowns, upper floors, roofs, chimneys.
- People: 330 of 49,460 samples inside a drawn piece (0.7 %): hut corners, stairs, porches, bridge rails.
- Traffic: 870 of 27,600 samples (3.2 %): heat wall, arcologies, sky dock towers, hulls, gate pylons.
- 25 of 194 street lanes and 33 of 366 turns run through a building.

## Inputs
- The drawn pieces of `CityWorld` (shape, place), the street graph, the walk map.

## Outputs
- Bodies for drawn pieces that had none; a walk map that goes round them; a safe height for every lane and turn.
- One log line: pieces made solid, lanes raised, lanes closed.

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | hero walks or runs at any drawn piece below head height | stops or slides along it | stairs, porches, rails, trees too |
| 2 | city people on their way | walk round the same pieces | at most 0.05 % of samples inside one |
| 3 | a street lane crosses something up to about 20 m high (the heat wall) | traffic climbs over it in good time and sinks again behind it | no more than 24 m up |
| 4 | a lane runs into something taller (sky dock, arcology) | that lane is closed to traffic; drivers take another street | 12 of 194 lanes; all 6 districts stay connected |
| 5 | player's car flies at any roof, upper floor, sign, chimney or tree | bumps and slides off | as walls do today |
| 6 | called car | comes down a free shaft; never through a roof | |
| 7 | doors | every door that could be reached before can still be reached | 98 doors |
| 8 | 60 s in the street and in the air, 1600x900 | average 55 FPS or more | |

## Measured after the change (2027-01-01)
- People 9 of 25,053 samples (0.04 %, one person at a market stall); traffic 0 of 13,800; far sky cars 0 of 3,840; player's car 0 of 1,600; hero 4 of 4,080 (one small box).
- Traffic, 4 runs of 3 minutes: 0 overlaps, 0 gridlocks, 15 to 17 % stopped in the air (12 to 14 % before). 54 lanes raised.
- 96 of 98 doors usable, the same 96 as before. Called car: 24 of 24.
- Work per game step about 10 % more than before. Frame rate at 1600x900, no screen sync, 3 runs each, alternating: street 54 to 113 (old 111 to 163), air 62 to 100 (old 87 to 114). Case 8 is narrowly missed in one of the three street runs.

## Edge cases that must be covered
- A hero or person who starts inside a newly solid piece is put on the nearest clear spot.
- Flat things (roads, snow, door glow, floor plates) and thin wall trim (windows, signs flat on a wall) never block walkers.
- Traffic stays apart while climbing: still 0 overlaps and 0 gridlocks.

## Explicitly out of scope
- People passing through each other, rooms indoors, the street fight, moving or redrawing any building.

## Status
- [x] Drafted (2027-01-01)
- [x] Reviewed by a human (user chose "Fly over", 2027-01-01)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
