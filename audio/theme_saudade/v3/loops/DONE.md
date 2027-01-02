All 4 Saudade v3 candidates now have a bar-cut menu loop (53-73 s, seam checked) and a -14 LUFS full mix; nobody has listened yet.

**No human has listened to any of these files.** Every number below is measured by script, not heard.

## Files

| File | What |
|---|---|
| `<name>_menu_loop.ogg` | menu loop, starts and ends on a bar line, loops with no gap |
| `<name>_theme_full.ogg` | full song, 10 ms fade-in, 4-bar fade-out ending on a bar line, -14 LUFS |
| `tools/loops.py` | the script (`tools/venv/bin/python tools/loops.py <name>`) |
| `tools/<name>.json` | every measured number, including exact sample positions |
| `tools/venv/` | Python venv with librosa (build tool only, not shipped; safe to delete) |

`<name>` = `rock_a`, `rock_b`, `pop_a`, `pop_b`. Vorbis quality 7, 48 kHz stereo.
Sources in `candidates/` and `stems/` were only read, never changed.

## How
- **BPM**: librosa's own guess is coarse (172.27 / 136.0 are just its step sizes). AI songs keep one tempo, so the script fits one exact beat grid to the onsets (0.005 BPM steps). The fitted BPM is the one used.
- **Bar 1** = first downbeat of that grid. The downbeat is guessed from where the kick (below 150 Hz) hits hardest. This guess may be off by a beat.
- **Loop pick**: search all bar-aligned spans of 46-74 s, away from intro (first 4 bars) and fade (last 10 bars). Score: the bars after the end point must match the bars after the start point (harmony + level), and the 400 ms level jump across the seam must be under 0.7 dB.
- **Seam**: the first half-beat of the loop is an equal-power crossfade from "what follows the end point" into the start. So the last sample flows straight into the first.
- **Loudness**: the full song is gained to -14 LUFS. The loop gets the same gain, so menu and theme match. A limiter runs only when true peak would pass -1 dBTP.
- **Seam check**: decode the loop `.ogg`, play it 3x back to back, measure at both seams. "Seam delta" = biggest sample step at the seam. Compare with the song's own 99th-percentile step. "Seam jump" = level of 400 ms after the seam minus 400 ms before.

## rock_a (anime rock)

| Item | Value |
|---|---|
| BPM (fitted / librosa / asked) | 169.96 / 172.27 / 170 |
| Bar length | 1.4121 s, bar 1 at 0.041 s |
| Loop bars | 40 to 92 (52 bars) |
| Loop span in source | 55.111 s to 128.538 s (samples 2645313-6169803) |
| Loop length | 73.43 s |
| Seam delta (3x render) | 0.0278 at both seams (song p99: 0.1093) |
| Seam loudness jump | -0.83 dB (limit 1 dB) |
| Loop LUFS / true peak | -13.9 LUFS / -1.9 dBTP |
| Full length / fade from | 147.39 s / 141.25 s |
| Full LUFS / true peak / LRA | -14.0 LUFS / -1.6 dBTP / 3.0 LU |
| Limiter | no (gain -0.7 dB only) |

## rock_b (anime rock)

| Item | Value |
|---|---|
| BPM (fitted / librosa / asked) | 172.08 / 172.27 / 170 |
| Bar length | 1.3947 s, bar 1 at 0.247 s |
| Loop bars | 11 to 58 (47 bars) |
| Loop span in source | 14.193 s to 79.742 s (samples 681272-3827624) |
| Loop length | 65.55 s |
| Seam delta (3x render) | 0.0183 at both seams (song p99: 0.1329) |
| Seam loudness jump | -0.09 dB |
| Loop LUFS / true peak | -14.1 LUFS / -1.4 dBTP |
| Full length / fade from | 145.79 s / 139.71 s |
| Full LUFS / true peak / LRA | -14.0 LUFS / -1.3 dBTP / 3.8 LU |
| Limiter | no (gain -0.4 dB only) |

## pop_a (piano-pop)

