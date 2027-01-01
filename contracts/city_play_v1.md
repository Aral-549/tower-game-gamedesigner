# Contract: city_play_v1 (Heat: points, missions, and reasons to roam)

## Purpose
Turns the living city into a game. Everything the player does earns Heat, and Heat visibly warms the frozen city.
Decides points, chains, missions, things to find, their animations, the HUD and the save file.
Flying rules stay in `sky_lane_flight_v1`, fights in `city_villains_v1`, sound rules in `city_sound_v1`.

## The idea
The city is frozen and people steal heater batteries from coats. So the points are Heat. Each district has a set of dead
street heaters. Light one and it stays lit for good: warm light on the snow, steam, visible from the sky.
The city itself is the progress bar: dark and cold at first, glowing at the end.

## Why roam when no mission is running
| Pull | How it works | Learned from |
|---|---|---|
| Something always in sight | dead heaters blink a faint ember; lit ones glow; from the air you see which streets are still dark | lit places as landmarks |
| Moth knows | no minimap: the lamp drone leans and pulses towards the nearest thing not found yet, faster when close | Ghost of Tsushima wind (ref 5) |
| Small surprises | every 60 to 120 s of roaming, one street moment nearby: a dropped battery, a cold person, a lost parcel | |
| Flying is fun by itself | rings chain; flying close past towers and cars pays too | |
| Things to find | 18 memory shards, 3 per district, in odd places: roofs, docks, behind the heat wall | |
| It stays yours | lit heaters, found shards and best times are kept; Heat buys car paints | |
No daily streaks, no timers that punish staying away, no random paid boxes: it should be fun, not a hook.

## Heat
| Action | Heat |
|---|---|
| ring | 10 x chain (chain 1 to 5; grows with each ring, ends after 6 s without one) |
| every ring of a lane in one go | 100, "Clean run" |
| close pass of a tower or car at speed, no touch | 5 x chain; same thing pays again after 10 s |
| heater lit | 50 |
| last heater of a district | 300 |
| memory shard | 75 |
| street moment helped | 30 |
| mission | 150 to 300, plus up to 100 for a good time |
Hitting something ends the chain. Heat never goes down except when spent.

## Missions of the first version (one of each kind)
| Mission | Given by | Goal | Ends with |
|---|---|---|---|
| Cold Delivery | a person by their dead heater in Rust Brooklyn | carry a battery by flying car to Dead Queens within 120 s; it loses charge with every bump | their window lights up, they wave |
| Ring Runner | a pilot at the Steam Seam dock | fly a marked lane of rings against the clock: bronze, silver, gold | the rings light one after another behind you |
| Stolen Heat | a shivering child near the Coat-cutter | beat the Coat-cutter in the street fight, bring the battery back | the child's coat starts to glow |

## Animations
| Moment | What is seen | Time |
|---|---|---|
| ring | ring pulses outward, embers fly from it into the gauge, number pops; each chain step is a bigger burst of fire (user: no scale notes) | 0.5 s |
| heater lit | hero kneels, strikes it, ember climbs, warm light spreads over the snow, steam, people nearby turn to it | 1.6 s |
| mission offered | camera eases in, both figures in view, painted card with ragged brush edge wipes on | 0.8 s |
| mission starts | title brushed across the screen, then shrinks to the goal line top left | 1.4 s |
| mission done | short slow motion, stamp lands, Heat counts up, world reward plays | 2.5 s, any key skips |
| mission failed | card cools to blue, "Try again" at once, nothing lost | 0.8 s |

## HUD (five-line design brief)
1. For a player who should look at the city, not the HUD; its one job is to show Heat and the present goal.
2. The move: the gauge is a heater coil that glows hotter as you chain; it fades away after 4 s without change.
3. The real thing shown: the coil of the heater battery from the story.
4. Accent: ember amber, from the lit heaters. Cold blue only for "failed" and "unlit".
5. Type: one condensed sign-painter face for titles, one plain readable face for text; both free to ship.
Painted brush edges, no rounded cards, no blur panels. Nothing flashes quickly (owner's comfort rule).

## Inputs
- hero and car position, ring passes and hits from `fly.gd`, fight result from `duel.gd`, E key, doors, people

## Outputs
- Heat total, chain, lit heaters, shards, best times, paints, saved in `user://city_play.json`
- one log line for each award, mission step and save

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|------------------|
| 1 | fly through 3 rings in a row | +10, +20, +30 |
| 2 | 6 s without a ring, or a hit | chain back to 1 |
| 3 | through the same ring back and forth | pays once per 20 s |
| 4 | every lane of the city | its rings pay, not only the first lane's |
| 5 | E at a dead heater | lights, +50, still lit after a restart |
| 6 | all heaters of a district lit | +300, the district's lamps warm up together |
| 7 | roam 2 minutes without a mission | at least one street moment; never during a fight, flight, room or mission |
| 8 | accept each mission and do it | its ending plays, Heat is added once, best time kept |
| 9 | fail or leave a mission | clear message, can be taken again, nothing stays stuck |
| 10 | quit at any time and come back | all found and earned things are there |
| 11 | save file broken or missing | starts fresh, no crash, old file kept as `.bad` |
| 12 | 60 s in the street and in the air, 1600x900 | average 55 FPS or more |

## Edge cases that must be covered
- Every heater, shard and mission person can be reached on foot or by car; none inside a wall or on a lane.
- Mission needs a car: one waits close by. Ending up in a room or fight during a timed mission pauses its clock.
- The Coat-cutter is already beaten: the child's mission brings them back.

## Build order (playable after each)
1. Heat, rings, chain, close passes, coil gauge, save.
2. Heaters, warm districts, Moth as guide.
3. The three missions with their animations.
4. Street moments, memory shards, car paints.

## Explicitly out of scope
- Tower floors, Arise count and endings, new villains, train and rides, spoken voices.

## Status
- [x] Drafted (2027-01-01)
- [x] Reviewed by a human (user chose "Build it in order", 2027-01-01)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
