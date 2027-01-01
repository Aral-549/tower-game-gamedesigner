# Contract: start_menu_v1 (start screen, settings, pause)

## Purpose
The first thing a player sees, and the same menu when they press Esc. Decides the start screen, settings and pause,
and how the game begins from them. Hands points and the save file to `play.gd`, sounds to `sound.gd`, and the opening
scene to its own contract.

## Design brief
Changed 2027-01-01, user: "Don't use the heater theme, that's only for first floor, cause this is a tower like game".
1. For somebody opening the game for the first time: show the tower they will climb, get them into it at once.
2. The move: the tower's own sign marks the chosen line: a diamond with a slit of light opening through it, as over its door.
   Starting a game makes the whole tower light up once, then a brush of ink wipes the screen into the game.
3. The real thing shown: a painting of the tower with its aura, breathing slowly, snow in front of it. It is also the
   loading picture, so there is no black wait.
4. Accent: the cyan light inside the tower. Everything else is ink and warm white. Nothing from a single floor.
5. Type: Big Shoulders for the title and lines, Barlow Condensed for small text (both already in the game).

## Layout
- Title in two big stacked words, lines below it, all in the left third. The tower stands free on the right.
- A thin shaft of light runs down the left edge; the sign rides on it from line to line like a lift.
- No boxes, cards, blur or rounded corners: the left side of the picture falls into shadow, so words stay readable.
- Small lines at the bottom: "Floor 1 of 10" with ten marks (reached floors lit; only with a saved game), and the keys.

## What is taken from the references
| Reference | Used for |
|---|---|
| 11 Godot Animated Menu | every line leans the picture a little |
| 63 Ink Brush Transition | the wipe from menu to game, written here in the style of our HUD strokes |
| 7, 8 Persona 5, Metaphor | big slanted type, lines arrive one after another |
| 35 Battlefield 2042 menus | the moving background stays slow and never competes with the text |
| 2, 47 Dead Space, Metro | the cursor is the tower's sign, not an arrow |

## Lines
| Where | Lines |
|---|---|
| Start, no saved game | New game, Settings, Quit |
| Start, saved game | Continue, New game, Settings, Quit |
| Pause (Esc in the game) | Back to the game, Settings, Start screen, Quit |
| Settings | Music, Sounds (0 to 10), Full screen, Calm camera, Back |

## Animations
| Moment | What is seen | Time |
|---|---|---|
| opening | the tower is already there from loading, the shaft opens downward, the title slides in, lines follow 0.07 s apart | 1.6 s, any key skips |
| move to a line | sign lights up, line slides 14 px, picture leans slowly | 0.18 s, camera 1.5 s |
| start | tower and sign light up, sparks, ink wipes over, workshop appears behind it | 1.4 s |
| pause | the left side falls into shadow, the game stands still behind it | 0.25 s |

## Inputs
- arrow keys or W S, Enter / Space / E, Esc, mouse, gamepad (stick, d-pad, A, B)
- saved game from `play.gd`; settings in `user://settings.json`

## Outputs
- `start(new)` to the city; volumes, full screen and calm camera applied and saved; one log line for each choice

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | open the game | start screen; the city behind it stands still, the hero cannot move, nothing can hurt or start behind it |
| 2 | Continue | workshop, with Heat and lit heaters as saved |
| 3 | New game with nothing saved | starts at once |
| 4 | New game with a saved game | asks "Start over?" with "Keep my game" chosen; only "Start over" begins, and the old save is kept as `.old` |
| 5 | Enter pressed many times | one start |
| 6 | Esc in the game | pause; game, people, cars and clocks stand still; Esc again goes on exactly there |
| 7 | Esc in a fight, in the car, or in a room | pause works in all of them; leaving a room is still E or its door |
| 8 | Esc on the start screen | goes one step back; never quits by itself |
| 9 | change volume, full screen or calm camera | heard or seen at once, still so after a restart |
| 10 | settings file broken, or with impossible values | normal settings, no crash |
| 11 | Quit, or the window closed | Heat is saved first |
| 12 | run with `--shots`, `--tour`, `--fly`, `--film`, `--duelcheck`, or as a test | no menu, as before |
| 13 | 60 s on the start screen, 1600x900 | average 55 FPS or more |

## Edge cases that must be covered
- Windows 4:3, 16:9 and 21:9: no text cut off, the tower is always in the picture.
- Mouse resting on a line while the keys are used: the last one moved decides, no jumping.
- A key held while the menu closes does not make the hero act.
- Comfort: no flicker or flash; the light at the start rises once. Calm camera: the picture does not drift, lean or breathe.

## Explicitly out of scope
- The opening scene after "New game", several save slots, changing keys, languages, credits page.

## Status
- [x] Drafted (2027-01-01)
- [x] Reviewed by a human (user chose "Yes, build it", title "Tower Game" for now, opening "The heater goes out", 2027-01-01)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
