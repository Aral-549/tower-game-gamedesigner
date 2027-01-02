Batch 2 done: floors 4-6, 2 instrumental songs each (picked from 3 seeds; ACE-Step 1.5 on Kaggle T4, no artist names in prompts), all in the key asked, each with a -14 LUFS full track, a bar-cut loop and a 3x seam render; no human has listened yet.

# Floor tracks batch 2: DONE

- Plan for all 10 floors: `PLAN.md`. Licences: `LICENSES.md`.
- Made by private kernel `sreebhatia/tower-floors-batch2`, version 1 (pushed 2026-12-31 11:18 IST after both GPU slots
  freed; ran ~18 min). Script: `kaggle_batch2/floors_batch2.py` (copy of batch 1 with new prompts and 3 seeds per floor).
  Run log, job list and prompts: `kaggle_batch2/run1_out/out/`.
- Prompts name no real artist: only genre, instruments, mood and scene (see `CAP` in the script).
- Settings: ACE-Step 1.5 turbo DiT + 5Hz LM 1.7B ("thinking" on for all 9), float16, 8 steps, 4/4, 120 s, fixed seeds
  (seed = floor*100 + 21/22/23). Each job took 59-65 s. Instrumental only, no Demucs.
- Loops: `tools/floor_loops.py` (per-file numbers in `tools/<name>.json`). Click test and key estimate:
  `tools/seam_key_check.py` -> `tools/seam_key.json`.

## Files

In each `floor_NN/` folder, per song `<name>`: `<name>_raw.wav` (straight from ACE-Step, 48 kHz, 120 s),
`<name>.wav` + `<name>.ogg` (full track, faded on a bar line, -14 LUFS), `<name>_loop.wav` + `<name>_loop.ogg`
(game loop, same gain as the full track), `<name>_loop3x_check.ogg` (the loop 3 times back to back).

| Floor | File | BPM asked / measured | Key asked / estimated | Full length | Loop (bars, length) | LUFS full / loop | True peak (loop) | Seam check |
|---|---|---|---|---|---|---|---|---|
| 4 drowned harbour (guess) | `floor_04/f04_b` | 128 / ~129 | F major / F major | 113.8 s | 24 bars, 44.7 s (bar 22-46) | -14.0 / -14.1 | -1.5 dBTP | pass |
| 4 drowned harbour (guess) | `floor_04/f04_c` | 128 / ~129 | F major / F major | 111.1 s | 24 bars, 45.1 s (bar 19-43) | -14.1 / -14.4 | -1.5 dBTP | pass (borderline, see below) |
| 5 mother's death (guess) | `floor_05/f05_b` | 140 / ~144 | A minor / A minor | 108.6 s | 24 bars, 41.1 s (bar 15-39) | -14.0 / -13.5 | -1.3 dBTP | pass |
| 5 mother's death (guess) | `floor_05/f05_c` | 140 / ~144 | A minor / A minor | 110.2 s | 24 bars, 41.1 s (bar 15-39) | -14.0 / -13.3 | -1.7 dBTP | pass |
| 6 lich | `floor_06/f06_b` | 124 / ~123 | E minor / E minor | 114.8 s | 24 bars, 47.0 s (bar 13-37) | -14.0 / -14.1 | -1.2 dBTP | pass |
| 6 lich | `floor_06/f06_c` | 124 / ~123 | E minor / E minor | 107.7 s | 16 bars, 31.0 s (bar 12-28) | -14.0 / -15.2 | -1.7 dBTP | pass |

## Spares and why they were dropped (in `floor_NN/rejected/`, do not ship)

| File | Key estimated | Seam | Why dropped |
|---|---|---|---|
| `f04_a` | A minor (asked F major) | fail | key drift and a click: seam high-frequency energy 139x vs 27x in the song there; sample step 0.71 vs song's top 0.18 |
| `f05_a` | A minor | weak | sample step at seam 0.47 vs song's top 0.19 (likely a soft click) |
| `f06_a` | E minor | fail | clear click: seam high-frequency energy 1462x vs 4x in the song at that spot |

No song drifted more than one step from its asked key except `f04_a`; the spare seeds covered it, so no re-run was needed.

## How the seam check works

- Loops are cut on beat-tracker bar lines, in whole 4-bar phrases, with a half-beat crossfade at the start.
- Measured on the decoded `_loop.ogg` played 3 times. Click score = energy above 6 kHz in 6 ms at the seam, over the
  loop's median. It "passes" when it is not above the loop's own 99th percentile and not far above what the original
  song has at that same moment (a drum hit there is music, not a click).
- `f04_b` (382x) and `f06_b` (184x): the seam sits on a drum hit; the original song has 490x and 126x there. Pass.
- `f04_c`: click score 42x, inside its own loop range (p99 1067x), but the source has only 5x there and the sample step
  (0.21) is above the song's usual top (0.13). No hard click by the numbers, but it is the one to listen to first.
- No clipped samples in any source file.

## Honest weak spots

- **No human has listened to any of this.** All checks are numbers. Listen to the six `_loop3x_check.ogg` files first.
- **Floors 4 and 5 are guesses.** The story notebook has not decided those worlds (see `PLAN.md`). Floor 5 is the
  guessed "mother's death" midpoint. If the story changes, these may need new prompts.
- **Two taps motif not checked.** Asked for in words only; ACE-Step does not know it. Likely needs a hand overlay in a DAW.
- **Key estimates are rough** (one chroma profile per song). F major and D minor share notes, so floor 4's reading could
  be either; the estimate said F major for both picks.
- **BPM is rough**: floor 5 came out ~144, a bit faster than the 140 asked.
- **f06_c is short and quiet**: 16-bar loop (31 s), loop is 1.2 LU below the full track, and it restarts ~5 dB louder
  than it ends. The player will hear it repeat often.
- **f05_b and f05_c loops use the same bar range** (bars 15-39) but are different songs.
- Loops are 31-47 s. On a long floor they will repeat a lot. Longer loops need longer generations.