| Item | Value |
|---|---|
| BPM (fitted / librosa / asked) | 134.25 / 136.0 / 136 |
| Bar length | 1.7876 s, bar 1 at 0.110 s |
| Loop bars | 32 to 65 (33 bars) |
| Loop span in source | 55.527 s to 114.519 s (samples 2665283-5496910) |
| Loop length | 58.99 s |
| Seam delta (3x render) | 0.0747 at both seams (song p99: 0.1761) |
| Seam loudness jump | +0.13 dB |
| Loop LUFS / true peak | -13.7 LUFS / -1.6 dBTP |
| Full length / fade from | 147.20 s / 139.55 s |
| Full LUFS / true peak / LRA | -14.0 LUFS / -1.5 dBTP / 9.6 LU |
| Limiter | yes, light (peaks only) |

## pop_b (piano-pop)

| Item | Value |
|---|---|
| BPM (fitted / librosa / asked) | 135.16 / 136.0 / 136 |
| Bar length | 1.7757 s, bar 1 at 1.218 s |
| Loop bars | 29 to 59 (30 bars) |
| Loop span in source | 50.937 s to 104.207 s (samples 2444985-5001955) |
| Loop length | 53.27 s |
| Seam delta (3x render) | 0.0082 at both seams (song p99: 0.0935) |
| Seam loudness jump | -0.47 dB |
| Loop LUFS / true peak | -14.1 LUFS / -1.2 dBTP |
| Full length / fade from | 147.32 s / 139.72 s |
| Full LUFS / true peak / LRA | -14.0 LUFS / -1.3 dBTP / 2.7 LU |
| Limiter | no (gain -0.3 dB only) |

All four seams pass: sample step below the song's own normal steps, level jump under 1 dB.

## Weak spots (honest, measured not heard)
- **Nobody listened.** A clean seam in numbers can still sound wrong: a melody cut mid-phrase, or a drum fill that jumps back.
- **Odd bar counts.** rock_b (47), pop_a (33) and pop_b (30) loops are not 8- or 16-bar phrases. Phrases may restart in an odd spot. If they sound off, cut to 32 or 48 bars.
- **Tempo is not what was asked.** ACE-Step was told 170 / 136. Measured: rock_b 172.08, pop_a 134.25, pop_b 135.16. Only rock_a is on target. Fine for the game, but beat-synced game events must use the measured BPM.
- **Small drift in pop_a.** First half fits 134.24 BPM, second half 134.37. Bars late in pop_a may sit a few tens of ms off the grid.
- **Downbeat is a guess.** pop_b's bar 1 starts at 1.218 s (beat 3 of the grid), picked by kick strength. If it is really beat 1, all pop_b bar numbers shift by half a bar. The loop is still a whole number of bars long, so it still loops cleanly.
- **Very little harmony change.** 89-97% of bars have near-identical chords to some other bar 8+ bars away (rock_a 97%, pop_b 96%, pop_a 92%, rock_b 89%). The songs likely circle one A-minor progression. Good for a loop; may feel samey as a 2.5-minute theme. This is a rough chroma measure.
- **Big level swings inside pop_a.** Bar-to-bar level changes up to 7.2 dB (LRA 9.6 LU, the others 2.7-3.8 LU). Its loop has quiet and loud parts. rock_a is the most even (max 2.8 dB).
- **Full songs end 2.6-4.2 s early.** The fade ends on the last bar line where the music is still above -45 dB. The original tails were near silence.
- **pop_a ended loud** (see `../DONE.md`). It now has a 7.6 s (4-bar) fade. It may sound like a radio fade, not a written ending.
- **Spectrum.** No clipped samples, no DC problem (offset under 0.0012). Content reaches 19.3-20 kHz, so no obvious low-bitrate cut-off. rock_b has the least top end (0.16% of energy above 16 kHz vs 0.55% for rock_a); it may sound duller. Typical AI artefacts (smeared cymbals, warbly sustained notes) cannot be found by these checks. They need ears.
- **The "two taps" ending motif** from v2 is still missing (see `../DONE.md`).
- **Game engine**: Vorbis loops are gapless in Godot/Unity/most engines, but check "loop" is turned on for the `.ogg` import and no loop offset is set.
