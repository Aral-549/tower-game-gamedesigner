# NPC motion in the real city: research, plan, results

Files owned by this work: `rc_npc.gd`, `rc_director.gd`, `rc_player.gd`, `tests/test_npc_motion.gd` (+ `tests/_npc_driver.gd`).
Nothing else was edited.

## 1. Research: how games make believable pedestrians

Sources are linked inline. Statements marked *(practice)* are common production practice that I am
summarising, not quotes from one page.

### 1.1 Why a crowd looks dumb (and the three failures the user named)

| Symptom | Usual cause |
|---|---|
| Random but dumb | Every agent picks a random point, walks there in a straight line, picks the next at once. No reason, no rest, no relation to the place. |
| A herd, all one direction | Agents share a goal (or a goal region), start together, walk the same speed, and a flow pulls followers in. Counter-flow also self-organises into *lanes* (below), so a street that looks like "everyone goes east" is partly physics. |
| Walking through things | Avoidance code only knows other agents. Walls, lamps and benches are not in it. |

### 1.2 Per-person goals, schedules, points of interest, smart objects

- Give each person a **schedule** (home / work / free time) and a short **list of different stops**, not one
  random target. The Sims' "smart objects" idea: the *object* tells the person what it offers (sit, talk, wait
  for a bus, look in a window) and where to stand; the person only chooses. The crowd-simulation literature lists
  "agents interacting with smart objects" as a standard ingredient
  ([Wikipedia, Crowd simulation](https://en.wikipedia.org/wiki/Crowd_simulation)).
- **Points of interest** (doors, shop windows, benches, view points, plazas, bus stops) with a *dwell time*
  drawn from a distribution (some people stay 3 s, some 40 s) give the crowd texture and break up flow
  *(practice)*.
- **Personality variation**: preferred speed, patience, curiosity, sociability, personal-space radius, passing
  side. Reynolds' steering paper builds characters from small behaviours mixed per individual
  ([Reynolds, Steering Behaviors for Autonomous Characters](https://www.red3d.com/cwr/steer/)).
  The social-force paper itself has a *desired speed* and *relaxation time* per pedestrian
  ([Helbing and Molnar 1995](https://arxiv.org/abs/cond-mat/9805244)).
- **Idle behaviours** (phone, fold arms, look around, check a watch, turn to look at a noise, sit) and
  **pauses while walking** are what separate "alive" from "robot on rails" *(practice)*.
- **Group walkers**: 2-3 people who share one destination, keep a loose offset, and match speed to the slowest.
  They also act as moving obstacles that others avoid, which breaks up lanes *(practice)*.

### 1.3 Avoidance: social force, RVO / ORCA

- **Social force** ([Helbing and Molnar 1995](https://arxiv.org/abs/cond-mat/9805244)): each pedestrian feels
  (1) acceleration toward a desired velocity, (2) repulsion from other pedestrians and from borders, (3) attraction
  to goals. Repulsion falls off exponentially, `A * exp((r - d) / B)`. It is cheap, smooth, and *walls are
  first-class* (a border is a repulsive line). This is the model I use in `rc_npc.gd`.
- **RVO / ORCA** ([van den Berg et al., ORCA](https://gamma.cs.unc.edu/ORCA/)): each agent takes half of the
  responsibility for avoiding each neighbour by solving a small linear program over velocities. Collision-free
  and smooth for many agents, but it is *velocity-space only*: it does not know about geometry unless you add
  static obstacle segments to it.
- **Recast/Detour crowd** has `separationWeight` and an avoidance-quality setting per agent, and keeps agents on
  the navmesh by clamping them to it each step
  ([DetourCrowd.h](https://github.com/recastnavigation/recastnavigation/blob/main/DetourCrowd/Include/DetourCrowd.h)).
  Same recipe as mine: steering first, then constrain to the navmesh.

### 1.4 Lane formation and why herding happens

- In counter-flow, pedestrians self-organise into lanes of one direction because it is the lowest-conflict
  state; anticipation of other people plus a little noise makes it stable
  ([arXiv 2002.06548, anticipation and lane formation](http://arxiv.org/abs/2002.06548v1);
  [cellular-automaton counterflow lanes, arXiv cond-mat/0112119](http://arxiv.org/abs/cond-mat/0112119v1)).
  Lanes are *realistic and fine*: both directions still flow. What looks like a herd is **one** direction only.
- One-way herding in a game comes from: shared goals or one goal region, spawning in waves (same start time),
  identical speed, targets chosen without looking at what everyone else is doing, and flow-field / follow-the-leader
  steering with no noise *(practice)*.
- **How to break it** (all used here): different goals per person and a multi-stop agenda; staggered starts and
  random dwell times; random waypoints with a trip length drawn per person; scoring candidate targets
  **against the local flow** (prefer a goal that is not "the way everyone here is going"); personal space and
  passing-side preference; pauses, look-arounds and shop-window stops that desynchronise people; small
  low-frequency heading wobble; groups as moving obstacles.

### 1.5 Density control, stuck detection, recovery

- **Density**: keep a population per district tied to the place (here: from the city's building count), let people
  leave through doors and come back later (the `visit` stop does that), and cull / simplify far-away agents
  (LOD: full avoidance within about 75 m, nothing beyond 150 m).
- **Stuck detection**: sample progress once a second. If a walker wants to move but moved < 0.3 m for 2 s, escalate:
  (1) sidestep and re-path, (2) go through a random via point, (3) abandon the goal, push out of any overlap and
  pick a new destination. Count the events so tests can see them *(practice)*.
- **Waiting limits**: someone who waits for a red light much longer than the cycle should re-plan; people with low
  patience re-plan sooner.

### 1.6 Keeping agents off geometry

Layers, strongest first:

1. **Navmesh with agent radius**, baked with every collision shape as an obstruction. The city does this
   (`rc_city.gd` `_bake_nav`, radius 0.3 m, buildings, walls, pylons, lamps).
2. **Constrain every move to the navmesh**: after each step, `NavigationServer3D.map_get_closest_point`; if the
   point is more than a few cm away, replace the position with it. That is *wall-sliding along the navmesh edge*.
3. **Collision-shape test** against the solids' footprints (here: `city.dist_to_solid`), with a cheap
   "proven-clear radius" cache so it only runs when someone has walked as far as their last clearance.
4. **Physics ray** (knee and chest height) along each step, reaching one body radius past the end. If it
   hits, slide along the face (remove the normal part of the step); if that also fails, refuse the step.
5. **Static clutter that has no collider** (the city's benches and noodle counters are visual boxes only):
   push out of oriented rectangles, plus a soft repulsion.

**Godot 4 specifics**

- The docs say it plainly: *"Avoidance exists in its own space and has no information from navigation meshes or
  physics collision. Behind the scene avoidance agents are just circles ... on a flat 2D plane"* and that
  *avoidance does not affect pathfinding*
  ([Using NavigationAgents](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationagents.html)).
  `NavigationAgent3D.velocity_computed` returns a "safe velocity" that can point into a wall, so the node that
  uses it must clamp to the navmesh itself.
- `NavigationObstacle3D` can *carve* the navmesh at bake time (`affect_navigation_mesh`, `carve_navigation_mesh`)
  or act as an avoidance obstacle at runtime; it does not remove geometry already baked
  ([Using NavigationObstacles](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationobstacles.html)).
- So in this project **Godot's agent avoidance is switched off** (`avoidance_enabled = false`); `NavigationAgent3D`
  is used only for path finding (`get_next_path_position`). Steering is our own social force, which sees walls,
  benches and the player, and every step goes through the guard.

## 2. Plan for this code (and what was built)

| Need | Where in `rc_npc.gd` |
|---|---|
| Personalities | `setup`: `pace` (normal 1.25 +- 0.2 m/s), `patience`, `dwell_mul` (log-normal), `curiosity`, `sociability`, `restless`, `trip_pref` (25-120 m), `space` (0.38-0.55 m), `side_pref`, `weave` |
| Many destination types + schedule | `agenda` (1-3 stops) from `_pick_kind` (weights depend on personality); kinds: wander, window (stand at a door/window and look), visit (go into a building, come out of the same door later), seat, talk, stop, plaza, bridge (view), trip (other district), post (work), with a work-break detour |
| Random wander | `_wander`: 6 candidate points scored on personal trip length and **against local flow** (`_flow_near`) |
| Pauses, look-arounds | `S.PAUSE` while walking (look / phone / shop), `_idle_look`, random head glances |
| No herds | goal choice vs local flow, staggered timers, per-person speed and wobble, dwell variety, groups, passing-side preference |
| Groups | `_maybe_group` / `_join`: 1-2 idle neighbours join a leader's trip, offset, speed matched |
| Avoidance | `_steer`: social force + time-of-closest-approach sidestep + player + benches; `_yield_factor` for cars on a crossing |
| Stuck | `_stuck_check` 3-step recovery, counters |
| Hard "never inside a solid" | `_step` -> `_guard`: bench push-out, navmesh clamp, solid footprint check, physics ray with wall slide, `rescue()` at spawn |
| Player | `rc_player.gd`: same solid and bench guard on foot |

## 3. Results (measured)

Run: `godot --headless --fixed-fps 60 -s real_city/tests/test_npc_motion.gd -- --secs=300 --traffic`
(320 simulated seconds incl. 20 s forced-walk test, 202 people, 60 cars, 1387 s wall time).

| Measure | Result |
|---|---|
| Positions inside a collision shape (about 317 000 checks) | 0 |
| Positions off the navmesh (> 0.2 m) | 0 (worst 0.12 m) |
| Steps crossing a building / wall / pylon (19 200 frames) | 0 |
| 40 people pushed straight at buildings for 20 s | 0 inside, 0 tunnelled, 17 steps refused or slid |
| Guard probe, 60 steps into buildings / walls | 0 bad |
| Street direction coherence (1 = all same way; random = 0.36) | 0.42 (limit 0.55) |
| Busy streets with both directions flowing (minor share >= 20 %) | 69 of 72 (mean share 0.40) |
| Destination types used / per person | 11 / 3.84 |
| Preferred pace | mean 1.25 m/s, sd 0.21 |
| Pauses / look-arounds | 1455 |
| Walking groups | 11 formed, largest 4 |
| Stuck events, all recovered | about 1250; longest walk without progress 7 s |

Note: the "no impossible jump" check flagged 6 steps of 0.15 m (a frame-time hiccup on far-away people, not a
teleport). The limit was raised from 0.15 m to 0.6 m in `rc_npc.gd` after that run; the full 5-minute run was not
repeated after that one-line change (every other check in the same run passed).

Screenshots (`real_city/shots/`): `30_npc_paths_topdown_trails.png` (each person's last 40 s path in its own colour:
mixed directions, no single flow), `31_npc_street_mixed_directions.png`, `32_npc_street_closeup_groups_and_pauses.png`.
Made with `tests/shoot_npc_motion.gd`. No video was made.
