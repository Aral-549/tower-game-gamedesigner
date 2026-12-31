# Contract: city_rides_v1 (two smooth loops, and boarding / landing that any hover vehicle can use)

## Purpose
Two closed, smooth sky routes that together reach every district in both directions, and ONE ride system
(approach, land, doors, get on, sit, get off, lift, merge) that works for every hover vehicle from a small data sheet.
A new vehicle needs a new sheet, not new animation code. Free flying by the player stays in `sky_lane_flight_v1`.

## Measured facts (2026-12-31, against the real building bodies)
| Route | Way round | Height | Length | Tightest bend (radius) | Least gap above roofs | Stops |
|---|---|---|---|---|---|---|
| Loop 1, hover cars | clockwise | 50 m | 991 m | 21 m | 14.0 m | all 6 docks, passing 13 to 23 m from each centre |
| Loop 2, train | anticlockwise | 62 m | 1064 m | 88 m | 24.7 m | Tower, Upper Terraces, Rust Brooklyn, Dead Queens, 19 to 27 m from each centre |
- The loops cross on the map but are 12 m apart in height. One lap of Loop 1 at 18 m/s is about 55 s without stops.
- Roof gaps count buildings with a body, within 6 m of the route. Spires and domes without one must be checked when built.
- Map: `~/Downloads/Design/tower-rides/two_loops_map.png`; route points: `plan1.py` beside it.

## Parts (each knows nothing about the others' insides)
| Part | Holds | Hands over |
|---|---|---|
| Path | smooth closed line, direction, speed limit per bend, rings every 22 m | position, heading and bank at any distance along it |
| Station | berths, approach and exit curves, floor height, door side, waiting marks, exit marks | a free berth, or "wait" |
| Vehicle sheet | size, seats (place, facing, pose), doors (place, kind, opening time), floor height, lean limit, speeds | the same fields for every vehicle |
| Ride | the vehicle's step in the cycle below | "doors open", "doors closed" |
| Rider | hero or any city person; the step in getting on or off | seat taken / free |

## Vehicle cycle (same order for every vehicle)
| Step | About | What is seen |
|---|---|---|
| 1 Leave the loop | 2.0 s | indicator lights, eases onto the approach curve |
| 2 Slow and level | 1.5 s | nose lifts slightly, banking fades out, engine glow turns down and forward |
| 3 Settle | 1.2 s | sinks on a cushion, snow blows outward, one small bounce, skids touch |
| 4 Open | 0.5 s | door or canopy opens, warm light falls on the snow, step slides out |
| 5 Exchange | as needed | riders off first, then on; at most 12 s |
| 6 Close | 0.5 s | step in, door shut, lights change to cyan |
| 7 Lift | 1.0 s | dips, then rises; glow brightens; people nearby lean from the gust |
| 8 Join the loop | 2.5 s | eases in only when there is a gap; no vehicle on the loop brakes hard |

## Rider moves (built once, fitted to each seat and door)
| Kind | Used by | Getting on | Riding | Getting off |
|---|---|---|---|---|
| Step in and sit | cars, taxis, police | walk to mark, hand on frame, step up, duck, turn, sit | driving or sitting pose | stand, duck, step down, straighten coat |
| Walk in | train, bus, cargo | walk through the door, find a seat or rail | sit, or stand holding a rail and sway in bends | walk out, look for the exit |
| Swing on | hover bikes, later | hand on bar, leg over, settle | lean with the bike | leg back, step off |
- Starting clips we already have: Interact, ClimbUp_1m, Sitting_Enter / Idle / Exit, Driving_Loop, Idle_Rail_Loop, Walk. Ducking, coat and gust details are new.
- Feet land on the mark, hands on the frame, hips on the seat: the last 0.4 s of a move is steered to the sheet's exact points.

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|------------------|-------|
| 1 | watch either loop for a full lap | no visible corner, jerk or sudden speed change | bends slow the vehicle and bank it |
| 2 | vehicle reaches a stop | runs steps 1 to 8 in order and rejoins | |
| 3 | E at a waiting mark beside an open door | hero gets on with the move for that vehicle, about 1.6 s | own car: takes the driver seat |
| 4 | E while riding, before a stop | "getting off at <stop>"; hero gets off there | |
| 5 | hero drives own car | same get-on and get-off moves replace today's white fade | |
| 6 | city people at a stop | queue on marks, let others off first, board, ride, leave elsewhere | |
| 7 | ride the train | window view of the city; walk between seat and door | uses the flying view's city |
| 8 | swap in a new vehicle sheet (car, taxi, van, train) | everything above works with no code change | the test of "any type" |
| 9 | same vehicle used 50 times in a row | same result each time, seats all free at the end | |
| 10 | both loops busy, 1600x900 | average 55 FPS or more, never under 40 | |

## Edge cases that must be covered
- Berth taken: the vehicle keeps to the loop and tries the next stop; it never hovers in the way.
- Vehicle full, or hero is last in the queue: door closes politely, clear message, next one comes.
- Rider pushed, or walks away while boarding: the move cancels and the seat is freed.
- Somebody under the skids or in the doorway: no landing, no closing.
- Hero leaves the car anywhere by hand landing: same moves, no station needed.
- Door blocked by a wall on one side: use the other side.
- Hero enters a fight or a room while a ride waits: the ride leaves; nothing stays stuck.

## Known effects on what exists
- The 9 straight lanes and their rings are replaced by the two loops in the flying view.
- The street painting still shows the old rings and rails until those districts are repainted.

## Build order (user plays after each)
1. One car, one dock: landing, door, get in, sit, get out (case 3, 5). Replaces the white fade.
2. Loop 1 with 3 vehicle sheets and stops at all 6 docks.
3. City people queue and ride.
4. Loop 2 and the train, with the window view.

## Explicitly out of scope
- Sound, tickets, crashes and fights on rides, hover bikes (only their place in the table), repainting the street view.

## Status
- [x] Drafted (2026-12-31)
- [ ] Reviewed by a human
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
