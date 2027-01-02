# Saudade v3: J-pop "sad banger" candidates (ACE-Step 1.5, Kaggle T4)

Nobody has listened yet. Everything below is measured, not heard.

## Candidates (`candidates/`)
Each is in `.ogg` (game) and `.wav` (master, 48 kHz stereo).

| File | Style | BPM | Key | Length | Loudness | Peak | Range (LRA) |
|---|---|---|---|---|---|---|---|
| `saudade_v3_rock_a` | anime rock | 170 | A minor | 150 s | -13.3 LUFS | -1.0 dBFS | 3.1 LU |
| `saudade_v3_rock_b` | anime rock | 170 | A minor | 150 s | -13.6 LUFS | -1.0 dBFS | 3.6 LU |
| `saudade_v3_pop_a` | piano-pop | 136 | A minor | 150 s | -13.8 LUFS | -0.9 dBFS | 9.7 LU |
| `saudade_v3_pop_b` | piano-pop | 136 | A minor | 150 s | -13.7 LUFS | -1.0 dBFS | 2.7 LU |
## Vocal demos: not made (stopped)
The two Japanese vocal demos (`vox_a`, `vox_b`) failed on all three Kaggle runs. We stopped trying.

| Run | What we changed | Result |
|---|---|---|
| 1 | float16 (default on T4) | NaN, no audio |
| 2 | `ACESTEP_DTYPE=float32` | same NaN; ACE-Step never reads that variable |
| 3 | real float32 path, LM on plain PyTorch | out of GPU memory: float32 model + 1.7B LM need more than the T4's 15 GB |

Logs: `kaggle/run1_log/run2_*`, `kaggle/run1_log/run3_*`.
Ways to try later, if vocals are wanted: a bigger GPU (Ampere or newer, 24 GB+), the smaller 0.6B LM, or a shorter song.
The four instrumentals above are the v3 deliverable.

## Stems (`stems/<name>/`)
6 FLAC stems per candidate from Demucs `htdemucs_6s`: vocals, drums, bass, guitar, piano, other.
Mean level (dB):

| Name | drums | bass | piano | other | guitar | vocals |
|---|---|---|---|---|---|---|
| rock_a | -20.7 | -22.2 | -26.0 | -26.0 | -35.1 | -61.7 |
| rock_b | -19.5 | -21.3 | -27.9 | -25.0 | -45.2 | -45.6 |
| pop_a | -20.2 | -25.1 | -22.2 | -26.3 | -64.2 | -61.8 |
| pop_b | -19.0 | -22.0 | -22.4 | -31.8 | -47.5 | -49.0 |

Very low stems (below about -45 dB) are mostly bleed, not a real part.
In the rock tracks, Demucs put much of the distorted guitar in "other", not "guitar".

## What may be weak (expected, not heard)
- No menu loop yet. Pick a candidate first, then cut the loop from it.
- The "two taps" ending motif from v2 is not in these. ACE-Step does not know it.
- pop_a ends loud (last 5 s at -35.6 dB mean). It may stop abruptly. The other three fade out.
- AI songs can wander in form. Choruses may not land where planned.

## Other files
| File | What |
|---|---|
| `LICENSES.md` | every licence, all free to ship |
| `NOTES.md` | prompts, seeds, run log, how to regenerate |
| `kaggle/saudade_v3.py`, `kaggle/kernel-metadata.json` | the Kaggle script |
| `kaggle/run1_log/` | run 1 log and job results |
