# Handoff, 2027-01-02

For the next person or agent who works on this, on a fresh machine. Read this, then `SPEC.md`, then the contract of what you touch.

## Where things are
- Work on branch `floor1-playable`. GitHub `main` is kept level with it by fast-forward only, never by force.
- The game: `prototype/snowy_anime_godot` (Godot 4.8), main scene `living/living_city.tscn`.
- On a fresh clone import once first: `godot --headless --path prototype/snowy_anime_godot --import`

## How to run
| What | Command, from `prototype/snowy_anime_godot` |
|---|---|
| the game | `godot --path .` |
| only the first scene, own test save | `godot --path . -- --still` |
| a golden test | the command is in the first lines of each file in `tests/golden/`; last line must say `RESULT bad=0` |

Checked on 2027-01-02 with a fresh clone of `main`: imports without script errors (7 minutes on the laptop), all 16 golden tests pass.
`first_sight_v1` and `landing_pads_v1` look at real pictures: they need a display (a virtual one will do) and hang with `--headless`.
`~/.cache/tower-art/hidden/gd.sh` in some test headers is a helper of the old laptop that runs Godot on a hidden display; use `godot` on your own virtual display instead.

## Working rules
- Contract in `contracts/` first, a human says yes, then code. Then a separate pass that tries to break it; never write tests only to confirm your own code.
- Structured log lines at stage boundaries (`g._log`), no print statements.
- `tests/golden/` may grow; existing cases are never changed without a yes. Every bug goes into `BUGLOG.md` and gets a case.
- All picture generation runs on Kaggle. Never put keys or tokens into files, logs or chat.
- No emojis anywhere. Commit and push only when the user asks.

## Decisions that hold
- Floor 1 is a neon city in snow; snow is always visible. Flying cars only.
- One painted look for street and flying view; nothing photo-real, nothing that looks 3D in the big moments.
- The woman in the tower is his mentor, not his sister. Her face is never shown before the top of the tower.
- The newest story notebook beats the older build plan. It is not in this repo; ask the user for it.
- How often the player uses Arise decides whether the Floor 1 city lives.
- Bosses block with the weapon and come close only when broken; the deathblow is a key press; no anime power-up.
- Comfort: no fast flicker, no flashes.

- Fights first (2027-01-02): only fights for now. Story scenes stay grey placeholders; do not wait for Kaggle.
- Fights explain nothing in words: the move itself shows what is coming.
- Strikes snap: fast up, a held threat, the blow in 2 to 3 frames, a little exaggerated. Big exaggeration waits for elves and dragons on later floors.
- Controls: Sekiro's normal layout, controller too, every key can be changed in Settings. No mirrored layout.

## Now: the fight with the Coat-cutter
Play it at once: `godot --path . -- --fight --save=test_fight` from `prototype/snowy_anime_godot`.

| Part | File (`living/`) | Contract |
|---|---|---|
| rules, no drawing | `duel_rules.gd` | `catch_return_v1`, `fight_flow_v1`, `fight_patterns_v1` (the newest wins) |
| flow, sounds, bars | `duel.gd` | same |
| bodies, arcs, sparks, weapons that meet | `fight2d/stage.gd`, `cutout.gd`, `poses.gd` | same |
| keys and controller | `controls.gd`, pages in `menu.gd` | `controls_v1` |

- Check balance after every change of the rules: `godot --headless --path . -s living/duel_sim.gd`. One button alone must win fewer than 60 of 200, half the blows deflected more than 120.
- Check the drawing: `godot --path . -- --duelcheck=<folder>` (needs a picture, so a screen or a virtual display). `faults` must be 0. `--moves` shows every blow of the boy, `--strip=<folder>` saves every frame.
- Golden tests: `tests/golden/catch_return_v1.gd`, `controls_v1.gd`.
- Look at frames one by one before saying a move feels right; that is how the worst faults were found.

Still open about the fight: cases 15 to 17 of `fight_patterns_v1` (weapons meet) are checked by eye only, and the sounds were never judged by ear.

## What was planned next, in this order
Each new part needs a contract and the user's yes before code. Nothing below is built.

