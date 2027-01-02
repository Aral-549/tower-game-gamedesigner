Batch 3 done: floors 7-10, 2 instrumental songs each (picked from 3 seeds; ACE-Step 1.5 on Kaggle T4, no artist names in prompts), each with a -14 LUFS full track, a bar-cut loop and a 3x seam render, all seams pass; no human has listened yet.

# Floor tracks batch 3: DONE

- Plan for all 10 floors: `PLAN.md`. Licences: `LICENSES.md`.
- Made by private kernel `sreebhatia/tower-floors-batch3`, version 1 (pushed 2026-12-31 11:51 IST, ran ~22 min).
  Script: `kaggle_batch3/floors_batch3.py` (copy of batch 2, new prompts, seeds floor*100 + 31/32/33).
  Run log, job list and prompts: `kaggle_batch3/run1_out/out/`.
- Prompts name no real artist: only genre, instruments, mood and scene (see `CAP` in the script).
- Settings: ACE-Step 1.5 turbo DiT + 5Hz LM 1.7B ("thinking" on for all 12), float16, 8 steps, 4/4, 120 s, fixed seeds.
  Each job took 61-67 s. Instrumental only, no Demucs.
- Loops: `tools/floor_loops.py` (per-file numbers in `tools/<name>.json`). Checks: `tools/seam_key_check.py` ->
  `tools/seam_key.json`, `tools/seam_source_compare.py` (seam vs the song at the same moment), `tools/seam_wav_vs_ogg.py`.
- Host memory was tight, so every song was cut and checked in its own call, one at a time; no temp files are left.

## Files

In each `floor_NN/` folder, per song `<name>`: `<name>_raw.wav` (straight from ACE-Step, 48 kHz, 120 s),
`<name>.wav` + `<name>.ogg` (full track, faded on a bar line, -14 LUFS), `<name>_loop.wav` + `<name>_loop.ogg`
(game loop, same gain as the full track), `<name>_loop3x_check.ogg` (the loop 3 times back to back).

| Floor | File | BPM asked / measured | Key asked / estimated | Full length | Loop (bars, length) | LUFS full / loop | True peak (loop) | Seam check |
|---|---|---|---|---|---|---|---|---|
| 7 machine sky city (guess) | `floor_07/f07_a` | 160 / ~162 | B minor / D major (same notes) | 112.9 s | 32 bars, 47.9 s (bar 33-65) | -14.0 / -14.2 | -1.4 dBTP | pass |
| 7 machine sky city (guess) | `floor_07/f07_c` | 160 / ~162 | B minor / F# minor (1 step) | 112.9 s | 32 bars, 48.0 s (bar 19-51) | -14.0 / -13.3 | -1.8 dBTP | pass |
| 8 two-taps memory lost (guess) | `floor_08/f08_a` | 132 / ~129 | G minor / D minor (1 step) | 114.6 s | 32 bars, 58.5 s (bar 25-57) | -14.0 / -12.6 | -1.6 dBTP | pass |
| 8 two-taps memory lost (guess) | `floor_08/f08_b` | 132 / ~129 | G minor / D minor (1 step) | 109.8 s | 24 bars, 43.7 s (bar 31-55) | -14.0 / -13.3 | -2.3 dBTP | pass |
| 9 dragon | `floor_09/f09_a` | 96 / ~96 | D minor / D minor | 111.8 s | 16 bars, 39.6 s (bar 23-39) | -14.0 / -13.4 | -1.7 dBTP | pass |
| 9 dragon | `floor_09/f09_c` | 96 / ~96 | D minor / D minor | 111.6 s | 16 bars, 40.3 s (bar 5-21) | -14.0 / -14.7 | -1.8 dBTP | pass |
| 10 the top | `floor_10/f10_a` | 84 / ~83 | A minor / A minor | 109.2 s | 16 bars, 45.5 s (bar 7-23) | -14.0 / -13.9 | -1.6 dBTP | pass |
| 10 the top | `floor_10/f10_b` | 84 / ~83 | A minor / A minor | 106.8 s | 16 bars, 45.3 s (bar 10-26) | -14.1 / -13.5 | -1.6 dBTP | pass |

Seam numbers (click score at the seam / same moment in the original song, x loop median):
f07_a 3 / 2.7, f07_c 2.7 / 2.7, f08_a 3.9 / 3.7, f08_b 37 / 38 (drum hit), f09_a 6.4 / 5.8, f09_c 11 / 8.5,
f10_a 15 / 15.5, f10_b 2.4 / 3.0. Sample step at every kept seam is below the song's own 99.9th percentile.
No clipped samples in any source file.

## Spares and why they were dropped (in `floor_NN/rejected/`, do not ship)

| File | Key estimated | Seam | Why dropped |
|---|---|---|---|
| `f07_b` | A minor (asked B minor) | pass | key drift of 2 steps; spare seeds covered it |
| `f08_c` | F major (1 step) | pass | spare; the two kept songs read closer (D minor) |
| `f09_b` | D minor | pass, borderline | seam spike 1383x is above its own loop's top (923x); kept the two cleaner seams |
| `f10_c` | C major (same notes) | pass | spare; the two kept songs read A minor |

No re-run was needed: every floor had 2 songs within one step of the asked key, with clean seams.

## Fix found in this batch (loop tool)

The first cut of floor 10 failed the seam test on all three songs (click score 120-500x vs 2-16x in the song).
The cut points were fine: the loop `.wav` already had the click. Cause: the loudness step (volume, limiter and
resampler in ffmpeg) runs on the loop file alone, and those filters start from silence at the file's first samples.
So the loop's first sample was near 0 while its last was ~0.19. Fix in `tools/floor_loops.py`: master three copies of
the loop back to back and keep the middle one, so both edges are processed like the middle of the song. After the fix
every batch 3 seam passed. Floors 1-6 were not touched, as asked (see risk below).

## Honest weak spots

- **No human has listened to any of this.** All checks are numbers. Listen to the eight `_loop3x_check.ogg` files first.
- **Floors 1-6 may have the same edge problem.** Their loops were made before the fix. Their seam tests passed, but any
  loop that went through the limiter (for example `f01_b`, `f02_b`) could have a small step at its first samples.
  Re-cutting them with the fixed tool is quick and changes nothing else. Not done here, because this item said not to
  touch floors 1-6.
- **Floor 8 is not in G minor.** All three seeds came out one step away (D minor or F major). That is inside the "one step"
  rule, so no re-run, but it is the floor with the weakest key match.
- **f07_c's key reading is weak** (F# minor, confidence 0.42). It may sit closer to B minor by ear.
- **Floors 7 and 8 are guesses** in `PLAN.md`; the story has not decided those worlds yet.
- **Floor 8's "one tap" idea and the two-taps motif elsewhere are not checked.** Asked for in words only.
- **Floor 10's lift to A major** was asked for in words only; the songs read A minor overall.
- **f08_b restarts 6.7 dB quieter** than its end, and **f10_a / f09_c restart ~3 dB louder.** No click, but a level
  change each lap.
- **f07_a and f07_c sound a bit dull on top** (spectrum stops near 16 kHz).
- **f09 loops are short** (16 bars, ~40 s) because the tempo is slow; they will repeat often.
