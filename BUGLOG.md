# Bug Log

## 2026-12-26 -- object sheet check accepted NaN sizes
- **Symptom:** `objects.py check` passed a row with `width_m = nan`.
- **Root cause:** `float("nan") < 0` is False, so NaN slipped through the number checks.
- **Stage/module:** `prototype/city_walk_godot/tools/objects.py` `check()`
- **Regression case added:** `tests/golden/test_object_bundle.py` -- `test_nan_is_not_a_valid_number`
- **Status:** fixed

## 2026-12-26 -- object sheet check crashed on a short row
- **Symptom:** a row with fewer columns than the header gave a Python traceback, not an error line.
- **Root cause:** missing cells come back as `None`; `.strip()` on `None` crashed.
- **Stage/module:** `tools/objects.py` `check()`
- **Regression case added:** `tests/golden/test_object_bundle.py` -- `test_short_row_reports_error_not_traceback`
- **Status:** fixed

## 2026-12-26 -- room prop with an unknown parent passed
- **Symptom:** `parent = r_nowhere` passed the check.
- **Root cause:** only an empty parent was checked, not that it names a real id.
- **Stage/module:** `tools/objects.py` `check()`
- **Regression case added:** `tests/golden/test_object_bundle.py` -- `test_room_prop_with_unknown_parent_fails`
- **Status:** fixed

## 2026-12-31 -- quick guard tap failed on the last deflect frame
- **Symptom:** guard tapped (not held) exactly 12 frames before a hit: the boy was hit instead of deflecting.
- **Root cause:** the guard state ended one frame before the 12-frame window did (`<` instead of `<=`).
- **Stage/module:** `prototype/fight_godot/scripts/combat.gd` `_free()`
- **Regression case added:** not yet -- needs a separate test pass (`tests/golden/` has no combat file so far)
- **Status:** open (code fixed, regression case missing)

## 2026-12-31 -- hit near the wall pushed the boy out of the arena
- **Symptom:** in random fights the boy's position went past the arena edge.
- **Root cause:** knockback was applied after the position was limited to the arena.
- **Stage/module:** `prototype/fight_godot/scripts/combat.gd` `tick()`
- **Regression case added:** not yet -- needs a separate test pass
- **Status:** open (code fixed, regression case missing)

---

## 2026-12-31 - City: hero steps out of a door into a wall
- **Symptom:** in the living city stress run, 8 of 98 doors put the hero's body partly inside a building when leaving the room.
- **Root cause:** `CityWorld.doors` positions are computed from a rough building radius, so some lie closer to a wall than the hero's own radius. `city.gd` uses the same points.
- **Stage/module:** `prototype/snowy_anime_godot/living/living_city.gd` `_leave()` (fixed there with `hero.gd` `clear_spot()`); the points in `city/city_world.gd` are unchanged.
- **Regression case added:** `tests/golden/city_bugs_v1.gd` -- case #3
- **Status:** verified (2027-01-02)

---

## 2026-12-31 - City: nobody on the streets after adding barriers
- **Symptom:** the living city started with 0 people (stage log `people count 0`); `polys_main` 13 of 3047, 0 usable doors. Loading also took 37 s.
- **Root cause:** `rc_city.gd` `setup_data()` tries 8 start points for the walk map but leaves `anchor` on the last one tried, not the best; a different random draw put it on an islet. Separately, `wait_sync()` probes from one fixed point that lies on an islet, so it always waited its full 30 s.
- **Stage/module:** `living/sim/real_city/rc_city.gd` (patched by `sync_sim.sh`), `living/city_sim.gd` `wait_sync()`. The original `prototype/npc_life_godot/real_city/rc_city.gd` still has the start-point fault.
- **Regression case added:** none yet (case to add: at least 90 of 98 doors reachable and people count above 0 at start, for several seeds)
- **Status:** open (code fixed in the living city copy only)

---

