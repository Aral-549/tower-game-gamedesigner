# Contract: Floor 1 music, hook first (v1)

## Purpose
Make one Floor 1 song the owner likes, before any other music is made.
The agent does all the music work. The owner only listens and answers
"yes", "no" or "closer", in plain words. No music knowledge is needed.
Playing the song inside the game is handed off to the city sound work.

## Story goal (owner, 2027-01-01: "keep the story as a goal while writing")
Source: `~/Downloads/Design/tower-game-plan/ENGAGING_GAME_PLAN.md` and `audio/floors/PLAN.md`.
The notebook itself was not found on this PC, so the owner corrects anything that is wrong.
- Main idea: "Every time the game saves you, it takes something from her."
- Every tune opens on the two taps ("Still here"): two short equal notes, then a gap.
- First half: home, familiar. Second half: the same idea, darker and driving (home, but parts are missing).
- The tune breaks off before its last note. Only the two taps answer.
- Later floors can take more notes away. Floor 8 loses the taps. They return at the top.

## Inputs
- Mood from `audio/floors/PLAN.md`, Floor 1: restless, cold, defiant; "sad banger, not sad monotone"
- Starting point: 150 BPM, A minor (the agent may change both)
- Optional from the owner: names of songs they like. Used only to describe
  energy and structure. Their audio and melodies are never used.

## Outputs
- Round 1: 4 different tunes written by the agent, about 15 s each, with simple drums, bass and chords
- Round 2: about 12 AI clips of 30 s built on the chosen tune (ACE-Step 1.5, turbo and SFT models)
- Round 3: one full song and one game loop, made from the chosen clip

## Behavior cases (input -> expected output)
| # | Input | Expected output | Notes |
|---|-------|-----------------|-------|
| 1 | Round 1 starts | 4 clips, clearly different from each other, numbered 1-4 | same loudness, so louder does not win |
| 2 | Owner says "2" | Round 2 uses tune 2 | |
| 3 | Owner says "none" | 4 new tunes, not small edits of the old ones | no AI clips yet |
| 4 | Owner says "2 but sadder" | 2 or 3 new versions of tune 2 | agent turns the words into music changes |
| 5 | A Round 2 clip has lost the tune | Clip is dropped before the owner hears it | |
| 6 | Owner likes no Round 2 clip | Stop, say what failed, suggest another method | do not make more of the same |
| 7 | Owner picks a clip | Full song and loop; two-taps motif placed by hand | |

## Edge cases that must be covered
- Owner likes the tune but not the sound: keep the notes, change the instruments
- Owner likes the sound but not the tune: keep the instruments, write new notes
- A tune sounds like a known song: drop it
- SFT model does not fit on the Kaggle T4: use turbo only, and say so

## Explicitly out of scope
- Floors 2-10 and the endings: nothing new until Floor 1 gets a "yes"
- Vocals: a separate decision after Round 2
- Deleting or replacing any existing track

## Status
- [x] Drafted
- [x] Reviewed by a human (owner said go, 2027-01-01)
- [ ] Implementation matches this contract
- [ ] Golden tests exist for every behavior case above (cases 1, 5 and 7 can be measured; the rest are the owner's ear)
