Endings v1 + floors 1/3 redo done: 3 ending themes (2 full instrumental songs each, picked from 3 seeds) and new floor 1 and floor 3 songs made with plain style words only (2 each, picked from 3 seeds); all from ACE-Step 1.5 on Kaggle; no human has listened yet.

# Ending themes + floor 1/3 redo: DONE

- Made by private kernel `sreebhatia/tower-endings-v1`, version 1 (pushed 2026-12-31 14:08 IST after the GPU slots
  freed up, ran 22 min). Script: `kaggle/endings_v1.py` (copy of `floors/kaggle_batch3/floors_batch3.py`, new prompts).
  Run log, job list and prompts: `kaggle/run1_out/out/` (`log.txt`, `jobs.json`, `done.json`).
- Prompts name no real artist: only genre, instruments, mood and scene (see `CAP` in the script).
- Settings: ACE-Step 1.5 turbo DiT + 5Hz LM 1.7B ("thinking" on for all 15), float16, 8 steps, 4/4, fixed seeds.
  Endings 160 s asked, floors 120 s. Each job took 58-78 s. Instrumental only, no Demucs.
- Licences: `LICENSES.md` (this folder) and new rows in `../floors/LICENSES.md`.
- Host memory was tight, so every song was mastered or cut in its own process, one at a time; no temp files left.

## Ending themes (full songs, not loops)

Tool: `tools/ending_master.py <ending> <name>` (numbers per song in `tools/<name>.json`). It trims silence at the start
and after the last sound (keeps 0.6 s of natural ring-out, 40 ms anti-click), sets -14 LUFS, true peak under -1 dBTP.
It adds **no fade-out**. Per song: `<name>_raw.wav` (straight from ACE-Step), `<name>.wav` + `<name>.ogg` (master).

| Ending (story) | File | Seed | BPM asked / measured | Key asked / read (whole, last 20 s) | Length | How it ends (last 12 s, dB vs song) | LUFS / peak |
|---|---|---|---|---|---|---|---|
| (a) he becomes the keeper | `keeper/keeper_s2` | 1102 | 128 / ~129 | D minor / F major (same notes), ends D major | 153.3 s | full band to ~6 s before the end, then rings out | -14.0 / -1.2 dBTP |
| (a) he becomes the keeper | `keeper/keeper_s3` | 1103 | 128 / ~129 (half-time read 64.6) | D minor / F major (same notes), ends D minor | 156.2 s | quiet piano outro, a last hit ~4 s before the end, then rings out | -14.0 / -1.3 dBTP |
| (b) the tower takes her | `tower_takes_her/tower_takes_her_s1` | 1201 | 140 / ~140 (half-time read 69.8) | E minor / E minor, ends E minor | 156.2 s | full band to the last 4 s, a hard stop, then rings out | -14.0 / -1.6 dBTP |
| (b) the tower takes her | `tower_takes_her/tower_takes_her_s2` | 1202 | 140 / ~144 | E minor / E minor, ends E minor | 159.7 s | soft outro, a last hit ~2 s before the end | -14.0 / -2.1 dBTP |
| (c) both go home | `both_go_home/both_go_home_s1` | 1301 | 120 / ~118 | A major / C major (= A minor notes), ends A minor | 154.5 s | full band to ~6 s before the end, a stop, then a ~5 s ring-out | -14.0 / -1.5 dBTP |
| (c) both go home | `both_go_home/both_go_home_s2` | 1302 | 120 / ~118 | A major / C major, ends C major | 158.1 s | break, a final hit ~2 s before the end, then rings out | -14.0 / -1.7 dBTP |

No clipped samples in any source file. "Ends ..." = key read of the last 20 s only.

Spares (in `<ending>/rejected/`, do not ship):

| File | Why dropped |
|---|---|
| `keeper/rejected/keeper_s1` | last 12 s stay quiet (~-21 dB) with no clear final hit; ends in A minor, not the home D minor |
| `tower_takes_her/rejected/tower_takes_her_s3` | drops out ~9 s before the end and trails off quietly; weakest key read (0.59) |
| `both_go_home/rejected/both_go_home_s3` | slow 7 s slide at the end, the closest to a fade-out |