## 2026-12-31 - Flying: a borrowed car cannot lift off
- **Symptom:** in the take-a-car run, 1 of 39 parked city cars never rose, always at (15.2, -35.9).
- **Root cause:** the traffic simulation parks that car partly inside a round tower (radius 11 m); the flying body started wedged in the wall. An earlier variant pushed the car under the city's hidden floor at y = 0.
- **Stage/module:** `prototype/snowy_anime_godot/living/fly.gd` `enter()` (now `_clear_pose()`), `surface()` and the height limit in `tick()`.
- **Regression case added:** `tests/golden/city_bugs_v1.gd` -- case #4
- **Status:** verified (2027-01-02)

---

## 2026-12-31 - Flying: another lane's rings block our lane
- **Symptom:** once rings were solid, the scripted pilot crashed on the straight line between the docks.
- **Root cause:** the first rings of the Rust Brooklyn - Dead Queens lane hang inside the Rust Brooklyn - Steam Seam lane (`CityWorld.LANES` share docks and height).
- **Stage/module:** `living/fly.gd` `_rings()`, `living/city_sim.gd` `merge_for_paint()`: rings within 8.6 m of our lane are hidden and not solid while flying. The city layout is unchanged, so the other lanes will meet the same clash.
- **Regression case added:** none yet (case to add: a straight flight dock to dock passes 4 rings with 0 hits)
- **Status:** open (code fixed for this lane only)

## 2026-12-31 - Fight: deathblow could not start in the middle of a combo
- **Symptom:** Matron broke while the boy was swinging; every further attack press hit the air until she recovered.
- **Root cause:** the deathblow was only checked when he stood free, not while an attack was running.
- **Stage/module:** `prototype/fight_godot/scripts/combat.gd`, `_boy()`
- **Regression case added:** none yet; needed in `tests/golden/` (combat_v2 case 10)
- **Status:** open (code fixed)

## 2026-12-31 - Fight: mashing attack won every fight
- **Symptom:** in 60 simulated fights, pressing only attack beat Matron 60 times, in about 17 seconds.
- **Root cause:** blocked hits broke her balance, and she was open to hits even after landing her own.
- **Stage/module:** `prototype/fight_godot/scripts/combat.gd`, posture and `_can_defend()`
- **Regression case added:** none yet; needed in `tests/golden/` (combat_v2 cases 2b, 2c, 2d). Simulated again: 0 of 60.
- **Status:** open (code fixed)

## 2026-12-31 - Fight: he walked through her staff, and her staff was too long
- **Symptom:** the boy stood against Matron's body while she was blocking; her staff looked taller than she is; big swings passed 300 to 400 px beyond him.
- **Root cause:** his lunge stopped 170 px from her body whatever she was doing; the staff was drawn 726 long on a 649 tall body; the reach numbers in the rules were smaller than the drawn blows.
- **Stage/module:** `prototype/fight_godot/scripts/combat.gd` (distances), `fighter.gd` `_hold()` (staff size)
- **Also found by `prototype/fight_godot/tools/reach_check.gd`:** 9 more blows whose rule distance did not match the drawing (kicks hit from 87 px too far, the leap landed 321 px past him). Fixed; the check now reports 0. The old demo reel used its own shorter distances; fixed too.
- **Regression case added:** none yet; needed in `tests/golden/` (combat_v2 cases 25 to 30)
- **Status:** open (code fixed)

## 2026-12-31 — Roofs flicker in stripes inside the see-through hole
- **Symptom:** dark and light stripes flicker on a roof when the hole opens around the hero
- **Root cause:** the snow sheet and the roof under it had exactly the same height, so they fought for each pixel
- **Stage/module:** `prototype/snowy_anime_godot/living/world.gdshader` (snow now lies 3 cm higher)
- **Regression case added:** none yet; needed in `tests/golden/`
- **Status:** open (code fixed, seen gone in pictures; golden case still needed)

