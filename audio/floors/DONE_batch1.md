Batch 1 done: floors 1-3, 2 instrumental candidates each (ACE-Step 1.5 on Kaggle T4), each with a -14 LUFS full track, a bar-cut seamless loop and a 3x seam render; no human has listened yet.

# Floor tracks batch 1: DONE

- Plan for all 10 floors: `PLAN.md`. Licences: `LICENSES.md`.
- Made by private kernel `sreebhatia/tower-floors-batch1`, version 1 (pushed 2026-12-30 23:18 IST, queued ~27 min,
  ran ~15 min). Script: `kaggle/floors_batch1.py`; run log and job list: `kaggle/run1_out/out/`.
- Settings: ACE-Step 1.5 turbo DiT + 5Hz LM 1.7B ("thinking" on for all 6), float16, 8 steps, 4/4, 120 s, fixed seeds.
  Each job took about 61-67 s on the T4. Instrumental only, no Demucs.
- Loops and masters: `tools/floor_loops.py` (per-file numbers in `tools/<name>.json`). Click test and key estimate:
  `tools/seam_key_check.py` -> `tools/seam_key.json`.

## Files

In each `floor_NN/` folder, per candidate `<name>`:
`<name>_raw.wav` (straight from ACE-Step, 48 kHz, 120 s), `<name>.wav` + `<name>.ogg` (full track, faded on a bar line,
-14 LUFS), `<name>_loop.wav` + `<name>_loop.ogg` (game loop, same gain as the full track), `<name>_loop3x_check.ogg`
(the loop played 3 times back to back, to hear the seam).

| Floor | File | BPM asked / measured | Key asked / estimated | Full length | Loop (bars, length) | LUFS full / loop | True peak | Seam check |
|---|---|---|---|---|---|---|---|---|
| 1 neon city | `floor_01/f01_a` | 150 / ~152 | A minor / C major (same notes) | 107.8 s | 36 bars, 57.6 s (bar 11-47) | -14.0 / -14.1 | -1.7 dBTP | pass |
| 1 neon city | `floor_01/f01_b` | 150 / ~152 | A minor / A minor | 112.2 s | 32 bars, 50.5 s (bar 30-62) | -14.0 / -14.1 | -1.6 dBTP | pass |
| 2 dwarves | `floor_02/f02_a` | 138 / ~136 | D minor / D minor | 109.2 s | 24 bars, 42.3 s (bar 10-34) | -14.0 / -13.7 | -1.4 dBTP | pass |
| 2 dwarves | `floor_02/f02_b` | 138 / ~136 | D minor / D minor | 113.0 s | 20 bars, 35.2 s (bar 20-40) | -14.0 / -13.5 | -1.6 dBTP | pass |
| 3 elves | `floor_03/f03_a` | 112 / ~112 | C major / C major | 113.6 s | 24 bars, 51.3 s (bar 10-34) | -14.0 / -14.7 | -1.6 dBTP | pass |
| 3 elves | `floor_03/f03_b` | 112 / ~117 | C major / E minor | 110.1 s | 24 bars, 49.8 s (bar 15-39) | -14.1 / -14.1 | -1.3 dBTP | pass |

How the seam check works:
- The loop is cut on bar lines found by a beat tracker, in whole 4-bar phrases. Its first half-beat is crossfaded
  with the audio that follows the cut, so the wave is continuous across the seam.
- Measured on the decoded `_loop.ogg` rendered 3 times: the sample step at both seams is inside the song's normal range,
  and the energy above 6 kHz at the seam (where a click would show) is no higher than the song's own drum hits.
  For `f01_b` and `f03_b` the seam lands on a big downbeat hit; the same hit is in the original song at that point
  (f03_b: 4897x median in the source vs 3124x at the seam), so it is music, not a click.
- No clipped samples in any source file.

## Honest weak spots

- **No human has listened to any of this.** All checks are numbers. Someone must listen to the six `_loop3x_check.ogg`
  files and the full tracks before any is used.
- **Artist names were in the prompts of this run.** Floor 1 said "Eve style" and floor 3 said "Tame Impala style". That
  breaks our own "style words only" rule. The fix is in `kaggle/floors_batch1.py`, but the re-push was refused
  ("Maximum batch GPU session count of 2 reached") because another chat's kernel held the second GPU slot. See
  `LICENSES.md`. Floors 1 and 3 are good candidates to regenerate with the fixed script once a slot is free.
- **Two taps motif not checked.** It was only asked for in words ("two short muted guitar stabs"). ACE-Step does not know
  it, and nothing here proves it is in the audio. It will likely need to be added by hand in a DAW.
- **Keys drift.** f03_b came out nearer E minor, not C major. f01_a reads as C major, which uses the same notes as A minor;
  by ear it may still sit in A minor. Key estimates are rough (one chroma profile per song).
- **BPM numbers are rough.** The beat tracker steps in coarse jumps (136, 152). f03_b may really be faster than asked.
- **Loop seam level jump in f01_a:** the loop restarts about 5.7 dB louder than it ends (the start is a bigger section).
  Not a click, but the player may hear the music "jump up" each lap.
- **f02_a sounds dull on top:** its spectrum stops near 15.7 kHz (others reach ~20 kHz).
- Loops are short (35-58 s). On a long floor the player will hear them repeat. Longer loops need longer generations.
- Loops start on the first bar that the beat tracker marks as bar 1. If the tracker picked the wrong beat as "1", the loop
  is still seamless but may start mid-phrase.
- Story rows for floors 4, 5, 7, 8 in `PLAN.md` are guesses; the story notebook has not decided those worlds yet.
