# Contract: controls_v1 (one place for all keys; Sekiro layout, controller, changeable)

## Purpose
Every action of the game has a name. `living/controls.gd` alone knows which key, mouse button or controller button belongs
to it; all other files ask for the action, never for a key. The player changes them in Settings. User, 2027-01-02:
"make sure the controls can be accessed and played like standard sekiro lefthanded and also controller and can also be
changed in the settings".

## Layouts
Standard follows Sekiro: the left hand moves, the mouse fights. User, 2027-01-02: "lefthanded means like the sekiro controls
only", so there is no mirrored layout. Controller names: Xbox / PlayStation.

### On foot and in fights
| Action | Standard | also | Controller |
|---|---|---|---|
| move | W A S D | arrows | left stick |
| attack (hold: heavy) | left mouse | J | RB / R1 |
| guard, deflect | right mouse | K | LB / L1 |
| step in a fight, run in the city | Shift | | B / Circle |
| give back a caught power | Ctrl | L (in a fight) | RT / R2 |
| jump, vault | Space | | A / Cross |
| use, talk, take | E | | X / Square |
| two taps | T | | D-pad up |
| call the car | C | | Y / Triangle |
| show the goal (hold) | Tab | | D-pad right |
| paint the car | P | | D-pad down |
| all keys | H | | View / Share |
| menu | Esc | | Menu / Options |

### Flying
| Action | Standard | Controller |
|---|---|---|
| forward, back | W S | RT, LT |
| turn | A D | left stick |
| up, down | Space, Ctrl | A, B |
| boosters | Shift | RB |
| get out | E | X |
| back to the dock | R | D-pad left |

The same button may do different things on foot, in a fight and in the air; inside one of these it has one meaning.
Sound (M), city light (L, not in a fight) and full screen (F) stay as they are, keyboard only, unless the
player gives the key to an action: then the action wins.

## Settings page "Controls"
Lines: Keyboard and mouse, Controller, Swap A and B, Stick dead zone (1 to 5), Back to normal.
The two lists show every action and its key; Enter or a click on one waits for the new key.

## Inputs
- key, mouse button, controller button, trigger and stick events; `user://settings.json`, new part `controls`

## Outputs
- `pressed(action)`, `held(action)`, `move()` as a direction, `label(action)` for the prompts
- events for the layout in use: `keyboard` or `controller`, the last one touched

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | nothing changed before | Standard; every key that worked until today still works |
| 2 | keys changed in the pause of a fight | valid at once when the fight goes on |
| 3 | a new key for an action | works at once, still there after a restart |
| 4 | the new key already belongs to another action of the same place | both trade keys, and the page says so; no action is ever without a key |
| 5 | the same key in another place (fight and flying) | allowed |
| 6 | Esc while a new key is awaited | nothing changes |
| 7 | 8 s without a key | nothing changes |
| 8 | Esc and the menu's own arrows, Enter | cannot be given away: the menu can always be reached |
| 9 | Back to normal | asks once, then the Standard table |
| 10 | any prompt, tip or key list | shows the key of the device in use; changes within 0.2 s when the player takes the controller or the keyboard |
| 11 | controller pulled out in the city or a fight | the game pauses and says so |
| 12 | controller plugged in while playing | works without a restart |
| 13 | stick half way | walking slower; in a fight any push past the dead zone is a full step |
| 14 | stick at rest with drift inside the dead zone | no movement |
| 15 | trigger | counts as pressed from half way, let go below a third: no double presses |
| 16 | key and controller at the same moment | both count, one press each |
| 17 | settings file broken, with unknown actions or keys, or two actions on one key | the sound parts are kept, the rest falls back to Standard |
| 18 | the whole game from New game to the end of the Coat-cutter fight | playable with each: keyboard and mouse, controller, without touching anything else |
| 19 | attack held for the heavy blow, guard tapped for the deflect | same number of frames on every device |
| 20 | any other file of `living/` and the two views of `city/` the game uses | contains no key of its own for an action in the tables |

## Edge cases that must be covered
- A key that is down while the layout changes does not stay pressed.
- The key that picked a line in the menu does not act in the game behind it.
- Mouse clicks in the menu never swing in the fight.
- Keyboards with other letters (AZERTY): keys go by their place, the prompt shows the letter printed there.
- Names that are too long for the key drawing ("Right Shift") are made smaller, never cut.
- `city/` originals are not edited: the room view gets its movement through `living/`.

## Explicitly out of scope
- Two controllers, motion control, rumble, lock-on (a fight has one line), touch.

## Status
- [x] Drafted (2027-01-02)
- [x] Reviewed by a human (user, 2027-01-02: "yes build both", then Sekiro layout only)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above