1. **Attacking first must feel worth it.** The user's last logged fight (2027-01-02, lost after 23 s): 35 swings, 25 on his guard, 7 knocked back,
   none on his body; 4 guards, 1 deflect. His balance does drop, but the player does not notice. Ideas to offer the user:
   - his guard gives way sooner, or a dash, kick or uppercut opens it for a moment;
   - the loss of balance is much clearer on his body: guard sinks, feet slide, blade shakes, the sound of each block gets duller;
   - he leaves a readable gap after his strings, so that waiting a moment pays.
   Ask first how the newest version felt. One-button play must still lose (`duel_sim.gd`).
2. **Sound of the fight** by ear with the user: deflects that climb, frost, catch, finishing blow. Needs a machine with speakers.
3. **Repo Unit** with the power *Clamp*. Body and place in the story: `city_villains_v1`. Plan: its grip closes on the arm; caught in time, the arm keeps the clamp
   and can hold a villain in place for a moment.
4. **Meter**, the small flying one, with the power *Mark*: its light marks him, caught it marks the villain instead.
5. **The Eldest**, mini boss with the long coat hook, power *Hook*. Learns the player's habits: too many early guards bring late cuts, too much
   stepping back brings thrusts. At the end kneels; the player presses the attack or walks away, and the Eldest remembers.
6. **The Matron**, power *Ward*. Her fight is separate for now (`prototype/fight_godot`) and has to move to the new fight system.
7. **Keep:** after a boss the arm keeps one caught power for good, and each floor's upgrade costs him a memory (story notebook).
8. **Bigger exaggeration** for elves, dragons and the like on later floors. Not on Floor 1.
9. Then the story again: Floor 1 main line (`floor1_main_v1`), the two taps in the whole game, paintings for "Still here".

The idea behind all powers: the arm catches a villain's own blow, gives it back once, and only bosses leave something behind. No auras, no shouting.

Questions only the user can answer: is the order of chapters in `floor1_main_v1` right; who is the Matron; what does the mentor say at the door.

Older bugs still open in `BUGLOG.md`: the separate Matron fight (five entries), people and hero skating, empty streets after the barriers, flight rings of another
lane, stripes in the see-through roof, lines across painted streets, dotted walls from the air, white blobs on long flames, rare hang after quitting.

## The first scene, "Still here"
Grey rough version on purpose: `living/still.gd`, `contracts/still_here_v1.md`. Her line at the door is not decided.

## Plan for a machine without a graphics card
Assumed, not checked: no GPU and no screen. Logic, text and tests need neither (`--headless`). Pictures come from Kaggle.
Speed (FPS), feel and sound cannot be judged there: collect those for the laptop, see the last list.

| # | Build | Why there | Done when |
|---|---|---|---|
| 0 | Set-up: Godot 4.8 headless, import, run all golden tests | shows the clone is complete | every test that passed on the laptop passes |
| 1 | The fight: the user's wishes after playing, then the Repo Unit | rules and poses need no graphics card | golden tests and `duel_sim.gd` pass, the user has played it |
| 2 | Later: Floor 1 main line: settle the open questions in `floor1_main_v1`, then chapter 1, "Cold", then "Four lights" | mostly story, steps and saves | each chapter plays from start to end in a headless test |
| 3 | The two taps in the whole game: T heals a little and calls Moth (notebook). Contract first | small rules | contract reviewed, tests pass |
| 4 | Bugs from `BUGLOG.md` that are logic: missing cases, people skating, empty streets, fight entries | repeatable by seed | each has a golden case |
| 5 | Later, Kaggle: key paintings of "Still here", then the 6-second wrist grab, then the hero | Kaggle has the GPU | the user picked from contact sheets |
| 6 | Put the picked paintings into the scene in place of the grey shapes | the timing stays as it is | still pictures looked at |

Keep for the laptop: FPS, look at 4K, how walking, flying and fighting feel, all sound by ear, films of the running game.
A software renderer (Mesa llvmpipe with a virtual display) may give slow still pictures on the new machine; try it, do not count on it.

Kaggle needs its own sign-in there: the user sets it up as a secret of that machine, never in the repo or the chat.

## Not in this repository
- Uncompressed music and stems, rejected takes, old loops, `city/paint_backup`, `kaggle/rust_paint_v1/cells_before_lines`: about 3.7 GB, only on the old laptop. The game uses none of it.
- Credentials, and the story notebook (PDF). Ask the user.
- `kaggle/still_here_v1`: made again by `kaggle/build_still_here_v1.py`.
- Godot's `.import` and `.uid` files are made again by the first import.