## 2026-12-31 — Level lines across painted streets and roofs
- **Symptom:** straight pink, yellow and dark lines run level across streets, ice and roofs in the painted city
- **Root cause:** `city/depth.gdshader` undid a brightness curve that opengl3 never applies, so the saved depth was bent: flat ground became level stairs, and the painter drew a line at each step
- **Stage/module:** depth render (`tools/render_city.gd`) -> Kaggle paint. Shader now checks `OUTPUT_IS_SRGB`; read back correct in opengl3 and vulkan. The Rust Brooklyn paint was cleaned by `kaggle/remove_lines_v1.py`. `city/render*/tiles/d_*.png` are still the bent ones: render them again before the next painting
- **Regression case added:** none yet; needed in `tests/golden/` (depth 100, 233.3 and 401 m must read back as 223.52, 155.80 and 70.61)
- **Status:** open (code fixed; golden case, new depth tiles and the other districts' paint still to do)

## 2026-12-31 — Dotted patches on walls in the flying view
- **Symptom:** regular dots of two different paints on walls and ledges after the painting was put on the flying view
- **Root cause:** a wall point was compared with the depth of the nearest dot of the depth picture (10 cm apart) without following the wall's slope to that dot, so the answer flipped from dot to dot; two boxes sharing one plane added to it
- **Stage/module:** `living/air.gdshader` `seen()`, `living/fly.gd` `bake_paint()`
- **Regression case added:** none yet; `contracts/sky_lane_flight_v1.md` case 20 describes it
- **Status:** open (fixed in code; a few dots remain on one ledge; golden case missing)

## 2026-12-31 — City never finishes loading without a screen
- **Symptom:** `stress_fly.gd` with `--headless` hung after "fly_ready"
- **Root cause:** `bake_paint()` waited for a drawn frame, which never comes in headless mode
- **Stage/module:** `living/fly.gd` `bake_paint()`
- **Regression case added:** `tests/golden/city_bugs_v1.gd` -- case #1
- **Status:** verified (2027-01-02)

## 2027-01-01 - City: people and hero skate
- **Symptom:** feet glide over the ground; worst for the hero, whose planted foot moved along at 95 % of his speed at a normal walk. Indoors the legs moved at one fixed speed.
- **Root cause:** walk (1.33 s), jog (0.93 s) and sprint (0.67 s) clips were mixed without a common step cycle, so above 1.8 m/s the legs fell out of step. The townspeople also had a correction factor of 1.35 that made their legs 35 % too fast.
- **Stage/module:** `living/hero.gd` `drive()`, `living/sim/real_city/rc_npc.gd` `_anim_speed()`; replaced by `living/gait.gd`. The original in `prototype/npc_life_godot` still has the fault.
- **Regression case added:** `tests/golden/city_motion_v1.gd` -- case #1 (hero only)
- **Status:** open (hero verified 2027-01-02; the townspeople still need their case)

## 2027-01-01 - City: people float over snow and sink into bridges
- **Symptom:** people seem to walk on air; shadows lie above their shoes.
- **Root cause:** everybody stood at one fixed height (0.08 m), but the drawn ground is at 0.03 (snow), 0.07 to 0.09 (roads) and 0.21 m (bridges). The hero stood at -0.02 m.
- **Stage/module:** `living/city_sim.gd` `ground_y()` (new), used by hero, people, shadows and footprints
- **Regression case added:** `tests/golden/city_motion_v1.gd` -- case #2
- **Status:** verified (2027-01-02)

## 2027-01-01 - City: people and cars go through drawn objects
- **Symptom:** people stand in stairs, porches and hut corners (0.7 % of samples); traffic flies through the heat wall, arcologies and sky docks (3.2 %)
- **Root cause:** many pieces were drawn without a body (`collide=false`), lying cylinders were put on the walk map as circles, and traffic lanes were never checked against buildings
- **Stage/module:** `living/city_sim.gd` `_make_solid()` (new), `living/sky_traffic.gd` `_measure_lanes()`, `_climb()` (new), `living/fly.gd` far sky cars and call path
- **Regression case added:** `tests/golden/city_motion_v1.gd` -- cases #3 and #4
- **Status:** verified (2027-01-02)

## 2027-01-01 - White blobs at the tips of long engine flames
- **Symptom:** round white glowing blobs with a black slit behind the car when the boosters burn
- **Root cause:** `pow()` of a number slightly below 0 at the edge of the flame gives "not a number", which the glow spreads
- **Stage/module:** `living/trail.gdshader` (now clamped to 0..1)
- **Regression case added:** none yet; needs a picture check of a boosting car
- **Status:** open (code fixed, seen gone in a picture; golden case missing)

## 2027-01-01 — Street prompts stay on the screen during the street fight
- **Symptom:** "E  Go inside" and "Your car 29 m" shown over the side-view fight
- **Root cause:** the street view writes them again while the cut into the fight is running, and nobody clears them afterwards
- **Stage/module:** `living/duel.gd`, `_view_fight`
- **Regression case added:** `tests/golden/city_bugs_v1.gd` -- case #6
- **Status:** verified (2027-01-02)

## 2027-01-01 — Opening: the radio shot never ended
- **Symptom:** in the first full run with the paintings in, the radio picture stayed on the screen (20 s, until a key was pressed)
- **Root cause:** the shot waited for her words to be finished, but `ui.gd` was hidden during shots and did not take new lines from its queue, so both waited for each other
- **Stage/module:** `living/ui.gd` `frame()`, `living/shots.gd` `frame()`; fixed: lines are shown over shots, and the shot ends after 14 s in any case
- **Regression case added:** none yet in `tests/golden/`; the check run plays the whole opening without pressing a key (38 of 38)
- **Status:** fixed, golden case open

## 2027-01-01 — Coat-cutter line hidden under the car prompt
- **Symptom:** "The Coat-cutter waits for the skiff to leave" was drawn under "E Fly this car" and could not be read
- **Root cause:** `duel.gd` placed its line by the Coat-cutter only and never looked at where the key prompt is
- **Stage/module:** `living/duel.gd` `street_frame()`
- **Regression case added:** `tests/golden/city_bugs_v1.gd` -- case #5
- **Status:** verified (2027-01-02)

## 2027-01-02 — Missions: second E after handing over the battery
- **Symptom:** script errors on every frame after pressing E twice at the person in Dead Queens
- **Root cause:** `near` still named the person until the next physics step, so the second E opened a card that does not exist
- **Stage/module:** `living/missions.gd` `use()`
- **Regression case added:** `tests/golden/missions_v1.gd` — case "5 handed over once"
- **Status:** verified

## 2027-01-02 — Missions: a damaged save broke the card and the counting
- **Symptom:** script errors with text, null or a list where the save should hold a number
- **Root cause:** `times()` turned whatever was saved straight into a number
- **Stage/module:** `living/missions.gd` `times()`
- **Regression case added:** `tests/golden/missions_v1.gd` — cases "damaged save"
- **Status:** verified

## 2027-01-02 — The Coat-cutter never fought while the own car stood at its first place
- **Symptom:** "The Coat-cutter waits for the skiff to leave", for ever, at the start of every game
- **Root cause:** the free place for the car at the Rust Brooklyn dock was 1.6 m from the middle of the fight place
- **Stage/module:** `living/fly.gd` `foot_spot()`
- **Regression case added:** `tests/golden/roam_v1.gd` — case "fight starts with the own car at its first place"
- **Status:** verified

## 2027-01-02 - City: people brush through the walls of big round towers
- **Symptom:** the new motion test found 97 of 13,680 samples with a person up to 0.3 m inside a round tower (radius 11 m)
- **Root cause:** the walk map drew every round wall as 12 corners on the circle, so its straight sides cut up to 0.37 m off a big one
- **Stage/module:** `living/sim/real_city/rc_city.gd` `_collect()` (kept in `living/sim.patch`); now 32 corners outside the circle. The original in `prototype/npc_life_godot` still has the fault.
- **Regression case added:** `tests/golden/city_motion_v1.gd` -- case #3 (now 0 of 13,680)
- **Status:** verified (2027-01-02)

## 2027-01-02 - Hero: the first breath outside was a black smudge
- **Symptom:** a black blot at the hero's mouth for half a second, the first time they breathe outside
- **Root cause:** puffs that wait for their turn are drawn solid black in the first round of a particle cloud; the breath started them one after the other
- **Stage/module:** `living/feel.gd` `setup()`; now they all start at once
- **Regression case added:** `tests/golden/first_sight_v1.gd` -- case #1 (failed before the fix)
- **Status:** verified (2027-01-02)

## 2027-01-02 - Screen: the pointer to the car lay on the district's name
- **Symptom:** "Your car 11 m" and "Rust Brooklyn" printed over each other when coming out
- **Root cause:** the pointer stays inside the window's top edge, where the name is written, and nothing kept them apart
- **Stage/module:** `living/ui.gd` `_prompts()`; the pointer waits the 3 s the name is there
- **Regression case added:** `tests/golden/first_sight_v1.gd` -- case #2 (failed before the fix)
- **Status:** verified (2027-01-02)

## 2027-01-02 - City: landing pads were blank glowing discs
- **Symptom:** nine flat yellow plates, 9 m wide, in the flying view (seen in the door photographs)
- **Root cause:** the pad is one glowing cylinder; the city merge turned all of it into a solid lit colour
- **Stage/module:** `living/city_sim.gd` `merge_for_paint()`; a dark plate with a lit rim and ring now
- **Regression case added:** `tests/golden/landing_pads_v1.gd` (9 of 9 bad before, 0 after)
- **Status:** verified (2027-01-02)

## 2027-01-02 - Moments: the freezing person could stand on a mission giver, a door or a heater
- **Symptom:** `roam_v1.gd` "person paid 0": E opened the mission card, the person could not be helped
- **Root cause:** `_place()` only asked whether the spot is free to stand on
- **Stage/module:** `living/roam.gd` `_place()`, new `_e_taken()`
- **Regression case added:** `tests/golden/moment_spots_v1.gd` (245 clashes in 600 places before, 0 after)
- **Status:** verified (2027-01-02)

## 2027-01-02 - Game stood still for ever while loading or walking, now and then
- **Symptom:** runs stopped while building the sea, after loading, or going through doors; also without a display (`city_bugs_v1.gd`, 25 min)
- **Root cause:** painted tiles were loaded on the engine's shared worker threads; packing a picture there asks the same threads for help and
  waits. With all of them waiting nobody works. Shown without the game: stood still after 14 rounds on the shared threads in 1 of 2 tries
- **Stage/module:** `living/paint.gd`; five threads of its own now, and quitting drops what has not begun
- **Regression case added:** `tests/golden/paint_threads_v1.gd` (a freeze shows as its timeout)
- **Status:** verified (2027-01-02): 2 x 60 rounds, `city_bugs_v1.gd` 2 of 2, no stop before quitting in 19 runs

## 2027-01-02 - Game rarely hangs after quitting
- **Symptom:** everything done, `quit()` called, the program does not end. 1 of 19 runs after the fix above (hidden display, NVIDIA)
- **Root cause:** not found; main thread asleep in a wait loop inside the engine
- **Stage/module:** engine shutdown, Godot 4.8; not tried on the real screen
- **Regression case added:** none
- **Status:** open

## 2027-01-02 - Attacks on the Coat-cutter did nothing
- **Symptom:** the user swung 14 times and hit twice; 10 blows were stopped without any effect.
- **Root cause:** a rule against button mashing stopped every plain blow unless he was open, and punished each one.
- **Stage/module:** `living/duel_rules.gd`
- **Regression case added:** `tests/golden/catch_return_v1.gd` - "flow 1 2"
- **Status:** verified by test; the user has not commented on it yet

## 2027-01-02 - Guard could not stop an own punch
- **Symptom:** in three logged fights most hits landed while the boy was in the middle of a punch.
- **Root cause:** guard was only read after the contact frame of an own blow.
- **Stage/module:** `living/duel_rules.gd`
- **Regression case added:** `tests/golden/catch_return_v1.gd` - "pat 13"
- **Status:** verified by test

## 2027-01-02 - Uppercut never came out
- **Symptom:** holding attack inside a string gave the heavy blow or nothing.
- **Root cause:** the string ended (21 frames) before the hold counted (24 frames).
- **Stage/module:** `living/duel_rules.gd`
- **Regression case added:** `tests/golden/catch_return_v1.gd` - "pat 4"
- **Status:** verified by test