## Floors 1 and 3 redo (plain style words)

Same plan as `../floors/PLAN.md` (floor 1: 150 BPM, A minor; floor 3: 112 BPM, C major), same instruments and mood,
no artist names. Cut with the fixed `../floors/tools/floor_loops.py` (3-copy mastering, no edge click). Checks:
`seam_key_check.py` -> `tools/seam_key.json`, `seam_source_compare.py`. Same files per song as batch 3.
The old `f01_a/b` and `f03_a/b` songs were not touched.

| Floor | File | Seed | BPM asked / measured | Key asked / read | Full length | Loop (bars, length) | LUFS full / loop | True peak (loop) | Seam check (click score / song at same spot) |
|---|---|---|---|---|---|---|---|---|---|
| 1 neon city | `floor_01/f01_d` | 141 | 150 / ~152 | A minor / A minor (0.88) | 114.9 s | 32 bars, 51.2 s (bar 27-59) | -14.0 / -14.0 | -1.6 dBTP | pass (1.2 / 1.4) |
| 1 neon city | `floor_01/f01_e` | 143 | 150 / ~152 | A minor / C major (same notes, 0.69) | 110.5 s | 32 bars, 51.0 s (bar 30-62) | -14.0 / -13.2 | -1.4 dBTP | pass (8.8 / 7.8) |
| 3 elves' spring day | `floor_03/f03_d` | 341 | 112 / ~112 | C major / C major (0.70) | 110.1 s | 16 bars, 33.7 s (bar 30-46) | -14.0 / -14.1 | -1.6 dBTP | pass (100 / 91, a drum hit) |
| 3 elves' spring day | `floor_03/f03_e` | 342 | 112 / ~112 | C major / C major (0.77) | 110.0 s | 16 bars, 33.6 s (bar 5-21) | -13.9 / -14.1 | -1.7 dBTP | pass (0.6 / 0.5) |

`f01_e` was made as `f01_f` (seed 143) and renamed after picking; its numbers are in `../floors/tools/f01_e.json`.
Spares (do not ship): `floor_01/rejected/f01_e_seed142*` (key read D minor, weak 0.40) and `floor_03/rejected/f03_f*`
(weakest key read 0.60; seam passes). Their numbers: `../floors/tools/rejected/`.

## Honest weak spots

- **No human has listened to any of this.** All checks are numbers. Listen to the six endings first, to the very end.
- **"Both go home" never lifts to A major.** Both kept songs read C major (the same notes as A minor) overall. s2 ends
  on a C major feel, s1 ends in A minor. A true A major lift would need a hand edit or another run.
- **The two-taps final sound is not checked.** It was asked for in words ("two short soft piano notes", and "answered by
  two more" for both go home). The tool only lists the last onsets; it cannot tell if they are the motif. Likely needs a
  hand-made overlay in a DAW, same as Saudade v3 and the floors.
- **keeper_s2 ends on a D major chord** (a bright last chord in a minor song). It may sound like hope; the story is
  lonely. keeper_s3 stays in D minor.
- **Quiet endings:** keeper_s3 and tower_takes_her_s2 spend their last 12 s ~15-20 dB below the song level, so they end
  softly. Not a fade (each has a final hit), but less of a "big finish".
- **both_go_home_s1 rings out for ~5 s** after the band stops. It reads as a decay, not a fade, but check by ear.
- **Endings are instrumental.** Vocals failed on the free T4 (NaN, see Saudade v3 notes), so no sung ending theme yet.
- **f01_d restarts 2.6 dB quieter** each lap; f01_e's loop is 0.8 dB louder than its full track.
- **Floor 3 loops are short** (16 bars, ~34 s), as in batch 1.
- **Lengths** came out 153-160 s, inside the 2-3 min ask; none is near 3 min.
- Kaggle note for next time: the kernel leaves the ACE-Step folder in its output, so download with
  `kaggle kernels output <kernel> -p <dir> --file-pattern '^out/' --page-size 200` (the default page size hit a 429 rate limit).
