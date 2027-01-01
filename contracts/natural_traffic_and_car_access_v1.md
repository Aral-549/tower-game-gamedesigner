# Contract: natural_traffic_and_car_access_v1 (flying traffic that looks driven, and a car always within reach)

## Purpose
City vehicles follow sensible routes round the city and look as if somebody is driving them. The hero can get into a
flying car quickly from anywhere on the streets. Flying itself stays in `sky_lane_flight_v1`; the two big sky loops,
the train and the get-in / get-out moves stay in `city_rides_v1`.

## Measured before the change (2027-01-01, 180 s, 46 cars)
- Exactly at 9.0 m/s for 51 % of the time; standing still in the air 21 %; 2.5 full stops per car per minute.
- 7951 speed changes harder than 6.5 m/s2. Every turn is a random draw: no car is going anywhere.
- Nearest city car the hero could take: 60 m (median), at times none. One car waits for the hero, in Rust Brooklyn only.

## Inputs
- `living/sky_traffic.gd` and the copied traffic logic under `living/sim/`; the street graph and lights of the city.
- Key C on foot: call a car. E: get in (as today).

## Outputs
- The same scene. Log lines: `car_called`, `car_arrived` or `car_refused` with the reason.

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | follow any car for a minute | it has a destination in the city and takes a sensible way there, then parks or picks the next one | no U-turns except at a dead end |
| 2 | compare cars | each driver has an own cruising speed (about 7 to 11 m/s), own height within the lane and own eagerness | never all the same speed |
| 3 | watch one car on a straight | speed and place in the lane drift slightly; no snapping | |
| 4 | car nears a red light or a queue | eases off early and glides up to it; standing still in the air at most 12 % of the time | lights are still obeyed |
| 5 | car starts, stops or bends | speed change is gradual; it slows for bends, leans into them, nose dips and lifts | |
| 6 | C on foot, outdoors | the hero's own car flies in, lands on the nearest clear place, and can be entered within about 10 s | |
| 7 | C with no room to land nearby | it lands at the nearest place that has room and the pointer shows the way; if none within 40 m: short clear message | |
| 8 | walk near any landed car | prompt "E  Fly this car" from about 5 m | was 3.4 m from its centre |
| 9 | stand near the foot of any of the 6 docks | a free car is waiting there | today only Rust Brooklyn |
| 10 | 60 s in the street at 1600x900 | average 55 FPS or more | as in the other contracts |

## Edge cases that must be covered
- C pressed again while the car is coming, in a room, in the air, or during a vault: no second car, nothing stuck.
- Hero walks away while the car is coming: it still lands at the chosen place; C calls it again.
- Somebody stands on the landing place: it waits above, then lands.
- Cars never overlap each other, and never run a red light (both are 0 today and must stay 0).

## Explicitly out of scope
- The two big sky loops, train, passengers, new get-in animation (`city_rides_v1`, still waiting for review).

## Measured after the change (2027-01-01, same 180 s run)
- Three seeds: standing still in the air 12 %, 12 %, 14 % (case 4 asks for 12 %: slightly missed on one seed); 0 overlaps, 0 red-light runs, 0 gridlocks.
- 40 calls from all districts: 40 landed and could be flown, median 6.0 s, slowest 10.2 s (hero stood on the landing place in some), 0 people hit.
- All 6 docks: car taken, lifted off and replaced later. 59.9 FPS over 40 s at 1600x900, with the street fight left out.

## Status
- [x] Drafted (2027-01-01)
- [x] Reviewed by a human (user chose "Yes, build it" and "Call it and docks", 2027-01-01)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
