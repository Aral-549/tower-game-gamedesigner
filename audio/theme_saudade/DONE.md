# Saudade: opening theme, v2 (done)

Made by the fallback route: notes written as MIDI in python, rendered with a free SoundFont. See `NOTES.md` for how.
Nobody has listened to it yet. Everything below is measured, not heard.

## Files (all in this folder)
| File | What |
|---|---|
| `theme_full.wav` / `.ogg` / `.mid` | full theme, 152.5 s, A minor, 80 BPM |
| `menu_loop.wav` / `.ogg` / `.mid` | seamless menu loop, 72.0 s (24 bars) |
| `stems/*.wav` | 7 stems of the full theme: piano, strings, pad, bass, drums, guitar, lead |
| `stems_loop/*.wav` | the same 7 stems for the loop |
| `kaggle/acestep_saudade.ipynb` | ACE-Step 1.5 on a Kaggle T4 (prompts and seeds 11, 12, 13), not yet run |
| `NOTES.md` | BPM, key, tools, prompts, seeds, how to regenerate, ACE-Step log |
| `LICENSES.md` | every licence |
| `compose_saudade.py`, `check_audio.py`, `gen_acestep.py`, `post_saudade.py` | scripts |
| `v1_sketch/` | the older 56 s numpy sketch, kept, not the deliverable |

## What was measured
- Full theme: 152.5 s, 44.1 kHz stereo, loudness -15.6 LUFS, peak -1.5 dBFS, no clipped samples. Short-term loudness rises from about -18.4 LUFS (intro) to about -14 LUFS (last chorus), so it does grow.
- Menu loop: 72.0 s, -15.8 LUFS, peak -1.5 dBFS. Seam test (loop played twice, step size at the join): 0.084 at the seam, against 0.077 for the 99.9th percentile of normal steps and 0.26 as the largest step in the music. So no click at the join. Loop made by rendering 3 passes and cutting the middle one.
- Two taps: two A4 notes, same loudness (measured peak 0.0987 both), 0.75 s apart, at 147.0 s and 147.76 s. They are the last sound of the full theme. They also end the intro, verse A, and the loop.
- Stems add up to the mix with one shared gain.

## What sounds weak (expected, not heard)
- Instruments are General MIDI SoundFont sounds. They will sound like a tidy MIDI demo, not a real band. The "Juno pad" and "tape warmth" are only effects on stock sounds.
- Drums and guitar are plain patterns. The groove is stiff and the lead is a basic saw. It is not close to Creepy Nuts or YOASOBI energy.
- The melody is simple and mine, not tested on anyone. It may be too plain for a theme.
- The lead and guitar stems are quiet next to piano and drums (lead mean about -37 dB vs piano -22 dB); mix balance was fixed by numbers only.
- The loop's last 50 ms is much quieter than its first 50 ms (RMS 0.064 vs 0.183), because it ends on the soft taps and starts on a kick. The join has no click, but it may feel like a small gap.
- The intro is already fairly loud (-18 LUFS); it may not feel like a quiet start.
- No vocal-demo version was made.
- ACE-Step 1.5 did not give any audio: it loaded on the 4 GB GPU but the PC ran out of RAM twice. The Kaggle notebook is untested. `post_saudade.py` is untested (no ACE-Step audio exists).
- SoundFont sample origin carries a small doubt (see `LICENSES.md`).

## Next, if wanted
Listen and mark what to change; run the Kaggle notebook for an ACE-Step version; or re-render the MIDI with better free instruments.
