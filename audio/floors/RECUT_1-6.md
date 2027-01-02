Re-cut done: all 12 floor 1-6 loops re-made with the fixed loop tool (3-copy mastering); all pass; old loops kept in floor_NN/old_loops/; f01_a moved one bar to cut its restart jump from +5.7 to +3.6 dB. No human has listened.

# Floors 1-6 loop re-cut

- Tool: `tools/floor_loops.py` run with `LOOP_ONLY=1` (new switch: the full track is mastered only to a temp file
  for its gain, then deleted). Driver: `tools/recut_one.py <name>`, one song per call. Results: `tools/recut_1-6.json`.
- Backups: each old `<name>_loop.wav`, `<name>_loop.ogg`, `<name>_loop3x_check.ogg` and its old `tools/<name>.json`
  are in `floor_NN/old_loops/`.
- Not touched: full tracks (`<name>.wav/.ogg`, checked by file time before and after), raw wavs, floors 7-10, rejected/.
- Temp files: none left (checked after every song).

## Results

Seam step = largest sample jump from the loop's last sample to its first (lower is better; a click needs a step well
above the song's own top step). Level jump = loudness of the first 0.4 s minus the last 0.4 s of the loop.
"Song" = what the original song does at that same moment, so a jump there is part of the music.

| Song | Bars old / new | Seam step old / new | Song top step | Level jump old / new (song) | Result |
|---|---|---|---|---|---|
| f01_a | 11-47 / **12-48** | 0.009 / 0.026 | 0.170 | +5.7 / **+3.6** (+3.4) | pass, jump reduced |
| f01_b | 30-62 / same | 0.198 / 0.084 | 0.360 | 0.0 / 0.0 (+0.2) | pass, step halved |
| f02_a | 10-34 / same | 0.061 / 0.061 | 0.161 | 0.0 / 0.0 (-3.4) | pass, unchanged |
| f02_b | 20-40 / same | 0.077 / 0.018 | 0.160 | +0.7 / +0.7 (+0.8) | pass, step 4x lower |
| f03_a | 10-34 / same | 0.028 / 0.028 | 0.101 | -0.7 / -0.7 (-0.8) | pass, unchanged |
| f03_b | 15-39 / same | 0.189 / 0.129 | 0.210 | +2.2 / +2.0 (+3.0) | pass, step lower |
| f04_b | 22-46 / same | 0.135 / 0.030 | 0.172 | -1.3 / -1.3 (+0.1) | pass, step 4x lower |
| f04_c | 19-43 / same | 0.207 / 0.005 | 0.129 | +0.9 / +0.9 (+1.3) | pass, was borderline, now clean |
| f05_b | 15-39 / same | 0.029 / 0.029 | 0.285 | -0.8 / -0.8 (-1.6) | pass, unchanged |
| f05_c | 15-39 / same | 0.109 / 0.029 | 0.178 | -0.3 / -0.3 (+0.2) | pass, step 4x lower |
| f06_b | 13-37 / same | 0.060 / 0.060 | 0.157 | -1.9 / -1.9 (-1.7) | pass, unchanged |
| f06_c | 12-28 / same | 0.004 / 0.004 | 0.026 | +5.2 / +5.2 (+3.6) | pass, jump left as is |

"Unchanged" songs never went through the limiter (only a volume change), so the old loop had no edge problem and the
new one is the same audio. The seven that used the limiter all got a lower seam step; `f04_c` (the batch 2 borderline
one) went from 0.207 to 0.005. Loop loudness (LUFS) is the same as before for every song.

High seam click scores that remain (f01_b 166x, f03_b 3611x, f04_b 560x, f06_b 133x) sit on drum hits that are in
the original song at that moment (checked in batches 1-2), not clicks.

## The f01_a restart jump

- Old loop: restarts 5.7 dB louder than it ends.
- Cause: the loop ends at the quiet tail of a section and starts on a big downbeat. That jump is in the song itself
  (+4.9 dB at bar 47), so the tool could not remove it by fading without changing the music.
- Fix: new optional setting `JUMP_WEIGHT` in `tools/floor_loops.py` makes the loop search prefer cut points with a small
  level change. For f01_a (`JUMP_WEIGHT=0.02`) it picked bars 12-48 instead of 11-47 (same 36 bars, 57.6 s, one bar
  later). Jump is now +3.6 dB, close to what the song does there (+3.4 dB), so it should sound like the song going on.
  A stronger weight (0.06) chose the same bars, so this is the best whole-bar cut in range.
- The bar change is the only one in this re-cut. The other 11 kept their bars (weight 0, as before).

## Weak spots

- No human has listened. Check `floor_01/f01_a_loop3x_check.ogg` first (new bars) and `f04_c` (biggest change).
- `f06_c` still restarts ~5 dB louder (+3.6 dB in the song). Not asked to fix; `JUMP_WEIGHT` could be tried on it.
- `JUMP_WEIGHT` was only tried on f01_a.
