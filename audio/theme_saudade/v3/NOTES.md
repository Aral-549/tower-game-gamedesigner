# Saudade v3: notes

Goal: a fast J-pop "sad banger" take on the opening theme, made with ACE-Step 1.5 on a free Kaggle T4.

## How it was made
- Script: `kaggle/saudade_v3.py`, pushed as private kernel `sreebhatia/saudade-v3-acestep`.
- It clones ACE-Step 1.5, installs it with `uv sync`, downloads the turbo DiT, VAE, text encoder and the 1.7B LM.
- Each job runs with the LM "thinking" first; if that fails it retries without the LM.
- Settings for every job: A minor, 4/4, 150 s, 8 steps (turbo), guidance 7.0, fixed seed.
- Then Demucs `htdemucs_6s` splits each candidate into 6 stems (FLAC).

## Jobs
| Name | Style | BPM | Seed | Result |
|---|---|---|---|---|
| rock_a | anime rock, instrumental | 170 | 101 | made (run 1) |
| rock_b | anime rock, instrumental | 170 | 102 | made (run 1) |
| pop_a | piano-pop, instrumental | 136 | 201 | made (run 1) |
| pop_b | piano-pop, instrumental | 136 | 202 | made (run 1) |
| vox_a | Japanese vocal demo | 170 | 301 | run 1 failed, see below |
| vox_b | Japanese vocal demo | 170 | 302 | run 1 failed, see below |

Prompts (captions) and lyrics are in `kaggle/saudade_v3.py` (`CAP_ROCK`, `CAP_POP`, `CAP_VOX`, `LYRICS_JA`).

## Run log
- Run 1 (kernel v1, pushed 2026-12-29 22:08 IST): 4 instrumentals made, about 80 s each on the T4.
  Both vocal jobs failed: "NaN or Inf latents", dtype float16. The T4 is an older GPU; float16 overflows there.
  Log: `kaggle/run1_log/`.
- Run 2 (kernel v2, pushed 2026-12-30 16:48 IST): only vox_a and vox_b, with `ACESTEP_DTYPE=float32`.
  Same NaN failure. ACE-Step names that variable in its error hint but never reads it. Log: `kaggle/run1_log/run2_*`.
- Run 3 (kernel v3, pushed 2026-12-30 17:38 IST): only vox_a and vox_b. Real float32: the init module is told
  "ROCm", whose branch defaults to float32 (`ACESTEP_ROCM_DTYPE`). LM on the `pt` backend to save GPU memory.
  Failed: CUDA out of memory while loading the LM (14.56 GiB in use); both jobs then refused for low VRAM.
  Log: `kaggle/run1_log/run3_*`. Vocals stopped here (60 min budget).
- Downloads: add `--page-size 200`. With the default 20 the file listing makes many calls and hits a 429 rate limit.

## Regenerate
```
kaggle kernels push -p kaggle/          # edit ONLY / JOBS in saudade_v3.py first
kaggle kernels output sreebhatia/saudade-v3-acestep -p kaggle_out --file-pattern '^out/'
```
Use `--file-pattern '^out/'`. Without it the download pulls the whole ACE-Step install.
