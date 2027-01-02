# Contract: still_here_v1 (the first scene, playable, grey rough version)

## Purpose
What happens between "New game" and the workshop: the day they met, six good years, the goodbye. The player learns to
move, E and the two taps, and meets her without seeing her face. When it ends it hands over to beat 1 of `opening_v1`.
This version is grey: plain shapes, real controls, real timing, real text. It answers one question: does the scene work
before anything is painted?

## Source
`Story notebook.pdf`, 27 Dec 2026 ("The first scene", "The two taps", "The faceless mentor", "How it begins").
User, 2027-01-02: "yes go with Still here playable, write the contract".
Parts marked NEW are not in the notebook and need a yes.

## The scene
| # | Beat | About | What is seen | Player does | Learns |
|---|---|---|---|---|---|
| 1 | Snow | 20 s | wide white field, a small boy, about 6, right sleeve empty; far off a dark shape sitting, back to us | walks with WASD | moving |
| 2 | Creeping | 15 s | the picture closes in slowly; her coat, snow on her shoulders, a faint light in the coat: the battery | walks up behind her | she may be dead |
| 3 | Two taps | 5 s | key prompt at her shoulder: "T  Tap" | T: his hand taps twice | the two taps |
| 4 | Silence | 2 s | nothing. Only wind. The prompt becomes "E  Take the battery" | E: he reaches | |
| 5 | The grab | 3 s | her hand closes on his wrist. "Still here." All sound stops for a breath | nothing | she is alive |
| 6 | Title | 4 s | the two of them small in the snow, from behind; the game's name brushed on | any key shortens | |
| 7 | Six good years (NEW) | 30 s | three short moments, one action each, see below | T or E | T means "I'm here" |
| 8 | The goodbye | 20 s | he is 12. She stands in the open doorway, back to us, snow behind her. She says her line | T: he taps twice | she does not tap back |
| 9 | The door | 4 s | she goes, the door shuts, the light narrows to a line and is gone. "Six years later" | | |
| 10 | Home | | `opening_v1` beat 1, unchanged | | |

### Beat 7: the three moments (NEW)
| Moment | Action | Her answer |
|---|---|---|
| a cup pushed across the table to him | E: takes it | two taps on the table |
| she fits the first junk arm on him; its fingers open | T: first tap with the new hand | two taps back on his arm |
| night, storm, the heater she built starts to glow | T: taps in the dark | two taps back, from the dark |
She answers every time. That is why beat 8 hurts. These stay small on purpose: the bigger memories belong to the floors,
where the tower takes them one by one, and this must not use them up.

## Her words
- Beat 5: "Still here." (notebook)
- Beat 8: NOT DECIDED. Working line, kept in one place in the text file so it can be changed without code:
  "You were a battery I didn't have to carry. Now you're just weight."
- One thing in beat 8 tells the player it is not the whole truth, without a word: her hand lifts a little after his
  taps, and closes again (NEW).

## Rules
- Her face is never visible: only from behind, or covered by hood and hair, in every frame.
- He has one arm in beats 1 to 6: every action uses the left hand. From the second moment on he has the junk arm.
- T is the two-tap key. In the rest of the game T does nothing yet; healing and calling Moth get their own contract.
- The player can never fail, die or get stuck. The grab is a surprise by stillness and sound stopping, not by a flash or a
  loud noise.
- Grey version: no painting, no new music, no Kaggle needed. The timing and the text are the real ones.

## Inputs
- New game from `menu.gd`; WASD or arrows, T, E, Esc, any key at beat 6; saved `still` step; "Calm camera" setting

## Outputs
- saved `still` step (0 to 10, apart from `story`, so old saves keep their meaning)
- at the end one call to `story.begin()`
- one structured log line for each beat: number, seconds taken, key pressed or none

## Behavior cases (input -> expected output)
| # | Input | Expected output |
|---|-------|-----------------|
| 1 | New game | beats 1 to 9 in order, each once, then the workshop |
| 2 | no key pressed in beat 1 | she stays there; after 8 s the WASD prompt shows; nothing else happens |
| 3 | player walks away from her | the field gently turns him back; the boy is never lost from the picture |
| 4 | T far away from her | he taps the air; the scene does not move on |
| 5 | E before the two taps | nothing is taken; the T prompt stays |
| 6 | T pressed many times in beat 3 | two taps, one time |
| 7 | no E for 6 s in beat 4 | the grab comes by itself |
| 8 | no T in beat 8 for 10 s | she waits, then goes; the scene goes on and the log says "no tap" |
| 9 | T held or hammered in beat 8 | he taps again, she still does not answer |
| 10 | Esc in any beat | pause as everywhere; the beat goes on from the same point |
| 11 | quit in the middle, Continue | starts at the beginning of the beat reached |
| 12 | Continue on a save from before this scene | the scene does not play; nothing is taken away |
| 13 | Esc, then "Skip this scene" | asks once, then goes to beat 10 in one ink wipe |
| 13b | no key for 10 s in a good moment | it goes on by itself |
| 14 | `--story`, `--shots`, `--tour`, tests | no snow scene; `opening_v1` golden test still passes unchanged |
| 15 | `--still` | starts at beat 1 with an empty test save, never the player's own |
| 16 | whole scene played without waiting | 90 s or more, 150 s or less |
| 17 | 60 s in the snow, 1600x900 | average 55 FPS or more |

## Edge cases that must be covered
- Two keys at the same moment (T and E): T first, E is not lost.
- A key held over a beat change does not trigger the next beat.
- 4:3, 16:9, 21:9: both people and the prompt are in the picture, no text cut off.
- Comfort: no flicker, no flash; with "Calm camera" the picture does not close in, it cuts softly.
- The text file with her line is missing or empty: beat 8 plays in silence, no crash.

## Explicitly out of scope
- Paintings and the 6-second wrist-grab animation: next step, over this same timing (Kaggle).
- Voices and new music; T as healing; the tower landing and the deal with the warm city, which the player learns later.

## Questions for the review
1. Her line at the door.
2. The three good moments, and her hand that almost answers: keep, change or drop?
3. T as the two-tap key?

## Status
- [x] Drafted (2027-01-02)
- [x] Reviewed by a human (user, 2027-01-02: "yes build the grey rough version", with the working line and the three moments)
- [x] Implementation matches this contract (adversarial run without a failure, 2027-01-02; sounds not checked by ear)
- [x] Golden tests: `tests/golden/still_here_v1.gd` (not in it: case 15 and case 17, checked by hand)
